# Destatis Hochschuldaten-Pipeline (GENESIS-API)

> **Systematische Erschließung und Abfrage der amtlichen deutschen Hochschulstatistik (Statistik 21311) über die REST-API von GENESIS-Online – als reproduzierbare Basis für automatisierte Datenpipelines.**

```mermaid
flowchart LR
    A[1. Statistik & Metadaten<br/>find & metadata] --> B[2. Variablen & Cubes<br/>10 Variablen / 48 Cubes]
    B --> C[3. Filter-Schlüssel<br/>Fächer, Hochschulen, NAT]
    C --> D[4. Datenabruf<br/>POST /data/cube via Postman]
    D --> E[Ausblick v2/v3<br/>n8n, PostgreSQL & Trendanalyse]
```
*Vierstufige API-Erkundung von der Katalogsuche bis zum reproduzierbaren Datenabruf.*

---

## 1. Idee & Ausgangslage
* **Problem / Ziel:** Amtliche Hochschuldaten des Statistischen Bundesamtes (Destatis) sind wertvoll für Markt- und Wettbewerbsanalysen, liegen aber in mehrdimensionalen Datenwürfeln (Cubes) mit eigenen Schlüsselcodes vor. Ziel war es, zwei konkrete Marktfragen über die GENESIS-REST-API reproduzierbar abzufragen:
  1. **BWL-Nachfrage & Internationalisierung:** Wie entwickelt sich die Studierendenzahl in Betriebswirtschaftslehre (`SF021`) über 10 Wintersemester in Deutschland – und welchen Anteil haben internationale Studierende (`NATA` vs. `NATD`)?
  2. **Studienanfänger an privaten Business Schools:** Wie entwickeln sich die Erstsemesterzahlen (`BIL016`) an KLU, EBS, Frankfurt School und WHU über 10 Wintersemester (deutsche vs. internationale Studierende)?
* **Warum dieses Projekt?** Ich wollte zeigen, wie man eine unbekannte Schnittstelle strukturiert kartiert, fachliche Besonderheiten der Datenmodellierung erkennt und alles sauber dokumentiert, bevor man eine Automatisierung baut.

## 2. Lösung im Überblick
Das Repository bildet **Version 1.0** der Pipeline: eine vollständig dokumentierte API-Erkundung samt [exportierter Postman-Collection](Postman/Genesis_API.postman_collection.json) und [anonymisierter Umgebungsvorlage](Postman/Genesis_API_Local_Environment.postman_environment.json). Statt blind Endpunkte durchzuprobieren, führt der Aufbau in vier nachvollziehbaren Schritten durch den GENESIS-Katalog bis zu den exakten CSV-Abfragen. Die Struktur ist modular vorbereitet, um darauf direkt eine automatisierte n8n- und PostgreSQL-Pipeline (v2.0) aufzusetzen.



```text
Destatis-HigherEd-Data-Pipeline/
├── README.md                                          # Projektdokumentation & 4-Phasen-Methodik
├── assets/                                            # Screenshots & Ablaufgrafiken (optional)
└── postman/
    ├── destatis_genesis_21311.postman_collection.json # Exportierte Postman-Requests
    └── genesis_environment.example.json               # Vorlage für Zugangsdaten (ohne Secrets)
```

## 3. Projektschritte (4-Phasen-Erkundung)

1. **Schritt 1 – Statistik & Metadaten identifizieren (`find/find` & `metadata/statistic`):**
   * Über die Stichwortsuche `"Studierende"` die **Statistik 21311** (*Statistik der Studierenden*) identifiziert.
   * Metadaten geprüft: halbjährliche Totalerhebung; endgültige Wintersemester-Daten erscheinen jeweils im August des Folgejahres.
2. **Schritt 2 – Variablen & Datenquader kartieren (`variables2statistic` & `cubes2statistic`):**
   * Alle **10 Variablen** der Statistik erfasst (u. a. Kennzahlen `BIL002` Studierende und `BIL016` Studienanfänger sowie Dimensionen wie `BILHS1` Hochschulen, `BILSF1` Studienfach und `NAT` Nationalität).
   * Aus **48 verfügbaren Cubes** die passenden Quader ausgewählt: Da Hochschulen und Studienfächer nicht in einem gemeinsamen Cube gekreuzt sind, kommen zwei getrennte Cubes zum Einsatz (`21311BS011` für BWL-Studierende gesamt, `21311BS107` für Studienanfänger nach Hochschule).
3. **Schritt 3 – Konkrete Filter-Schlüssel nachschlagen (`values2variable`):**
   * Exakte Schlüsselcodes für Fächer (`SF021` für BWL), Nationalität (`NATD` / `NATA`) und die ausgewählten Business Schools (`HS1960` KLU, `HS6370` Frankfurt School, `HS1190` WHU sowie alle drei historischen/standortbezogenen EBS-Codes `HS1540`, `HS1541`, `HS1542`) ermittelt.
4. **Schritt 4 – Gezielter Datenabruf in Postman (`data/cube`):**
   * Beide Abfragen als reproduzierbare `POST`-Requests (`x-www-form-urlencoded`) mit `timeslices=10` und CSV-Ausgabe aufgesetzt. Die Antwort liefert klar getrennte Metazeilen (`K;...`) und Datenzeilen (`D;...`).

![Post Request](assets/screenshot_post_request_data_cube%2021311BS011.png)

<details>
<summary><strong>Detail-Referenz: Variablen & Hochschul-Codes anzeigen</strong></summary>

### Kartierte Variablen der Statistik 21311
| Variable | Bezeichnung | Typ | Ausprägungen / Steuerung |
| :--- | :--- | :--- | :--- |
| `BIL002` | Studierende | Wert | Reine Kennzahl |
| `BIL016` | Studienanfänger | Wert | Reine Kennzahl |
| `BILHS1` | Hochschulen | sachlich | 439 Ausprägungen |
| `BILSF1` | Studienfach | sachlich | 203 Ausprägungen |
| `BILAP1` | Angestrebte Abschlussprüfung | sachlich | 101 Ausprägungen |
| `NAT` | Nationalität | sachlich | 2 Ausprägungen (`NATD`, `NATA`) |
| `GES` | Geschlecht | sachlich | 2 Ausprägungen (`GESM`, `GESW`) |
| `DINSG` | Deutschland insgesamt | räumlich | 1 Ausprägung (`DG`) |
| `DLAND` | Bundesländer | räumlich | 16 Ausprägungen (`01`–`16`) |
| `SEMEST` | Semester | zeitidentifizierend | Steuerung über `timeslices` / Zeitparameter |

### Abgefragte Hochschul-Codes (`BILHS1`)
| Hochschule | Code | Amtliche Bezeichnung in GENESIS |
| :--- | :--- | :--- |
| **KLU** | `HS1960` | KLU Kühne Logistics University Hamburg (Priv. U) |
| **Frankfurt School** | `HS6370` | Frankfurt Sch. of Finance & Managem.-HfB (Priv. U) |
| **WHU** | `HS1190` | Wiss. H f. Unternehmensführung Vallendar (Priv. U) |
| **EBS** | `HS1540` | Priv. wissenschaftliche H Oestrich-Winkel (E.B.S.) |
| **EBS** | `HS1541` | EBS U für Wirt. u. R. Wiesb. in Oestrich-W.(Priv.) |
| **EBS** | `HS1542` | EBS U für Wirt. u. R. Wiesb. in Wiesbaden (Priv.) |

</details>

## 4. Verwendete Tools & Technik
* **Postman:** Strukturierte API-Exploration, Verwaltung von Umgebungsvariablen (`username` / `password` bzw. API-Token) und Export einer teilbaren Collection.
* **GENESIS-Online REST-API (Destatis):** Katalog-, Metadaten- und Cube-Abfragen per `POST`-Request (`application/x-www-form-urlencoded`).
* **Mermaid / Markdown:** Technische Dokumentation und Ablaufvisualisierung direkt im Repository.

## 5. Ergebnisse & Erkenntnisse
* **Was funktioniert:** Alle Katalog- und Datenabfragen laufen reproduzierbar über die Postman-Collection und liefern strukturierte CSV-Zeitreihen über 10 Wintersemester.
* **Wichtige Erkenntnisse aus der Datenmodellierung:**
  * *Keine Kreuzung von Hochschule und Studienfach:* Die Statistik trennt beides auf Cube-Ebene – das erfordert zwei getrennte Abfragen statt einer einzigen Riesentabelle.
  * *Historische Code-Splits beachten:* Die EBS taucht durch Umbenennungen und Standortaufteilung (Oestrich-Winkel / Wiesbaden) unter drei Codes (`HS1540`–`HS1542`) auf. Wer nur einen Code abfragt, bekommt unvollständige Zeitreihen.
  * *Zeiträume werden dynamisch gesteuert:* `SEMEST` besitzt keine statische Schlüsselliste, sondern wird über Zeitparameter (`timeslices`) gesteuert.

## 6. Nächste Schritte / Roadmap
* **v1.0 (Aktuell):** Strukturierte API-Erkundung und reproduzierbare Postman-Collection.
* **v2.0 (Geplant):** Automatisierter ETL-Workflow mit **n8n** und **PostgreSQL** (Parsen der `D;...`-Zeilen, Zusammenführen der drei EBS-Codes, Speicherung historischer Zeitreihen).
* **v3.0 (Geplant):** Auswertung und Visualisierung der Zeitreihen (Wachstumsraten, Ausländeranteile, automatisierte Trend-Zusammenfassungen).

---

*Datenquelle: Statistisches Bundesamt (Destatis), GENESIS-Online, Statistik 21311 (Statistik der Studierenden). © Statistisches Bundesamt (Destatis).*