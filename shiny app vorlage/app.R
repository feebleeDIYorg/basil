library(shiny)
library(ggplot2)
library(gridExtra)
library(shinyWidgets)

ui <- fluidPage(
  titlePanel("Insulin-Infusionsmuster Analyse"),
  
  sidebarLayout(
    sidebarPanel(
      fileInput("file", "Wähle CamAPS Datei",
                multiple = FALSE,
                accept = c("text/plain", ".txt")),
      
      dateRangeInput(
        inputId = "daterange",
        label = "Zeitraum auswählen:",
        start = Sys.Date()-15,
        end = Sys.Date()-1,
        min = NULL,
        max = Sys.Date()-1,
        format = "dd.mm.yyyy",
        language = "de",
        separator = " - "
      ),
      
      sliderInput("trimming", "Trimming-Anteil:",
                  min = 0, max = 0.5,
                  value = 0.1, step = 0.05,
                  post = ""),
      
      actionButton("update", "Analyse aktualisieren")
    ),
    
    mainPanel(
      plotOutput("infusionPlot"),
      h4("Stündliche Zusammenfassung"),
      tableOutput("summaryTable")
    )
  )
)

server <- function(input, output, session) {
  
  getData <- reactive({
    req(input$file)
    
    lines <- readLines(input$file$datapath)
    infusion_start <- which(grepl("^Insulin_infusion \\*+$", lines)) + 3
    infusion_end <- which(grepl("^Glucose_concentration \\*+$", lines)) - 1
    
    infusion_text <- lines[infusion_start:infusion_end]
    infusion_df <- read.table(text = infusion_text, 
                              header = FALSE,
                              stringsAsFactors = FALSE)
    
    library(lubridate)
    library(dplyr)
    library(tidyr)
    
    
    # Parsen der DateTime mit expliziter Zeitzone
    infusion_df$DateTime <- parse_date_time(
      paste(infusion_df[,1], infusion_df[,2]),
      orders = "d/m/Y H:M",
      tz = "Europe/Berlin"  # Zeitzone setzen
    )
    
    
    # library(dplyr)
    # infusion_df %>% 
    #   select(DateTime, V3) %>% 
    #   rename(InfusionRate = V3) %>% 
    #   mutate(InfusionRate = as.numeric(InfusionRate)) -> infusion_df
    # 
    # # compute lenght of period between each infusion
    # infusion_df <- infusion_df %>% 
    #   mutate(NextDateTime = lead(DateTime)) %>% 
    #   mutate(InfusionPeriod = as.numeric(difftime(NextDateTime, DateTime, units = "hours")))
    # infusion_df <- infusion_df %>% 
    #   filter(!is.na(InfusionPeriod))
    # 
    # infusion_df %>% 
    #   rename(Start = DateTime, End = NextDateTime) %>% 
    #   mutate(Units = (InfusionRate * InfusionPeriod)) -> infusion_df
    

    # Annahme: Dein Dataframe heißt 'df' mit einer Spalte 'datetime' (POSIXct) und 'value'
    # Füge für jeden Tag eine Zeile um 00:00 Uhr hinzu und übernehme den vorherigen Wert
    
    # Erzeuge alle 00:00 Uhr Zeitstempel für vorhandene Tage
    # Midnights mit lubridate erstellen
    dates <- unique(date(infusion_df$DateTime))
    midnights <- ymd_hms(paste(dates, "00:00:00"), tz = "Europe/Berlin")
    
    
    # Identifiziere fehlende 00:00 Uhr Einträge
    new_rows <- data.frame(DateTime = midnights[!midnights %in% infusion_df$DateTime])
    
    # Füge neue Zeilen zum Dataframe hinzu
    infusion_df <- bind_rows(infusion_df, new_rows) %>% 
      arrange(DateTime) %>%        # Sortiere nach Zeit
      fill(V3) %>%              # Fülle 'value' von der vorherigen Zeile nach unten
      distinct(DateTime, .keep_all = TRUE)  # Entferne Duplikate, falls ursprünglich vorhanden
    
    ## Dasselbe nun mit den Stunden
    # Beginn Stunden mit lubridate erstellen
    hourly_starts <- infusion_df %>%
      mutate(hour = floor_date(DateTime, "hour")) %>%
      distinct(hour) %>%
      rename(DateTime = hour)
    
    # Identifiziere fehlende xx:00 Uhr Einträge
    new_rows <- data.frame(Start = hourly_starts[!hourly_starts %in% infusion_df$DateTime])
    
    # Füge neue Zeilen zum Dataframe hinzu
    infusion_df <- bind_rows(infusion_df, new_rows) %>% 
      arrange(DateTime) %>%        # Sortiere nach Zeit
      fill(V3) %>%              # Fülle 'value' von der vorherigen Zeile nach unten
      distinct(DateTime, .keep_all = TRUE)  # Entferne Duplikate, falls ursprünglich vorhanden
    
    infusion_df %>%
      select(DateTime, V3) %>%
      rename(InfusionRate = V3) %>%
      mutate(InfusionRate = as.numeric(InfusionRate)) -> infusion_df

    # compute lenght of period for each infusion rate
    infusion_df <- infusion_df %>%
      mutate(NextDateTime = lead(DateTime)) %>%
      # mutate(NextDateTime = NextDateTime - seconds(1)) %>%
      mutate(InfusionPeriod = as.numeric(difftime(NextDateTime, DateTime, units = "hours")))
    infusion_df <- infusion_df %>%
      filter(!is.na(InfusionPeriod)) %>%
      filter(!is.na(InfusionRate))

    infusion_df %>%
      rename(Start = DateTime, End = NextDateTime) %>%
      mutate(Units = (InfusionRate * InfusionPeriod)) %>%
      mutate(Units = round(Units,digits = 3)) -> infusion_df
    
    
    
    
    available_dates <- unique(date(infusion_df$Start))
    
    updateDateRangeInput(
      session = session,
      inputId = "daterange",
      start = min(available_dates),
      end = max(available_dates),
      min = min(available_dates),
      max = max(available_dates)
    )
    
    return(infusion_df)
  })
  
  processData <- eventReactive(input$update, {
    df <- getData()
    req(input$trimming)
    
    date_range_start <- as.POSIXct(input$daterange[1], tz = "Europe/Berlin")
    date_range_end <- as.POSIXct(input$daterange[2], tz = "Europe/Berlin") + 86400 - 1
    
    df <- df[df$Start >= date_range_start & 
               df$Start <= date_range_end, ]
    
    req(nrow(df) > 0)
    
    df$hour <- format(df$Start, "%H")
    
    # Dynamische Spaltennamen mit aktuellem Trimming-Wert
    trim_val <- input$trimming
    trim_label <- paste0("Getrimmter Mittelwert (", trim_val*100, "%)")
    
    # Notwendige Pakete laden
    library(lubridate)
    
    
    # Berechne stündliche Summen
    hourly_sums <- df %>%
      mutate(
        date = date(Start),      # Extrahiere Datum (ohne Uhrzeit)
        hour = hour(Start)       # Extrahiere Stunde
      ) %>%
      group_by(date, hour) %>%             # Gruppiere nach Datum und Stunde
      summarise(
        total = sum(Units, na.rm = TRUE),  # Summiere die Werte
        .groups = "drop"                   # Gruppierung nach Berechnung entfernen
      )
    
    # Ergebnis anzeigen
    print(hourly_sums)
    
    
    daily_pattern <- aggregate(
      hourly_sums$total ~ hour, 
      data = hourly_sums,
      FUN = function(x) {
        c(
          mean = mean(x),
          trimmed_mean = mean(x, trim = trim_val),
          median = median(x),
          q25 = quantile(x, 0.25),
          q75 = quantile(x, 0.75),
          min = min(x),
          max = max(x)
        )
      }
    )
    
    
    daily_pattern <- data.frame(
      hour = daily_pattern$hour,
      mean = daily_pattern[[2]][,1],
      trimmed_mean = daily_pattern[[2]][,2],
      median = daily_pattern[[2]][,3],
      q25 = daily_pattern[[2]][,4],
      q75 = daily_pattern[[2]][,5],
      min = daily_pattern[[2]][,6],
      max = daily_pattern[[2]][,7]
    )
    
    names(daily_pattern) <- c("Stunde", 
                              "Mittelwert",
                              trim_label,
                              "Median",
                              "25% Perzentil",
                              "75% Perzentil",
                              "Minimum",
                              "Maximum")
    
    daily_pattern$Stunde <- sprintf("%02d", as.numeric(daily_pattern$Stunde))
    daily_pattern <- daily_pattern[order(daily_pattern$Stunde), ]
    
    return(daily_pattern)
  })
  
  output$infusionPlot <- renderPlot({
    df <- processData()
    req(df)
    
    # Dynamischer Spaltenname für getrimmten Mittelwert
    trim_col <- names(df)[3]
    
    p1 <- ggplot(df, aes(x = Stunde)) +
      geom_point(aes(y = Mittelwert), size = 2, color = "steelblue") +
      geom_line(aes(y = Mittelwert, group = 1), color = "steelblue") +
      geom_point(aes(y = .data[[trim_col]]), size = 2, color = "red") +
      geom_line(aes(y = .data[[trim_col]], group = 1), 
                color = "red", linetype = "dashed") +
      theme_minimal() +
      labs(title = "Mittelwerte der stündlichen Infusionsrate (rot = getrimmt)",
           x = "Stunde",
           y = "Infusionsrate",
           color = "Statistik") +
      theme(axis.text.x = element_text(angle = 45, hjust = 1),
            legend.position = "bottom") +
      scale_color_manual(values = c("steelblue", "red")) +
      guides(color = guide_legend(title = NULL))
    
    p2 <- ggplot(df, aes(x = Stunde, y = Median)) +
      geom_point(size = 2, color = "darkorange") +
      geom_errorbar(aes(ymin = `25% Perzentil`, ymax = `75% Perzentil`), 
                    width = 0.2, color = "darkorange") +
      theme_minimal() +
      labs(title = "Median und 25/75% Percentile der stündlichen Infusionsrate",
           x = "Stunde",
           y = "Infusionsrate") +
      theme(axis.text.x = element_text(angle = 45, hjust = 1))
    
    grid.arrange(p1, p2, ncol = 1)
  })
  
  output$summaryTable <- renderTable({
    df <- processData()
    req(df)
    
    # Neue Spaltenreihenfolge
    df_display <- df[, c("Stunde", 
                         "Median", 
                         "25% Perzentil", 
                         "75% Perzentil",
                         "Mittelwert", 
                         names(df)[3])]  # Dynamischer Name für getrimmten Mittelwert
    
    # Spaltennamen für die Summenzeile
    col_names <- names(df_display)
    
    # Summen berechnen
    sums <- colSums(df_display[, sapply(df_display, is.numeric)], na.rm = TRUE)
    sums["Stunde"] <- NA
    
    # Gesamtzeile erstellen
    total_row <- setNames(data.frame(
      "Gesamt",
      sums["Median"],
      NA,              # 25% Perzentil
      NA,              # 75% Perzentil
      sums["Mittelwert"],
      sums[names(df)[3]],  # Getrimmter Mittelwert
      stringsAsFactors = FALSE
    ), col_names)
    
    # Daten kombinieren
    df_display <- rbind(
      df_display,
      total_row
    )
    
    # Formatierung
    df_display[,2:6] <- round(df_display[,2:6], 2)
    df_display[nrow(df_display), c(3:4)] <- "-"
    df_display
  }, align = 'c', rownames = FALSE)
  
}



shinyApp(ui = ui, server = server)


