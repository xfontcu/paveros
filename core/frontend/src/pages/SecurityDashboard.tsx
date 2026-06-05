/**
 * SecurityDashboard — PaverBD (M38)
 * Panel AEGIS: alertas, Sentry Code, Quorum, anomalías, DDL audit.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { securityApi } from '../services/api'
import {
  Shield, AlertTriangle, Fingerprint, Lock, Eye, Clock,
  CheckCircle2, XCircle, RefreshCw, Loader2
} from 'lucide-react'

type Tab = 'aegis' | 'sentry' | 'quorum' | 'anomalies' | 'ddl' | 'heartbeat'

export default function SecurityDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('aegis')
  const [showResolved, setShowResolved] = useState(false)
  const qc = useQueryClient()

  const tabs: { key: Tab; label: string; icon: React.ReactNode }[] = [
    { key: 'aegis', label: t('securityDashboard.aegisAlerts'), icon: <AlertTriangle size={16} /> },
    { key: 'sentry', label: t('securityDashboard.sentryCode'), icon: <Fingerprint size={16} /> },
    { key: 'quorum', label: t('securityDashboard.dualKeyQuorum'), icon: <Lock size={16} /> },
    { key: 'anomalies', label: t('securityDashboard.anomalies'), icon: <Eye size={16} /> },
    { key: 'ddl', label: t('securityDashboard.shieldAthena'), icon: <Shield size={16} /> },
    { key: 'heartbeat', label: t('securityDashboard.temporal'), icon: <Clock size={16} /> },
  ]

  // ── Queries ─────────────────────────────────────────────────────────────────
  const aegis = useQuery({ queryKey: ['aegis-alerts', showResolved], queryFn: () => securityApi.aegisAlerts(undefined, showResolved), enabled: tab === 'aegis' })
  const sentry = useQuery({ queryKey: ['sentry-objects'], queryFn: () => securityApi.sentryObjects(), enabled: tab === 'sentry' })
  const quorum = useQuery({ queryKey: ['quorum-requests'], queryFn: () => securityApi.quorumRequests(), enabled: tab === 'quorum' })
  const anomalies = useQuery({ queryKey: ['session-anomalies'], queryFn: () => securityApi.sessionAnomalies(), enabled: tab === 'anomalies' })
  const ddl = useQuery({ queryKey: ['ddl-audit'], queryFn: () => securityApi.ddlAudit(), enabled: tab === 'ddl' })
  const heartbeats = useQuery({ queryKey: ['heartbeats'], queryFn: () => securityApi.heartbeats(), enabled: tab === 'heartbeat' })
  const threats = useQuery({ queryKey: ['threat-patterns'], queryFn: () => securityApi.threatPatterns(), enabled: tab === 'aegis' })

  const verifyMut = useMutation({
    mutationFn: () => securityApi.sentryVerify(),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['sentry-objects'] }),
  })
  const resolveMut = useMutation({
    mutationFn: (id: string) => securityApi.resolveAlert(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['aegis-alerts'] }),
  })

  const severityColor = (s: string) => {
    if (s === 'critical') return 'bg-red-100 text-red-800'
    if (s === 'high') return 'bg-orange-100 text-orange-800'
    if (s === 'medium') return 'bg-yellow-100 text-yellow-800'
    return 'bg-blue-100 text-blue-800'
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Shield className="text-red-600" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-900">{t('security.title')}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('security.subtitle')}</p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b">
        {tabs.map(tb => (
          <button key={tb.key} onClick={() => setTab(tb.key)}
            className={`flex items-center gap-1.5 px-4 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === tb.key ? 'bg-red-50 text-red-700 border-b-2 border-red-600' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}>
            {tb.icon} {tb.label}
          </button>
        ))}
      </div>

      {/* ── AEGIS Tab ────────────────────────────────────────────────────── */}
      {tab === 'aegis' && (
        <div className="space-y-4">
          <div className="flex items-center gap-4">
            <label className="flex items-center gap-2 text-sm">
              <input type="checkbox" checked={showResolved} onChange={e => setShowResolved(e.target.checked)} className="rounded" />
              {t('securityDashboard.showResolved')}
            </label>
            <span className="text-sm text-gray-600 dark:text-gray-300">{aegis.data?.count ?? 0} {t('securityDashboard.alerts')}</span>
          </div>

          {/* Threat patterns summary */}
          {threats.data?.patterns && (
            <div className="bg-gray-50 border rounded-xl p-3">
              <p className="text-xs font-medium text-gray-600 mb-2">{t('securityDashboard.threatPatterns', { count: threats.data.count })}</p>
              <div className="flex flex-wrap gap-1">
                {threats.data.patterns.map((p: Record<string, unknown>, i: number) => (
                  <span key={i} className={`text-xs px-2 py-0.5 rounded-full ${severityColor(String(p.severity))}`}>
                    {String(p.pattern_name)}
                  </span>
                ))}
              </div>
            </div>
          )}

          <div className="overflow-x-auto">
            <table className="w-full text-sm border-collapse">
              <thead><tr className="bg-gray-50">
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.type')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.severity')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.source')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.detail')}</th>
                <th className="px-3 py-2 text-left font-medium">IP</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.date')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('common.action')}</th>
              </tr></thead>
              <tbody>
                {(aegis.data?.alerts ?? []).map((a: Record<string, unknown>, i: number) => (
                  <tr key={i} className="border-b hover:bg-gray-50">
                    <td className="px-3 py-2 font-mono text-xs">{String(a.alert_type)}</td>
                    <td className="px-3 py-2"><span className={`text-xs px-2 py-0.5 rounded-full ${severityColor(String(a.severity))}`}>{String(a.severity)}</span></td>
                    <td className="px-3 py-2 text-xs">{String(a.source_schema)}.{String(a.source_table)}</td>
                    <td className="px-3 py-2 text-xs max-w-xs truncate">{String(a.detail ?? '')}</td>
                    <td className="px-3 py-2 text-xs font-mono">{String(a.client_ip ?? '')}</td>
                    <td className="px-3 py-2 text-xs">{String(a.detected_at ?? '').slice(0, 19)}</td>
                    <td className="px-3 py-2">
                      {!a.is_resolved && (
                        <button onClick={() => resolveMut.mutate(String(a.id))}
                          className="text-xs px-2 py-1 bg-green-100 text-green-700 rounded hover:bg-green-200">
                          {t('securityDashboard.resolve')}
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* ── Sentry Code Tab ──────────────────────────────────────────────── */}
      {tab === 'sentry' && (
        <div className="space-y-4">
          <div className="flex items-center gap-3">
            <button onClick={() => verifyMut.mutate()} disabled={verifyMut.isPending}
              className="flex items-center gap-2 px-4 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 disabled:opacity-50 text-sm">
              {verifyMut.isPending ? <Loader2 size={16} className="animate-spin" /> : <RefreshCw size={16} />}
              {t('securityDashboard.verifyIntegrity')}
            </button>
            {verifyMut.data && (
              <span className={`text-sm font-medium ${verifyMut.data.tampered_objects === 0 ? 'text-green-600' : 'text-red-600'}`}>
                {verifyMut.data.tampered_objects === 0 ? t('securityDashboard.integrityOk') : t('securityDashboard.tamperedObjects', { count: verifyMut.data.tampered_objects })}
              </span>
            )}
            <span className="text-sm text-gray-600 dark:text-gray-300 ml-auto">{sentry.data?.count ?? 0} {t('securityDashboard.registeredObjects')}</span>
          </div>
          <div className="overflow-x-auto max-h-[60vh] overflow-y-auto">
            <table className="w-full text-xs border-collapse">
              <thead className="sticky top-0 bg-white"><tr className="bg-gray-50">
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.schema')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.object')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.type')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.hashSha256')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.trusted')}</th>
              </tr></thead>
              <tbody>
                {(sentry.data?.objects ?? []).map((o: Record<string, unknown>, i: number) => (
                  <tr key={i} className="border-b hover:bg-gray-50">
                    <td className="px-3 py-1.5 font-mono">{String(o.schema_name)}</td>
                    <td className="px-3 py-1.5 font-mono">{String(o.object_name)}</td>
                    <td className="px-3 py-1.5">{String(o.object_type)}</td>
                    <td className="px-3 py-1.5 font-mono text-gray-600 dark:text-gray-300 max-w-[200px] truncate">{String(o.hash_hex ?? '')}</td>
                    <td className="px-3 py-1.5">{o.is_trusted ? <CheckCircle2 size={14} className="text-green-500" /> : <XCircle size={14} className="text-red-500" />}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* ── Quorum Tab ───────────────────────────────────────────────────── */}
      {tab === 'quorum' && (
        <div className="space-y-4">
          <p className="text-sm text-gray-600">{t('securityDashboard.quorumDescription')}</p>
          <div className="overflow-x-auto">
            <table className="w-full text-sm border-collapse">
              <thead><tr className="bg-gray-50">
                <th className="px-3 py-2 text-left font-medium">{t('common.action')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.detail')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.requester')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.required')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.current')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.status')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.date')}</th>
              </tr></thead>
              <tbody>
                {(quorum.data?.requests ?? []).map((q: Record<string, unknown>, i: number) => (
                  <tr key={i} className="border-b hover:bg-gray-50">
                    <td className="px-3 py-2 font-mono text-xs">{String(q.action_type)}</td>
                    <td className="px-3 py-2 text-xs max-w-xs truncate">{String(q.action_detail ?? '')}</td>
                    <td className="px-3 py-2 text-xs">{String(q.requester_name ?? '')}</td>
                    <td className="px-3 py-2 text-center">{String(q.required_approvals)}</td>
                    <td className="px-3 py-2 text-center">{String(q.current_approvals)}</td>
                    <td className="px-3 py-2"><span className={`text-xs px-2 py-0.5 rounded-full ${
                      q.status === 'approved' ? 'bg-green-100 text-green-700' :
                      q.status === 'pending' ? 'bg-yellow-100 text-yellow-700' : 'bg-gray-100 text-gray-600'
                    }`}>{String(q.status)}</span></td>
                    <td className="px-3 py-2 text-xs">{String(q.created_at ?? '').slice(0, 16)}</td>
                  </tr>
                ))}
                {(quorum.data?.requests ?? []).length === 0 && (
                  <tr><td colSpan={7} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('securityDashboard.noQuorumRequests')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* ── Anomalies Tab ────────────────────────────────────────────────── */}
      {tab === 'anomalies' && (
        <div className="overflow-x-auto">
          <p className="text-sm text-gray-600 mb-3">{t('securityDashboard.anomalyDescription')}</p>
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.score')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.flags')}</th>
              <th className="px-3 py-2 text-left font-medium">IP</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.action')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.detected')}</th>
            </tr></thead>
            <tbody>
              {(anomalies.data?.anomalies ?? []).map((a: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2"><span className={`font-bold ${Number(a.anomaly_score) >= 70 ? 'text-red-600' : 'text-yellow-600'}`}>{String(a.anomaly_score)}</span></td>
                  <td className="px-3 py-2 text-xs font-mono">{String(a.anomaly_flags ?? '')}</td>
                  <td className="px-3 py-2 text-xs font-mono">{String(a.client_ip ?? '')}</td>
                  <td className="px-3 py-2 text-xs">{String(a.action_taken ?? '')}</td>
                  <td className="px-3 py-2 text-xs">{String(a.detected_at ?? '').slice(0, 19)}</td>
                </tr>
              ))}
              {(anomalies.data?.anomalies ?? []).length === 0 && (
                <tr><td colSpan={5} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('securityDashboard.noAnomaliesDetected')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}

      {/* ── DDL Audit (Shield of Athena) Tab ─────────────────────────────── */}
      {tab === 'ddl' && (
        <div className="space-y-4">
          <div className="bg-red-50 border border-red-200 rounded-xl px-4 py-3 flex items-start gap-3">
            <Shield size={18} className="text-red-500 mt-0.5 flex-shrink-0" />
            <div className="text-sm text-red-800">
              <strong>{t('securityDashboard.shieldAthenaActive')}</strong> {t('securityDashboard.shieldDescription')}
            </div>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-sm border-collapse">
              <thead><tr className="bg-gray-50">
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.event')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.schemaObject')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.login')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.blocked')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.date')}</th>
                <th className="px-3 py-2 text-left font-medium">SQL</th>
              </tr></thead>
              <tbody>
                {(ddl.data?.events ?? []).map((e: Record<string, unknown>, i: number) => (
                  <tr key={i} className="border-b hover:bg-gray-50">
                    <td className="px-3 py-2 font-mono text-xs">{String(e.event_type)}</td>
                    <td className="px-3 py-2 text-xs">{String(e.object_schema ?? '')}.{String(e.object_name ?? '')}</td>
                    <td className="px-3 py-2 text-xs">{String(e.login_name ?? '')}</td>
                    <td className="px-3 py-2">{e.was_blocked ? <XCircle size={14} className="text-red-500" /> : <CheckCircle2 size={14} className="text-green-500" />}</td>
                    <td className="px-3 py-2 text-xs">{String(e.event_date ?? '').slice(0, 19)}</td>
                    <td className="px-3 py-2 text-xs font-mono max-w-xs truncate text-gray-600 dark:text-gray-300">{String(e.tsql_command ?? '').slice(0, 80)}</td>
                  </tr>
                ))}
                {(ddl.data?.events ?? []).length === 0 && (
                  <tr><td colSpan={6} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('securityDashboard.noDdlEvents')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* ── Heartbeat / Temporal Tab ──────────────────────────────────────── */}
      {tab === 'heartbeat' && (
        <div className="space-y-4">
          <p className="text-sm text-gray-600">{t('securityDashboard.temporalDescription')}</p>
          <div className="overflow-x-auto">
            <table className="w-full text-sm border-collapse">
              <thead><tr className="bg-gray-50">
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.checkTime')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.serverTime')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.drift')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('securityDashboard.healthy')}</th>
              </tr></thead>
              <tbody>
                {(heartbeats.data?.heartbeats ?? []).map((h: Record<string, unknown>, i: number) => (
                  <tr key={i} className="border-b hover:bg-gray-50">
                    <td className="px-3 py-2 text-xs">{String(h.check_time ?? '').slice(0, 19)}</td>
                    <td className="px-3 py-2 text-xs">{String(h.server_time ?? '').slice(0, 19)}</td>
                    <td className="px-3 py-2 text-xs font-mono">{String(h.drift_ms ?? 0)}</td>
                    <td className="px-3 py-2">{h.is_healthy ? <CheckCircle2 size={14} className="text-green-500" /> : <XCircle size={14} className="text-red-500" />}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}
