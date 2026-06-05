/**
 * KnowledgeCreate - PaverBD
 * Formulario para crear una nueva entrada de conocimiento (Know-How).
 * Campos obligatorios: titulo, contenido, dominio.
 */
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowLeft, Plus, BookOpen, AlertTriangle } from 'lucide-react'
import { Button, Card } from '../components/ui'
import { useCreateKnowledge } from '../hooks/useApi'
import { useTranslation } from 'react-i18next'

// ---- Config ----
const getDomains = (t: (key: string) => string) => [
  { value: 'diseno', label: t('knowledgeCreate.domainDiseno') },
  { value: 'Fabricación', label: t('knowledgeCreate.domainFabricacion') },
  { value: 'mecanizado', label: t('knowledgeCreate.domainMecanizado') },
  { value: 'mantenimiento', label: t('knowledgeCreate.domainMantenimiento') },
  { value: 'comercial', label: t('knowledgeCreate.domainComercial') },
  { value: 'calidad', label: t('knowledgeCreate.domainCalidad') },
  { value: 'Producción', label: t('knowledgeCreate.domainProduccion') },
  { value: 'general', label: t('knowledgeCreate.domainGeneral') },
]

const getSeverities = (t: (key: string) => string) => [
  { value: 'informativa', label: t('knowledgeCreate.severityInformativa') },
  { value: 'importante', label: t('knowledgeCreate.severityImportante') },
  { value: 'critica', label: t('knowledgeCreate.severityCritica') },
]

const getObjectTypes = (t: (key: string) => string) => [
  { value: 'die', label: t('knowledgeCreate.objectTypeDie') },
  { value: 'component', label: t('knowledgeCreate.objectTypeComponent') },
  { value: 'product', label: t('knowledgeCreate.objectTypeProduct') },
  { value: 'machine', label: t('knowledgeCreate.objectTypeMachine') },
  { value: 'material', label: t('knowledgeCreate.objectTypeMaterial') },
]


export default function KnowledgeCreate() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const createMut = useCreateKnowledge()
  const domains = getDomains(t)
  const severities = getSeverities(t)
  const objectTypes = getObjectTypes(t)

  const [form, setForm] = useState({
    title: '',
    content: '',
    domain: '',
    category: '',
    severity: 'informativa',
    tags: '',
  })

  const [linkType, setLinkType] = useState('')
  const [linkSearch, setLinkSearch] = useState('')

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    const { name, value } = e.target
    setForm(prev => ({ ...prev, [name]: value }))
  }

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    if (!form.title.trim() || !form.content.trim() || !form.domain) return

    const payload: Record<string, unknown> = {
      title: form.title.trim(),
      content: form.content.trim(),
      domain: form.domain,
      severity: form.severity,
    }
    if (form.category.trim()) payload.category = form.category.trim()
    if (form.tags.trim()) payload.tags = form.tags.trim()
    if (linkType && linkSearch.trim()) {
      payload.linked_object_type = linkType
      payload.linked_object_query = linkSearch.trim()
    }

    createMut.mutate(payload, {
      onSuccess: (data: Record<string, unknown>) => {
        const newId = data?.id
        if (newId) navigate(`/knowledge/${newId}`)
        else navigate('/knowledge')
      },
    })
  }

  const canSubmit = form.title.trim() && form.content.trim() && form.domain

  return (
    <div className="max-w-2xl mx-auto space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/knowledge')}>
          <ArrowLeft size={16} /> {t('knowledgeCreate.back')}
        </Button>
        <div className="flex items-center gap-2">
          <BookOpen className="text-paver-blue" size={24} />
          <h1 className="text-2xl font-bold text-gray-800">{t('knowledge.newEntry')}</h1>
        </div>
      </div>

      {/* Form */}
      <Card>
        <form onSubmit={handleSubmit} className="space-y-5">
          {/* Title */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">
              {t('knowledgeCreate.title')} <span className="text-red-500">*</span>
            </label>
            <input
              type="text"
              name="title"
              value={form.title}
              onChange={handleChange}
              required
              placeholder={t('knowledgeCreate.tituloDelConocimiento')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>

          {/* Content */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">
              {t('knowledgeCreate.content')} <span className="text-red-500">*</span>
            </label>
            <textarea
              name="content"
              value={form.content}
              onChange={handleChange}
              required
              rows={10}
              placeholder={t('knowledgeCreate.contentPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
            />
          </div>

          {/* Domain */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">
              {t('knowledgeCreate.domain')} <span className="text-red-500">*</span>
            </label>
            <select
              name="domain"
              value={form.domain}
              onChange={handleChange}
              required
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              <option value="">{t('knowledgeCreate.selectDomain')}</option>
              {domains.map(d => (
                <option key={d.value} value={d.value}>{d.label}</option>
              ))}
            </select>
          </div>

          {/* Category + Severity */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('knowledgeCreate.category')}</label>
              <input
                type="text"
                name="category"
                value={form.category}
                onChange={handleChange}
                placeholder={t('knowledgeCreate.categoryPlaceholder')}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('knowledgeCreate.severity')}</label>
              <select
                name="severity"
                value={form.severity}
                onChange={handleChange}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                {severities.map(s => (
                  <option key={s.value} value={s.value}>{s.label}</option>
                ))}
              </select>
            </div>
          </div>

          {/* Tags */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('knowledgeCreate.tags')}</label>
            <input
              type="text"
              name="tags"
              value={form.tags}
              onChange={handleChange}
              placeholder={t('knowledgeCreate.tagsPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
            <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{t('knowledgeCreate.tagsHelp')}</p>
          </div>

          {/* Link to object */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('knowledgeCreate.linkObject')}</label>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <select
                value={linkType}
                onChange={e => setLinkType(e.target.value)}
                className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                <option value="">{t('knowledgeCreate.selectObjectType')}</option>
                {objectTypes.map(ot => (
                  <option key={ot.value} value={ot.value}>{ot.label}</option>
                ))}
              </select>
              <input
                type="text"
                value={linkSearch}
                onChange={e => setLinkSearch(e.target.value)}
                placeholder={t('knowledgeCreate.idONombreDelObjeto')}
                disabled={!linkType}
                className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue disabled:opacity-50"
              />
            </div>
            <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{t('knowledgeCreate.linkObjectHelp')}</p>
          </div>

          {/* Error */}
          {createMut.isError && (
            <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{t('knowledgeCreate.createError')}</span>
            </div>
          )}

          {/* Actions */}
          <div className="flex justify-end gap-3 pt-2 border-t border-gray-100">
            <Button type="button" variant="ghost" onClick={() => navigate('/knowledge')}>
              {t('knowledgeCreate.cancel')}
            </Button>
            <Button type="submit" variant="primary" icon={<Plus size={16} />} loading={createMut.isPending} disabled={!canSubmit}>
              {t('knowledgeCreate.createButton')}
            </Button>
          </div>
        </form>
      </Card>
    </div>
  )
}
