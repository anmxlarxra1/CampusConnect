-- =====================================================================
-- CampusConnect – migration 4: show sample events at sensible local times
--
-- Migration 2 computed times like "today + 10 hours" from midnight UTC,
-- which displays as 3:30 PM in India (UTC+5:30), and Open Mic at 1:00 AM.
-- This shifts ONLY the 7 untouched sample events so 10:00 means 10:00 in
-- Asia/Kolkata. Rows created by users (created_by not null) or any event
-- with another title are not touched. Registrations are unaffected.
-- =====================================================================
update public.events
set starts_at = starts_at - interval '5 hours 30 minutes',
    ends_at   = ends_at   - interval '5 hours 30 minutes'
where created_by is null
  and title in ('HackCampus 2026', 'Career Fair: Tech & Engineering', 'Intro to Git & GitHub',
                'Open Mic Night', 'Inter-Department Football Cup', 'AI Ethics Panel', 'Life Drawing Session');
