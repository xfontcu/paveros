import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { Upload, Trash2, Download, File, FileText, Image as ImageIcon } from 'lucide-react'
import { Card } from './ui'
import ConfirmModal from './ConfirmModal'
import api from '../services/api'

interface Attachment {
  id: string
  die_id: string
  file_path: string
  file_type: string
  original_filename: string
  uploaded_by: string
  uploaded_at: string
  is_active: boolean
}

interface DieAttachmentsPanelProps {
  dieId: string
}

const ALLOWED_TYPES = ['pdf', 'dwg', 'dxf', 'jpg', 'jpeg', 'png', 'step', 'stp']
const MAX_FILE_SIZE_MB = 5

function getFileIcon(fileType: string) {
  if (['jpg', 'jpeg', 'png'].includes(fileType.toLowerCase())) {
    return <ImageIcon size={20} className="text-blue-500" />
  }
  if (fileType.toLowerCase() === 'pdf') {
    return <FileText size={20} className="text-red-500" />
  }
  return <File size={20} className="text-gray-500" />
}

export default function DieAttachmentsPanel({ dieId }: DieAttachmentsPanelProps) {
  const { t } = useTranslation()
  const [attachments, setAttachments] = useState<Attachment[]>([])
  const [loading, setLoading] = useState(false)
  const [uploading, setUploading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [success, setSuccess] = useState<string | null>(null)
  const [deleteConfirmOpen, setDeleteConfirmOpen] = useState(false)
  const [deleteTargetId, setDeleteTargetId] = useState<string | null>(null)
  const [deleting, setDeleting] = useState(false)

  // Load attachments on mount
  useEffect(() => {
    loadAttachments()
  }, [dieId])

  async function loadAttachments() {
    try {
      setLoading(true)
      setError(null)
      const response = await api.get(`/dies/${dieId}/attachments`)
      setAttachments(response.data || [])
    } catch (err: any) {
      setError(err.response?.data?.detail || t('dieDetail.errorLoadingAttachments'))
    } finally {
      setLoading(false)
    }
  }

  async function handleFileSelect(event: React.ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0]
    if (!file) return

    setError(null)
    setSuccess(null)

    // Validar tamaño
    const fileSizeMB = file.size / (1024 * 1024)
    if (fileSizeMB > MAX_FILE_SIZE_MB) {
      setError(t('dieDetail.fileTooLarge', { max: MAX_FILE_SIZE_MB }))
      return
    }

    // Validar extensión
    const fileExt = file.name.split('.').pop()?.toLowerCase()
    if (!fileExt || !ALLOWED_TYPES.includes(fileExt)) {
      setError(t('dieDetail.invalidFileType', { allowed: ALLOWED_TYPES.join(', ') }))
      return
    }

    try {
      setUploading(true)
      const formData = new FormData()
      formData.append('file', file)

      await api.post(
        `/dies/${dieId}/attachments`,
        formData,
        {
          headers: { 'Content-Type': 'multipart/form-data' },
        }
      )

      setSuccess(t('dieDetail.fileUploadedSuccessfully'))
      await loadAttachments()
      // Reset input
      event.target.value = ''
    } catch (err: any) {
      setError(err.response?.data?.detail || t('dieDetail.errorUploadingFile'))
    } finally {
      setUploading(false)
    }
  }

  function openDeleteConfirm(attachmentId: string) {
    setDeleteTargetId(attachmentId)
    setDeleteConfirmOpen(true)
  }

  async function confirmDelete() {
    if (!deleteTargetId) return

    try {
      setDeleting(true)
      setError(null)
      await api.delete(`/dies/${dieId}/attachments/${deleteTargetId}`)
      setSuccess(t('dieDetail.fileDeletedSuccessfully'))
      setDeleteConfirmOpen(false)
      setDeleteTargetId(null)
      await loadAttachments()
    } catch (err: any) {
      setError(err.response?.data?.detail || t('dieDetail.errorDeletingFile'))
    } finally {
      setDeleting(false)
    }
  }

  return (
    <>
      <ConfirmModal
        isOpen={deleteConfirmOpen}
        isDangerous={true}
        title={t('dieDetail.deleteFileTitle')}
        message={t('dieDetail.deleteFileMessage')}
        confirmText={t('common.delete')}
        cancelText={t('common.cancel')}
        onConfirm={confirmDelete}
        onCancel={() => {
          setDeleteConfirmOpen(false)
          setDeleteTargetId(null)
        }}
        isLoading={deleting}
      />
      <Card title={t('dieDetail.tabAttachments')}>
        <div className="space-y-4">
        {/* Upload Section */}
        <div className="border-2 border-dashed border-gray-300 rounded-lg p-6 text-center hover:border-blue-400 transition-colors">
          <input
            type="file"
            id="file-input"
            className="hidden"
            accept={ALLOWED_TYPES.map((t) => `.${t}`).join(',')}
            onChange={handleFileSelect}
            disabled={uploading}
          />
          <label htmlFor="file-input" className="cursor-pointer flex flex-col items-center">
            <Upload size={32} className="text-gray-400 mb-2" />
            <span className="font-medium text-gray-700">
              {uploading
                ? t('dieDetail.uploading')
                : t('dieDetail.dragOrClickToUpload')}
            </span>
            <span className="text-xs text-gray-500 mt-1">
              {t('dieDetail.maxFileSize')}: {MAX_FILE_SIZE_MB}MB
            </span>
            <span className="text-xs text-gray-500">
              {t('dieDetail.allowedFormats')}: {ALLOWED_TYPES.join(', ')}
            </span>
          </label>
        </div>

        {/* Messages */}
        {error && (
          <div className="p-3 bg-red-50 border border-red-200 rounded-lg text-sm text-red-700">
            {error}
          </div>
        )}
        {success && (
          <div className="p-3 bg-green-50 border border-green-200 rounded-lg text-sm text-green-700">
            {success}
          </div>
        )}

        {/* Attachments List */}
        <div>
          {loading ? (
            <div className="text-center py-6 text-gray-500">
              {t('common.loading')}...
            </div>
          ) : attachments.length === 0 ? (
            <div className="text-center py-6 text-gray-500">
              {t('dieDetail.noAttachments')}
            </div>
          ) : (
            <div className="space-y-2 max-h-96 overflow-y-auto">
              {attachments.map((att) => (
                <div
                  key={att.id}
                  className="flex items-center gap-3 p-3 bg-gray-50 rounded-lg hover:bg-gray-100 transition-colors border border-gray-100"
                >
                  {getFileIcon(att.file_type)}
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-medium text-gray-800 truncate">
                      {att.original_filename}
                    </p>
                    <p className="text-xs text-gray-500">
                      {new Date(att.uploaded_at).toLocaleDateString('es-ES', {
                        year: 'numeric',
                        month: 'short',
                        day: 'numeric',
                        hour: '2-digit',
                        minute: '2-digit',
                      })}
                    </p>
                  </div>
                  <div className="flex items-center gap-1">
                    <button
                      onClick={() => {
                        const link = document.createElement('a')
                        link.href = `/api/v1/dies/${dieId}/attachments/${att.id}/download`
                        link.click()
                      }}
                      className="p-1.5 text-gray-500 hover:text-blue-600 hover:bg-blue-50 rounded transition-colors"
                      title={t('common.download')}
                    >
                      <Download size={16} />
                    </button>
                    <button
                      onClick={() => openDeleteConfirm(att.id)}
                      className="p-1.5 text-gray-500 hover:text-red-600 hover:bg-red-50 rounded transition-colors"
                      title={t('common.delete')}
                    >
                      <Trash2 size={16} />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
      </Card>
    </>
  )
}
