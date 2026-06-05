/**
 * useDeviceProfile — Context + hook para perfil dispositivo adaptativo
 * ═══════════════════════════════════════════════════════════════════
 *
 * ADR-015 Frontend Adaptive Architecture. Consulta `ui.device_profiles` y
 * aplica CSS variables al root `<html>` para que TODA la UI responda al
 * perfil activo (font-size mínimo, alto contraste, touch target px, etc.).
 *
 * Perfiles iniciales V403:
 *   - office_desk      → 11pt, normal contrast, 32px touch
 *   - industrial_press → 16pt, high contrast, 96px touch, audio alerts
 *   - mobile_tablet    → 14pt, normal contrast, 64px touch
 *   - plc_terminal     → 18pt, high contrast, 96px touch, audio alerts
 *
 * Persistencia: localStorage `paveros.device_profile_code`
 */
import {
  createContext,
  useContext,
  useEffect,
  useState,
  useCallback,
  type ReactNode,
} from 'react'
import { useQuery } from '@tanstack/react-query'
import api from '../services/api'

export interface DeviceProfile {
  id: string
  profile_code: string
  display_name: string
  min_font_pt: number
  high_contrast: boolean
  touch_target_px_min: number
  audio_alerts: boolean
  layout_density: 'compact' | 'normal' | 'spacious'
  notes_i18n_key: string | null
}

interface DeviceProfileContextValue {
  currentProfile: DeviceProfile | null
  profiles: DeviceProfile[]
  setProfileCode: (code: string) => void
  loading: boolean
}

const DeviceProfileContext = createContext<DeviceProfileContextValue | null>(null)

const STORAGE_KEY = 'paveros.device_profile_code'
const DEFAULT_PROFILE = 'office_desk'

function applyProfileToRoot(profile: DeviceProfile | null): void {
  if (!profile) return
  const root = document.documentElement
  root.style.setProperty('--paveros-font-min-pt', String(profile.min_font_pt))
  root.style.setProperty('--paveros-touch-target-px', String(profile.touch_target_px_min))
  root.dataset.deviceProfile = profile.profile_code
  root.dataset.highContrast = profile.high_contrast ? 'true' : 'false'
  root.dataset.layoutDensity = profile.layout_density
  root.dataset.audioAlerts = profile.audio_alerts ? 'true' : 'false'
}

export function DeviceProfileProvider({ children }: { children: ReactNode }) {
  const [selectedCode, setSelectedCode] = useState<string>(() => {
    return localStorage.getItem(STORAGE_KEY) || DEFAULT_PROFILE
  })

  const { data: profiles = [], isLoading } = useQuery<DeviceProfile[]>({
    queryKey: ['ui', 'device-profiles'],
    queryFn: async () => {
      const { data } = await api.get<{ items: DeviceProfile[] } | DeviceProfile[]>('/ui/device-profiles')
      return Array.isArray(data) ? data : data.items
    },
    staleTime: 1000 * 60 * 60,
  })

  const currentProfile = profiles.find((p) => p.profile_code === selectedCode) || null

  useEffect(() => {
    applyProfileToRoot(currentProfile)
  }, [currentProfile])

  const setProfileCode = useCallback((code: string) => {
    setSelectedCode(code)
    localStorage.setItem(STORAGE_KEY, code)
  }, [])

  return (
    <DeviceProfileContext.Provider
      value={{ currentProfile, profiles, setProfileCode, loading: isLoading }}
    >
      {children}
    </DeviceProfileContext.Provider>
  )
}

export function useDeviceProfile(): DeviceProfileContextValue {
  const ctx = useContext(DeviceProfileContext)
  if (!ctx) {
    throw new Error('useDeviceProfile debe usarse dentro de <DeviceProfileProvider>')
  }
  return ctx
}
