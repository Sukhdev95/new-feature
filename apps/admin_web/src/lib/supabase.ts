import { createClient } from '@supabase/supabase-js'

// Vite Environment Variables से Supabase Credentials लें
const supabaseUrl = import.meta.env.VITE_SUPABASE_URL?.trim() || ''
const supabaseKey = import.meta.env.VITE_SUPABASE_ANON_KEY?.trim() || ''

export const isSupabaseConfigured = Boolean(supabaseUrl && supabaseKey)

if (!isSupabaseConfigured) {
  console.warn(
    'Supabase Configuration Missing: apps/admin_web/.env.local में VITE_SUPABASE_URL और VITE_SUPABASE_ANON_KEY सेट करें।',
  )
}

// Supabase Client बनाएँ (Credentials न होने पर ऐप क्रैश होने से बचाने के लिए safe placeholder)
export const supabase = createClient(
  supabaseUrl || 'https://placeholder.supabase.co',
  supabaseKey || 'placeholder-anon-key',
)
