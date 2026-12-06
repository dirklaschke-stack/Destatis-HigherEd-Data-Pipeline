# SQL-Skripte (PostgreSQL / Supabase)

Datenbank-Struktur der Pipeline als Code („Migrationen“). Skripte werden in Nummern-Reihenfolge einmalig ausgeführt, z. B. im Supabase SQL Editor.

| Skript | Inhalt |
|---|---|
| `01_tabellen.sql` | Tabellen `genesis_rohdaten` (Rohdaten), `bwl_studierende` (21311BS011), `uni_studienanfaenger` (21311BS107), Stammdaten `hochschulen` inkl. EBS-Gruppierung |
| `02_views.sql` | Auswertungs-Views `v_studienanfaenger_gruppe` (EBS zusammengefasst, Jahr, Klartext) und `v_bwl_studierende` |
| `03_ki_auswertung.sql` | Tabelle `ki_auswertung`: freigegebene bzw. abgelehnte KI-Einordnungen je Semester |

Regeln:
- Bestehende Skripte nicht nachträglich ändern; Änderungen kommen als neues Skript (`02_…sql`).
- Skripte sind wiederholbar (`if not exists`, `on conflict do nothing`).
- Keine Zugangsdaten in diesem Ordner.
