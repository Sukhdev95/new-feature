
import { createClient } from '@supabase/supabase-js'

// Vite Environment Variables से Supabase Credentials लें
const supabaseUrl = import.meta.env.VITE_SUPABASE_URL?.trim()
const supabaseKey = import.meta.env.VITE_SUPABASE_ANON_KEY?.trim()

// Credentials न मिलने पर स्पष्ट Error दिखाएँ
if (!supabaseUrl || !supabaseKey) {
  throw new Error(
    'Supabase Configuration Missing: .env.local में VITE_SUPABASE_URL और VITE_SUPABASE_ANON_KEY जाँचें।'
  )
}

// Supabase Client बनाएँ
export const supabase = createClient(supabaseUrl, supabaseKey)
