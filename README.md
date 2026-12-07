# Destatis Hochschuldaten-Pipeline (GENESIS-API → n8n → Supabase → Web)

> **Eine vollautomatische Datenpipeline, die amtliche Hochschuldaten von Destatis abruft, in einer Cloud-Datenbank speichert, von Claude (KI) einordnen lässt und als öffentliche Webseite veröffentlicht – mit menschlicher Freigabe vor jeder Veröffentlichung.**

```mermaid
flowchart LR
    A["GENESIS-Online<br/>REST-API (Destatis)"] -->|monatlich, POST /data/cube| B["n8n Cloud<br/>Abruf, Prüfung, Parsing"]
    B -->|Upsert| C[("Supabase<br/>PostgreSQL")]
    C --> D["Power BI<br/>Dashboard"]
    C --> E["n8n: CSV-Export"]
    C --> F["Claude (Anthropic)<br/>KI-Einordnung"]
    F -->|Entwurf per Mail| G{"Freigabe<br/>durch Mensch"}
    G -->|Überarbeiten, max. 3 Runden| F
    G -->|Freigeben| H["GitHub-Repo<br/>docs/daten/"]
    E --> H
    H --> I["GitHub Pages<br/>öffentliche Seite"]
    B -.->|bei Fehler| J["Fehler-Mail"]
```

*Ende-zu-Ende-Ablauf: Von der amtlichen Schnittstelle bis zur öffentlichen Ergebnisseite, ohne manuelle Zwischenschritte außer der inhaltlichen Freigabe.* **[Zur öffentlichen Ergebnisseite](https://dirklaschke-stack.github.io/Destatis-HigherEd-Data-Pipeline/)**

![Öffentliche Ergebnisseite](assets/screenshot_oeffentliche_seite.png)

---

## 1. Idee & Ausgangslage

* **Problem:** Amtliche Hochschuldaten des Statistischen Bundesamtes (Destatis) sind wertvoll für Markt- und Wettbewerbsanalysen. Sie liegen aber in mehrdimensionalen Datenwürfeln (Cubes) mit eigenen Schlüsselcodes, werden nur halbjährlich aktualisiert und müssen jedes Mal von Hand abgerufen, aufbereitet und ausgewertet werden.
* **Ziel:** Zwei konkrete Marktfragen dauerhaft und automatisch beantworten:
  1. **BWL-Nachfrage & Internationalisierung:** Wie entwickelt sich die Zahl der BWL-Studierenden (`SF021`) in Deutschland, und welchen Anteil haben internationale Studierende (`NATA` vs. `NATD`)?
  2. **Private Business Schools:** Wie entwickeln sich die Studienanfänger (`BIL016`) an KLU, EBS, Frankfurt School und WHU im Vergleich zum Markt?
* **Motivation:** Ich wollte Schritt für Schritt lernen, wie man eine unbekannte Schnittstelle strukturiert erschließt und daraus eine robuste, dokumentierte Pipeline baut: von der API-Erkundung in Postman über Workflow-Automation in n8n bis zu Datenbank, BI-Dashboard und einem bewusst kontrollierten KI-Einsatz.

## 2. Lösung im Überblick

Die Pipeline besteht aus fünf Bausteinen, die jeweils eine klare Aufgabe haben:

| Baustein | Aufgabe |
| :--- | :--- |
| **Postman** | API-Erkundung und reproduzierbare Test-Requests |
| **n8n (Cloud)** | Monatlicher Abruf, Statusprüfung, Parsing, Speichern, Export, KI-Schritt, Fehler-Mail |
| **Supabase (PostgreSQL)** | Zentrale Ablage: Rohdaten, bereinigte Tabellen, Auswertungs-Views, KI-Texte |
| **Power BI** | Internes Dashboard, direkt an Supabase angebunden |
| **GitHub Pages** | Öffentliche Ergebnisseite, liest die von n8n geschriebenen Dateien |

Die Datenbank folgt einem einfachen Schichtenmodell: **Rohdaten** (unveränderte API-Antwort) → **bereinigte Tabellen** (eine Zeile pro Semester/Hochschule/Nationalität) → **Views** (EBS zusammengefasst, Klartexte, Jahreszahl).

```text
destatis-highered-data-pipeline/
├── README.md                     # Diese Projektdokumentation
├── .gitignore                    # Schützt lokale Zugangsdaten vor dem Commit
├── assets/                       # Banner und Screenshots
├── docs/                         # Öffentliche Seite (GitHub Pages)
│   ├── index.html                # Ergebnisseite: Kennzahlen, KI-Einordnung, Grafiken
│   └── daten/                    # Wird monatlich von n8n überschrieben
│       ├── studienanfaenger.csv
│       ├── bwl_studierende.csv
│       └── ki_auswertung.md      # Nur freigegebene KI-Texte
├── n8n/
│   ├── README.md                 # Aufbau der beiden n8n-Workflows, Import-Anleitung
│   ├── destatis_highered_data_pipeline.json   # Export Hauptworkflow (bereinigt)
│   └── destatis_highered_fehlermeldung.json   # Export Fehler-Workflow (bereinigt)
├── postman/
│   ├── destatis_genesis_21311.postman_collection.json  # Alle Requests der API-Erkundung
│   └── genesis_environment.example.json                # Vorlage ohne Zugangsdaten
├── powerbi/
│   └── destatis-highered-dashboard.pbix                # Power-BI-Bericht
└── sql/
    ├── README.md                 # Reihenfolge und Regeln der SQL-Skripte
    ├── 01_tabellen.sql           # Tabellen und Stammdaten
    ├── 02_views.sql              # Auswertungs-Views
    └── 03_ki_auswertung.sql      # Tabelle für freigegebene KI-Texte
```

## 3. Projektschritte

1. **API erkunden (Postman):** Über die GENESIS-Katalogsuche die Statistik 21311 (*Statistik der Studierenden*) gefunden, ihre 10 Variablen und 48 Cubes kartiert und die passenden Schlüssel nachgeschlagen. Ergebnis: zwei Cubes, `21311BS011` (BWL-Studierende nach Nationalität) und `21311BS107` (Studienanfänger nach Hochschule). Alle Requests liegen in der [Postman-Collection](postman/destatis_genesis_21311.postman_collection.json).
2. **Abruf automatisieren (n8n):** Zwei HTTP-Requests holen beide Cubes. Eine Statusprüfung lässt nur Antworten mit `Status.Code = 0` durch, bei Netzwerkfehlern wird bis zu dreimal wiederholt.
3. **Parsen ohne Code:** Die Antwort steckt als Textblock in `Object.Content`. Mit reinen No-Code-Nodes (Set → Split Out → Filter → Set) wird daraus ein sauberer Datensatz pro Zeile. Sonderzeichen von Destatis (`-`, `.`, `/`, `x`) werden abgefangen: `-` wird 0, alles andere bleibt leer statt den Lauf abzubrechen.
4. **Speichern (Supabase):** Rohdaten werden unverändert gesichert, die bereinigten Zeilen per Upsert geschrieben. So entstehen keine Dubletten, egal wie oft der Workflow läuft. Die [SQL-Skripte](sql/README.md) legen Tabellen und Views an.
5. **Auswerten (Power BI):** Power BI Desktop ist über den Supabase Session Pooler (SSL) angebunden und liest direkt aus den Views.
6. **Veröffentlichen (GitHub Pages):** n8n exportiert die Views monatlich als CSV in `docs/daten/`. Die [öffentliche Seite](https://dirklaschke-stack.github.io/Destatis-HigherEd-Data-Pipeline/) ([Quellcode](docs/index.html)) berechnet daraus Kennzahlen und Grafiken selbst.
7. **KI-Einordnung mit Freigabe (Claude):** Nur wenn ein neues Semester vorliegt, schreibt Claude eine kurze Einordnung. n8n schickt den Entwurf per Mail mit Formular (*Freigeben* / *Überarbeiten + Feedback*). Erst nach Freigabe landet der Text auf der Seite, nach drei Runden ohne Freigabe bleibt der alte Text stehen.
8. **Überwachen:** Ein eigener Fehler-Workflow schickt eine Mail, sobald der Hauptworkflow abbricht.

![Postman-Request für Cube 21311BS011](assets/screenshot_postman_data_cube_21311bs011.png)

<details>
<summary><strong>Detail: Variablen und Hochschul-Codes der Statistik 21311</strong></summary>

| Variable | Bezeichnung | Typ | Ausprägungen / Steuerung |
| :--- | :--- | :--- | :--- |
| `BIL002` | Studierende | Wert | Kennzahl |
| `BIL016` | Studienanfänger | Wert | Kennzahl |
| `BILHS1` | Hochschulen | sachlich | 439 Ausprägungen |
| `BILSF1` | Studienfach | sachlich | 203 Ausprägungen |
| `BILAP1` | Angestrebte Abschlussprüfung | sachlich | 101 Ausprägungen |
| `NAT` | Nationalität | sachlich | `NATD`, `NATA` |
| `GES` | Geschlecht | sachlich | `GESM`, `GESW` |
| `DINSG` | Deutschland insgesamt | räumlich | `DG` |
| `DLAND` | Bundesländer | räumlich | `01`–`16` |
| `SEMEST` | Semester | zeitidentifizierend | Steuerung über `timeslices` |

| Hochschule | Code | Hinweis |
| :--- | :--- | :--- |
| KLU | `HS1960` | Kühne Logistics University Hamburg |
| Frankfurt School | `HS6370` | Frankfurt School of Finance & Management |
| WHU | `HS1190` | Vallendar |
| EBS | `HS1540`, `HS1541`, `HS1542` | Alter Name, Oestrich-Winkel, Wiesbaden. In der View zu „EBS“ zusammengefasst. |

</details>

<details>
<summary><strong>Detail: Datenmodell in Supabase</strong></summary>

| Objekt | Art | Inhalt |
| :--- | :--- | :--- |
| `genesis_rohdaten` | Tabelle | Jede API-Antwort unverändert, mit Statuscode und Zeitpunkt |
| `bwl_studierende` | Tabelle | BWL-Studierende je Semester und Nationalität (Schlüssel: Semester, Fach, Nationalität) |
| `uni_studienanfaenger` | Tabelle | Studienanfänger je Semester, Hochschul-Code und Nationalität |
| `hochschulen` | Tabelle | Stammdaten: Code → Name → Gruppe (für die EBS-Zusammenführung) |
| `ki_auswertung` | Tabelle | KI-Texte je Semester mit Status (`freigegeben` / `abgelehnt`) und Rundenzahl |
| `v_studienanfaenger_gruppe` | View | Anfänger je Hochschulgruppe, mit Jahr und Klartext |
| `v_bwl_studierende` | View | BWL-Studierende mit Jahr und Klartext |

</details>

<details>
<summary><strong>Detail: Auftrag an Claude (System-Prompt im n8n-Node KiEntwurf)</strong></summary>

```text
Du bist Datenanalyst für Hochschulstatistik und schreibst für eine öffentliche Webseite.
Schreibe auf Deutsch in Markdown.
Aufbau: erste Zeile genau '## KI-Einordnung (Stand: <neuestes Semester>)', danach 4 bis 5
Aufzählungspunkte im Format '- **Kurzer Titel.** Ein bis drei Sätze.'
Regeln: Nur Aussagen, die direkt aus den Daten folgen. Nenne konkrete Zahlen im deutschen
Format (1.234; 39,7 %). Vergleiche die vier Hochschulen zusammen mit BWL bundesweit
(Achtung: Anfänger vs. alle Studierenden, nur Trends vergleichen). Ursachen nur als
Vermutung kennzeichnen ('möglicherweise'). EBS ist die Summe ihrer Standorte.
Keine Einleitung, kein Schluss, keine weiteren Überschriften.
```

Ab der zweiten Runde bekommt Claude zusätzlich die vorherige Fassung und das Feedback aus dem Freigabe-Formular.

</details>

## 4. Tools & Tech-Stack

* **GENESIS-Online REST-API (Destatis):** Katalog-, Metadaten- und Cube-Abfragen per `POST` (`application/x-www-form-urlencoded`), Token im Header.
* **Postman:** API-Erkundung, Umgebungsvariablen, exportierte Collection.
* **n8n Cloud:** Workflow-Automation mit Schedule Trigger, HTTP Request, Set, Split Out, Filter, If, Merge, Postgres, Convert to File, GitHub, Gmail (*Send and Wait*), Anthropic und Error Trigger.
* **Supabase (PostgreSQL, Region EU-West):** Tabellen, Views mit `security_invoker`, Row Level Security, Zugriff über den Session Pooler mit SSL.
* **Claude (Anthropic):** Textliche Einordnung der Zahlen, eingebunden über den n8n-Anthropic-Node.
* **Power BI Desktop:** Dashboard auf Basis der Views.
* **GitHub & GitHub Pages:** Versionierung, öffentliche Ergebnisseite ohne eigenen Server.
* **HTML/CSS/JavaScript:** Eigenständige Ergebnisseite ohne externe Bibliotheken, SVG-Grafiken.

## 5. Ergebnisse & Erkenntnisse

* **Ergebnis:** Die Pipeline ist für einen monatlichen Lauf ohne Zutun eingerichtet und Ende zu Ende getestet. Neue Destatis-Daten erscheinen automatisch in Supabase, Power BI und auf der öffentlichen Seite. Die inhaltliche Deutung braucht genau einen Klick.
* **Erste Befunde (WS 2016/17 bis WS 2025/26):** Die vier Hochschulen gewinnen zusammen rund 40 % an Studienanfängern, während die Zahl der BWL-Studierenden bundesweit leicht sinkt. Getragen wird das Wachstum vor allem von der Frankfurt School und zuletzt von internationalen Anfängern.
* **Robustheit eingebaut:**
  * *Statusprüfung statt Vertrauen auf HTTP 200:* GENESIS meldet Fehler oft im Antworttext, nicht im HTTP-Status.
  * *Upsert statt Insert:* Wiederholte Läufe überschreiben, statt Dubletten zu erzeugen.
  * *Sonderwerte abfangen:* Ein „.“ für „geheim“ bricht den Lauf nicht mehr ab.
  * *Fehler-Workflow:* Abbrüche werden per Mail gemeldet.
* **Erkenntnisse aus der API:**
  * Hochschule und Studienfach sind in keinem gemeinsamen Cube gekreuzt, daher zwei getrennte Abfragen.
  * Der Filter `NAT = *` führte zu Timeouts. Ohne Filter liefert der Cube beide Ausprägungen trotzdem und antwortet schnell.
  * Die EBS erscheint unter drei Codes. Der Wiesbadener Code endet mit WS 2023/24, nachdem die Law School nach Oestrich-Winkel umgezogen ist.
* **Bewusster KI-Einsatz:** Zahlen werden automatisch aktualisiert, Deutungen nicht. Ein Mensch gibt jede öffentliche KI-Aussage frei, mit bis zu drei Feedback-Runden. Alle Entwürfe sind in `ki_auswertung` nachvollziehbar.
* **Praktische Stolpersteine:**
  * Neuere Claude-Modelle „denken“ vor der Antwort. Dieses Nachdenken zählt zum Token-Limit, ein zu knappes Limit schneidet den Text ab.
  * In n8n müssen Credentials mit dem Projekt des Workflows geteilt sein, sonst scheitern zeitgesteuerte Läufe, obwohl manuelle Tests funktionieren.
  * Liegt der Fehler-Workflow in einem anderen n8n-Projekt, muss er den Aufruf ausdrücklich erlauben (*This workflow can be called by*), sonst blockiert n8n ihn.

## 6. Nächste Schritte / Roadmap

* **Weitere Dimensionen:** Abschlussart (`BILAP1`) ergänzen, um Bachelor- und Master-Effekte zu trennen, z. B. bei der Frankfurt School.
* **Mehr Vergleichsgruppen:** Weitere private und staatliche Business Schools als Benchmark aufnehmen.
* **Power BI im Web:** Bericht im Power-BI-Dienst mit geplanter Aktualisierung veröffentlichen.
* **Datenqualität überwachen:** Automatische Plausibilitätsprüfung, z. B. Warnung bei Sprüngen über 50 % zum Vorjahr.

---

*Datenquelle: Statistisches Bundesamt (Destatis), GENESIS-Online, Statistik 21311 (Statistik der Studierenden). © Statistisches Bundesamt (Destatis). KI-Texte: Claude (Anthropic), freigegeben durch den Autor.*
