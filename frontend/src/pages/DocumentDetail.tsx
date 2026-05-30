/**
 * DocumentDetail - PaverBD
 * Detalle de documento con 4 tabs: General, Versiones, Vinculos, Workflow.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ArrowLeft, FileText, Download, Clock, Link2, Shield, Tag, CheckCircle,
  Archive, Upload, Plus, X, User, ChevronRight,
} from 'lucide-react'
import {
  useDocVaultDocument, useDocVaultApprove, useDocVaultArchive,
  useDocVaultNewVersion, useDocVaultAddTag, useDocVaultRemoveTag,
} from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import clsx from 'clsx'

// ---- Config ----
const statusColors: Record<string, string> = {
  borrador:     'bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300',
  en_revisión:  'bg-yellow-100 text-yellow-700 dark:bg-yellow-900/30 dark:text-yellow-400',
  aprobado:     'bg-green-100 text-green-700 dark:bg-green-900/30 dark:text-green-400',
  publicado:    'bg-blue-100 text-blue-700 dark:bg-blue-900/30 dark:text-blue-400',
  obsoleto:     'bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-400',
  archivado:    'bg-purple-100 text-purple-700 dark:bg-purple-900/30 dark:text-purple-400',
}
const statusKeys: Record<string, string> = {
  borrador: 'documentDetail.statusDraft', en_revisión: 'documentDetail.statusInReview',
  aprobado: 'documentDetail.statusApproved', publicado: 'documentDetail.statusPublished',
  obsoleto: 'documentDetail.statusObsolete', archivado: 'documentDetail.statusArchived',
}

const workflowStatusColors: Record<string, string> = {
  pendiente: 'text-yellow-600 dark:text-yellow-400',
  aprobado:  'text-green-600 dark:text-green-400',
  rechazado: 'text-red-600 dark:text-red-400',
  omitido:   'text-gray-400',
}
const workflowStatusKeys: Record<string, string> = {
  pendiente: 'common.pending', aprobado: 'documentDetail.statusApproved',
  rechazado: 'documentDetail.statusRejected', omitido: 'documentDetail.statusSkipped',
}

const confidentialityKeys: Record<string, string> = {
  publico: 'documentDetail.confPublic', interno: 'documentDetail.confInternal',
  confidencial: 'documentDetail.confConfidential', restringido: 'documentDetail.confRestricted',
}

function formatBytes(bytes?: number): string {
  if (!bytes) return '-'
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

type TabId = 'general' | 'versiones' | 'vinculos' | 'workflow'
const tabDefs: { id: TabId; labelKey: string; icon: typeof FileText }[] = [
  { id: 'general',   labelKey: 'documentDetail.tabGeneral',   icon: FileText },
  { id: 'versiones', labelKey: 'documentDetail.tabVersions', icon: Clock },
  { id: 'vinculos',  labelKey: 'documentDetail.tabLinks',  icon: Link2 },
  { id: 'workflow',  labelKey: 'documentDetail.tabWorkflow',   icon: Shield },
]

export default function DocumentDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { canWrite, canApprove } = usePermissions()

  const { data: doc, isLoading } = useDocVaultDocument(id || '')
  const approveMut = useDocVaultApprove()
  const archiveMut = useDocVaultArchive()
  const newVersionMut = useDocVaultNewVersion()
  const addTagMut = useDocVaultAddTag()
  const removeTagMut = useDocVaultRemoveTag()

  const [activeTab, setActiveTab] = useState<TabId>('general')
  const [newTag, setNewTag] = useState('')
  const [showVersionUpload, setShowVersionUpload] = useState(false)

  if (isLoading) {
    return (
      <div className="flex items-center justify-center py-16">
        <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
          <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
          <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
        </svg>
      </div>
    )
  }

  if (!doc) {
    return (
      <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
        <FileText size={40} className="mb-3 opacity-50" />
        <p className="text-sm">{t('documentDetail.notFound')}</p>
      </div>
    )
  }

  const sCfgColor = statusColors[doc.status] || statusColors.borrador
  const sCfgLabel = t(statusKeys[doc.status] || statusKeys.borrador)

  const handleApprove = () => { if (id) approveMut.mutate(id) }
  const handleArchive = () => { if (id) archiveMut.mutate(id) }

  const handleAddTag = () => {
    if (newTag.trim() && id) {
      addTagMut.mutate({ id, tag: newTag.trim() })
      setNewTag('')
    }
  }

  const handleVersionUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file || !id) return
    const formData = new FormData()
    formData.append('file', file)
    formData.append('change_description', `${t('documentDetail.versionUpdated')}: ${file.name}`)
    newVersionMut.mutate({ id, formData })
    setShowVersionUpload(false)
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <button onClick={() => navigate('/documents')} className="p-2 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg">
            <ArrowLeft size={20} className="text-gray-600 dark:text-gray-300" />
          </button>
          <div>
            <div className="flex items-center gap-2">
              <h1 className="text-xl font-bold text-gray-800 dark:text-gray-100">{doc.title}</h1>
              <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', sCfgColor)}>
                {sCfgLabel}
              </span>
            </div>
            <p className="text-sm text-gray-500 dark:text-gray-400">
              {doc.document_number} - v{doc.current_version} - {doc.repo_name}
            </p>
          </div>
        </div>
        <div className="flex items-center gap-2 flex-wrap">
          {canApprove('gmao') && (doc.status === 'borrador' || doc.status === 'en_revisión') && (
            <button
              onClick={handleApprove}
              disabled={approveMut.isPending}
              className="flex items-center gap-1.5 px-3 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors text-sm"
            >
              <CheckCircle size={16} />
              {t('common.approve')}
            </button>
          )}
          {canWrite('gmao') && doc.status !== 'archivado' && (
            <button
              onClick={handleArchive}
              disabled={archiveMut.isPending}
              className="flex items-center gap-1.5 px-3 py-2 bg-purple-600 text-white rounded-lg hover:bg-purple-700 transition-colors text-sm"
            >
              <Archive size={16} />
              {t('documentDetail.archive')}
            </button>
          )}
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 border-b border-gray-200 dark:border-gray-700">
        {tabDefs.map(tab => (
          <button
            key={tab.id}
            onClick={() => setActiveTab(tab.id)}
            className={clsx(
              'flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 transition-colors',
              activeTab === tab.id
                ? 'border-paver-blue text-paver-blue'
                : 'border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300'
            )}
          >
            <tab.icon size={16} />
            {t(tab.labelKey)}
          </button>
        ))}
      </div>

      {/* Tab content */}
      <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-100 dark:border-gray-700 p-6">
        {activeTab === 'general' && (
          <div className="space-y-6">
            {/* Metadatos */}
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
              <InfoField label={t('certificatesList.number')} value={doc.document_number} />
              <InfoField label={t('common.type')} value={doc.document_type} />
              <InfoField label={t('documentDetail.confidentiality')} value={t(confidentialityKeys[doc.confidentiality] || '') || doc.confidentiality} />
              <InfoField label={t('documentDetail.file')} value={doc.file_name} />
              <InfoField label={t('documentDetail.size')} value={formatBytes(doc.file_size_bytes)} />
              <InfoField label="SHA-256" value={doc.sha256_hash?.substring(0, 16) + '...'} />
              <InfoField label={t('documentDetail.uploadedBy')} value={doc.subido_por} />
              <InfoField label={t('documentDetail.company')} value={doc.empresa} />
              <InfoField label={t('documentDetail.created')} value={new Date(doc.created_at).toLocaleString('es-ES')} />
              {doc.approved_at && <InfoField label={t('documentDetail.statusApproved')} value={`${doc.aprobado_por_nombre} (${new Date(doc.approved_at).toLocaleDateString('es-ES')})`} />}
            </div>
            {doc.description && (
              <div>
                <span className="text-xs text-gray-500 dark:text-gray-400 font-medium">{t('common.description')}</span>
                <p className="text-sm text-gray-700 dark:text-gray-300 mt-1">{doc.description}</p>
              </div>
            )}

            {/* Tags */}
            <div>
              <span className="text-xs text-gray-500 dark:text-gray-400 font-medium flex items-center gap-1 mb-2">
                <Tag size={14} /> Tags
              </span>
              <div className="flex flex-wrap gap-2">
                {(doc.tags as { id: string; tag: string }[] || []).map((t: { id: string; tag: string }) => (
                  <span key={t.id} className="inline-flex items-center gap-1 px-2.5 py-1 bg-blue-50 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300 rounded-full text-xs">
                    {t.tag}
                    {canWrite('gmao') && (
                      <button onClick={() => id && removeTagMut.mutate({ id, tagId: t.id })} className="hover:text-red-500">
                        <X size={12} />
                      </button>
                    )}
                  </span>
                ))}
                {canWrite('gmao') && (
                  <div className="flex items-center gap-1">
                    <input
                      type="text"
                      value={newTag}
                      onChange={e => setNewTag(e.target.value)}
                      onKeyDown={e => e.key === 'Enter' && handleAddTag()}
                      placeholder={t('documentDetail.newTag')}
                      className="px-2 py-1 border border-gray-200 dark:border-gray-600 rounded-lg text-xs w-28 bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200"
                    />
                    <button onClick={handleAddTag} className="p-1 hover:bg-gray-100 dark:hover:bg-gray-700 rounded" aria-label={t('documentDetail.addTag')}>
                      <Plus size={14} className="text-paver-blue" />
                    </button>
                  </div>
                )}
              </div>
            </div>

            {/* Download */}
            <a
              href={`/api/v1/documents/${doc.file_path}`}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm"
            >
              <Download size={16} />
              {t('common.download')} {doc.file_name}
            </a>
          </div>
        )}

        {activeTab === 'versiones' && (
          <div className="space-y-4">
            <div className="flex items-center justify-between">
              <h3 className="font-semibold text-gray-700 dark:text-gray-200">{t('documentDetail.versionHistory')}</h3>
              {canWrite('gmao') && (
                <button
                  onClick={() => setShowVersionUpload(true)}
                  className="flex items-center gap-1.5 px-3 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm"
                >
                  <Upload size={16} />
                  {t('documentDetail.newVersion')}
                </button>
              )}
            </div>
            {showVersionUpload && (
              <div className="p-4 bg-blue-50 dark:bg-blue-900/20 rounded-lg border border-blue-200 dark:border-blue-800">
                <label className="flex items-center gap-2 cursor-pointer">
                  <Upload size={16} className="text-paver-blue" />
                  <span className="text-sm text-gray-700 dark:text-gray-300">{t('documentDetail.selectFileNewVersion')}</span>
                  <input type="file" className="hidden" onChange={handleVersionUpload} />
                </label>
              </div>
            )}
            <div className="space-y-3">
              {(doc.versions as Array<{
                id: string; version_number: number; change_description?: string;
                file_name: string; file_size_bytes?: number; uploaded_at: string;
                uploaded_by_name: string;
              }> || []).map((v) => (
                <div key={v.id} className="flex items-start gap-3 p-3 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
                  <div className="w-8 h-8 bg-paver-blue/10 rounded-full flex items-center justify-center flex-shrink-0">
                    <span className="text-xs font-bold text-paver-blue">v{v.version_number}</span>
                  </div>
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-medium text-gray-800 dark:text-gray-100">{v.file_name}</p>
                    {v.change_description && (
                      <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{v.change_description}</p>
                    )}
                    <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">
                      {v.uploaded_by_name} - {new Date(v.uploaded_at).toLocaleString('es-ES')} - {formatBytes(v.file_size_bytes)}
                    </p>
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}

        {activeTab === 'vinculos' && (
          <div className="space-y-4">
            <h3 className="font-semibold text-gray-700 dark:text-gray-200">{t('documentDetail.linkedEntities')}</h3>
            {(doc.links as Array<{
              id: string; entity_type: string; entity_id: string;
              link_type: string; created_at: string; created_by_name?: string;
            }> || []).length === 0 ? (
              <p className="text-sm text-gray-500 dark:text-gray-400 py-4 text-center">{t('documentDetail.noLinks')}</p>
            ) : (
              <div className="space-y-2">
                {(doc.links as Array<{
                  id: string; entity_type: string; entity_id: string;
                  link_type: string; created_at: string; created_by_name?: string;
                }>).map((link) => (
                  <div key={link.id} className="flex items-center gap-3 p-3 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
                    <Link2 size={16} className="text-paver-blue flex-shrink-0" />
                    <div className="flex-1 min-w-0">
                      <p className="text-sm font-medium text-gray-800 dark:text-gray-100 capitalize">
                        {link.entity_type.replace('_', ' ')}
                      </p>
                      <p className="text-xs text-gray-500 dark:text-gray-400">{link.entity_id} - {link.link_type}</p>
                    </div>
                    <ChevronRight size={16} className="text-gray-300" />
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {activeTab === 'workflow' && (
          <div className="space-y-4">
            <h3 className="font-semibold text-gray-700 dark:text-gray-200">{t('documentDetail.approvalWorkflow')}</h3>
            {(doc.workflow as Array<{
              id: string; step_order: number; status: string;
              decision_date?: string; comments?: string; role_required?: string;
              approver_name: string;
            }> || []).length === 0 ? (
              <p className="text-sm text-gray-500 dark:text-gray-400 py-4 text-center">{t('documentDetail.noWorkflow')}</p>
            ) : (
              <div className="space-y-3">
                {(doc.workflow as Array<{
                  id: string; step_order: number; status: string;
                  decision_date?: string; comments?: string; role_required?: string;
                  approver_name: string;
                }>).map((step) => {
                  const wCfgColor = workflowStatusColors[step.status] || workflowStatusColors.pendiente
                  const wCfgLabel = t(workflowStatusKeys[step.status] || workflowStatusKeys.pendiente)
                  return (
                    <div key={step.id} className="flex items-start gap-3 p-3 bg-gray-50 dark:bg-gray-700/50 rounded-lg">
                      <div className="w-8 h-8 bg-gray-200 dark:bg-gray-600 rounded-full flex items-center justify-center flex-shrink-0">
                        <span className="text-xs font-bold text-gray-600 dark:text-gray-300">{step.step_order}</span>
                      </div>
                      <div className="flex-1">
                        <div className="flex items-center gap-2">
                          <User size={14} className="text-gray-500 dark:text-gray-400" />
                          <span className="text-sm font-medium text-gray-800 dark:text-gray-100">{step.approver_name}</span>
                          <span className={clsx('text-xs font-medium', wCfgColor)}>{wCfgLabel}</span>
                        </div>
                        {step.role_required && (
                          <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{t('documentDetail.role')}: {step.role_required}</p>
                        )}
                        {step.comments && (
                          <p className="text-xs text-gray-500 dark:text-gray-400 mt-1 italic">{step.comments}</p>
                        )}
                        {step.decision_date && (
                          <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
                            {new Date(step.decision_date).toLocaleString('es-ES')}
                          </p>
                        )}
                      </div>
                    </div>
                  )
                })}
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  )
}

function InfoField({ label, value }: { label: string; value?: string | null }) {
  return (
    <div>
      <span className="text-xs text-gray-500 dark:text-gray-400 font-medium">{label}</span>
      <p className="text-sm text-gray-800 dark:text-gray-100 mt-0.5">{value || '-'}</p>
    </div>
  )
}
