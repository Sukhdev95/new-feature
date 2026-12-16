# Edit Question + Preview integration patch

The current `EditQuestionForm.tsx` source was pasted in chat, not uploaded as a raw file. Apply these changes to that exact current file.

## 1. Import and state
Add near the existing Supabase import:

```tsx
import { uploadQuestionImages, deleteQuestionImages, normalizeQuestionMedia, type QuestionMediaItem } from './questionMedia'
```

Inside the component add:

```tsx
const [questionMedia, setQuestionMedia] = useState<QuestionMediaItem[]>([])
const [newImageFiles, setNewImageFiles] = useState<File[]>([])
```

In the question `.select(...)`, append `question_media`. After `const q = questionResult.data`, set:

```tsx
const loadedMedia = normalizeQuestionMedia(q.question_media, q.question_image_url)
setQuestionMedia(loadedMedia)
```

## 2. Add image section before the Quality Verification section

```tsx
<section style={sectionStyle}>
  <h4>Question Images / प्रश्न की Images (अधिकतम 5)</h4>
  <p style={{ color: 'var(--admin-muted)', fontSize: 12 }}>JPG, PNG या WebP। Upload से पहले WebP compression (प्रति image अधिकतम 300 KB)।</p>
  <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill,minmax(130px,1fr))', gap: 10 }}>
    {questionMedia.map((item, index) => <div key={`${item.path || item.url}-${index}`} style={{ border: '1px solid var(--admin-border)', borderRadius: 8, padding: 8 }}>
      <img src={item.url} alt={`Question image ${index + 1}`} style={{ width: '100%', height: 100, objectFit: 'contain' }} />
      <button type="button" disabled={saving} onClick={() => setQuestionMedia(previous => previous.filter((_, i) => i !== index))}>Remove</button>
    </div>)}
    {newImageFiles.map((file, index) => <div key={`${file.name}-${index}`} style={{ border: '1px solid var(--admin-border)', borderRadius: 8, padding: 8 }}>
      <img src={URL.createObjectURL(file)} alt={`New question image ${index + 1}`} style={{ width: '100%', height: 100, objectFit: 'contain' }} />
      <button type="button" disabled={saving} onClick={() => setNewImageFiles(previous => previous.filter((_, i) => i !== index))}>Remove</button>
    </div>)}
  </div>
  <input type="file" accept="image/jpeg,image/png,image/webp" multiple disabled={saving || questionMedia.length + newImageFiles.length >= 5}
    onChange={event => { const picked = Array.from(event.target.files || []); setNewImageFiles(previous => [...previous, ...picked].slice(0, 5 - questionMedia.length)); event.currentTarget.value = '' }} />
  <small>{questionMedia.length + newImageFiles.length}/5 images</small>
</section>
```

## 3. Save images in `handleSubmit`

After the `questions.update(...)` succeeds and before `onSaved()`:

```tsx
const uploaded = await uploadQuestionImages(questionId, newImageFiles, questionMedia.length)
const finalMedia = [...questionMedia, ...uploaded].slice(0, 5)
const { error: mediaSaveError } = await supabase.from('questions')
  .update({ question_media: finalMedia }).eq('id', questionId)
if (mediaSaveError) {
  await deleteQuestionImages(uploaded)
  throw mediaSaveError
}
const removed = normalizeQuestionMedia(q?.question_media, q?.question_image_url)
  .filter(old => old.path && !finalMedia.some(current => current.path === old.path))
// Database update के बाद ही पुराने Storage objects हटाएँ।
await deleteQuestionImages(removed)
```

For the `removed` calculation, keep the initially loaded media in a ref/state snapshot (e.g. `originalQuestionMedia`) because `q` is scoped to the load effect. Set that snapshot when loading. If legacy URL has no `path`, it is not deleted from Storage.

## 4. QuestionPreview

Where the preview currently renders `question.question_image_url`, replace that block with:

```tsx
{(() => {
  const media = Array.isArray(question.question_media) ? question.question_media : []
  const urls = media.map((item: { url?: string }) => item.url).filter((url): url is string => !!url)
  const imageUrls = urls.length ? urls : (question.question_image_url ? [question.question_image_url] : [])
  return imageUrls.length ? <div style={{ display: 'grid', gap: 10, marginTop: 12 }}>
    {imageUrls.slice(0, 5).map((url, index) => <img key={`${url}-${index}`} src={url} alt={`Question image ${index + 1}`} style={{ width: '100%', maxHeight: 320, objectFit: 'contain', borderRadius: 8 }} />)}
  </div> : null
})()}
```

This preserves the legacy image field and supports the new multi-image array.
