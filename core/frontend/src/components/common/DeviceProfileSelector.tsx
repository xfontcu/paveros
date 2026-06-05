/**
 * DeviceProfileSelector — Dropdown header para cambiar perfil dispositivo
 * ═══════════════════════════════════════════════════════════════════════
 *
 * ADR-015 Frontend Adaptive Architecture. Permite al usuario cambiar el
 * perfil dispositivo en runtime (oficina/prensa industrial/tablet/PLC).
 * Aplicar = CSS variables se recalculan automáticamente vía
 * DeviceProfileProvider.
 *
 * Casos de uso típicos:
 *   - Operario asignado a prensa selecciona 'industrial_press' al login
 *   - Director cambia a 'office_desk' para revisión en oficina
 *   - Tablet de mantenimiento selecciona 'mobile_tablet'
 */
import { useTranslation } from 'react-i18next'
import { Monitor, Factory, Tablet, Cpu } from 'lucide-react'
import { useDeviceProfile } from '../../hooks/useDeviceProfile'
import type { DeviceProfile } from '../../hooks/useDeviceProfile'

const PROFILE_ICONS: Record<string, typeof Monitor> = {
  office_desk: Monitor,
  industrial_press: Factory,
  mobile_tablet: Tablet,
  plc_terminal: Cpu,
}

export default function DeviceProfileSelector() {
  const { t } = useTranslation()
  const { currentProfile, profiles, setProfileCode, loading } = useDeviceProfile()

  if (loading || profiles.length === 0) return null

  const CurrentIcon = currentProfile
    ? PROFILE_ICONS[currentProfile.profile_code] ?? Monitor
    : Monitor

  return (
    <div className="relative inline-flex items-center">
      <label
        htmlFor="device-profile-select"
        className="sr-only"
      >
        {t('device_profile.label', 'Perfil dispositivo')}
      </label>
      <CurrentIcon
        className="absolute left-2 w-4 h-4 text-gray-500 dark:text-gray-400 pointer-events-none"
        aria-hidden="true"
      />
      <select
        id="device-profile-select"
        value={currentProfile?.profile_code ?? ''}
        onChange={(e) => setProfileCode(e.target.value)}
        className="appearance-none pl-7 pr-7 py-1 text-xs font-medium bg-white dark:bg-dark-elevated border border-gray-300 dark:border-dark-border rounded-md text-gray-700 dark:text-dark-text hover:border-gray-400 focus:outline-none focus:ring-2 focus:ring-paver-gold cursor-pointer"
        aria-label={t('device_profile.aria_label', 'Cambiar perfil dispositivo')}
        title={
          currentProfile
            ? t(currentProfile.notes_i18n_key ?? '', currentProfile.display_name)
            : ''
        }
      >
        {profiles.map((p: DeviceProfile) => (
          <option key={p.id} value={p.profile_code}>
            {t(`device.${p.profile_code}`, p.display_name)}
          </option>
        ))}
      </select>
    </div>
  )
}
