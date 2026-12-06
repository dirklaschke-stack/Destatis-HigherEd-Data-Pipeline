-- =====================================================================
-- destatis-highered: Auswertungs-Views ("Gold")
-- Ausführen im Supabase SQL Editor (wiederholbar dank "or replace")
-- Eine View speichert keine Daten, sie ist eine gespeicherte Abfrage
-- und zeigt nach jedem n8n-Lauf automatisch den aktuellen Stand.
-- =====================================================================

-- 1) Studienanfänger je Hochschul-GRUPPE (EBS-Codes zusammengefasst)
create or replace view v_studienanfaenger_gruppe
with (security_invoker = true) as
select
  u.semester,
  substring(u.semester from 4 for 4)::int        as jahr,          -- 'WS 2025/26' -> 2025 (zum Sortieren)
  h.gruppe                                        as hochschule,
  u.nationalitaet,
  case u.nationalitaet
    when 'NATD' then 'Deutsche'
    when 'NATA' then 'Ausländer'
    else u.nationalitaet
  end                                             as nationalitaet_text,
  sum(u.anzahl)                                   as anzahl,
  count(*)                                        as anzahl_codes   -- wie viele HS-Codes eingeflossen sind
from uni_studienanfaenger u
join hochschulen h on h.code = u.hochschule
group by u.semester, h.gruppe, u.nationalitaet;

-- 2) BWL-Studierende mit Jahr und Klartext
create or replace view v_bwl_studierende
with (security_invoker = true) as
select
  b.semester,
  substring(b.semester from 4 for 4)::int        as jahr,
  b.nationalitaet,
  case b.nationalitaet
    when 'NATD' then 'Deutsche'
    when 'NATA' then 'Ausländer'
    else b.nationalitaet
  end                                             as nationalitaet_text,
  b.anzahl,
  b.qualitaet
from bwl_studierende b;
