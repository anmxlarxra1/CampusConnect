-- =====================================================================
-- CampusConnect – migration 3: lock down trigger functions
--
-- Supabase's security advisor flagged that the two SECURITY DEFINER trigger
-- functions are listed as callable via /rest/v1/rpc/… . Postgres refuses to
-- run trigger functions outside a trigger, so this is not exploitable, but
-- revoking EXECUTE removes them from the API surface entirely.
-- Triggers keep working: EXECUTE is only checked when a trigger is created.
-- =====================================================================
revoke execute on function public.handle_new_user()            from public, anon, authenticated;
revoke execute on function public.enforce_event_registration() from public, anon, authenticated;
