suppressMessages({library(lubridate); library(dplyr); library(tidyr)})
args <- commandArgs(trailingOnly=TRUE)
lines <- readLines(args[1])
infusion_start <- which(grepl("^Insulin_infusion \\*+$", lines)) + 3
infusion_end <- which(grepl("^Glucose_concentration \\*+$", lines)) - 1
infusion_df <- read.table(text = lines[infusion_start:infusion_end], header = FALSE, stringsAsFactors = FALSE)
infusion_df$DateTime <- parse_date_time(paste(infusion_df[,1], infusion_df[,2]), orders = "d/m/Y H:M", tz = "Europe/Berlin")
dates <- unique(date(infusion_df$DateTime))
midnights <- ymd_hms(paste(dates, "00:00:00"), tz = "Europe/Berlin")
new_rows <- data.frame(DateTime = midnights[!midnights %in% infusion_df$DateTime])
infusion_df <- bind_rows(infusion_df, new_rows) %>% arrange(DateTime) %>% fill(V3) %>% distinct(DateTime, .keep_all = TRUE)
hourly_starts <- infusion_df %>% mutate(hour = floor_date(DateTime, "hour")) %>% distinct(hour) %>% rename(DateTime = hour)
new_rows <- data.frame(Start = hourly_starts[!hourly_starts %in% infusion_df$DateTime])
infusion_df <- bind_rows(infusion_df, new_rows) %>% arrange(DateTime) %>% fill(V3) %>% distinct(DateTime, .keep_all = TRUE)
infusion_df %>% select(DateTime, V3) %>% rename(InfusionRate = V3) %>% mutate(InfusionRate = as.numeric(InfusionRate)) -> infusion_df
infusion_df <- infusion_df %>% mutate(NextDateTime = lead(DateTime)) %>% mutate(InfusionPeriod = as.numeric(difftime(NextDateTime, DateTime, units = "hours")))
infusion_df <- infusion_df %>% filter(!is.na(InfusionPeriod)) %>% filter(!is.na(InfusionRate))
infusion_df %>% rename(Start = DateTime, End = NextDateTime) %>% mutate(Units = (InfusionRate * InfusionPeriod)) %>% mutate(Units = round(Units,digits = 3)) -> df
cat("rows", nrow(df), "\n", file=stderr())
date_range_start <- as.POSIXct(args[2], tz = "Europe/Berlin")
date_range_end <- as.POSIXct(args[3], tz = "Europe/Berlin") + 86400 - 1
df <- df[df$Start >= date_range_start & df$Start <= date_range_end, ]
trim_val <- as.numeric(args[4])
hourly_sums <- df %>% mutate(date = date(Start), hour = hour(Start)) %>% group_by(date, hour) %>% summarise(total = sum(Units, na.rm = TRUE), .groups = "drop")
out <- hourly_sums %>% group_by(hour) %>% summarise(mean = mean(total), trimmed = mean(total, trim = trim_val), median = median(total), q25 = unname(quantile(total, 0.25)), q75 = unname(quantile(total, 0.75)), min = min(total), max = max(total), n = n())
write.csv(as.data.frame(out), stdout(), row.names = FALSE)
