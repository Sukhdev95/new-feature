# TestKosh

TestKosh is a Rajasthan exam preparation and online test series monorepo containing the Student Flutter App, Admin Web Panel, Supabase backend (migrations & Edge Functions), and quality-check workflows.

## Repository Structure

```text
apps/
  admin_web/     # React 19 + TypeScript + Vite 8 + Tailwind v4 admin dashboard
  student_app/   # Flutter Android app (Supabase + Firebase Messaging & Crashlytics)
supabase/
  functions/     # Edge Functions (manage-student, delete-account, send-push-notification)
  migrations/    # PostgreSQL schema, RLS policies, and SECURITY DEFINER RPCs
scripts/         # Utility scripts (e.g., CSV question validation)
docs/            # Project status, legal pages, and security release checklist
```

## Quick Start

### Admin Web
```bash
npm install
npm run dev      # Start Vite dev server
npm run build    # Type-check and build production bundle
npm run lint     # Run oxlint checks
```

Required environment variables in `apps/admin_web/.env.local`:
- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_ANON_KEY`

### Student App (Flutter)
```bash
cd apps/student_app
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run --dart-define=SUPABASE_URL=<url> --dart-define=SUPABASE_PUBLISHABLE_KEY=<key>
```

### Supabase Edge Functions
Set `ALLOWED_ORIGIN` in production secrets to restrict CORS to your Admin Web domain.
