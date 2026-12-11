import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import './index.css'
// Admin UI styles ko alag files mein rakha hai taaki maintenance aasaan rahe.
import "./CSS/admin-layout.css";
import "./CSS/admin-components.css";
import "./CSS/admin-responsive.css";
import "./CSS/admin-theme.css";
import App from './App.tsx'

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <App />
  </StrictMode>,
) 