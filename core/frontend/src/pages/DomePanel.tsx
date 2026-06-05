/**
 * Panel Visual de la Cúpula Cuántica — PaverBD Fase 4
 * Administración del sistema: estado, roles, permisos, auditoría
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Shield, Lock, FileText, Eye, Zap, Globe, Settings,
  ChevronRight, RefreshCw,
} from 'lucide-react'
import { Card, Button } from '../components/ui'
import {
  useSystemState, useUpdateSystemState, useDomeRoles,
  useAuditLedger,
} from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'

type SystemState = {
  state_mode: string; activated_by_name?: string;
  activated_at: string; reason: string;
}
type DomeRole = {
  role_code: string; role_name: string; security_level: number;
  permissions: string;
}
type AuditEntry = {
  table_name: string; action: string; performed_by_name: string;
  performed_at: string; ip_address: string; session_context: string;
}

const modeConfig: Record<string, { color: string; bg: string; border: string; icon: React.ReactNode; desc: string }> = {
  IMPLEMENTACION: {
    color: 'text-yellow-800', bg: 'bg-yellow-50', border: 'border-yellow-300',
    icon: <Settings size={28} className="text-yellow-600" />,
    desc: 'Modo desarrollo y pruebas. Datos no productivos.',
  },
  Simulación: {
    color: 'text-blue-800', bg: 'bg-blue-50', border: 'border-blue-300',
    icon: <Eye size={28} className="text-blue-600" />,
    desc: 'Modo simulación. Escenarios what-if sin afectar datos reales.',
  },
  REAL: {
    color: 'text-green-800', bg: 'bg-green-50', border: 'border-green-300',
    icon: <Zap size={28} className="text-green-600" />,
    desc: 'Modo produccion. Datos reales y Operaciónes críticas.',
  },
}

const levelColors = ['', 'bg-gray-200', 'bg-blue-200', 'bg-yellow-200', 'bg-orange-200', 'bg-red-200']
const levelNames = ['', 'Operario', 'Técnico', 'Supervisor', 'Gerente', 'Soberano']

export default function DomePanel() {
  const { t } = useTranslation()
  const { isAdmin, isManager, isSupervisor, securityLevel, roleCode, roleName, permissions } = usePermissions()

  const { data: stateData, isLoading: loadingState } = useSystemState()
  const { data: rolesData } = useDomeRoles()
  const { data: auditData } = useAuditLedger({ page_size: 20 })
  const updateState = useUpdateSystemState()

  const [newMode, setNewMode] = useState('')
  const [modeReason, setModeReason] = useState('')
  const [showModeChange, setShowModeChange] = useState(false)

  const state = stateData as SystemState | undefined
  const roles = (rolesData as DomeRole[]) || []
  const audit = (auditData as AuditEntry[]) || []
  const currentMode = state?.state_mode || 'IMPLEMENTACION'
  const mc = modeConfig[currentMode] || modeConfig.IMPLEMENTACION

  const handleModeChange = () => {
    if (!newMode || modeReason.length < 5) return
    updateState.mutate(
      { state_mode: newMode, reason: modeReason },
      {
        onSuccess: () => {
          setShowModeChange(false)
          setNewMode('')
          setModeReason('')
        },
      }
    )
  }

  if (loadingState) {
    return <div className="animate-pulse"><div className="h-64 bg-gray-100 rounded-xl" /></div>
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <div className="w-12 h-12 bg-gradient-to-br from-paver-blue to-paver-dark rounded-xl flex items-center justify-center">
          <Shield size={24} className="text-paver-gold" />
        </div>
        <div>
          <h1 className="text-2xl font-bold text-gray-800">{t('domePanel.title')}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('domePanel.subtitle')}</p>
        </div>
      </div>

      {/* Estado del Sistema */}
      <div className={`p-6 rounded-xl border-2 ${mc.border} ${mc.bg}`}>
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-4">
            {mc.icon}
            <div>
              <h2 className={`text-xl font-bold ${mc.color}`}>{t('domePanel.mode')}: {currentMode}</h2>
              <p className={`text-sm ${mc.color} opacity-75`}>{mc.desc}</p>
              {state?.activated_by_name && (
                <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">
                  {t('domePanel.activatedBy')} {state.activated_by_name} {' '}
                  {new Date(state.activated_at).toLocaleString('es-ES')}
                </p>
              )}
            </div>
          </div>
          {isAdmin && (
            <Button
              variant="secondary"
              size="sm"
              icon={<RefreshCw size={14} />}
              onClick={() => setShowModeChange(!showModeChange)}
            >
              {t('domePanel.changeMode')}
            </Button>
          )}
        </div>

        {/* Formulario cambio de modo */}
        {showModeChange && isAdmin && (
          <div className="mt-4 pt-4 border-t border-gray-200 space-y-3">
            <div className="flex gap-3">
              {Object.keys(modeConfig).filter(m => m !== currentMode).map(m => {
                const cfg = modeConfig[m]
                return (
                  <button
                    key={m}
                    className={`flex-1 p-3 rounded-lg border-2 text-left transition-all ${
                      newMode === m ? `${cfg.border} ${cfg.bg}` : 'border-gray-200 hover:border-gray-300'
                    }`}
                    onClick={() => setNewMode(m)}
                  >
                    <div className="flex items-center gap-2">
                      {cfg.icon}
                      <span className={`font-medium ${cfg.color}`}>{m}</span>
                    </div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{cfg.desc}</p>
                  </button>
                )
              })}
            </div>
            <textarea
              className="w-full border rounded-lg p-2 text-sm"
              rows={2}
              placeholder={t('domePanel.modeReasonPlaceholder')}
              value={modeReason}
              onChange={e => setModeReason(e.target.value)}
            />
            <div className="flex justify-end gap-2">
              <Button variant="ghost" size="sm" onClick={() => setShowModeChange(false)}>{t('common.cancel')}</Button>
              <Button
                variant="primary" size="sm"
                loading={updateState.isPending}
                disabled={!newMode || modeReason.length < 5}
                onClick={handleModeChange}
              >
                {t('domePanel.confirmChange')}
              </Button>
            </div>
          </div>
        )}
      </div>

      {/* Mi Perfil de Seguridad */}
      <Card title={t('domePanel.mySecurityProfile')}>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div className="space-y-3">
            <div className="flex items-center gap-3">
              <div className={`w-10 h-10 rounded-full ${levelColors[securityLevel] || levelColors[1]} flex items-center justify-center font-bold text-lg`}>
                {securityLevel}
              </div>
              <div>
                <p className="font-semibold text-gray-800">{levelNames[securityLevel] || 'Nivel ' + securityLevel}</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{roleCode} — {roleName}</p>
              </div>
            </div>
            <div className="flex gap-2 flex-wrap">
              {isSupervisor && <span className="px-2 py-0.5 rounded text-xs bg-yellow-100 text-yellow-700">{t('domePanel.supervisor')}</span>}
              {isManager && <span className="px-2 py-0.5 rounded text-xs bg-orange-100 text-orange-700">{t('domePanel.manager')}</span>}
              {isAdmin && <span className="px-2 py-0.5 rounded text-xs bg-red-100 text-red-700">{t('domePanel.administrator')}</span>}
            </div>
          </div>
          <div className="md:col-span-2">
            <p className="text-xs text-gray-600 dark:text-gray-300 mb-2">{t('domePanel.activePermissions')} ({permissions.length})</p>
            <div className="flex flex-wrap gap-1.5">
              {permissions.map(p => (
                <span key={p} className="px-2 py-0.5 rounded text-[11px] bg-paver-blue/10 text-paver-blue font-mono">
                  {p}
                </span>
              ))}
            </div>
          </div>
        </div>
      </Card>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Roles del Sistema */}
        {isSupervisor && roles.length > 0 && (
          <Card title={`${t('domePanel.systemRoles')} (${roles.length})`}>
            <div className="overflow-y-auto max-h-80 space-y-2">
              {roles.map(r => (
                <div key={r.role_code} className="flex items-center gap-3 p-2 rounded-lg hover:bg-gray-50">
                  <div className={`w-8 h-8 rounded-full ${levelColors[r.security_level] || levelColors[1]} flex items-center justify-center text-sm font-bold`}>
                    {r.security_level}
                  </div>
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-medium text-gray-800 flex items-center gap-2">
                      {r.role_name}
                      <span className="text-xs text-gray-500 dark:text-gray-400 font-mono">{r.role_code}</span>
                    </p>
                    <p className="text-[11px] text-gray-600 dark:text-gray-300 truncate">
                      {r.permissions || t('domePanel.noPermissions')}
                    </p>
                  </div>
                  <ChevronRight size={14} className="text-gray-300" />
                </div>
              ))}
            </div>
          </Card>
        )}

        {/* Auditoría */}
        {isManager && (
          <Card title={t('domePanel.auditLog')}>
            <div className="overflow-y-auto max-h-80 space-y-1">
              {audit.length > 0 ? audit.map((a, i) => (
                <div key={i} className="flex items-start gap-2 p-2 rounded hover:bg-gray-50 text-xs">
                  <div className={`w-1.5 h-1.5 rounded-full mt-1.5 flex-shrink-0 ${
                    a.action === 'INSERT' ? 'bg-green-400' :
                    a.action === 'UPDATE' ? 'bg-blue-400' :
                    'bg-red-400'
                  }`} />
                  <div className="flex-1 min-w-0">
                    <p className="text-gray-700">
                      <span className="font-medium">{a.action}</span> en{' '}
                      <span className="font-mono text-gray-600 dark:text-gray-300">{a.table_name}</span>
                    </p>
                    <p className="text-gray-500 dark:text-gray-400">
                      {a.performed_by_name} — {new Date(a.performed_at).toLocaleString('es-ES')}
                      {a.ip_address && <span className="ml-1">({a.ip_address})</span>}
                    </p>
                  </div>
                </div>
              )) : (
                <p className="text-center py-6 text-gray-500 dark:text-gray-400">{t('domePanel.noAuditRecords')}</p>
              )}
            </div>
          </Card>
        )}
      </div>

      {/* Arquitectura de Seguridad */}
      <Card title={t('domePanel.securityArchitecture')}>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6 text-sm">
          <div className="space-y-2">
            <h3 className="font-semibold text-gray-700 flex items-center gap-2">
              <Lock size={16} className="text-paver-blue" /> Capa IAM
            </h3>
            <ul className="space-y-1 text-gray-600 text-xs">
              <li className="flex items-center gap-1"><ChevronRight size={10} /> 45 roles con 5 niveles</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> 16 permisos granulares</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> JWT enriquecido con dome_iam</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> Fallback seguro (L1 lectura)</li>
            </ul>
          </div>
          <div className="space-y-2">
            <h3 className="font-semibold text-gray-700 flex items-center gap-2">
              <Globe size={16} className="text-paver-blue" /> Capa RLS
            </h3>
            <ul className="space-y-1 text-gray-600 text-xs">
              <li className="flex items-center gap-1"><ChevronRight size={10} /> Filtrado por company_id</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> L1-L4: solo su empresa</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> L5: visión cross-company</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> Aplicado en todos los endpoints</li>
            </ul>
          </div>
          <div className="space-y-2">
            <h3 className="font-semibold text-gray-700 flex items-center gap-2">
              <FileText size={16} className="text-paver-blue" /> Capa Auditoría
            </h3>
            <ul className="space-y-1 text-gray-600 text-xs">
              <li className="flex items-center gap-1"><ChevronRight size={10} /> Registro automático POST/PUT/DELETE</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> APPEND ONLY (trigger protege)</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> IP + contexto JWT</li>
              <li className="flex items-center gap-1"><ChevronRight size={10} /> Integridad con hash</li>
            </ul>
          </div>
        </div>
      </Card>
    </div>
  )
}
