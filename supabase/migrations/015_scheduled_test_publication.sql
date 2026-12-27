-- Scheduled publication for prepared tests.
-- A scheduled test remains unpublished until the database scheduler reaches its time.

ALTER TABLE public.tests
  ADD COLUMN IF NOT EXISTS scheduled_publish_at timestamptz;

CREATE INDEX IF NOT EXISTS idx_tests_scheduled_publish_at
  ON public.tests (scheduled_publish_at)
  WHERE is_published = false AND scheduled_publish_at IS NOT NULL;

CREATE OR REPLACE FUNCTION public.publish_scheduled_tests()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
  published_count integer;
BEGIN
  WITH due_tests AS (
    UPDATE public.tests
       SET is_published = true
     WHERE is_published = false
       AND scheduled_publish_at IS NOT NULL
       AND scheduled_publish_at <= pg_catalog.now()
    RETURNING id
  )
  SELECT pg_catalog.count(*)::integer
    INTO published_count
    FROM due_tests;

  RETURN published_count;
END;
$$;

REVOKE ALL ON FUNCTION public.publish_scheduled_tests() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.publish_scheduled_tests() FROM anon, authenticated;
GRANT EXECUTE ON FUNCTION public.publish_scheduled_tests() TO service_role;

-- Configure a one-minute job when pg_cron is installed in this Supabase project.
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_catalog.pg_extension WHERE extname = 'pg_cron')
     AND pg_catalog.to_regnamespace('cron') IS NOT NULL THEN
    EXECUTE $job$
      SELECT cron.unschedule(jobid)
        FROM cron.job
       WHERE jobname = 'testkosh-publish-scheduled-tests'
    $job$;
    EXECUTE $job$
      SELECT cron.schedule(
        'testkosh-publish-scheduled-tests',
        '* * * * *',
        'SELECT public.publish_scheduled_tests();'
      )
    $job$;
  ELSE
    RAISE NOTICE 'pg_cron is not installed; schedule the publish_scheduled_tests() function from Supabase Cron after enabling pg_cron.';
  END IF;
END;
$$;
