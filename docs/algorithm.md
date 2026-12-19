# Algorithmus

Dieses Dokument beschreibt die Portierung der Shiny-Logik aus `shiny app vorlage/app.R` in die native Swift-App.

## 1. Datei einlesen

`CamAPSParser` liest die Textdatei zeilenweise und sucht den Abschnitt:

- Start: `Insulin_infusion` gefolgt von Sternchen
- Ende: unmittelbar vor `Glucose_concentration`

Die ersten drei Zeilen des Abschnitts sind Überschriften. Danach erwartet der Parser Datenzeilen im Format:

```text
dd/MM/yyyy HH:mm    Rate
```

Komma- und Punkt-Dezimalzahlen werden akzeptiert. Die Zeitstempel sind lokale Uhrzeiten ohne Zeitzone. Die App liest sie in der Zeitzone des Geräts; die Stunden in der Auswertung entsprechen damit immer der Uhrzeit in der Datei, und Sommerzeitwechsel werden mit der Zeitzone des Geräts gerechnet.

## 2. Infusionssegmente erzeugen

Die Rohdaten beschreiben Zeitpunkte, ab denen eine Infusionsrate gilt. Für die stündliche Auswertung braucht die App Zeitabschnitte mit Dauer:

```text
Units = Rate * Dauer in Stunden
```

Die App fügt volle Stunden als künstliche Zeitpunkte ein. Wenn an einem künstlichen Zeitpunkt kein neuer Messwert existiert, wird die zuletzt bekannte Rate übernommen. Dadurch werden Abschnitte sauber an Stunden- und Tagesgrenzen getrennt. Die berechneten Units werden wie in der Shiny-App auf drei Nachkommastellen gerundet, und zwar wie R ab Version 4.0 (`round(x, 3)`): Von den beiden Nachbarwerten gewinnt der, der in Gleitkomma-Rechnung näher liegt, bei Gleichstand der gerade.

Unterschied zu app.R: Die App legt Stundengrenzen für alle Stunden an. app.R tut das nur für Stunden, in denen es einen Eintrag gibt, und schlägt die Units einer Stunde ohne eigenen Eintrag der Stunde davor zu.

## 3. Zeitraum filtern

Der gewählte Start- und Endtag wird inklusiv verwendet:

- Start: `00:00:00` des Starttags
- Ende: `23:59:59` des Endtags

Es werden Segmente berücksichtigt, deren Startzeit innerhalb dieses Bereichs liegt.

## 3a. Unvollständige Stunden und Lücken

- Eine Stunde eines Tages zählt nur, wenn ihre Segmente zusammen die ganze Stunde abdecken. Das betrifft praktisch nur Anfang und Ende der Datei (z. B. erster Eintrag um 00:08, Export um 14:37). Bei der Zeitumstellung im Herbst kommt eine Stunde doppelt vor, sie bleibt drin.
- Liegen im Zeitraum mindestens drei Stunden ohne Eintrag, zeigt die App einen Hinweis. Gerechnet wird dort weiter mit der letzten Rate.

## 4. Stündliche Summen

Die gefilterten Segmente werden zuerst pro Kalendertag und Stunde gruppiert. Innerhalb jeder Gruppe summiert die App die Units.

Danach werden alle Tageswerte derselben Stunde zusammengeführt. Aus diesen Werten entstehen:

- Mittelwert
- getrimmter Mittelwert
- Median
- 25% Perzentil
- 75% Perzentil
- Minimum
- Maximum

Der getrimmte Mittelwert folgt der R-Logik `mean(x, trim = ...)`: Werte werden sortiert, dann wird auf beiden Seiten `floor(n * trim)` entfernt.

Die Perzentile nutzen die R-Standardmethode `type = 7`.

## 5. Ausgabe

Die App zeigt die gewählte Kennzahl (Median, getrimmter Mittelwert oder Mittelwert) als Stufenlinie mit dem Band vom 25. bis 75. Perzentil, dazu gestrichelt den Mittelwert (bzw. den Median, wenn der Mittelwert gewählt ist), eine Stundenliste mit Tagessumme und je Stunde ein Detail mit allen Kennzahlen.

## 6. Abgleich mit app.R

`BasalTests/AppRReferenceTests.swift` rechnet eine synthetische Datei (`BasalTests/Reference/synthetic_camaps.txt`) und vergleicht alle Kennzahlen mit `BasalTests/Reference/app_r_reference.csv`. Die CSV erzeugt `BasalTests/Reference/reference.R` mit der Rechnung aus app.R:

```sh
for t in 0.1 0.25 0.5; do Rscript reference.R synthetic_camaps.txt 2025-01-07 2025-01-14 $t; done
```
