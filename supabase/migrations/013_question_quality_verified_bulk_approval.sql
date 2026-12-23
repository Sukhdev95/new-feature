-- TestKosh: Save verification independently and protect approval at database level.
-- Apply after the existing question_quality_reviews table has been created.

CREATE INDEX IF NOT EXISTS idx_question_quality_reviews_verified_pending
  ON public.question_quality_reviews (review_status, question_id)
  WHERE review_status = 'pending'
    AND source_verified IS TRUE
    AND answer_verified IS TRUE
    AND fact_verified IS TRUE;

CREATE OR REPLACE FUNCTION public.enforce_question_quality_approval_verification()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.review_status = 'approved' THEN
    -- New or updated row must contain all three positive confirmations.
    IF NEW.source_verified IS DISTINCT FROM TRUE
       OR NEW.answer_verified IS DISTINCT FROM TRUE
       OR NEW.fact_verified IS DISTINCT FROM TRUE THEN
      RAISE EXCEPTION
        'Question cannot be approved until Source, Answer and Fact are all verified.'
        USING ERRCODE = '23514';
    END IF;

    -- On a status transition, the flags must already have been saved before
    -- this UPDATE. A single request cannot set flags and approve together.
    IF TG_OP = 'UPDATE' AND OLD.review_status IS DISTINCT FROM 'approved' THEN
      IF OLD.source_verified IS DISTINCT FROM TRUE
         OR OLD.answer_verified IS DISTINCT FROM TRUE
         OR OLD.fact_verified IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION
          'Save all three verification flags before approving this Question.'
          USING ERRCODE = '23514';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_enforce_question_quality_approval_verification
  ON public.question_quality_reviews;

CREATE TRIGGER trg_enforce_question_quality_approval_verification
BEFORE INSERT OR UPDATE
ON public.question_quality_reviews
FOR EACH ROW
EXECUTE FUNCTION public.enforce_question_quality_approval_verification();
