import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { ArrowLeft, AlertCircle } from 'lucide-react'
import { Button, Input } from '../components/ui'
import * as apiModule from '../services/api'
import { usePermissions } from '../hooks/usePermissions'
import { masters } from '../services/api'

export default function DieCreate() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()

  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [processTypes, setProcessTypes] = useState<Array<{ id: string; name: string }>>([])
  const [pressLines, setPressLines] = useState<Array<{ id: string; name: string }>>([])
  const [form, setForm] = useState({
    die_number: '',
    process_type_id: '',
    press_line_id: '',
    status: 'design',
    notes: '',
    shut_height_mm: '',
    strip_width_mm: '',
    progression_mm: '',
    num_stages: '1',
  })

  // Load process types and press lines on mount
  useEffect(() => {
    masters.getProcessTypes()
      .then((r: unknown) => {
        const items = Array.isArray(r) ? r : (r as Record<string, unknown>)?.items
        if (Array.isArray(items)) setProcessTypes(items as Array<{ id: string; name: string }>)
      })
      .catch(() => {})
    masters.getPressLines()
      .then((r: unknown) => {
        const items = Array.isArray(r) ? r : (r as Record<string, unknown>)?.items
        if (Array.isArray(items)) setPressLines(items as Array<{ id: string; name: string }>)
      })
      .catch(() => {})
  }, [])

  if (!canWrite('gmao')) {
    return (
      <div className="flex items-center justify-center min-h-screen">
        <div className="text-center text-red-600">
          <AlertCircle className="w-12 h-12 mx-auto mb-3" />
          <p>{t('common.noPermission')}</p>
        </div>
      </div>
    )
  }

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    const { name, value } = e.target
    setForm(prev => ({ ...prev, [name]: value }))
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError('')
    setLoading(true)

    try {
      // Validar campos requeridos
      if (!form.die_number.trim()) {
        throw new Error(t('dieCreate.numberRequired'))
      }
      if (!form.process_type_id) {
        throw new Error(t('dieCreate.processRequired'))
      }

      const payload = {
        die_number: form.die_number.trim(),
        process_type_id: form.process_type_id || null,
        press_line_id: form.press_line_id || null,
        status: form.status,
        notes: form.notes.trim() || null,
        shut_height_mm: form.shut_height_mm ? parseFloat(form.shut_height_mm) : null,
        strip_width_mm: form.strip_width_mm ? parseFloat(form.strip_width_mm) : null,
        progression_mm: form.progression_mm ? parseFloat(form.progression_mm) : null,
        num_stages: form.num_stages ? parseInt(form.num_stages) : 1,
      }

      const response = await apiModule.dies.create(payload as any)
      const newDie = response as { id: string; die_number: string }

      // Navegar al detalle del nuevo troquel
      navigate(`/dies/${newDie.id}`)
    } catch (err) {
      setError(err instanceof Error ? err.message : t('common.error'))
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Button
          variant="ghost"
          size="sm"
          onClick={() => navigate(-1)}
          className="p-1"
        >
          <ArrowLeft size={16} />
        </Button>
        <h1 className="text-2xl font-bold text-gray-800">{t('dieCreate.title')}</h1>
      </div>

      {/* Error alert */}
      {error && (
        <div className="p-4 bg-red-50 border border-red-200 rounded-lg text-red-700 text-sm">
          {error}
        </div>
      )}

      {/* Form */}
      <form onSubmit={handleSubmit} className="max-w-2xl bg-white rounded-xl shadow-sm border border-gray-100 p-6 space-y-6">
        {/* Nombre/Número del troquel */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            {t('dieCreate.dieNumber')} <span className="text-red-500">*</span>
          </label>
          <Input
            type="text"
            name="die_number"
            placeholder="ej: M-1234"
            value={form.die_number}
            onChange={handleChange}
            required
            disabled={loading}
          />
          <p className="text-xs text-gray-500 mt-1">{t('dieCreate.dieNumberHelp')}</p>
        </div>

        {/* Tipo de proceso */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            {t('dieCreate.processType')} <span className="text-red-500">*</span>
          </label>
          <select
            name="process_type_id"
            value={form.process_type_id}
            onChange={handleChange}
            required
            disabled={loading || processTypes.length === 0}
            className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
          >
            <option value="">{t('common.select')}</option>
            {processTypes.map(pt => (
              <option key={pt.id} value={pt.id}>{pt.name}</option>
            ))}
          </select>
          {processTypes.length === 0 && (
            <p className="text-xs text-amber-600 mt-1">{t('dieCreate.noProcessTypes')}</p>
          )}
        </div>

        {/* Línea de prensa */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            {t('dieCreate.pressLine')}
          </label>
          <select
            name="press_line_id"
            value={form.press_line_id}
            onChange={handleChange}
            disabled={loading}
            className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
          >
            <option value="">{t('common.select')}</option>
            {pressLines.map(pl => (
              <option key={pl.id} value={pl.id}>{pl.name}</option>
            ))}
          </select>
        </div>

        {/* Estado */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            {t('dieCreate.status')}
          </label>
          <select
            name="status"
            value={form.status}
            onChange={handleChange}
            disabled={loading}
            className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
          >
            <option value="design">{t('dieCreate.design')}</option>
            <option value="manufacturing">{t('dieCreate.manufacturing')}</option>
            <option value="active">{t('dieCreate.active')}</option>
            <option value="maintenance">{t('dieCreate.maintenance')}</option>
            <option value="retired">{t('dieCreate.retired')}</option>
          </select>
        </div>

        {/* Dimensiones */}
        <div className="grid grid-cols-2 gap-4">
          <Input
            type="number"
            name="shut_height_mm"
            placeholder={t('dieCreate.shutHeight')}
            step="0.01"
            min="0"
            value={form.shut_height_mm}
            onChange={handleChange}
            disabled={loading}
            label={t('dieCreate.shutHeightMm')}
          />
          <Input
            type="number"
            name="strip_width_mm"
            placeholder={t('dieCreate.stripWidth')}
            step="0.01"
            min="0"
            value={form.strip_width_mm}
            onChange={handleChange}
            disabled={loading}
            label={t('dieCreate.stripWidthMm')}
          />
          <Input
            type="number"
            name="progression_mm"
            placeholder={t('dieCreate.progression')}
            step="0.01"
            min="0"
            value={form.progression_mm}
            onChange={handleChange}
            disabled={loading}
            label={t('dieCreate.progressionMm')}
          />
          <Input
            type="number"
            name="num_stages"
            placeholder={t('dieCreate.numStages')}
            min="1"
            value={form.num_stages}
            onChange={handleChange}
            disabled={loading}
            label={t('dieCreate.numStages')}
          />
        </div>

        {/* Notas */}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-2">
            {t('dieCreate.notes')}
          </label>
          <textarea
            name="notes"
            placeholder={t('dieCreate.notesPlaceholder')}
            value={form.notes}
            onChange={handleChange}
            disabled={loading}
            rows={3}
            className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
          />
        </div>

        {/* Botones */}
        <div className="flex gap-3 justify-end pt-4 border-t border-gray-100">
          <Button
            type="button"
            variant="ghost"
            onClick={() => navigate(-1)}
            disabled={loading}
          >
            {t('common.cancel')}
          </Button>
          <Button
            type="submit"
            loading={loading}
            disabled={loading}
          >
            {t('dieCreate.create')}
          </Button>
        </div>
      </form>
    </div>
  )
}
