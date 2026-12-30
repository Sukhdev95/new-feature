import { BookOpen, GraduationCap } from 'lucide-react'

// Sidebar के लिए साफ Book + Graduation Cap वाला compact logo।
export function TestKoshMark({ size = 30 }: { size?: number }) {
  return (
    <span
      role="img"
      aria-label="TestKosh"
      style={{
        display: 'inline-flex',
        width: size,
        height: size,
        flex: '0 0 auto',
        alignItems: 'center',
        justifyContent: 'center',
        position: 'relative',
        borderRadius: Math.max(9, size * 0.27),
        background: '#0F766E',
        color: '#FFFFFF',
        boxShadow: '0 2px 7px rgba(15, 118, 110, 0.22)',
      }}
    >
      <BookOpen
        size={size * 0.68}
        strokeWidth={2.2}
        style={{ position: 'absolute', bottom: size * 0.12, left: size * 0.16 }}
      />
      <GraduationCap
        size={size * 0.72}
        strokeWidth={2.4}
        color="#F97316"
        style={{ position: 'absolute', top: size * 0.01, left: size * 0.14 }}
      />
    </span>
  )
}
