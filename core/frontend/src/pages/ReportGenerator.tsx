/**
 * ReportGenerator — Grid of available report templates.
 * Each card: icon, name, description, "Generar" button.
 * Click generates -> downloads DOCX file.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  FileText, Truck, Receipt, Shield, Wrench, AlertTriangle,
  Download, Loader2, Search, ClipboardList, ShieldCheck,
  Factory, BarChart3, Cog,
} from 'lucide-react'
import { Button, Card } from '../components/ui'
import api, { getErrorMessage } from '../services/api'

interface Template {
  id: string
  name: string
  description: string
  format: string
  entity_type: string
}

const TEMPLATE_ICONS: Record<string, typeof FileText> = {
  oferta: FileText,
  albaran: Truck,
  factura: Receipt,
  certificado_lote: Shield,
  hoja_ruta: Wrench,
  informe_8d: AlertTriangle,
  maintenance_sheet: ClipboardList,
  quality_report: ShieldCheck,
  orden_trabajo: Factory,
  oee_report: BarChart3,
  ficha_troquel: Cog,
}

const TEMPLATE_COLORS: Record<string, string> = {
  oferta: 'bg-blue-50 text-blue-600 border-blue-200',
  albaran: 'bg-green-50 text-green-600 border-green-200',
  factura: 'bg-amber-50 text-amber-600 border-amber-200',
  certificado_lote: 'bg-purple-50 text-purple-600 border-purple-200',
  hoja_ruta: 'bg-slate-50 text-slate-600 border-slate-200',
  informe_8d: 'bg-red-50 text-red-600 border-red-200',
  maintenance_sheet: 'bg-orange-50 text-orange-600 border-orange-200',
  quality_report: 'bg-teal-50 text-teal-600 border-teal-200',
  orden_trabajo: 'bg-indigo-50 text-indigo-600 border-indigo-200',
  oee_report: 'bg-cyan-50 text-cyan-600 border-cyan-200',
  ficha_troquel: 'bg-rose-50 text-rose-600 border-rose-200',
}

const ENTITY_LABELS: Record<string, string> = {
  quotation: 'ID Oferta (quotation)',
  delivery_note: 'ID Albaran (delivery_note)',
  invoice: 'ID Factura (invoice)',
  production_order: 'ID Orden Producción',
  machining_template: 'ID Plantilla Mecanizado',
  eight_d: 'ID Informe 8D',
  work_order: 'ID Orden de Trabajo (OT)',
  nonconformance: 'ID No Conformidad',
  machine: 'ID Maquina',
  die: 'ID Troquel',
}

const STATIC_TEMPLATES: Template[] = [
  {
    id: 'oferta',
    name: 'Oferta Comercial',
    description: 'Oferta completa: troquel, pieza, Condiciones y totales',
    format: 'docx',
    entity_type: 'quotation',
  },
  {
    id: 'albaran',
    name: 'Albaran de Entrega',
    description: 'Albaran con items, cantidades y firmas',
    format: 'docx',
    entity_type: 'delivery_note',
  },
  {
    id: 'factura',
    name: 'Factura',
    description: 'Factura con lineas, subtotal, IVA y total',
    format: 'docx',
    entity_type: 'invoice',
  },
  {
    id: 'certificado_lote',
    name: 'Certificado Conformidad Lote',
    description: 'Certificado con material, controles y resumen SPC',
    format: 'docx',
    entity_type: 'production_order',
  },
  {
    id: 'hoja_ruta',
    name: 'Hoja de Ruta',
    description: 'Plantilla mecanizado con fases y tiempos',
    format: 'docx',
    entity_type: 'machining_template',
  },
  {
    id: 'informe_8d',
    name: 'Informe 8D',
    description: 'Informe 8D completo: D1 a D8 con acciones',
    format: 'docx',
    entity_type: 'eight_d',
  },
  {
    id: 'maintenance_sheet',
    name: 'Hoja de Mantenimiento',
    description: 'Resumen OT mantenimiento: operaciones, componentes y firmas',
    format: 'docx',
    entity_type: 'work_order',
  },
  {
    id: 'quality_report',
    name: 'Informe Calidad',
    description: 'Informe de no conformidad: causa raiz, acciones correctivas y preventivas',
    format: 'docx',
    entity_type: 'nonconformance',
  },
  {
    id: 'orden_trabajo',
    name: 'Orden de Trabajo',
    description: 'Detalle orden de produccion: cantidades, tiradas y resultados',
    format: 'docx',
    entity_type: 'production_order',
  },
  {
    id: 'oee_report',
    name: 'Informe OEE',
    description: 'Eficiencia operativa ultimos 30 dias: disponibilidad, rendimiento, calidad',
    format: 'docx',
    entity_type: 'machine',
  },
  {
    id: 'ficha_troquel',
    name: 'Ficha Tecnica Troquel',
    description: 'Dossier troquel: componentes, historial mantenimiento, desgaste',
    format: 'docx',
    entity_type: 'die',
  },
]

export default function ReportGenerator() {
  const { t } = useTranslation()
  const [generating, setGenerating] = useState<string | null>(null)
  const [entityIds, setEntityIds] = useState<Record<string, string>>({})
  const [error, setError] = useState<string | null>(null)

  const handleGenerate = async (template: Template) => {
    const entityId = entityIds[template.id]?.trim()
    if (!entityId) {
      setError(t('reportGenerator.missingEntityId', `Introduce el ${ENTITY_LABELS[template.entity_type] || 'ID'} para generar el informe.`))
      return
    }

    setError(null)
    setGenerating(template.id)

    try {
      const response = await api.get(
        `/reports/generate/${template.id}/${entityId}`,
        { responseType: 'blob' }
      )

      // Create download link
      const blob = new Blob([response.data], {
        type: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      })
      const url = window.URL.createObjectURL(blob)
      const link = document.createElement('a')
      link.href = url
      link.download = `${template.id}_${entityId}.docx`
      document.body.appendChild(link)
      link.click()
      document.body.removeChild(link)
      window.URL.revokeObjectURL(url)
    } catch (err) {
      setError(getErrorMessage(err, t('reportGenerator.errorGenerating', `Error generando ${template.name}`)))
    } finally {
      setGenerating(null)
    }
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div>
        <h1 className="text-2xl font-bold text-gray-800">{t('reportGenerator.title', 'Generador de Reportes')}</h1>
        <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
          {t('reportGenerator.subtitle', 'Genera documentos DOCX a partir de datos del sistema. Introduce el ID de la entidad y pulsa Generar.')}
        </p>
      </div>

      {error && (
        <div className="bg-red-50 border border-red-200 rounded-lg px-4 py-3 text-sm text-red-700">
          {error}
        </div>
      )}

      {/* Template Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {STATIC_TEMPLATES.map((template) => {
          const Icon = TEMPLATE_ICONS[template.id] || FileText
          const colorClass = TEMPLATE_COLORS[template.id] || 'bg-gray-50 text-gray-600 border-gray-200'
          const isGenerating = generating === template.id

          return (
            <Card key={template.id} className="p-4 flex flex-col gap-3">
              {/* Icon + Title */}
              <div className="flex items-start gap-3">
                <div className={`w-10 h-10 rounded-lg border flex items-center justify-center flex-shrink-0 ${colorClass}`}>
                  <Icon size={20} />
                </div>
                <div className="flex-1 min-w-0">
                  <h3 className="font-semibold text-gray-800 text-sm">{template.name}</h3>
                  <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{template.description}</p>
                </div>
              </div>

              {/* Entity ID Input */}
              <div className="flex gap-2">
                <div className="flex-1 relative">
                  <Search size={14} className="absolute left-2.5 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
                  <input
                    type="text"
                    placeholder={ENTITY_LABELS[template.entity_type] || 'Entity ID'}
                    value={entityIds[template.id] || ''}
                    onChange={(e) => setEntityIds(prev => ({ ...prev, [template.id]: e.target.value }))}
                    className="w-full pl-8 pr-3 py-1.5 text-xs border border-gray-300 rounded-md focus:ring-1 focus:ring-blue-500 focus:border-blue-500"
                  />
                </div>
                <Button
                  size="sm"
                  onClick={() => handleGenerate(template)}
                  disabled={isGenerating || !entityIds[template.id]?.trim()}
                  className="flex items-center gap-1.5 text-xs"
                >
                  {isGenerating ? (
                    <Loader2 size={14} className="animate-spin" />
                  ) : (
                    <Download size={14} />
                  )}
                  {t('reportGenerator.generate', 'Generar')}
                </Button>
              </div>

              {/* Format badge */}
              <div className="flex items-center gap-1">
                <span className="text-[10px] px-1.5 py-0.5 bg-blue-100 text-blue-700 rounded font-medium uppercase">
                  {template.format}
                </span>
              </div>
            </Card>
          )
        })}
      </div>
    </div>
  )
}
