/**
 * i18n.ts — Configuración multiidioma PaverBD
 * Migración 056 — Catalán (ca) | Español (es) | English (en)
 *
 * El idioma se lee del JWT (campo 'language') al hacer login.
 * Se Almacéna en localStorage y se aplica globalmente.
 */
import i18n from 'i18next'
import { initReactI18next } from 'react-i18next'
import axios from 'axios'

import ca from './locales/ca.json'
import es from './locales/es.json'
import en from './locales/en.json'
import pt from './locales/pt.json'

const LANG_KEY = 'paver_language'
const API_BASE = import.meta.env.VITE_API_BASE || '/api/v1'

// Leer idioma guardado o default 'es'
const savedLang = localStorage.getItem(LANG_KEY) || 'es'

i18n
  .use(initReactI18next)
  .init({
    resources: {
      ca: { translation: ca },
      es: { translation: es },
      en: { translation: en },
      pt: { translation: pt },
    },
    lng: savedLang,
    fallbackLng: 'es',
    interpolation: {
      escapeValue: false, // React ya escapa
    },
  })

/**
 * Cambia el idioma globalmente, lo persiste en localStorage y en BD
 */
export function changeLanguage(lang: string) {
  if (['ca', 'es', 'en', 'pt'].includes(lang)) {
    i18n.changeLanguage(lang)
    localStorage.setItem(LANG_KEY, lang)
    // Persistir en BD (fire & forget)
    axios.put(`${API_BASE}/auth/language`, { language: lang }, { withCredentials: true }).catch(() => {})
  }
}

/**
 * Inicializa el idioma desde el JWT al hacer login
 */
export function setLanguageFromToken(lang?: string) {
  if (lang && ['ca', 'es', 'en', 'pt'].includes(lang)) {
    changeLanguage(lang)
  }
}

export default i18n
