/**
 * CertificatesList — Migration 144
 * Gestión de certificados de calidad de proveedores (CoC/CoA).
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { logger } from '../utils/logger'
import { FileCheck, Plus, CheckCircle, XCircle } from 'lucide-react'
import { spareParts, getErrorMessage } from '../services/api'
import { useAuth } from '../contexts/AuthContext'

 
type R = Record<string, any>

const TYPE_LABELS: Record<string, string> = {
  coc: 'CoC', coa: 'CoA', material_cert: 'Material',
  heat_treatment: 'Trat. Térmico', coating: 'Recubrimiento',
  dimensional: 'Dimensional', test_report: 'Ensayo', other: 'Otro',
}

const VERIF_COLORS: Record<string, string> = {
  pending: 'bg-amber-500/20 text-amber-300',
  verified: 'bg-green-500/20 text-green-300',
  rejected: 'bg-red-500/20 text-red-300',
  expired: 'bg-gray-500/20 text-gray-400',
}

export default function CertificatesList() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [certs, setCerts] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState({ certificate_type: 'coc', certificate_number: '', supplier_id: '', notes: '' })
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    try {
      setLoading(true)
      const data = await spareParts.certificates()
      // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
      let list = normalizeApiList(data)
      const originalLength = list.length
      const currentCompanyId = user?.company_id
      list = list.filter(c => !c.deleted_at && (!c.company_id || c.company_id === currentCompanyId))
      if (list.length < originalLength) {
        logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted o cross-company en CertificatesList`)
      }
      setCerts(list)
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setLoading(false) }
  }, [user?.company_id])

  useEffect(() => { load() }, [load])

  const handleCreate = async () => {
    if (!form.certificate_number) return setError(t('certificatesList.numberRequired'))
    try {
      await spareParts.createCertificate(form)
      setShowCreate(false)
      setForm({ certificate_type: 'coc', certificate_number: '', supplier_id: '', notes: '' })
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const handleVerify = async (id: string, status: string) => {
    try {
      await spareParts.verifyCertificate(id, status)
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const pending = certs.filter(c => c.verification_status === 'pending').length

  return (
    <div className="p-6 space-y-6">
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <FileCheck className="w-6 h-6 text-emerald-400" />
          <h1 className="text-2xl font-bold text-white">{t('certificatesList.title')}</h1>
          {pending > 0 && <span className="bg-amber-500/20 text-amber-300 px-2 py-1 rounded text-xs">{pending} {t('certificatesList.pendingCount')}</span>}
        </div>
        <button onClick={() => setShowCreate(true)}
          className="flex items-center gap-2 bg-emerald-600 hover:bg-emerald-500 text-white px-4 py-2 rounded text-sm">
          <Plus className="w-4 h-4" /> {t('certificatesList.newCertificate')}
        </button>
      </div>

      {error && (
        <div className="bg-red-500/20 text-red-300 p-3 rounded text-sm flex items-center justify-between">
          <span>{error}</span>
          <button onClick={() => { setError(''); load() }} className="text-xs underline hover:text-red-200">{t('certificatesList.retry')}</button>
        </div>
      )}

      {/* Create form */}
      {showCreate && (
        <div className="bg-slate-800 rounded-lg p-4 space-y-3">
          <h3 className="text-white font-semibold">{t('certificatesList.newCertificate')}</h3>
          <div className="grid grid-cols-4 gap-3">
            <select value={form.certificate_type} onChange={e => setForm(f => ({ ...f, certificate_type: e.target.value }))}
              className="bg-slate-700 text-white rounded px-3 py-2 text-sm">
              {Object.entries(TYPE_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
            <input placeholder={t('certificatesList.certificateNumber')} value={form.certificate_number}
              onChange={e => setForm(f => ({ ...f, certificate_number: e.target.value }))}
              className="bg-slate-700 text-white rounded px-3 py-2 text-sm" />
            <input placeholder={t('common.notes')} value={form.notes}
              onChange={e => setForm(f => ({ ...f, notes: e.target.value }))}
              className="bg-slate-700 text-white rounded px-3 py-2 text-sm" />
            <div className="flex gap-2">
              <button onClick={handleCreate} className="bg-emerald-600 hover:bg-emerald-500 text-white px-4 py-2 rounded text-sm">{t('common.save')}</button>
              <button onClick={() => setShowCreate(false)} className="bg-slate-600 text-white px-4 py-2 rounded text-sm">{t('common.cancel')}</button>
            </div>
          </div>
        </div>
      )}

      {/* Table */}
      <div className="bg-slate-800 rounded-lg overflow-hidden">
        <table className="w-full text-sm">
          <thead className="bg-slate-700 text-slate-300">
            <tr>
              <th className="px-4 py-3 text-left">{t('common.type')}</th>
              <th className="px-4 py-3 text-left">{t('certificatesList.number')}</th>
              <th className="px-4 py-3 text-left">{t('certificatesList.supplier')}</th>
              <th className="px-4 py-3 text-center">{t('certificatesList.verification')}</th>
              <th className="px-4 py-3 text-left">{t('certificatesList.verified')}</th>
              <th className="px-4 py-3 text-left">{t('common.notes')}</th>
              <th className="px-4 py-3 text-center">{t('common.actions')}</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={7} className="text-center py-8 text-slate-400">{t('common.loading')}</td></tr>
            ) : certs.length === 0 ? (
              <tr><td colSpan={7} className="text-center py-8 text-slate-500">{t('certificatesList.noCertificates')}</td></tr>
            ) : certs.map((c: R) => (
              <tr key={c.id} className="border-t border-slate-700 hover:bg-slate-700/50">
                <td className="px-4 py-3">
                  <span className="bg-slate-600 text-white px-2 py-1 rounded text-xs">
                    {TYPE_LABELS[c.certificate_type] || c.certificate_type}
                  </span>
                </td>
                <td className="px-4 py-3 text-white font-mono">{c.certificate_number}</td>
                <td className="px-4 py-3 text-slate-300">{c.supplier_name || '—'}</td>
                <td className="px-4 py-3 text-center">
                  <span className={`px-2 py-1 rounded text-xs ${VERIF_COLORS[c.verification_status] || ''}`}>
                    {c.verification_status === 'pending' ? t('common.pending') : c.verification_status === 'verified' ? t('certificatesList.statusVerified') : c.verification_status === 'rejected' ? t('certificatesList.statusRejected') : t('certificatesList.statusExpired')}
                  </span>
                </td>
                <td className="px-4 py-3 text-slate-400 text-xs">{c.verified_at || '—'}</td>
                <td className="px-4 py-3 text-slate-400 text-xs max-w-[200px] truncate">{c.notes || '—'}</td>
                <td className="px-4 py-3 text-center">
                  {c.verification_status === 'pending' && (
                    <div className="flex gap-1 justify-center">
                      <button onClick={() => handleVerify(c.id, 'verified')}
                        className="p-1 hover:bg-green-500/20 rounded" title={t('certificatesList.verify')} aria-label={t('certificatesList.verify')}>
                        <CheckCircle className="w-4 h-4 text-green-400" />
                      </button>
                      <button onClick={() => handleVerify(c.id, 'rejected')}
                        className="p-1 hover:bg-red-500/20 rounded" title={t('common.reject')} aria-label={t('common.reject')}>
                        <XCircle className="w-4 h-4 text-red-400" />
                      </button>
                    </div>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}

