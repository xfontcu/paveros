/**
 * EightDReport — Migration 105
 * 8D step-by-step workflow: D1-D8 with expandable sections.
 * Dark theme.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  FileWarning, ArrowLeft, ChevronDown, ChevronRight,
  CheckCircle, Clock, AlertTriangle, Save,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

// DISCIPLINES initialized with placeholder labels, will use t() for labels and descriptions
const DISCIPLINES = [
  { num: 1, key: 'd1_team', labelKey: 'eightDReport.d1Label', descKey: 'eightDReport.d1Desc' },
  { num: 2, key: 'd2_problem_description', labelKey: 'eightDReport.d2Label', descKey: 'eightDReport.d2Desc' },
  { num: 3, key: 'd3_containment_actions', labelKey: 'eightDReport.d3Label', descKey: 'eightDReport.d3Desc' },
  { num: 4, key: 'd4_root_cause', labelKey: 'eightDReport.d4Label', descKey: 'eightDReport.d4Desc' },
  { num: 5, key: 'd5_corrective_actions', labelKey: 'eightDReport.d5Label', descKey: 'eightDReport.d5Desc' },
  { num: 6, key: 'd6_verification', labelKey: 'eightDReport.d6Label', descKey: 'eightDReport.d6Desc' },
  { num: 7, key: 'd7_preventive_actions', labelKey: 'eightDReport.d7Label', descKey: 'eightDReport.d7Desc' },
  { num: 8, key: 'd8_closure', labelKey: 'eightDReport.d8Label', descKey: 'eightDReport.d8Desc' },
]

export default function EightDReport() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const [report, setReport] = useState<R | null>(null)
  const [loading, setLoading] = useState(true)
  const [openSection, setOpenSection] = useState<number | null>(null)
  const [editText, setEditText] = useState('')
  const [saving, setSaving] = useState(false)

  const load = useCallback(() => {
    if (!id) return
    setLoading(true)
    api.get(`/quality-reactive/8d/${id}`)
      .then(r => {
        setReport(r.data)
        setOpenSection(r.data.current_discipline || 1)
      })
      .catch(() => setReport(null))
      .finally(() => setLoading(false))
  }, [id])

  useEffect(() => { load() }, [load])

  const handleSaveDiscipline = async (dNum: number) => {
    if (!id || !editText.trim()) return
    setSaving(true)
    try {
      await api.put(`/quality-reactive/8d/${id}/discipline/${dNum}`, {
        content: editText,
      })
      setEditText('')
      load()
    } catch (err) {
      alert(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const handleApprove = async () => {
    if (!id) return
    setSaving(true)
    try {
      await api.post(`/quality-reactive/8d/${id}/approve`)
      load()
    } catch (err) {
      alert(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="animate-spin h-8 w-8 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
      </div>
    )
  }

  if (!report) {
    return (
      <div className="text-center py-16">
        <FileWarning size={48} className="mx-auto text-gray-600 mb-4" />
        <p className="text-gray-400">{t('eightDReport.notFound')}</p>
        <button onClick={() => navigate(-1)} className="mt-4 text-sm text-[#c8a96e] hover:underline">{t('common.back')}</button>
      </div>
    )
  }

  const currentD = report.current_discipline || 1
  const isClosed = report.status === 'cerrado'

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate(-1)} className="text-gray-400 hover:text-gray-200">
          <ArrowLeft size={20} />
        </button>
        <FileWarning className="text-[#c8a96e]" size={24} />
        <div className="flex-1">
          <h1 className="text-xl font-bold text-gray-100">{report.report_code}</h1>
          <p className="text-sm text-gray-400">{report.title}</p>
        </div>
        <span className={`px-3 py-1 rounded-full text-xs font-semibold ${
          isClosed ? 'bg-green-500/20 text-green-300' : 'bg-blue-500/20 text-blue-300'
        }`}>
          {report.status}
        </span>
      </div>

      {/* Step indicator */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
        <div className="flex items-center gap-1">
          {DISCIPLINES.map((d, i) => {
            const done = report[d.key] && report[d.key].length > 0
            const isCurrent = d.num === currentD
            return (
              <div
                key={d.num}
                className={`flex-1 flex items-center justify-center gap-1 px-2 py-2 rounded text-xs font-medium cursor-pointer transition-colors ${
                  done
                    ? 'bg-green-500/20 text-green-300 border border-green-500/30'
                    : isCurrent
                    ? 'bg-[#c8a96e]/20 text-[#c8a96e] border border-[#c8a96e]/30'
                    : 'bg-gray-700/30 text-gray-500 border border-gray-700/30'
                }`}
                onClick={() => setOpenSection(d.num)}
                title={t(d.labelKey)}
              >
                {done ? <CheckCircle size={12} /> : <span>D{d.num}</span>}
                {i < DISCIPLINES.length - 1 && <span />}
              </div>
            )
          })}
        </div>
      </div>

      {/* Deadlines */}
      <div className="grid grid-cols-2 gap-4">
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 flex items-center gap-3">
          <Clock size={18} className="text-orange-400" />
          <div>
            <p className="text-xs text-gray-400">{t('eightDReport.deadlineContainment')}</p>
            <p className="text-sm text-gray-200">
              {report.deadline_containment ? new Date(report.deadline_containment).toLocaleString() : '-'}
            </p>
          </div>
        </div>
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 flex items-center gap-3">
          <AlertTriangle size={18} className="text-red-400" />
          <div>
            <p className="text-xs text-gray-400">{t('eightDReport.deadline8d')}</p>
            <p className="text-sm text-gray-200">
              {report.deadline_8d ? new Date(report.deadline_8d).toLocaleString() : '-'}
            </p>
          </div>
        </div>
      </div>

      {/* NC Link */}
      {report.nc && (
        <div
          className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 cursor-pointer hover:bg-gray-700/30 transition-colors"
          onClick={() => navigate(`/quality/reactive/nc/${report.nc.id}`)}
        >
          <p className="text-xs text-gray-400 mb-1">{t('eightDReport.linkedNonConformity')}</p>
          <p className="text-sm text-gray-200 font-semibold">{report.nc.nc_code} - {report.nc.title}</p>
        </div>
      )}

      {/* Disciplines */}
      <div className="space-y-3">
        {DISCIPLINES.map(d => {
          const isOpen = openSection === d.num
          const content = report[d.key]
          const hasContent = content && content.length > 0

          return (
            <div key={d.num} className="bg-gray-800/50 rounded-xl border border-gray-700/50 overflow-hidden">
              <button
                onClick={() => setOpenSection(isOpen ? null : d.num)}
                className="w-full flex items-center gap-3 p-4 hover:bg-gray-700/30 transition-colors text-left"
              >
                <div className={`w-8 h-8 rounded-full flex items-center justify-center text-xs font-bold ${
                  hasContent ? 'bg-green-500/20 text-green-300' : 'bg-gray-700/50 text-gray-400'
                }`}>
                  D{d.num}
                </div>
                <div className="flex-1">
                  <p className="text-sm font-semibold text-gray-200">{t(d.labelKey)}</p>
                  <p className="text-xs text-gray-500">{t(d.descKey)}</p>
                </div>
                {isOpen ? <ChevronDown size={16} className="text-gray-400" /> : <ChevronRight size={16} className="text-gray-400" />}
              </button>

              {isOpen && (
                <div className="px-4 pb-4 border-t border-gray-700/50">
                  {hasContent && (
                    <div className="mt-3 p-3 bg-gray-900/50 rounded-lg">
                      <p className="text-sm text-gray-200 whitespace-pre-wrap">{content}</p>
                    </div>
                  )}

                  {!isClosed && (
                    <div className="mt-3 space-y-2">
                      <textarea
                        value={openSection === d.num ? editText : ''}
                        onChange={e => setEditText(e.target.value)}
                        placeholder={t('eightDReport.writePlaceholder', { label: t(d.labelKey) })}
                        className="w-full bg-gray-900/50 border border-gray-700 rounded-lg p-3 text-sm text-gray-200 placeholder-gray-500 focus:border-[#c8a96e] focus:outline-none"
                        rows={4}
                      />
                      <button
                        onClick={() => handleSaveDiscipline(d.num)}
                        disabled={saving || !editText.trim()}
                        className="flex items-center gap-2 px-4 py-2 bg-[#c8a96e] hover:bg-[#b89a5e] disabled:bg-gray-700 text-gray-900 rounded-lg text-sm font-medium transition-colors"
                      >
                        <Save size={14} />
                        {saving ? t('common.saving') : t('common.save')}
                      </button>
                    </div>
                  )}
                </div>
              )}
            </div>
          )
        })}
      </div>

      {/* Approve */}
      {!isClosed && currentD >= 8 && (
        <div className="flex justify-end">
          <button
            onClick={handleApprove}
            disabled={saving}
            className="flex items-center gap-2 px-6 py-3 bg-green-600 hover:bg-green-500 disabled:bg-gray-700 text-white rounded-lg font-medium transition-colors"
          >
            <CheckCircle size={18} />
            {t('eightDReport.approveAndClose')}
          </button>
        </div>
      )}
    </div>
  )
}
