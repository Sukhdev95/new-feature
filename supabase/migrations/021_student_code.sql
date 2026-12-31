-- Human-readable short Student ID (e.g., TK-1001, TK-1002, ...)
-- Keeps Supabase Auth UUID (profiles.id) unchanged so no foreign keys or RLS policies break.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS student_code text;

CREATE SEQUENCE IF NOT EXISTS public.student_code_seq
  START WITH 1001
  INCREMENT BY 1
  NO MAXVALUE
  CACHE 1;

-- Backfill existing students safely (orders by created_at if present, else id)
DO $$
DECLARE
  has_created_at boolean;
  rec record;
  next_num bigint;
BEGIN
  SELECT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'profiles'
      AND column_name = 'created_at'
  ) INTO has_created_at;

  IF has_created_at THEN
    FOR rec IN
      SELECT id
      FROM public.profiles
      WHERE student_code IS NULL OR btrim(student_code) = ''
      ORDER BY created_at ASC NULLS LAST, id ASC
    LOOP
      next_num := nextval('public.student_code_seq');
      UPDATE public.profiles
      SET student_code = 'TK-' || next_num::text
      WHERE id = rec.id;
    END LOOP;
  ELSE
    FOR rec IN
      SELECT id
      FROM public.profiles
      WHERE student_code IS NULL OR btrim(student_code) = ''
      ORDER BY id ASC
    LOOP
      next_num := nextval('public.student_code_seq');
      UPDATE public.profiles
      SET student_code = 'TK-' || next_num::text
      WHERE id = rec.id;
    END LOOP;
  END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS idx_profiles_student_code
  ON public.profiles (student_code)
  WHERE student_code IS NOT NULL;

CREATE OR REPLACE FUNCTION public.assign_student_code()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
  IF NEW.student_code IS NULL OR btrim(NEW.student_code) = '' THEN
    NEW.student_code := 'TK-' || nextval('public.student_code_seq')::text;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_assign_student_code ON public.profiles;
CREATE TRIGGER trg_assign_student_code
  BEFORE INSERT ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.assign_student_code();
