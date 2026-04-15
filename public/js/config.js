// ---------------------------------------------------------------------
// Browser-side Supabase config.
//
// These two values are PUBLIC and safe to ship to the browser:
//   - SUPABASE_URL
//   - SUPABASE_ANON_KEY
// RLS policies (see supabase/schema.sql) are what actually keep data
// private. The service_role key must NEVER be put here — it lives only
// in the serverless Telegram function's environment variables.
//
// On Vercel, this file is rewritten at build time (see build step in
// package.json / vercel.json) so you don't commit real keys into git.
// Locally, just replace the placeholders below.
// ---------------------------------------------------------------------

export const SUPABASE_URL      = "__SUPABASE_URL__";
export const SUPABASE_ANON_KEY = "__SUPABASE_ANON_KEY__";
