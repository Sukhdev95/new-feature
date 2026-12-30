import type { FormEvent } from 'react'
import { Eye, EyeOff } from 'lucide-react'

type LoginScreenProps = {
  email: string
  password: string
  showPassword: boolean
  isSubmitting: boolean
  errorMessage: string
  onEmailChange: (value: string) => void
  onPasswordChange: (value: string) => void
  onToggleShowPassword: () => void
  onSubmit: (e: FormEvent) => void
}

export function LoginScreen({
  email,
  password,
  showPassword,
  isSubmitting,
  errorMessage,
  onEmailChange,
  onPasswordChange,
  onToggleShowPassword,
  onSubmit,
}: LoginScreenProps) {
  return (
    <main className="login-page">
      <form className="login-card" onSubmit={onSubmit}>
        <div className="login-brand-logo">
          <img
            src="/testkosh_admin_logo.png"
            alt="TestKosh — Prepare Smart. Achieve More."
          />
        </div>
        <h1>Admin Login</h1>
        <p>TestKosh Admin Panel में सुरक्षित Login करें</p>

        <label>Email Address</label>
        <input
          type="email"
          value={email}
          onChange={(e) => onEmailChange(e.target.value)}
          placeholder="admin@example.com"
          required
        />

        <label>Password</label>
        <div style={{ position: 'relative', display: 'flex', alignItems: 'center' }}>
          <input
            type={showPassword ? 'text' : 'password'}
            value={password}
            onChange={(e) => onPasswordChange(e.target.value)}
            placeholder="Enter password"
            style={{ width: '100%', paddingRight: 42 }}
            required
          />
          <button
            type="button"
            onClick={onToggleShowPassword}
            aria-label={showPassword ? 'Hide password' : 'Show password'}
            title={showPassword ? 'Hide password' : 'Show password'}
            style={{
              position: 'absolute',
              right: 10,
              background: 'transparent',
              border: 0,
              color: 'var(--admin-muted)',
              cursor: 'pointer',
              display: 'inline-flex',
              padding: 4,
            }}
          >
            {showPassword ? <EyeOff size={18} /> : <Eye size={18} />}
          </button>
        </div>

        {errorMessage && <div className="error-message">{errorMessage}</div>}

        <button className="primary-button" disabled={isSubmitting}>
          {isSubmitting ? 'Logging in...' : 'Login to Dashboard'}
        </button>
      </form>
    </main>
  )
}
