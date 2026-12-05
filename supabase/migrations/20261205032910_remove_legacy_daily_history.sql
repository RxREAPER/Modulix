-- The retired Daily Tasks history through 2026-12-05 is removed at the
-- owner's request. Task lists, completion IDs, focus logs and current Tasks Hub
-- data are deliberately outside this cleanup. Keep future legacy history.
CREATE OR REPLACE FUNCTION public.prune_retired_daily_task_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF pg_catalog.jsonb_typeof(NEW.date_history) = 'object' THEN
    SELECT COALESCE(pg_catalog.jsonb_object_agg(e.key, e.value), '{}'::jsonb)
      INTO NEW.date_history
      FROM pg_catalog.jsonb_each(NEW.date_history) AS e
     WHERE e.key ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
       AND e.key > '2026-12-05';
  ELSE
    NEW.date_history := '{}'::jsonb;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.prune_retired_daily_task_history() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS prune_retired_daily_task_history ON public.daily_tasks;
CREATE TRIGGER prune_retired_daily_task_history
  BEFORE INSERT OR UPDATE OF date_history ON public.daily_tasks
  FOR EACH ROW EXECUTE FUNCTION public.prune_retired_daily_task_history();
UPDATE public.daily_tasks
   SET date_history = date_history
 WHERE date_history <> '{}'::jsonb;
