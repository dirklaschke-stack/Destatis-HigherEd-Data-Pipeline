-- =====================================================================
-- destatis-highered: Tabelle für die KI-Einordnung (Claude via n8n)
-- Jede Runde der Freigabe-Schleife endet mit einer Zeile:
--   status 'freigegeben' -> Text wurde auf die öffentliche Seite geschrieben
--   status 'abgelehnt'   -> nach 3 Runden keine Freigabe, alter Text bleibt
-- n8n prüft vor dem KI-Schritt: Gibt es für das neueste Semester schon
-- eine Zeile? Wenn ja, wird keine neue Einordnung erstellt.
-- =====================================================================

create table if not exists ki_auswertung (
  id           bigint generated always as identity primary key,
  semester     text        not null,   -- z. B. 'WS 2025/26'
  status       text        not null check (status in ('freigegeben', 'abgelehnt')),
  runden       integer     not null,   -- 1 bis 3
  text         text        not null,   -- Markdown, wie auf der Seite angezeigt
  feedback     text,                   -- letztes Feedback (bei 'abgelehnt')
  erstellt_am  timestamptz not null default now()
);

-- Schutz: Zugriff von außen (Supabase-API) gesperrt; n8n nutzt den Datenbank-Benutzer
alter table ki_auswertung enable row level security;
