-- =====================================================================
-- CampusConnect – sample events (migration 2 of 2)
--
-- Inserts demo events ONLY if the events table is empty, so it never
-- duplicates or overwrites anything. Dates are relative to the day it runs.
-- Delete this file before applying if you don't want sample data.
-- =====================================================================
insert into public.events (title, description, location, starts_at, ends_at, category, host_name, capacity)
select v.title, v.description, v.location, v.starts_at, v.ends_at, v.category, v.host_name, v.capacity
from (values
    ('HackCampus 2026',
     'Our flagship 36-hour hackathon. Build anything — apps, AI models, hardware. Meals provided. Beginners welcome!',
     'Innovation Hub, Main Hall',
     date_trunc('day', now()) + interval '3 days 9 hours', date_trunc('day', now()) + interval '4 days 21 hours',
     'tech', 'Coding Club', 150),
    ('Career Fair: Tech & Engineering',
     'Meet recruiters from 40+ companies offering internships and graduate roles. Bring printed CVs.',
     'Sports Centre Arena',
     date_trunc('day', now()) + interval '1 day 10 hours', date_trunc('day', now()) + interval '1 day 16 hours',
     'career', 'Careers Service', null::int),
    ('Intro to Git & GitHub',
     'Hands-on workshop: commits, branches, pull requests and merge conflicts.',
     'Computer Lab B204',
     date_trunc('day', now()) + interval '2 days 17 hours', date_trunc('day', now()) + interval '2 days 19 hours',
     'academic', 'Coding Club', 40),
    ('Open Mic Night',
     'Music, poetry, comedy — the stage is yours. Free hot chocolate!',
     'Student Union Café',
     date_trunc('day', now()) + interval '1 day 19 hours 30 minutes', date_trunc('day', now()) + interval '1 day 22 hours',
     'social', 'Student Union', 120),
    ('Inter-Department Football Cup',
     'Cheer on your department in the semi-finals!',
     'North Playing Fields',
     date_trunc('day', now()) + interval '5 days 14 hours', date_trunc('day', now()) + interval '5 days 18 hours',
     'sports', 'Athletics Union', null::int),
    ('AI Ethics Panel',
     'Faculty and industry speakers discuss bias, transparency and regulation in AI, followed by Q&A.',
     'Lecture Theatre 1',
     date_trunc('day', now()) + interval '8 days 16 hours', date_trunc('day', now()) + interval '8 days 18 hours',
     'academic', 'AI Society', 200),
    ('Life Drawing Session',
     'Relaxed, guided life drawing for all abilities. All materials provided.',
     'Art Studio 2',
     date_trunc('day', now()) + interval '6 days 18 hours', date_trunc('day', now()) + interval '6 days 20 hours',
     'arts', 'Art Society', 20)
) as v(title, description, location, starts_at, ends_at, category, host_name, capacity)
where not exists (select 1 from public.events);
