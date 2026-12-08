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

Die App fügt volle Stunden als künstliche Zeitpunkte ein. Wenn an einem künstlichen Zeitpunkt kein neuer Messwert existiert, wird die zuletzt bekannte Rate übernommen. Dadurch werden Abschnitte sauber an Stunden- und Tagesgrenzen getrennt. Die berechneten Units werden wie in der Shiny-App auf drei Nachkommastellen gerundet.

## 3. Zeitraum filtern

Der gewählte Start- und Endtag wird inklusiv verwendet:

- Start: `00:00:00` des Starttags
- Ende: `23:59:59` des Endtags

Es werden Segmente berücksichtigt, deren Startzeit innerhalb dieses Bereichs liegt.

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

Die UI zeigt:

- einen blauen Verlauf für den Mittelwert
- einen roten gestrichelten Verlauf für den getrimmten Mittelwert
- einen orangefarbenen Median mit 25/75-Perzentil-Spanne
- eine Tabelle mit den wichtigsten stündlichen Werten und einer Gesamtzeile
