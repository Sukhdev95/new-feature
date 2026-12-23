-- TestKosh: preserve legacy test types and make elapsed attempt time server-authoritative.
-- Safe to re-run. Apply after migration 011.

BEGIN;

-- Existing databases may still contain tests created with the old default `regular`.
-- Keep that value valid while allowing all currently supported TestKosh categories.
ALTER TABLE public.tests
    DROP CONSTRAINT IF EXISTS tests_test_type_allowed_check;

ALTER TABLE public.tests
    ADD CONSTRAINT tests_test_type_allowed_check
    CHECK (
        test_type IS NULL OR test_type IN (
            'regular',
            'pyq',
            'topic_test',
            'practice_test',
            'mock_test',
            'mixed_test',
            'daily_quiz',
            'current_affairs'
        )
    );

-- Ensure the duration field exists on older installations.
ALTER TABLE public.test_attempts
    ADD COLUMN IF NOT EXISTS time_taken_seconds INTEGER NOT NULL DEFAULT 0;

-- Repair old submitted attempts that were incorrectly stored as zero seconds.
UPDATE public.test_attempts
   SET time_taken_seconds = GREATEST(
       0,
       FLOOR(EXTRACT(EPOCH FROM (COALESCE(submitted_at, created_at) - started_at)))::INTEGER
   )
 WHERE status = 'submitted'
   AND COALESCE(time_taken_seconds, 0) = 0
   AND COALESCE(submitted_at, created_at) IS NOT NULL
   AND started_at IS NOT NULL;

-- Apply the database clock whenever an in-progress attempt becomes submitted.
-- This also protects installations where an older submission RPC is still deployed.
CREATE OR REPLACE FUNCTION public.set_test_attempt_elapsed_time()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    IF OLD.status IS DISTINCT FROM 'submitted'
       AND NEW.status = 'submitted' THEN
        NEW.time_taken_seconds := GREATEST(
            0,
            FLOOR(EXTRACT(EPOCH FROM (clock_timestamp() - OLD.started_at)))::INTEGER
        );
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_set_test_attempt_elapsed_time ON public.test_attempts;
CREATE TRIGGER trg_set_test_attempt_elapsed_time
BEFORE UPDATE OF status ON public.test_attempts
FOR EACH ROW
EXECUTE FUNCTION public.set_test_attempt_elapsed_time();

COMMIT;
