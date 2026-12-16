# TestKosh Question Image Feature

## Included
- `ManualQuestionForm.tsx`: multi-image selection and Storage upload for new manual questions.
- `questionMedia.ts`: JPG/PNG/WebP validation, browser-side WebP compression, max 300 KB per image, max 5 images, upload/delete helpers.
- `test_screen.dart`: reads `question_media` and renders up to 5 images; old `question_image_url` remains supported.
- `011_question_media_storage.sql`: manual DB + Storage setup; NOT applied automatically.
- `EDIT_AND_PREVIEW_INTEGRATION.md`: exact integration patch for the current Edit form and QuestionPreview. Those complete current files were not available as raw attachments, so they are not replaced blindly.

## Copy paths
- `ManualQuestionForm.tsx` → `apps/admin_web/src/pages/ManualQuestionForm.tsx`
- `questionMedia.ts` → `apps/admin_web/src/pages/questionMedia.ts`
- `test_screen.dart` → `apps/student_app/lib/screens/test_screen.dart`
- `011_question_media_storage.sql` → `apps/student_app/supabase/migrations/011_question_media_storage.sql`

## Before using uploads
1. Review and run `011_question_media_storage.sql` manually in Supabase SQL Editor.
2. Confirm the existing helper is named `public.is_active_admin()` and returns true for an active admin. The Storage policies depend on it.
3. Apply the Edit/Preview integration instructions in `EDIT_AND_PREVIEW_INTEGRATION.md`.
4. Run Admin `npm run build` and Flutter `flutter analyze`.

No database migration, Storage policy, upload, or deployment was executed by this package creation.
