-- =====================================================================
-- destatis-highered: Tabellen in Supabase/PostgreSQL
-- Ausführen im Supabase SQL Editor (einmalig)
-- =====================================================================

-- 1) ROHDATEN ("Bronze"): jede API-Antwort unverändert ablegen
create table if not exists genesis_rohdaten (
  id            bigint generated always as identity primary key,
  cube          text        not null,              -- z. B. '21311BS011'
  status_code   integer,                           -- GENESIS Status.Code (0 = erfolgreich)
  content       text,                              -- Object.Content, der komplette Textblock
  abgerufen_am  timestamptz not null default now() -- wann n8n abgerufen hat
);

-- 2) BEREINIGT ("Silber"): BWL-Studierende nach Nationalität (Cube 21311BS011)
create table if not exists bwl_studierende (
  semester       text        not null,   -- 'WS 2025/26'
  fach           text        not null,   -- 'SF021' (BWL)
  nationalitaet  text        not null,   -- 'NATD' / 'NATA'
  anzahl         integer,                -- darf leer sein (z. B. bei '.' = geheim)
  qualitaet      text,                   -- 'e', 'p', 'r' ...
  quelle         text        not null default '21311BS011',
  geladen_am     timestamptz not null default now(),
  primary key (semester, fach, nationalitaet)
);

-- 3) BEREINIGT ("Silber"): Studienanfänger je Hochschule (Cube 21311BS107)
create table if not exists uni_studienanfaenger (
  semester       text        not null,
  hochschule     text        not null,   -- 'HS1960' usw.
  nationalitaet  text        not null,
  anzahl         integer,
  qualitaet      text,
  quelle         text        not null default '21311BS107',
  geladen_am     timestamptz not null default now(),
  primary key (semester, hochschule, nationalitaet)
);

-- 4) STAMMDATEN: Hochschul-Codes -> Klarname und Gruppe (für EBS-Zusammenführung)
create table if not exists hochschulen (
  code    text primary key,
  name    text not null,
  gruppe  text not null
);

insert into hochschulen (code, name, gruppe) values
  ('HS1960', 'KLU Kühne Logistics University Hamburg', 'KLU'),
  ('HS6370', 'Frankfurt School of Finance & Management', 'Frankfurt School'),
  ('HS1190', 'WHU – Otto Beisheim School of Management', 'WHU'),
  ('HS1540', 'EBS (alter Name, Oestrich-Winkel)', 'EBS'),
  ('HS1541', 'EBS Universität, Standort Oestrich-Winkel', 'EBS'),
  ('HS1542', 'EBS Universität, Standort Wiesbaden', 'EBS')
on conflict (code) do nothing;
