/**
 * MeetingCreate - PaverBD
 * Formulario para crear una nueva Reunión con selección de plantilla y orden del dia.
 * Campos obligatorios: titulo.
 */
import { useState, useMemo, useEffect } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowLeft, Plus, Users, AlertTriangle, X, FileText, GripVertical, Trash2 } from 'lucide-react'
import { Button, Card } from '../components/ui'
import { useAuth } from '../contexts/AuthContext'
import { useCreateMeeting, useMeetingStaffLookup, useMeetingTemplates, useTemplateAgenda } from '../hooks/useApi'
import { extractItems } from '../services/api'
import { useTranslation } from 'react-i18next'

// ---- Config ----
const meetingTypes = [
  { value: 'Producción', label: 'Producción' },
  { value: 'calidad', label: 'Calidad' },
  { value: 'mantenimiento', label: 'Mantenimiento' },
  { value: 'direccion', label: 'Dirección' },
  { value: 'diseno', label: 'Diseño' },
  { value: 'seguridad', label: 'Seguridad' },
  { value: 'mejora_continua', label: 'Mejora Continua' },
  { value: 'Fabricación', label: 'Fabricación' },
  { value: 'comercial', label: 'Comercial' },
  { value: 'Homologación', label: 'Homologación' },
  { value: 'revisión', label: 'Revisión' },
  { value: 'general', label: 'General' },
]

const objectTypes = [
  { value: 'die', label: 'Troquel' },
  { value: 'manufacturing_order', label: 'OF' },
  { value: 'product', label: 'Producto' },
  { value: 'customer', label: 'Cliente' },
]

interface StaffOption {
  id: string
  full_name: string
  [key: string]: unknown
}

interface AgendaItem {
  title: string
  description: string
  duration_min: number | null
}

interface TemplateItem {
  id: string
  template_code: string
  template_name: string
  meeting_type: string
  default_duration_min: number
  default_location?: string
  objectives_template?: string
  recurrence?: string
  agenda_items_count: number
}

export default function MeetingCreate() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { user } = useAuth()
  const createMut = useCreateMeeting()
  const { data: staffRaw } = useMeetingStaffLookup()
  const { data: templatesRaw } = useMeetingTemplates()

  const staffList = useMemo(() => {
    return extractItems<StaffOption>(staffRaw)
  }, [staffRaw])

  const templates = useMemo(() => {
    return extractItems<TemplateItem>(templatesRaw, 'templates')
  }, [templatesRaw])

  const [selectedTemplateId, setSelectedTemplateId] = useState('')
  const { data: templateAgendaRaw } = useTemplateAgenda(selectedTemplateId)

  const [form, setForm] = useState({
    title: '',
    meeting_type: '',
    meeting_date: '',
    meeting_time: '',
    location: '',
    objectives: '',
  })

  const [agendaItems, setAgendaItems] = useState<AgendaItem[]>([])
  const [selectedAttendees, setSelectedAttendees] = useState<StaffOption[]>([])
  const [attendeeSearch, setAttendeeSearch] = useState('')
  const [linkType, setLinkType] = useState('')
  const [linkSearch, setLinkSearch] = useState('')

  // When template selected, pre-fill form and load agenda items
  useEffect(() => {
    if (!selectedTemplateId) return
    const tpl = templates.find(t => t.id === selectedTemplateId)
    if (!tpl) return

    setForm(prev => ({
      ...prev,
      meeting_type: tpl.meeting_type || prev.meeting_type,
      location: tpl.default_location || prev.location,
      objectives: tpl.objectives_template || prev.objectives,
    }))
  }, [selectedTemplateId, templates])

  // Load agenda items from template
  useEffect(() => {
    if (!templateAgendaRaw) return
    const items = extractItems<Record<string, unknown>>(templateAgendaRaw, 'agenda_items')
    if (items.length > 0) {
      setAgendaItems(items.map((it: Record<string, unknown>) => ({
        title: String(it.title || ''),
        description: String(it.description || ''),
        duration_min: (it.duration_min as number | null) || null,
      })))
    }
  }, [templateAgendaRaw])

  const filteredStaff = useMemo(() => {
    if (!attendeeSearch) return staffList.slice(0, 20)
    const q = attendeeSearch.toLowerCase()
    return staffList.filter(s =>
      s.full_name?.toLowerCase().includes(q) &&
      !selectedAttendees.find(a => a.id === s.id)
    ).slice(0, 20)
  }, [staffList, attendeeSearch, selectedAttendees])

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    const { name, value } = e.target
    setForm(prev => ({ ...prev, [name]: value }))
  }

  const handleAddAttendee = (staff: StaffOption) => {
    setSelectedAttendees(prev => [...prev, staff])
    setAttendeeSearch('')
  }

  const handleRemoveAttendee = (staffId: string) => {
    setSelectedAttendees(prev => prev.filter(a => a.id !== staffId))
  }

  const handleAddAgendaItem = () => {
    setAgendaItems(prev => [...prev, { title: '', description: '', duration_min: null }])
  }

  const handleRemoveAgendaItem = (idx: number) => {
    setAgendaItems(prev => prev.filter((_, i) => i !== idx))
  }

  const handleAgendaChange = (idx: number, field: keyof AgendaItem, value: string | number | null) => {
    setAgendaItems(prev => prev.map((item, i) =>
      i === idx ? { ...item, [field]: value } : item
    ))
  }

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    if (!form.title.trim()) return

    const payload: Record<string, unknown> = {
      title: form.title.trim(),
      company_id: user?.company_id ?? 1,
      meeting_type: form.meeting_type || 'general',
      meeting_date: form.meeting_date
        ? (form.meeting_time
          ? `${form.meeting_date}T${form.meeting_time}:00`
          : `${form.meeting_date}T00:00:00`)
        : new Date().toISOString(),
    }
    if (form.location.trim()) payload.location = form.location.trim()
    if (form.objectives.trim()) payload.objectives = form.objectives.trim()
    if (selectedAttendees.length > 0) {
      payload.attendee_ids = selectedAttendees.map(a => a.id)
    }
    if (selectedTemplateId) {
      payload.template_id = selectedTemplateId
    }
    if (agendaItems.length > 0) {
      payload.agenda_items = agendaItems.filter(a => a.title.trim()).map((a, i) => ({
        sort_order: i + 1,
        title: a.title.trim(),
        description: a.description.trim() || null,
        duration_min: a.duration_min || null,
      }))
    }
    if (linkType && linkSearch.trim()) {
      payload.linked_object_type = linkType
      payload.linked_object_query = linkSearch.trim()
    }

    createMut.mutate(payload, {
      onSuccess: (data: Record<string, unknown>) => {
        const newId = data?.id
        if (newId) navigate(`/meetings/${newId}`)
        else navigate('/meetings')
      },
    })
  }

  const canSubmit = form.title.trim().length > 0

  return (
    <div className="max-w-3xl mx-auto space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/meetings')}>
          <ArrowLeft size={16} /> {t('meetingCreate.volver')}
        </Button>
        <div className="flex items-center gap-2">
          <Users className="text-paver-blue" size={24} />
          <h1 className="text-2xl font-bold text-gray-800">{t('meetings.newMeeting')}</h1>
        </div>
      </div>

      {/* Template selector */}
      {templates.length > 0 && (
        <Card title={t('meetingCreate.plantillaDeReunion')} icon={<FileText size={18} />}>
          <div className="space-y-3">
            <p className="text-sm text-gray-500">
              {t('meetingCreate.seleccionaPlantilla')}
            </p>
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
              {templates.map(tpl => (
                <button
                  key={tpl.id}
                  type="button"
                  onClick={() => setSelectedTemplateId(tpl.id === selectedTemplateId ? '' : tpl.id)}
                  className={`text-left p-3 rounded-lg border-2 transition-all ${
                    selectedTemplateId === tpl.id
                      ? 'border-paver-blue bg-paver-blue/5'
                      : 'border-gray-100 hover:border-gray-300'
                  }`}
                >
                  <p className="text-sm font-medium text-gray-800">{tpl.template_name}</p>
                  <p className="text-xs text-gray-500 mt-0.5">
                    {meetingTypes.find(t => t.value === tpl.meeting_type)?.label || tpl.meeting_type}
                    {tpl.agenda_items_count > 0 && ` - ${tpl.agenda_items_count} puntos`}
                    {tpl.recurrence && ` - ${tpl.recurrence}`}
                  </p>
                </button>
              ))}
            </div>
          </div>
        </Card>
      )}

      {/* Form */}
      <Card>
        <form onSubmit={handleSubmit} className="space-y-5">
          {/* Title */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">
              {t('meetingCreate.titulo')} <span className="text-red-500">*</span>
            </label>
            <input
              type="text"
              name="title"
              value={form.title}
              onChange={handleChange}
              required
              placeholder={t('meetingCreate.tituloDeLaReunion')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>

          {/* Type */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('meetingCreate.tipo')}</label>
            <select
              name="meeting_type"
              value={form.meeting_type}
              onChange={handleChange}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              <option value="">{t('meetingCreate.seleccionarTipo')}</option>
              {meetingTypes.map(t => (
                <option key={t.value} value={t.value}>{t.label}</option>
              ))}
            </select>
          </div>

          {/* Date and time */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('meetingCreate.fecha')}</label>
              <input
                type="date"
                name="meeting_date"
                value={form.meeting_date}
                onChange={handleChange}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('meetingCreate.hora')}</label>
              <input
                type="time"
                name="meeting_time"
                value={form.meeting_time}
                onChange={handleChange}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
          </div>

          {/* Location */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('meetingCreate.lugar')}</label>
            <input
              type="text"
              name="location"
              value={form.location}
              onChange={handleChange}
              placeholder={t('meetingCreate.salaDeReunionesOficina')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>

          {/* Objectives */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('meetingCreate.objetivos')}</label>
            <textarea
              name="objectives"
              value={form.objectives}
              onChange={handleChange}
              rows={3}
              placeholder={t('meetingCreate.objetivosDeLaReunion')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
            />
          </div>

          {/* Agenda items */}
          <div>
            <div className="flex items-center justify-between mb-2">
              <label className="block text-sm font-medium text-gray-700">{t('meetingCreate.ordenDelDia')}</label>
              <button
                type="button"
                onClick={handleAddAgendaItem}
                className="flex items-center gap-1 text-xs text-paver-blue hover:underline"
              >
                <Plus size={12} /> {t('meetingCreate.anadirPunto')}
              </button>
            </div>
            {agendaItems.length === 0 ? (
              <p className="text-xs text-gray-400 py-2">{t('meetingCreate.sinPuntos')}</p>
            ) : (
              <div className="space-y-2">
                {agendaItems.map((item, idx) => (
                  <div key={idx} className="flex items-start gap-2 p-3 bg-gray-50 rounded-lg">
                    <GripVertical size={16} className="text-gray-300 mt-2 flex-shrink-0" />
                    <span className="text-xs font-bold text-gray-400 mt-2.5 flex-shrink-0 w-5">{idx + 1}.</span>
                    <div className="flex-1 space-y-2">
                      <input
                        type="text"
                        value={item.title}
                        onChange={e => handleAgendaChange(idx, 'title', e.target.value)}
                        placeholder={t('meetingCreate.tituloDelPunto')}
                        className="w-full px-2 py-1.5 border border-gray-200 rounded text-sm focus:outline-none focus:ring-1 focus:ring-paver-blue/30"
                      />
                      <div className="flex gap-2">
                        <input
                          type="text"
                          value={item.description}
                          onChange={e => handleAgendaChange(idx, 'description', e.target.value)}
                          placeholder={t('meetingCreate.descripcionOpcional')}
                          className="flex-1 px-2 py-1.5 border border-gray-200 rounded text-xs focus:outline-none focus:ring-1 focus:ring-paver-blue/30"
                        />
                        <input
                          type="number"
                          value={item.duration_min ?? ''}
                          onChange={e => handleAgendaChange(idx, 'duration_min', e.target.value ? parseInt(e.target.value) : null)}
                          placeholder="Min"
                          className="w-16 px-2 py-1.5 border border-gray-200 rounded text-xs text-center focus:outline-none focus:ring-1 focus:ring-paver-blue/30"
                        />
                      </div>
                    </div>
                    <button
                      type="button"
                      onClick={() => handleRemoveAgendaItem(idx)}
                      className="text-gray-400 hover:text-red-500 mt-2 flex-shrink-0"
                    >
                      <Trash2 size={14} />
                    </button>
                  </div>
                ))}
              </div>
            )}
          </div>

          {/* Attendees multi-select */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('meetingCreate.asistentes')}</label>
            {selectedAttendees.length > 0 && (
              <div className="flex flex-wrap gap-2 mb-2">
                {selectedAttendees.map(a => (
                  <span
                    key={a.id}
                    className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-medium bg-paver-blue/10 text-paver-blue"
                  >
                    {a.full_name}
                    <button type="button" onClick={() => handleRemoveAttendee(a.id)} className="hover:text-red-500">
                      <X size={12} />
                    </button>
                  </span>
                ))}
              </div>
            )}
            <input
              type="text"
              value={attendeeSearch}
              onChange={e => setAttendeeSearch(e.target.value)}
              placeholder={t('meetingCreate.buscarPersonal')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
            {attendeeSearch && filteredStaff.length > 0 && (
              <div className="mt-1 max-h-40 overflow-y-auto border border-gray-100 rounded-lg divide-y divide-gray-50">
                {filteredStaff.map(s => (
                  <button
                    key={s.id}
                    type="button"
                    onClick={() => handleAddAttendee(s)}
                    className="w-full text-left px-3 py-2 hover:bg-blue-50/50 transition-colors text-sm"
                  >
                    {s.full_name}
                  </button>
                ))}
              </div>
            )}
          </div>

          {/* Link to object */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('meetingCreate.vincularObjeto')}</label>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <select
                value={linkType}
                onChange={e => setLinkType(e.target.value)}
                className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                <option value="">{t('meetingCreate.tipoObjeto')}</option>
                {objectTypes.map(ot => (
                  <option key={ot.value} value={ot.value}>{ot.label}</option>
                ))}
              </select>
              <input
                type="text"
                value={linkSearch}
                onChange={e => setLinkSearch(e.target.value)}
                placeholder={t('meetingCreate.idONombre')}
                disabled={!linkType}
                className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue disabled:opacity-50"
              />
            </div>
            <p className="text-xs text-gray-400 mt-1">{t('meetingCreate.opcional')}</p>
          </div>

          {/* Error */}
          {createMut.isError && (
            <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{t('meetingCreate.errorCrear')}</span>
            </div>
          )}

          {/* Actions */}
          <div className="flex justify-end gap-3 pt-2 border-t border-gray-100">
            <Button type="button" variant="ghost" onClick={() => navigate('/meetings')}>
              {t('meetingCreate.cancelar')}
            </Button>
            <Button type="submit" variant="primary" icon={<Plus size={16} />} loading={createMut.isPending} disabled={!canSubmit}>
              {t('meetingCreate.crearReunion')}
            </Button>
          </div>
        </form>
      </Card>
    </div>
  )
}
