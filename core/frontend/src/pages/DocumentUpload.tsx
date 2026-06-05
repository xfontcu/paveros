/**
 * DocumentUpload - PaverBD
 * Formulario para subir documento al DocVault.
 * Drag & drop, selección de repositorio, tipo, tags.
 */
import { useState, useRef, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { useNavigate } from 'react-router-dom'
import { ArrowLeft, Upload, FileText, X, Tag, FolderOpen } from 'lucide-react'
import { useDocVaultRepositories, useDocVaultUpload } from '../hooks/useApi'
import clsx from 'clsx'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'

// ---- Config ----
const docTypeOptions = [
  { value: 'plano', label: 'Plano' },
  { value: 'informe', label: 'Informe' },
  { value: 'certificado', label: 'Certificado' },
  { value: 'contrato', label: 'Contrato' },
  { value: 'manual', label: 'Manual' },
  { value: 'procedimiento', label: 'Procedimiento' },
  { value: 'instruccion', label: 'Instruccion' },
  { value: 'ficha_tecnica', label: 'Ficha Tecnica' },
  { value: 'foto', label: 'Foto' },
  { value: 'video', label: 'Video' },
  { value: 'programa_cnc', label: 'Programa CNC' },
  { value: 'archivo_cad', label: 'Archivo CAD' },
  { value: 'hoja_Cálculo', label: 'Hoja de Cálculo' },
  { value: 'presentacion', label: 'Presentacion' },
  { value: 'acta', label: 'Acta' },
  { value: 'oferta', label: 'Oferta' },
  { value: 'albaran', label: 'Albaran' },
  { value: 'factura', label: 'Factura' },
  { value: 'pedido', label: 'Pedido' },
  { value: 'reclamacion', label: 'Reclamacion' },
  { value: 'otro', label: 'Otro' },
]

const confidentialityOptions = [
  { value: 'publico', label: 'Publico' },
  { value: 'interno', label: 'Interno' },
  { value: 'confidencial', label: 'Confidencial' },
  { value: 'restringido', label: 'Restringido' },
]

interface Repository {
  id: string
  repo_code: string
  repo_name: string
  [key: string]: unknown
}

function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

export default function DocumentUpload() {
  const { t } = useTranslation()
  const { t: _t } = useTranslation()
  const navigate = useNavigate()
  const uploadMut = useDocVaultUpload()
  const { data: reposRaw } = useDocVaultRepositories()
  const repos = normalizeApiList<Repository>(reposRaw)

  // ---- State ----
  const [file, setFile] = useState<File | null>(null)
  const [repositoryId, setRepositoryId] = useState('')
  const [documentType, setDocumentType] = useState('otro')
  const [title, setTitle] = useState('')
  const [description, setDescription] = useState('')
  const [confidentiality, setConfidentiality] = useState('interno')
  const [tags, setTags] = useState<string[]>([])
  const [tagInput, setTagInput] = useState('')
  const [dragOver, setDragOver] = useState(false)
  const [error, setError] = useState('')

  const fileInputRef = useRef<HTMLInputElement>(null)

  // ---- Drag & Drop ----
  const handleDragOver = useCallback((e: React.DragEvent) => {
    e.preventDefault()
    setDragOver(true)
  }, [])

  const handleDragLeave = useCallback(() => {
    setDragOver(false)
  }, [])

  const handleDrop = useCallback((e: React.DragEvent) => {
    e.preventDefault()
    setDragOver(false)
    const droppedFile = e.dataTransfer.files[0]
    if (droppedFile) {
      setFile(droppedFile)
      if (!title) setTitle(droppedFile.name.replace(/\.[^/.]+$/, ''))
    }
  }, [title])

  const handleFileSelect = (e: React.ChangeEvent<HTMLInputElement>) => {
    const selectedFile = e.target.files?.[0]
    if (selectedFile) {
      setFile(selectedFile)
      if (!title) setTitle(selectedFile.name.replace(/\.[^/.]+$/, ''))
    }
  }

  const handleAddTag = () => {
    const t = tagInput.trim()
    if (t && !tags.includes(t)) {
      setTags([...tags, t])
      setTagInput('')
    }
  }

  const handleRemoveTag = (tag: string) => {
    setTags(tags.filter(t => t !== tag))
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError('')

    if (!file) { setError(t('documentUpload.seleccionaUnArchivo')); return }
    if (!repositoryId) { setError(t('documentUpload.seleccionaUnRepositorio')); return }
    if (!title.trim()) { setError(t('documentUpload.elTituloEsObligatorio')); return }

    const formData = new FormData()
    formData.append('file', file)
    formData.append('repository_id', repositoryId)
    formData.append('title', title.trim())
    formData.append('document_type', documentType)
    formData.append('confidentiality', confidentiality)
    if (description.trim()) formData.append('description', description.trim())
    if (tags.length > 0) formData.append('tags', tags.join(','))

    try {
      const result = await uploadMut.mutateAsync(formData)
      navigate(`/documents/${result.id}`)
    } catch (err: unknown) {
      const axErr = err as { response?: { data?: { detail?: string } } }
      setError(axErr?.response?.data?.detail || 'Error al subir documento')
    }
  }

  return (
    <div className="max-w-3xl mx-auto space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate('/documents')} className="p-2 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg">
          <ArrowLeft size={20} className="text-gray-600 dark:text-gray-300" />
        </button>
        <Upload className="text-paver-blue" size={28} />
        <h1 className="text-2xl font-bold text-gray-800 dark:text-gray-100">{t('documentUpload.subirDocumento')}</h1>
      </div>

      <form onSubmit={handleSubmit} className="space-y-6">
        {/* Drop zone */}
        <div
          onDragOver={handleDragOver}
          onDragLeave={handleDragLeave}
          onDrop={handleDrop}
          onClick={() => fileInputRef.current?.click()}
          className={clsx(
            'border-2 border-dashed rounded-xl p-8 text-center cursor-pointer transition-colors',
            dragOver
              ? 'border-paver-blue bg-paver-blue/5'
              : file
                ? 'border-green-300 bg-green-50 dark:bg-green-900/10 dark:border-green-800'
                : 'border-gray-200 dark:border-gray-600 hover:border-paver-blue/50 bg-white dark:bg-gray-800'
          )}
        >
          <input
            ref={fileInputRef}
            type="file"
            className="hidden"
            onChange={handleFileSelect}
          />
          {file ? (
            <div className="flex items-center justify-center gap-3">
              <FileText size={24} className="text-green-600" />
              <div className="text-left">
                <p className="font-medium text-gray-800 dark:text-gray-100">{file.name}</p>
                <p className="text-sm text-gray-600 dark:text-gray-300">{formatBytes(file.size)}</p>
              </div>
              <button
                type="button"
                onClick={(e) => { e.stopPropagation(); setFile(null) }}
                className="p-1 hover:bg-gray-100 dark:hover:bg-gray-700 rounded"
              >
                <X size={16} className="text-gray-500 dark:text-gray-400" />
              </button>
            </div>
          ) : (
            <div>
              <Upload size={32} className="mx-auto text-gray-500 dark:text-gray-400 mb-2" />
              <p className="text-sm text-gray-600 dark:text-gray-300">
                {t('documentUpload.arrayaUnArchivoAquiOHazClicParaSelecciónar')}
              </p>
              <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{t('documentUpload.maximo100MB')}</p>
            </div>
          )}
        </div>

        {/* Form fields */}
        <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-100 dark:border-gray-700 p-6 space-y-4">
          {/* Repositorio */}
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              <FolderOpen size={14} className="inline mr-1" />
              {t('documentUpload.repositorio')} *
            </label>
            {repos.length === 0 ? (
              <EmptyDropdownNotice entity="repositorios" masterPath="/master-data" hint="Crea al menos un repositorio DocVault antes de subir documentos" />
            ) : (
              <select
                value={repositoryId}
                onChange={e => setRepositoryId(e.target.value)}
                required
                className="w-full px-3 py-2.5 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                <option value="">{t('documentUpload.seleccionarRepositorio')}</option>
                {repos.map(r => (
                  <option key={r.id} value={r.id}>{r.repo_name}</option>
                ))}
              </select>
            )}
          </div>

          {/* Tipo */}
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">{t('documentUpload.tipoDeDocumento')} *</label>
            <select
              value={documentType}
              onChange={e => setDocumentType(e.target.value)}
              className="w-full px-3 py-2.5 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              {docTypeOptions.map(o => (
                <option key={o.value} value={o.value}>{o.label}</option>
              ))}
            </select>
          </div>

          {/* Titulo */}
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">{t('documentUpload.titulo')} *</label>
            <input
              type="text"
              value={title}
              onChange={e => setTitle(e.target.value)}
              required
              minLength={3}
              maxLength={300}
              placeholder={t('documentUpload.tituloDeLaPlantilla')}
              className="w-full px-3 py-2.5 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>

          {/* Descripción */}
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">{t('documentUpload.descripcion')}</label>
            <textarea
              value={description}
              onChange={e => setDescription(e.target.value)}
              maxLength={500}
              rows={3}
              placeholder={t('documentUpload.descripcionOpcionalDelDocumento')}
              className="w-full px-3 py-2.5 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
            />
          </div>

          {/* Confidencialidad */}
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">{t('documentUpload.confidencialidad')}</label>
            <select
              value={confidentiality}
              onChange={e => setConfidentiality(e.target.value)}
              className="w-full px-3 py-2.5 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              {confidentialityOptions.map(o => (
                <option key={o.value} value={o.value}>{o.label}</option>
              ))}
            </select>
          </div>

          {/* Tags */}
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              <Tag size={14} className="inline mr-1" />
              {t('documentUpload.tags')}
            </label>
            <div className="flex flex-wrap gap-2 mb-2">
              {tags.map(t => (
                <span key={t} className="inline-flex items-center gap-1 px-2.5 py-1 bg-blue-50 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300 rounded-full text-xs">
                  {t}
                  <button type="button" onClick={() => handleRemoveTag(t)} className="hover:text-red-500">
                    <X size={12} />
                  </button>
                </span>
              ))}
            </div>
            <div className="flex gap-2">
              <input
                type="text"
                value={tagInput}
                onChange={e => setTagInput(e.target.value)}
                onKeyDown={e => { if (e.key === 'Enter') { e.preventDefault(); handleAddTag() } }}
                placeholder={t('documentUpload.anadirTag')}
                className="flex-1 px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              />
              <button
                type="button"
                onClick={handleAddTag}
                className="px-3 py-2 bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300 rounded-lg hover:bg-gray-200 dark:hover:bg-gray-600 text-sm"
              >
                {t('documentUpload.anadir')}
              </button>
            </div>
          </div>
        </div>

        {/* Error */}
        {error && (
          <div className="p-3 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg text-sm text-red-700 dark:text-red-400">
            {error}
          </div>
        )}

        {/* Submit */}
        <div className="flex justify-end gap-3">
          <button
            type="button"
            onClick={() => navigate('/documents')}
            className="px-4 py-2.5 border border-gray-200 dark:border-gray-600 rounded-lg text-sm text-gray-600 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-700"
          >
            {t('documentUpload.cancelar')}
          </button>
          <button
            type="submit"
            disabled={uploadMut.isPending || !file}
            className="flex items-center gap-2 px-6 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium disabled:opacity-50 disabled:cursor-not-allowed"
          >
            {uploadMut.isPending ? (
              <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
              </svg>
            ) : (
              <Upload size={16} />
            )}
            {uploadMut.isPending ? t('documentUpload.subiendo') : t('documentUpload.subirDocumento')}
          </button>
        </div>
      </form>
    </div>
  )
}
