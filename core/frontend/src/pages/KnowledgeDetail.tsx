/**
 * KnowledgeDetail - PaverBD
 * Detalle de entrada de conocimiento con contenido, sidebar, objetos vinculados,
 * adjuntos y valoraciones.
 */
import { useState, useRef } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ArrowLeft, CheckCircle, Star, Download, Upload,
  BookOpen, Tag, Link2, Paperclip, FileText, User, Calendar,
} from 'lucide-react'
import { Button, Card } from '../components/ui'
import {
  useKnowledgeEntry, useKnowledgeAttachments, useKnowledgeRatings,
  useKnowledgeLinkedObjects, useRateKnowledge, useUploadKnowledgeAttachment,
} from '../hooks/useApi'
import { knowledge as knowledgeApi, extractItems } from '../services/api'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

// ---- Config ----
const domainConfig: Record<string, { label: string; bg: string; text: string }> = {
  diseno:        { label: 'Diseño',        bg: 'bg-purple-100', text: 'text-purple-700' },
  Fabricación:   { label: 'Fabricación',   bg: 'bg-blue-100',   text: 'text-blue-700' },
  mecanizado:    { label: 'Mecanizado',    bg: 'bg-cyan-100',   text: 'text-cyan-700' },
  mantenimiento: { label: 'Mantenimiento', bg: 'bg-orange-100', text: 'text-orange-700' },
  comercial:     { label: 'Comercial',     bg: 'bg-green-100',  text: 'text-green-700' },
  calidad:       { label: 'Calidad',       bg: 'bg-red-100',    text: 'text-red-700' },
  Producción:    { label: 'Producción',    bg: 'bg-amber-100',  text: 'text-amber-700' },
  general:       { label: 'General',       bg: 'bg-gray-100',   text: 'text-gray-700' },
}

export default function KnowledgeDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { data: entry, isLoading } = useKnowledgeEntry(id!)
  const { data: attachmentsRaw } = useKnowledgeAttachments(id!)
  const { data: ratingsRaw } = useKnowledgeRatings(id!)
  const { data: linkedRaw } = useKnowledgeLinkedObjects(id!)

  const uploadMut = useUploadKnowledgeAttachment()
  const rateMut = useRateKnowledge()

  const [ratingScore, setRatingScore] = useState(0)
  const [ratingComment, setRatingComment] = useState('')
  const [hoverStar, setHoverStar] = useState(0)
  const fileInputRef = useRef<HTMLInputElement>(null)

  if (isLoading) {
    return (
      <div className="animate-pulse space-y-4">
        <div className="h-10 bg-gray-100 rounded-lg w-1/3" />
        <div className="h-64 bg-gray-100 rounded-xl" />
      </div>
    )
  }

  const e = entry as Record<string, unknown> | undefined
  if (!e) return <div className="text-center py-12 text-gray-500 dark:text-gray-400">{t('knowledgeDetail.notFound')}</div>

  const domain = String(e.domain || 'general')
  const dCfg = domainConfig[domain] || domainConfig.general
  const attachments = extractItems<Record<string, unknown>>(attachmentsRaw)
  const ratings = extractItems<Record<string, unknown>>(ratingsRaw)
  const linkedObjects = extractItems<Record<string, unknown>>(linkedRaw)
  const avgScore = ratings.length > 0
    ? ratings.reduce((sum, r) => sum + Number(r.score || 0), 0) / ratings.length
    : Number(e.avg_score || 0)

  const handleUpload = () => {
    fileInputRef.current?.click()
  }

  const onFileSelected = (ev: React.ChangeEvent<HTMLInputElement>) => {
    const file = ev.target.files?.[0]
    if (!file) return
    const formData = new FormData()
    formData.append('file', file)
    uploadMut.mutate({ id: id!, formData })
    ev.target.value = ''
  }

  const handleRate = () => {
    if (ratingScore < 1) return
    rateMut.mutate(
      { id: id!, data: { score: ratingScore, comment: ratingComment || undefined } },
      { onSuccess: () => { setRatingScore(0); setRatingComment('') } }
    )
  }

  const tags = e.tags ? String(e.tags).split(',').map(t => t.trim()).filter(Boolean) : []

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/knowledge')}>
          <ArrowLeft size={16} /> {t('knowledgeDetail.back')}
        </Button>
        <div className="flex-1 min-w-0">
          <div className="flex flex-wrap items-center gap-2">
            <h1 className="text-2xl font-bold text-gray-800">{String(e.title)}</h1>
            {Boolean(e.is_verified) && (
              <span className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-medium bg-green-100 text-green-700">
                <CheckCircle size={12} />
                {t('knowledgeDetail.verified')}
              </span>
            )}
          </div>
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        {/* Main content */}
        <div className="lg:col-span-2 space-y-4">
          <Card title={t('knowledgeDetail.content')} icon={<FileText size={18} />}>
            <p className="text-sm text-gray-700 whitespace-pre-wrap leading-relaxed">
              {String(e.content || t('knowledgeDetail.noContent'))}
            </p>
          </Card>

          {/* Tags */}
          {tags.length > 0 && (
            <Card title={t('knowledgeDetail.tags')} icon={<Tag size={18} />}>
              <div className="flex flex-wrap gap-2">
                {tags.map((tag, i) => (
                  <span key={i} className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-medium bg-gray-100 text-gray-600">
                    <Tag size={10} />
                    {tag}
                  </span>
                ))}
              </div>
            </Card>
          )}

          {/* Linked objects */}
          <Card title={t('knowledgeDetail.linkedObjects', { count: linkedObjects.length })} icon={<Link2 size={18} />}>
            {linkedObjects.length === 0 ? (
              <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('knowledgeDetail.noLinkedObjects')}</p>
            ) : (
              <div className="divide-y divide-gray-100">
                {linkedObjects.map((obj, idx) => (
                  <div key={idx} className="flex items-center justify-between py-2.5">
                    <div>
                      <span className="text-xs font-medium text-gray-600 dark:text-gray-300 uppercase">{String(obj.object_type)}</span>
                      <p className="text-sm font-medium text-gray-800">{String(obj.object_name || obj.object_id)}</p>
                    </div>
                    <button
                      onClick={() => {
                        const type = String(obj.object_type)
                        const objId = String(obj.object_id)
                        if (type === 'die') navigate(`/dies/${objId}`)
                        else if (type === 'component') navigate(`/components/${objId}`)
                        else if (type === 'product') navigate(`/products/${objId}`)
                        else if (type === 'work_order') navigate(`/work-orders/${objId}`)
                        else if (type === 'manufacturing_order') navigate(`/manufacturing-orders/${objId}`)
                      }}
                      className="text-xs text-paver-blue hover:underline"
                    >
                      {t('knowledgeDetail.view')}
                    </button>
                  </div>
                ))}
              </div>
            )}
          </Card>

          {/* Attachments */}
          <Card title={t('knowledgeDetail.attachments', { count: attachments.length })} icon={<Paperclip size={18} />}>
            <input type="file" ref={fileInputRef} onChange={onFileSelected} className="hidden" />
            {attachments.length === 0 ? (
              <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('knowledgeDetail.noAttachments')}</p>
            ) : (
              <div className="divide-y divide-gray-100 mb-3">
                {attachments.map((att, idx) => (
                  <div key={idx} className="flex items-center justify-between py-2.5">
                    <div className="flex items-center gap-2 min-w-0">
                      <Paperclip size={14} className="text-gray-500 dark:text-gray-400 flex-shrink-0" />
                      <span className="text-sm text-gray-700 truncate">{String(att.filename || att.file_name)}</span>
                    </div>
                    <a
                      href={knowledgeApi.downloadAttachment(id!, String(att.id))}
                      className="flex items-center gap-1 text-xs text-paver-blue hover:underline flex-shrink-0"
                    >
                      <Download size={12} />
                      {t('knowledgeDetail.download')}
                    </a>
                  </div>
                ))}
              </div>
            )}
            <Button variant="secondary" size="sm" icon={<Upload size={14} />} loading={uploadMut.isPending} onClick={handleUpload}>
              {t('knowledgeDetail.uploadAttachment')}
            </Button>
          </Card>

          {/* Ratings */}
          <Card title={t('knowledgeDetail.ratings')} icon={<Star size={18} />}>
            <div className="flex items-center gap-3 mb-4">
              <div className="flex items-center gap-0.5">
                {[1, 2, 3, 4, 5].map(s => (
                  <Star
                    key={s}
                    size={20}
                    className={s <= Math.round(avgScore) ? 'text-amber-400 fill-amber-400' : 'text-gray-200'}
                  />
                ))}
              </div>
              <span className="text-sm font-medium text-gray-700">{avgScore.toFixed(1)}</span>
              <span className="text-xs text-gray-500 dark:text-gray-400">{t('knowledgeDetail.ratingsCount', { count: ratings.length })}</span>
            </div>

            <div className="border-t border-gray-100 pt-4">
              <p className="text-sm font-medium text-gray-700 mb-2">{t('knowledgeDetail.yourRating')}</p>
              <div className="flex items-center gap-1 mb-3">
                {[1, 2, 3, 4, 5].map(s => (
                  <button
                    key={s}
                    type="button"
                    onMouseEnter={() => setHoverStar(s)}
                    onMouseLeave={() => setHoverStar(0)}
                    onClick={() => setRatingScore(s)}
                  >
                    <Star
                      size={24}
                      className={clsx(
                        'transition-colors cursor-pointer',
                        s <= (hoverStar || ratingScore) ? 'text-amber-400 fill-amber-400' : 'text-gray-200 hover:text-amber-200'
                      )}
                    />
                  </button>
                ))}
              </div>
              <textarea
                value={ratingComment}
                onChange={ev => setRatingComment(ev.target.value)}
                placeholder={t('knowledgeDetail.comentarioOpcional')}
                rows={2}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none mb-2"
              />
              <Button variant="primary" size="sm" disabled={ratingScore < 1} loading={rateMut.isPending} onClick={handleRate}>
                {t('knowledgeDetail.submitRating')}
              </Button>
            </div>
          </Card>
        </div>

        {/* Sidebar */}
        <div className="space-y-4">
          <Card title={t('knowledgeDetail.information')} icon={<BookOpen size={18} />}>
            <dl className="space-y-3 text-sm">
              <div>
                <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('knowledgeDetail.domain')}</dt>
                <dd>
                  <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', dCfg.bg, dCfg.text)}>
                    {dCfg.label}
                  </span>
                </dd>
              </div>
              {Boolean(e.category) && (
                <div>
                  <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('knowledgeDetail.category')}</dt>
                  <dd className="font-medium text-gray-800">{String(e.category)}</dd>
                </div>
              )}
              {Boolean(e.severity) && (
                <div>
                  <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('knowledgeDetail.severity')}</dt>
                  <dd className="font-medium text-gray-800">{t(`knowledgeDetail.severity${String(e.severity).charAt(0).toUpperCase() + String(e.severity).slice(1)}`) || String(e.severity)}</dd>
                </div>
              )}
              <div>
                <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('knowledgeDetail.verification')}</dt>
                <dd className="flex items-center gap-1">
                  {e.is_verified ? (
                    <span className="inline-flex items-center gap-1 text-green-600 font-medium">
                      <CheckCircle size={14} /> {t('knowledgeDetail.verified')}
                    </span>
                  ) : (
                    <span className="text-gray-500 dark:text-gray-400">{t('knowledgeDetail.notVerified')}</span>
                  )}
                </dd>
              </div>
              {Boolean(e.author_name) && (
                <div>
                  <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('knowledgeDetail.author')}</dt>
                  <dd className="font-medium text-gray-800 flex items-center gap-1.5">
                    <User size={14} className="text-gray-500 dark:text-gray-400" />
                    {String(e.author_name)}
                  </dd>
                </div>
              )}
              <div>
                <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('knowledgeDetail.createdDate')}</dt>
                <dd className="font-medium text-gray-800 flex items-center gap-1.5">
                  <Calendar size={14} className="text-gray-500 dark:text-gray-400" />
                  {new Date(String(e.created_at)).toLocaleDateString('es-ES', {
                    day: '2-digit', month: 'short', year: 'numeric',
                  })}
                </dd>
              </div>
              {Boolean(e.modified_at) && (
                <div>
                  <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('knowledgeDetail.lastModified')}</dt>
                  <dd className="text-gray-600 text-xs">
                    {new Date(String(e.modified_at)).toLocaleString('es-ES')}
                  </dd>
                </div>
              )}
            </dl>
          </Card>
        </div>
      </div>
    </div>
  )
}
