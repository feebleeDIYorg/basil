# Funktion zum Einlesen der Insulin-Infusionsdaten
read_insulin_infusion <- function(file_path) {
  # Alle Zeilen einlesen
  lines <- readLines(file_path)
  
  # Start der Insulin-Infusionsdaten finden (nach "Insulin_infusion" Header)
  infusion_start <- which(grepl("^Insulin_infusion \\*+$", lines)) + 3
  
  # Ende finden (vor dem nächsten Abschnitt "Glucose_concentration")
  infusion_end <- which(grepl("^Glucose_concentration \\*+$", lines)) - 1
  
  # Insulin-Infusionsdaten extrahieren und als Dataframe einlesen
  infusion_text <- lines[infusion_start:infusion_end]
  infusion_df <- read.table(text = infusion_text, 
                           header = TRUE,
                           stringsAsFactors = FALSE)
  
  # Überprüfen des Datumformats
  print("Erste DateTime-Werte:")
  print(head(infusion_df$DateTime))
  
  return(infusion_df)
}

# Daten einlesen
insulin_infusion <- read_insulin_infusion("2024-12-29 camaps_data.txt")

# Überprüfen der ersten Zeilen
head(insulin_infusion)

# DateTime-Spalte erstellen
insulin_infusion$DateTime <- as.POSIXct(paste(insulin_infusion[,1], insulin_infusion[,2]), 
                                       format="%d/%m/%Y %H:%M")

# Nur die Stunde (00-23) extrahieren
insulin_infusion$hour <- format(insulin_infusion$DateTime, "%H")

# Direkte Zusammenfassung pro Stunde über alle Tage
daily_pattern <- aggregate(
  insulin_infusion[,3] ~ hour, 
  data = insulin_infusion,
  FUN = function(x) c(
    mean = round(mean(x), 2),
    sd = round(sd(x), 2),
    min = round(min(x), 2),
    max = round(max(x), 2)
  )
)

# Ergebnis in übersichtliches Dataframe umwandeln
daily_pattern <- data.frame(
  hour = daily_pattern$hour,
  mean = daily_pattern[[2]][,1],
  sd = daily_pattern[[2]][,2],
  min = daily_pattern[[2]][,3],
  max = daily_pattern[[2]][,4]
)

# Stunden als Faktor mit führenden Nullen formatieren
daily_pattern$hour <- sprintf("%02d", as.numeric(daily_pattern$hour))

# Nach Stunden sortieren
daily_pattern <- daily_pattern[order(daily_pattern$hour), ]

# Erste Zeilen anzeigen
head(daily_pattern)

# ggplot2 laden, falls noch nicht geschehen
library(ggplot2)

# Visualisierung erstellen
ggplot(daily_pattern, aes(x = hour, y = mean)) +
  geom_point(size = 2) +  # Punkte für Mittelwerte
  geom_errorbar(aes(ymin = mean - sd, ymax = mean + sd), 
                width = 0.2) +  # Fehlerbalken für SD
  theme_minimal() +  # Minimalistisches Design
  labs(title = "Mittleres Tägliches Insulin-Infusionsmuster",
       x = "Stunde",
       y = "Mittlere Infusionsrate") +
  theme(axis.text.x = element_text(angle = 45, hjust = 1)) +  # Stunden schräg für bessere Lesbarkeit
  scale_x_discrete(breaks = sprintf("%02d", 0:23))  # Alle Stunden anzeigen


