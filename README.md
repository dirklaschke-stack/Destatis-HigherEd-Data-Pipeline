# Destatis-HigherEd-Data-Pipeline

Strukturierte Erschließung und Abfrage der amtlichen deutschen Hochschulstatistik (**Statistik 21311 – Statistik der Studierenden**) über die REST-API von **GENESIS-Online** (Statistisches Bundesamt / Destatis) mithilfe von Postman – ohne vorherige Kenntnis der API-Dokumentation.

Das Repository startet in **v1.0** mit einer vollständig reproduzierbaren API-Erkundung und Postman-Collection und ist modular darauf ausgelegt, in den nächsten Ausbaustufen zu einer automatisierten **n8n + PostgreSQL**-Datenpipeline sowie einer **KI-gestützten Trendanalyse** erweitert zu werden.

![Visual](/assets/banner.jpg)

---

## Projektziel & Forschungsfragen

1. **BWL-Nachfrage & Internationalisierung in Deutschland (10-Jahres-Trend):**
   Wie entwickelt sich die Zahl der Studierenden im Fach *Betriebswirtschaftslehre* (`SF021`) über die letzten 10 Wintersemester in Deutschland – und welchen Einfluss haben internationale Studierende (`NATA` vs. `NATD`) auf diese Entwicklung?

2. **Studienanfänger an privaten Business Schools (10-Jahres-Vergleich):**
   Wie viele Studienanfänger (`BIL016`) sind in den letzten 10 Wintersemestern an der **KLU**, der **EBS**, der **Frankfurt School** und der **WHU** gestartet – jeweils aufgeschlüsselt nach deutschen (`NATD`) und ausländischen (`NATA`) Studienanfängern?

---

## Repository-Struktur

```text
Destatis-HigherEd-Data-Pipeline/
├── README.md                                              # Gesamtdokumentation & 4-Phasen-Erkundung
└── postman/
    ├── destatis_genesis_21311.postman_collection.json     # Exportierte Postman-Requests
    └── genesis_environment.example.json                   # Vorlage für Umgebungsvariablen (ohne Secrets)
```

---

## Methodik: Strukturierte API-Erkundung in 4 Phasen

Da die GENESIS-REST-API mehrdimensionale Datenquader (Cubes) über eigene Katalog- und Metadaten-Endpunkte organisiert, folgt die Erschließung einem vierstufigen Vorgehen:

### Phase 1: Statistik & Metadaten identifizieren

1. **Statistiknummer über Stichwortsuche finden (`POST .../find/find`)**
   * **Input:** `term: "Studierende"`
   * **Ergebnis:** Statistik **`21311`** (*Statistik der Studierenden*).

2. **Methodik, Periodizität & Rahmenbedingungen prüfen (`POST .../metadata/statistic`)**
   * **Input:** `name: "21311"`, `area: "all"`, `language: "de"`
   * **Ergebnis:** Halbjährliche Totalerhebung (Sommer- und Wintersemester). Endgültige Wintersemester-Daten erscheinen jeweils im August des Folgejahres.

---

### Phase 2: Variablen & Datenquader (Cubes) kartieren

1. **Alle Kennzahlen und Dimensionen der Statistik abrufen (`POST .../catalogue/variables2statistic`)**
   * **Input:** `name: "21311"`, `area: "all"`, `pagelength: "100"`, `language: "de"`
   * **Ergebnis:** Die Statistik besitzt genau **10 Variablen** (die Anzahl der Merkmalsausprägungen ergibt sich jeweils aus der anschließenden Katalogabfrage `catalogue/values2variable`):

| Variable | Bezeichnung | Typ | Ausprägungen / Werte |
| :--- | :--- | :--- | :--- |
| **`BIL002`** | Studierende | `Wert` | keine Ausprägungsliste (reine Kennzahl) |
| **`BIL016`** | Studienanfänger | `Wert` | keine Ausprägungsliste (reine Kennzahl) |
| **`BILAP1`** | Angestrebte Abschlussprüfung | `sachlich` | **101** Ausprägungen |
| **`BILHS1`** | Hochschulen | `sachlich` | **439** Ausprägungen |
| **`BILSF1`** | Studienfach | `sachlich` | **203** Ausprägungen |
| **`DINSG`** | Deutschland insgesamt | `räumlich insgesamt` | **1** Ausprägung (`DG`) |
| **`DLAND`** | Bundesländer | `räumlich` | **16** Ausprägungen (`01` bis `16`) |
| **`GES`** | Geschlecht | `sachlich` | **2** Ausprägungen (`GESM`, `GESW`) |
| **`NAT`** | Nationalität | `sachlich` | **2** Ausprägungen (`NATD`, `NATA`) |
| **`SEMEST`** | Semester | `zeitidentifizierend` | keine statische Ausprägungsliste (`Code: 103`, Steuerung über Zeitparameter) |

2. **Passende Datenquader für die Merkmalskombinationen heraussuchen (`POST .../catalogue/cubes2statistic`)**
   * **Input:** `name: "21311"`, `selection: "*"`, `area: "Alle"`, `pagelength: "100"`, `language: "de"`
   * **Ergebnis:** Es existieren **48 Cubes** (jeweils `WS 1998/99–WS 2025/26`). Hochschulen (`BILHS1`) und Studienfächer (`BILSF1`) sind darin nicht miteinander gekreuzt, weshalb zwei getrennte Cubes genutzt werden:
     * **Für Fragestellung 1:** **`21311BS011`** (*Studierende, Deutschland insgesamt, Studienfach, Nationalität, Semester*).
     * **Für Fragestellung 2:** **`21311BS107`** (*Studienanfänger, Deutschland insgesamt, Nationalität, Hochschulen, Semester*).

---

### Phase 3: Konkrete Filter-Schlüssel (`classifyingkey`) nachschlagen

Für alle sachlichen und räumlichen Dimensionen werden über **`POST .../catalogue/values2variable`** (`selection: "*"`, `pagelength: "2000"`, `language: "de"`) die exakten Schlüsselcodes ermittelt:

* **`BILSF1` (*Studienfach*):** **`SF021`** für *Betriebswirtschaftslehre* (optional als Vergleichsreferenz: `SF182` für *Internationale Betriebswirtschaft/Management* und `SF184` für *Wirtschaftswissenschaften*).
* **`NAT` (*Nationalität*):** **`NATD`** für *Deutsche* und **`NATA`** für *Ausländer* (auf Cube-Ebene erfolgt keine weitere Trennung nach Bildungsausländern und Bildungsinländern).
* **`DINSG` (*Deutschland insgesamt*):** **`DG`** (*Deutschland*) – in den `BS`-Cubes bereits fest enthalten.
* **`SEMEST` (*Semester*):** Liefert bei `values2variable` keine statische Werteliste (`Code: 103`), da Zeitscheiben beim Datenabruf über Zeitparameter (`timeslices` oder `startyear`/`endyear`) gesteuert werden.
* **`BILHS1` (*Hochschulen*):** Alle drei EBS-Codes werden abgefragt, um Standortaufteilungen (Oestrich-Winkel & Wiesbaden) und Umbenennungen lückenlos abzudecken:

| Hochschule | Code (`BILHS1`) | Amtliche Bezeichnung in GENESIS (`Content`) |
| :--- | :--- | :--- |
| **KLU** | `HS1960` | KLU Kühne Logistics University Hamburg (Priv. U) |
| **Frankfurt School** | `HS6370` | Frankfurt Sch. of Finance & Managem.-HfB (Priv. U) |
| **WHU** | `HS1190` | Wiss. H f. Unternehmensführung Vallendar (Priv. U) |
| **EBS** | `HS1540` | Priv. wissenschaftliche H Oestrich-Winkel (E.B.S.) |
| **EBS** | `HS1541` | EBS U für Wirt. u. R. Wiesb. in Oestrich-W.(Priv.) |
| **EBS** | `HS1542` | EBS U für Wirt. u. R. Wiesb. in Wiesbaden (Priv.) |

---

### Phase 4: Gezielter Datenabruf in Postman (`POST .../data/cube`)

Beide Abfragen werden als `POST`-Request mit `Content-Type: application/x-www-form-urlencoded` an `https://genesis.destatis.de/genesisWS/rest/2020/data/cube` gesendet (Authentifizierung über Header `username` / `password` bzw. API-Token):

* **Abfrage 1 – BWL-Studierende in Deutschland (10 Jahre, Deutsche vs. Ausländer)**
  * **Parameter:** `name: "21311BS011"`, `area: "all"`, `values: "true"`, `metadata: "true"`, `additionals: "false"`, `timeslices: "10"`, `classifyingvariable1: "BILSF1"`, `classifyingkey1: "SF021"`, `classifyingvariable2: "NAT"`, `classifyingkey2: "*"`, `format: "csv"`, `language: "de"`.
  * **Ergebnisstruktur (`Object.Content`):** Semikolon-separierter CSV-Block mit Metazeilen (`K;...`) und Datenzeilen (`D;...`), die jeweils `DG`, `SF021`, `NATD` bzw. `NATA`, das Semester (`WS 2016/17` bis `WS 2025/26`) und den Kennzahlwert `BIL002` (*Studierende*) enthalten.

* **Abfrage 2 – Studienanfänger an KLU, EBS, Frankfurt School & WHU (10 Jahre, Deutsche vs. Ausländer)**
  * **Parameter:** `name: "21311BS107"`, `area: "all"`, `values: "true"`, `metadata: "true"`, `additionals: "false"`, `timeslices: "10"`, `classifyingvariable1: "BILHS1"`, `classifyingkey1: "HS1960,HS6370,HS1190,HS1540,HS1541,HS1542"`, `classifyingvariable2: "NAT"`, `classifyingkey2: "*"`, `format: "csv"`, `language: "de"`.
  * **Ergebnisstruktur (`Object.Content`):** Datenzeilen (`D;...`) mit `DG`, dem jeweiligen Hochschulcode (`HS...`), `NATD` bzw. `NATA`, dem Semester und dem Kennzahlwert `BIL016` (*Studienanfänger*).

---


## Roadmap für kommende Ausbaustufen

* **v1.0 (Aktuell):** Strukturierte API-Erkundung, dokumentierte Postman-Collection und reproduzierbare Abruf-Parameter für Statistik `21311`.
* **v2.0 (Geplant):** Automatisierte Datenpipeline mit **n8n** und **PostgreSQL** (Parsing der `D;...`-Datenzeilen, Zusammenführung der drei EBS-Codes, Speicherung historischer Zeitreihen).
* **v3.0 (Geplant):** **KI-gestützte Auswertung** auf den aufbereiteten Zeitreihen (automatisierte Trendanalysen, Berechnung von Wachstumsraten und Ausländeranteilen sowie LLM-generierte Management-Summaries).

---

## Datenquelle & Lizenzhinweis

* **Datenquelle:** Statistisches Bundesamt (Destatis), GENESIS-Online, Statistik `21311` (*Statistik der Studierenden*).
* Es gelten die Nutzungsbedingungen und Datenlizenzbestimmungen von Destatis (`© Statistisches Bundesamt (Destatis)`).