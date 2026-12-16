import { supabase } from '../lib/supabase'

export type QuestionMediaItem = {
  url: string
  path: string
  mime_type: string
  size_bytes: number
  sort_order: number
}

const BUCKET = 'question-media'
const MAX_IMAGES = 5
const MAX_BYTES = 300 * 1024
const ALLOWED_TYPES = ['image/jpeg', 'image/png', 'image/webp']

async function compressImage(file: File): Promise<Blob> {
  if (!ALLOWED_TYPES.includes(file.type)) {
    throw new Error(`${file.name}: केवल JPG, PNG या WebP image स्वीकार है।`)
  }
  const image = await createImageBitmap(file)
  try {
    const scale = Math.min(1, 1800 / Math.max(image.width, image.height))
    const canvas = document.createElement('canvas')
    canvas.width = Math.max(1, Math.round(image.width * scale))
    canvas.height = Math.max(1, Math.round(image.height * scale))
    const context = canvas.getContext('2d')
    if (!context) throw new Error('Image compression शुरू नहीं हो सका।')
    context.drawImage(image, 0, 0, canvas.width, canvas.height)

    for (const quality of [0.82, 0.72, 0.62, 0.52, 0.42, 0.32]) {
      const blob = await new Promise<Blob | null>(resolve => canvas.toBlob(resolve, 'image/webp', quality))
      if (blob && blob.size <= MAX_BYTES) return blob
    }
    throw new Error(`${file.name}: Compress करने के बाद भी image 300 KB से बड़ी है। छोटी image चुनें।`)
  } finally {
    image.close()
  }
}

export async function uploadQuestionImages(questionId: string, files: File[], startOrder = 0): Promise<QuestionMediaItem[]> {
  if (!files.length) return []
  if (files.length + startOrder > MAX_IMAGES) throw new Error('एक Question में अधिकतम 5 Images रख सकते हैं।')
  const uploaded: QuestionMediaItem[] = []
  try {
    for (let index = 0; index < files.length; index++) {
      const blob = await compressImage(files[index])
      const path = `${questionId}/${crypto.randomUUID()}.webp`
      const { error } = await supabase.storage.from(BUCKET).upload(path, blob, {
        contentType: 'image/webp', cacheControl: '31536000', upsert: false,
      })
      if (error) throw error
      const { data } = supabase.storage.from(BUCKET).getPublicUrl(path)
      uploaded.push({ url: data.publicUrl, path, mime_type: 'image/webp', size_bytes: blob.size, sort_order: startOrder + index + 1 })
    }
    return uploaded
  } catch (error) {
    if (uploaded.length) await supabase.storage.from(BUCKET).remove(uploaded.map(item => item.path))
    throw error
  }
}

export async function deleteQuestionImages(items: QuestionMediaItem[]) {
  const paths = items.map(item => item.path).filter(Boolean)
  if (!paths.length) return
  const { error } = await supabase.storage.from(BUCKET).remove(paths)
  if (error) throw error
}

export function normalizeQuestionMedia(value: unknown, legacyUrl?: unknown): QuestionMediaItem[] {
  const rows = Array.isArray(value) ? value : []
  const normalized = rows.filter((item): item is QuestionMediaItem =>
    !!item && typeof item === 'object' && typeof (item as QuestionMediaItem).url === 'string',
  )
  if (normalized.length) return normalized.slice(0, MAX_IMAGES)
  if (typeof legacyUrl === 'string' && legacyUrl.trim()) {
    return [{ url: legacyUrl.trim(), path: '', mime_type: 'image/*', size_bytes: 0, sort_order: 1 }]
  }
  return []
}
