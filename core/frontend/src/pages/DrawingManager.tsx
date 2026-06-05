/**
 * DrawingManager - PaverBD Migration 106
 * Grid of 2D drawings per die. Upload, create revisión, approve.
 * Status badges (borrador/revisión/aprobado/obsoleto).
 */
import { useState, useEffect, useCallback, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Image, Upload, Plus, CheckCircle, RefreshCw,
  AlertTriangle, FileText, Copy,
  Filter, X,
} from 'lucide-react'
import { engineeringWorkflowApi } from '../services/api'
import EntityLink from '../components/ui/EntityLink'

interface Drawing {
  id: string
  drawing_code: string
  die_id: string
  die_number: string
  component_def_id: string | null
  component_position: string | null
  component_category: string | null
  title: string
  revisión: number
  file_path: string | null
  file_type: string
  status: string
  has_gdt: boolean
  approved_by_name: string | null
  approved_at: string | null
  created_at: string
  modified_at: string
}

export default function DrawingManager() {
  const { t } = useTranslation()
  const [drawings, setDrawings] = useState<Drawing[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')
  const [statusFilter, setStatusFilter] = useState('')
  const [dieFilter] = useState('')
  const [showCreate, setShowCreate] = useState(false)
  const [uploadingId, setUploadingId] = useState<string | null>(null)
  const fileInputRef = useRef<HTMLInputElement>(null)

  // Create form
  const [newDrawing, setNewDrawing] = useState({
    die_id: '',
    title: '',
    file_type: 'pdf',
    has_gdt: false,
  })

  const load = useCallback(async () => {
    setLoading(true)
    try {
      const params: Record<string, unknown> = {}
      if (statusFilter) params.status = statusFilter
      if (dieFilter) params.die_id = dieFilter
      const res = await engineeringWorkflowApi.drawingsList(params)
      setDrawings(res.items || [])
      setError('')
    } catch { setError(t('drawingManager.failedLoadDrawings')) } finally { setLoading(false) }
  }, [statusFilter, dieFilter, t])

  useEffect(() => { load() }, [load])

  const handleCreate = async () => {
    if (!newDrawing.die_id || !newDrawing.title) {
      setError(t('drawingManager.dieIdTitleRequired'))
      return
    }
    try {
      const res = await engineeringWorkflowApi.drawingCreate(newDrawing)
      setSuccess(`${t('drawingManager.drawing')} ${res.drawing_code} ${t('drawingManager.created')}`)
      setShowCreate(false)
      setNewDrawing({ die_id: '', title: '', file_type: 'pdf', has_gdt: false })
      load()
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : t('drawingManager.createFailed'))
    }
  }

  const handleUpload = async (drawingId: string, file: File) => {
    setUploadingId(drawingId)
    try {
      await engineeringWorkflowApi.drawingUpload(drawingId, file)
      setSuccess(t('drawingManager.fileUploaded'))
      load()
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : t('drawingManager.uploadFailed'))
    } finally { setUploadingId(null) }
  }

  const handleNewRevision = async (drawingId: string) => {
    try {
      const res = await engineeringWorkflowApi.drawingNewRevision(drawingId)
      setSuccess(`${t('drawingManager.newRevision')} ${res.revisión} ${t('drawingManager.created')}: ${res.drawing_code}`)
      load()
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : t('drawingManager.revisionFailed'))
    }
  }

  const handleApprove = async (drawingId: string) => {
    try {
      await engineeringWorkflowApi.drawingApprove(drawingId)
      setSuccess(t('drawingManager.drawingApproved'))
      load()
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : t('drawingManager.approveFailed'))
    }
  }

  const statusBadge = (status: string) => {
    const colors: Record<string, string> = {
      borrador: 'bg-gray-100 text-gray-700',
      revisión: 'bg-blue-100 text-blue-700',
      aprobado: 'bg-green-100 text-green-700',
      obsoleto: 'bg-red-100 text-red-500 line-through',
    }
    const statusLabel = t(`drawingManager.status${status.charAt(0).toUpperCase() + status.slice(1)}`, status)
    return (
      <span className={`px-2 py-0.5 rounded text-xs font-medium ${colors[status] || 'bg-gray-100 text-gray-600'}`}>
        {statusLabel}
      </span>
    )
  }

  const fileTypeBadge = (ft: string) => {
    const colors: Record<string, string> = {
      pdf: 'bg-red-50 text-red-600',
      dxf: 'bg-blue-50 text-blue-600',
      step: 'bg-green-50 text-green-600',
      iges: 'bg-yellow-50 text-yellow-600',
      visi: 'bg-purple-50 text-purple-600',
    }
    return (
      <span className={`px-1.5 py-0.5 rounded text-[10px] font-mono font-bold uppercase ${colors[ft] || 'bg-gray-50 text-gray-600 dark:text-gray-300'}`}>
        {ft}
      </span>
    )
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <h1 className="text-2xl font-bold text-gray-900">
          {t('engWorkflow.drawingManager', 'Drawing Manager')}
        </h1>
        <button
          onClick={() => setShowCreate(!showCreate)}
          className="px-4 py-2 bg-paver-blue text-white rounded-lg text-sm font-medium hover:bg-paver-blue/90 flex items-center gap-2"
        >
          <Plus className="w-4 h-4" /> {t('common.new', 'New Drawing')}
        </button>
      </div>

      {error && (
        <div className="bg-red-50 border border-red-200 rounded-lg p-3 text-sm text-red-700 flex items-center justify-between">
          <span className="flex items-center gap-2"><AlertTriangle className="w-4 h-4" />{error}</span>
          <button onClick={() => setError('')}><X className="w-4 h-4" /></button>
        </div>
      )}
      {success && (
        <div className="bg-green-50 border border-green-200 rounded-lg p-3 text-sm text-green-700 flex items-center justify-between">
          <span className="flex items-center gap-2"><CheckCircle className="w-4 h-4" />{success}</span>
          <button onClick={() => setSuccess('')}><X className="w-4 h-4" /></button>
        </div>
      )}

      {/* Create Form (collapsible) */}
      {showCreate && (
        <div className="bg-white rounded-xl shadow-sm border p-5 space-y-4">
          <h3 className="text-sm font-semibold text-gray-800">{t('drawingManager.newDrawing')}</h3>
          <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('drawingManager.dieId')}</label>
              <input
                value={newDrawing.die_id}
                onChange={e => setNewDrawing(p => ({ ...p, die_id: e.target.value }))}
                className="w-full px-3 py-2 border rounded-lg text-sm"
                placeholder={t('drawingManager.pasteDieUuid')}
              />
            </div>
            <div className="sm:col-span-2">
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('common.title')}</label>
              <input
                value={newDrawing.title}
                onChange={e => setNewDrawing(p => ({ ...p, title: e.target.value }))}
                className="w-full px-3 py-2 border rounded-lg text-sm"
                placeholder={t('drawingManager.drawingTitle')}
              />
            </div>
            <div className="flex items-end gap-2">
              <select
                value={newDrawing.file_type}
                onChange={e => setNewDrawing(p => ({ ...p, file_type: e.target.value }))}
                className="px-3 py-2 border rounded-lg text-sm bg-white"
              >
                {['pdf', 'dxf', 'step', 'iges', 'visi'].map(ft => <option key={ft}>{ft}</option>)}
              </select>
              <button onClick={handleCreate} className="px-4 py-2 bg-paver-blue text-white rounded-lg text-sm whitespace-nowrap">
                {t('common.create')}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Filters */}
      <div className="flex items-center gap-3">
        <div className="flex items-center gap-2">
          <Filter className="w-4 h-4 text-gray-500 dark:text-gray-400" />
          <select
            value={statusFilter}
            onChange={e => setStatusFilter(e.target.value)}
            className="px-3 py-1.5 border rounded-lg text-sm bg-white"
          >
            <option value="">{t('drawingManager.allStatuses')}</option>
            <option value="borrador">{t('drawingManager.borrador')}</option>
            <option value="revisión">{t('drawingManager.revision')}</option>
            <option value="aprobado">{t('drawingManager.approved')}</option>
            <option value="obsoleto">{t('drawingManager.obsolete')}</option>
          </select>
        </div>
        <button onClick={load} className="p-1.5 hover:bg-gray-100 rounded-lg" aria-label={t('common.refresh')}>
          <RefreshCw className="w-4 h-4 text-gray-600 dark:text-gray-300" />
        </button>
      </div>

      {/* Hidden file input for uploads */}
      <input
        ref={fileInputRef}
        type="file"
        className="hidden"
        accept=".pdf,.dxf,.step,.stp,.iges,.igs"
        onChange={e => {
          const file = e.target.files?.[0]
          if (file && uploadingId) handleUpload(uploadingId, file)
          e.target.value = ''
        }}
      />

      {/* Grid */}
      {loading ? (
        <div className="flex justify-center py-12"><RefreshCw className="w-6 h-6 animate-spin text-paver-blue" /></div>
      ) : drawings.length === 0 ? (
        <div className="bg-white rounded-xl border p-8 text-center text-gray-500 dark:text-gray-400">
          <Image className="w-10 h-10 mx-auto mb-2 opacity-40" />
          <p>{t('drawingManager.noDrawingsFound')}</p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {drawings.map(d => (
            <div key={d.id} className="bg-white rounded-xl shadow-sm border p-4 hover:shadow-md transition-shadow">
              {/* Header */}
              <div className="flex items-start justify-between mb-3">
                <div>
                  <p className="text-sm font-mono font-bold text-gray-900">{d.drawing_code}</p>
                  <p className="text-xs text-gray-500 dark:text-gray-400"><EntityLink type="die" id={d.die_id} label={d.die_number} /> | Rev {d.revisión}</p>
                </div>
                <div className="flex items-center gap-1">
                  {fileTypeBadge(d.file_type)}
                  {statusBadge(d.status)}
                </div>
              </div>

              {/* Title */}
              <p className="text-sm text-gray-700 mb-2 line-clamp-2">{d.title}</p>

              {/* Component info */}
              {d.component_position && (
                <p className="text-xs text-gray-500 dark:text-gray-400 mb-2">
                  {t('drawingManager.component')}: {d.component_position} ({d.component_category})
                </p>
              )}
              {!d.component_def_id && (
                <p className="text-xs text-purple-500 mb-2 font-medium">{t('drawingManager.assemblyDrawing')}</p>
              )}

              {/* GDT badge */}
              {d.has_gdt && (
                <span className="inline-block px-1.5 py-0.5 bg-indigo-50 text-indigo-600 rounded text-[10px] font-medium mb-2">
                  GD&T
                </span>
              )}

              {/* Approval */}
              {d.approved_by_name && (
                <p className="text-xs text-green-600 mb-2">
                  {t('drawingManager.approvedBy')} {d.approved_by_name} ({d.approved_at ? new Date(d.approved_at).toLocaleDateString('es-ES') : ''})
                </p>
              )}

              {/* File status */}
              <div className="mb-3">
                {d.file_path ? (
                  <span className="text-xs text-green-600 flex items-center gap-1">
                    <FileText className="w-3 h-3" /> {t('drawingManager.fileAttached')}
                  </span>
                ) : (
                  <span className="text-xs text-orange-500 flex items-center gap-1">
                    <AlertTriangle className="w-3 h-3" /> {t('drawingManager.noFile')}
                  </span>
                )}
              </div>

              {/* Actions */}
              <div className="flex items-center gap-2 border-t pt-3">
                <button
                  onClick={() => {
                    setUploadingId(d.id)
                    fileInputRef.current?.click()
                  }}
                  className="flex-1 px-2 py-1.5 text-xs border rounded-lg hover:bg-gray-50 flex items-center justify-center gap-1"
                  title={t('drawingManager.uploadFile')}
                >
                  <Upload className="w-3 h-3" /> {t('drawingManager.upload')}
                </button>
                {d.status !== 'obsoleto' && (
                  <button
                    onClick={() => handleNewRevision(d.id)}
                    className="flex-1 px-2 py-1.5 text-xs border rounded-lg hover:bg-blue-50 flex items-center justify-center gap-1"
                    title={t('drawingManager.newRevision')}
                  >
                    <Copy className="w-3 h-3" /> {t('drawingManager.newRev')}
                  </button>
                )}
                {(d.status === 'borrador' || d.status === 'revisión') && (
                  <button
                    onClick={() => handleApprove(d.id)}
                    className="flex-1 px-2 py-1.5 text-xs bg-green-50 border border-green-200 rounded-lg hover:bg-green-100 flex items-center justify-center gap-1 text-green-700"
                    title={t('drawingManager.approve')}
                  >
                    <CheckCircle className="w-3 h-3" /> {t('drawingManager.approve')}
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  )
}
