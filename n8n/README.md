# n8n-Workflows

Die Pipeline besteht aus zwei Workflows in n8n Cloud. Node-Namen folgen PascalCase ohne Leerzeichen und Umlaute.

## 1. `destatis-highered-data-pipeline` (Hauptworkflow)

**Trigger:** `ZeitplanMonatlich` (1. des Monats, 06:00 Uhr, Europe/Berlin) und `Start` (manuell für Tests).

| Gruppe | Nodes | Aufgabe |
| :--- | :--- | :--- |
| Abruf | `BS011BwlStudierende`, `BS107UniStudienanfaenger` | `POST /data/cube`, 3 Versuche bei Fehlern |
| Prüfung | `PruefeStatusBS011`, `PruefeStatusBS107`, `AbbruchGenesisFehler` | Nur `Status.Code = 0` geht weiter, sonst bewusster Abbruch |
| Rohdaten | `SpeichereRohdaten` | Unveränderte Antwort nach `genesis_rohdaten` |
| Parsen | `SplitZeilen…`, `ZeilenEinzeln…`, `NurDatenzeilen…`, `Felder…` | Textblock → ein Item pro Datenzeile (No-Code) |
| Speichern | `SpeichereBS011`, `SpeichereBS107` | Upsert; `-` → 0, andere Sonderwerte → NULL |
| Steuerung | `WarteAufBeide`, `PruefeNeuesSemester` | Wartet auf beide Stränge, prüft, ob es für das neueste Semester schon einen KI-Text gibt |
| Export | `Lese…`, `Csv…`, `SchreibeCsv…` | Views als CSV nach `docs/daten/` (GitHub-Node) |
| KI-Einordnung | `KiNoetig`, `LeseKiDaten`, `KiEntwurf`, `EntwurfText`, `SendeEntwurf`, `PruefeFreigabe`, `NochEineRunde`, `SpeichereFreigabe`, `SchreibeKiText`, `SpeichereAbgelehnt`, `InfoKeineFreigabe` | Claude schreibt, Mail mit Formular, max. 3 Runden, nur Freigegebenes wird veröffentlicht |

## 2. `destatis-highered-fehlermeldung` (Fehler-Workflow)

`BeiFehler` (Error Trigger) → `SendeFehlerMail` (Gmail): Mail mit Fehlermeldung, letztem Node, Zeitpunkt und Link zur Ausführung. Er ist im Hauptworkflow unter *Settings → Error Workflow* eingetragen.

## Benötigte Credentials in n8n

| Name | Typ | Verwendung |
| :--- | :--- | :--- |
| `Genesis Token` | Header Auth (`username`) | GENESIS-API |
| `Supabase Destatis` | Postgres (Session Pooler, SSL) | Lesen und Schreiben in Supabase |
| `GitHub Destatis Pipeline` | GitHub API (Fine-grained Token, nur dieses Repo, *Contents: Read and write*) | Dateien in `docs/daten/` |
| `Gmail account` | Gmail OAuth2 | Freigabe-Mails und Fehler-Mails |
| Anthropic | n8n-Inklusiv-Credits oder eigener API-Key | Node `KiEntwurf` |

Wichtig: Alle Credentials müssen mit dem n8n-Projekt des Workflows geteilt sein, sonst scheitern zeitgesteuerte Läufe und Formular-Antworten.
