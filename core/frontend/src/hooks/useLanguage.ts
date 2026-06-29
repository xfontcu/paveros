/**
 * useLanguage.ts — Hook compatibilidad para i18n con react-i18next
 *
 * Wrapper que proporciona interfaz consistente para obtener y cambiar idioma.
 * Internamente usa useTranslation() de react-i18next.
 */
import { useTranslation } from 'react-i18next'
import { changeLanguage } from '../i18n'

export interface UseLanguageReturn {
  language: string
  setLanguage: (lang: string) => void
  t: (key: string, defaultValue?: string) => string
}

export function useLanguage(): UseLanguageReturn {
  const { i18n, t } = useTranslation()

  return {
    language: i18n.language || 'es',
    setLanguage: changeLanguage,
    t: (key: string, defaultValue?: string) => {
      const result = t(key)
      // Si la clave no fue traducida, devolver el defaultValue o la clave
      return result === key ? (defaultValue || key) : result
    },
  }
}

export default useLanguage
