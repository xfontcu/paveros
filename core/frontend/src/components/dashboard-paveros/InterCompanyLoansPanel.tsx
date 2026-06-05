/**
 * InterCompanyLoansPanel.tsx
 * Panel de préstamos cross-empresa entre Páver / Relem / Fontime.
 * ADR-004 Decisión 17: préstamos permitidos y auditables.
 * ADR-004 Decisión 18: fecha límite devolución obligatoria (max 6 meses).
 * ADR-004 Decisión 20 (Zero-Typing): empleados solo seleccionan de maestros.
 * ADR-004 Decisión 21: bloqueo si dato no en maestro + escalado responsable.
 *
 * Máquina de estados: requested → approved → in_transit → received → returned/consumed
 */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { ArrowLeftRight, Plus, X, AlertTriangle, Check, Truck, RotateCcw, Trash2 } from 'lucide-react'
import { message } from 'antd'
import { useLoansPanel } from '../../hooks/paveros/useInterCompanyLoans'
import SectionErrorBoundary from '../ui/SectionErrorBoundary'
import type { InterCompanyLoan, EstadoPrestamo } from '../../mocks/paverosDashboardMocks'
import type { EmpresaPaverOS, LoanStatusAction } from '../../api/paveros/interCompanyLoansApi'

// ─── Constantes ───────────────────────────────────────────────────────────────

const EMPRESAS: EmpresaPaverOS[] = ['Paver', 'Relem', 'Fontime']

const ESTADO_COLORS: Record<EstadoPrestamo, string> = {
  requested:   'bg-blue-500/20 text-blue-300',
  approved:    'bg-green-500/20 text-green-300',
  in_transit:  'bg-yellow-500/20 text-yellow-300',
  received:    'bg-cyan-500/20 text-cyan-300',
  overdue:     'bg-red-500/20 text-red-300',
  returned:    'bg-gray-500/20 text-gray-400',
  consumed:    'bg-purple-500/20 text-purple-300',
}

const EMPRESA_COLORS: Record<EmpresaPaverOS, string> = {
  Paver:   'bg-blue-500/20 text-blue-300 border-blue-500/30',
  Relem:   'bg-green-500/20 text-green-300 border-green-500/30',
  Fontime: 'bg-purple-500/20 text-purple-300 border-purple-500/30',
}

// ─── Subcomponentes ───────────────────────────────────────────────────────────

function EmpresaBadge({ empresa }: { empresa: EmpresaPaverOS }) {
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium border ${EMPRESA_COLORS[empresa]}`}>
      {empresa}
    </span>
  )
}

function EstadoBadge({ estado }: { estado: EstadoPrestamo }) {
  const { t } = useTranslation()
  const labels: Record<EstadoPrestamo, string> = {
    requested:  t('paveros.prestamos.estadoSolicitado', 'Solicitado'),
    approved:   t('paveros.prestamos.estadoAprobado', 'Aprobado'),
    in_transit: t('paveros.prestamos.estadoEnTransito', 'En tránsito'),
    received:   t('paveros.prestamos.estadoRecibido', 'Recibido'),
    overdue:    t('paveros.prestamos.estadoVencido', 'VENCIDO'),
    returned:   t('paveros.prestamos.estadoDevuelto', 'Devuelto'),
    consumed:   t('paveros.prestamos.estadoConsumido', 'Consumido'),
  }
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${ESTADO_COLORS[estado]}`}>
      {labels[estado]}
    </span>
  )
}

// ─── Modal nuevo préstamo ─────────────────────────────────────────────────────

interface NuevoPrestamoModalProps {
  onClose: () => void
  onCrear: (data: Parameters<ReturnType<typeof useLoansPanel>['crearPrestamo']>[0]) => void
  isCreating: boolean
}

function NuevoPrestamoModal({ onClose, onCrear, isCreating }: NuevoPrestamoModalProps) {
  const { t } = useTranslation()

  const [formData, setFormData] = useState({
    item_codigo: '',
    item_descripcion: '',
    cantidad: 1,
    empresa_prestamista: 'Paver' as EmpresaPaverOS,
    empresa_prestataria: 'Relem' as EmpresaPaverOS,
    fecha_limite_devolucion: '',
    razon_emergencia: '',
  })

  const [errores, setErrores] = useState<Record<string, string>>({})

  // Calcular fecha máxima (6 meses)
  const hoy = new Date()
  const fechaMin = new Date(hoy)
  fechaMin.setDate(fechaMin.getDate() + 1)
  const fechaMax = new Date(hoy)
  fechaMax.setMonth(fechaMax.getMonth() + 6)
  const fechaMinStr = fechaMin.toISOString().split('T')[0]
  const fechaMaxStr = fechaMax.toISOString().split('T')[0]

  const validar = () => {
    const e: Record<string, string> = {}
    if (!formData.item_codigo.trim()) e.item_codigo = t('paveros.prestamos.errorCodigoRequerido', 'Código requerido')
    if (!formData.item_descripcion.trim()) e.item_descripcion = t('paveros.prestamos.errorDescRequerida', 'Descripción requerida')
    if (formData.cantidad < 1) e.cantidad = t('paveros.prestamos.errorCantidadMinima', 'Mínimo 1 unidad')
    if (formData.empresa_prestamista === formData.empresa_prestataria) {
      e.empresa_prestataria = t('paveros.prestamos.errorMismaEmpresa', 'Debe ser empresa diferente')
    }
    if (!formData.fecha_limite_devolucion) e.fecha_limite_devolucion = t('paveros.prestamos.errorFechaRequerida', 'Fecha obligatoria')
    if (!formData.razon_emergencia.trim()) e.razon_emergencia = t('paveros.prestamos.errorRazonRequerida', 'Razón de emergencia obligatoria')
    setErrores(e)
    return Object.keys(e).length === 0
  }

  const handleSubmit = () => {
    if (!validar()) return
    onCrear(formData)
  }

  const empresasDisponibles = EMPRESAS.filter(e => e !== formData.empresa_prestamista)

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 backdrop-blur-sm p-4">
      <div className="bg-gray-900 border border-gray-700 rounded-2xl shadow-2xl w-full max-w-lg max-h-[90vh] overflow-y-auto">
        {/* Cabecera */}
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-800">
          <div className="flex items-center gap-2">
            <ArrowLeftRight size={18} className="text-blue-400" />
            <h3 className="text-base font-bold text-white">
              {t('paveros.prestamos.nuevoPrestamoTitle', 'Nuevo préstamo cross-empresa')}
            </h3>
          </div>
          <button onClick={onClose} className="p-1.5 hover:bg-gray-800 rounded-lg text-gray-500 dark:text-gray-400">
            <X size={16} />
          </button>
        </div>

        <div className="px-6 py-4 space-y-4">
          {/* Código ítem */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('paveros.prestamos.campoCodigoItem', 'Código ítem')}
            </label>
            <input
              type="text"
              value={formData.item_codigo}
              onChange={e => setFormData(p => ({ ...p, item_codigo: e.target.value.toUpperCase() }))}
              placeholder="PUNCH-CRN-010-STD"
              className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm placeholder-gray-500 font-mono"
            />
            {errores.item_codigo && <p className="text-xs text-red-400 mt-1">{errores.item_codigo}</p>}
          </div>

          {/* Descripción */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('paveros.prestamos.campoDescripcion', 'Descripción del ítem')}
            </label>
            <input
              type="text"
              value={formData.item_descripcion}
              onChange={e => setFormData(p => ({ ...p, item_descripcion: e.target.value }))}
              placeholder={t('paveros.prestamos.campoDescripcionPlaceholder', 'Descripción breve del ítem')}
              className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm placeholder-gray-500"
            />
            {errores.item_descripcion && <p className="text-xs text-red-400 mt-1">{errores.item_descripcion}</p>}
          </div>

          {/* Cantidad */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('paveros.prestamos.campoCantidad', 'Cantidad')}
            </label>
            <input
              type="number"
              min={1}
              value={formData.cantidad}
              onChange={e => setFormData(p => ({ ...p, cantidad: Number(e.target.value) }))}
              className="w-32 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm"
            />
            {errores.cantidad && <p className="text-xs text-red-400 mt-1">{errores.cantidad}</p>}
          </div>

          {/* Empresas */}
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">
                {t('paveros.prestamos.campoPrestamista', 'Empresa prestamista')}
              </label>
              <select
                value={formData.empresa_prestamista}
                onChange={e => setFormData(p => ({
                  ...p,
                  empresa_prestamista: e.target.value as EmpresaPaverOS,
                  empresa_prestataria: EMPRESAS.filter(emp => emp !== e.target.value)[0],
                }))}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm"
              >
                {EMPRESAS.map(emp => (
                  <option key={emp} value={emp}>{emp}</option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">
                {t('paveros.prestamos.campoPrestataria', 'Empresa prestataria')}
              </label>
              <select
                value={formData.empresa_prestataria}
                onChange={e => setFormData(p => ({ ...p, empresa_prestataria: e.target.value as EmpresaPaverOS }))}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm"
              >
                {empresasDisponibles.map(emp => (
                  <option key={emp} value={emp}>{emp}</option>
                ))}
              </select>
              {errores.empresa_prestataria && <p className="text-xs text-red-400 mt-1">{errores.empresa_prestataria}</p>}
            </div>
          </div>

          {/* Fecha límite */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('paveros.prestamos.campoFechaLimite', 'Fecha límite devolución (máx. 6 meses)')}
            </label>
            <input
              type="date"
              value={formData.fecha_limite_devolucion}
              min={fechaMinStr}
              max={fechaMaxStr}
              onChange={e => setFormData(p => ({ ...p, fecha_limite_devolucion: e.target.value }))}
              className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm"
            />
            {errores.fecha_limite_devolucion && (
              <p className="text-xs text-red-400 mt-1">{errores.fecha_limite_devolucion}</p>
            )}
          </div>

          {/* Razón emergencia */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('paveros.prestamos.campoRazon', 'Razón de emergencia')}
            </label>
            <textarea
              value={formData.razon_emergencia}
              onChange={e => setFormData(p => ({ ...p, razon_emergencia: e.target.value }))}
              placeholder={t('paveros.prestamos.campoRazonPlaceholder', 'Explica el motivo del préstamo urgente...')}
              rows={3}
              className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm placeholder-gray-500 resize-none"
            />
            {errores.razon_emergencia && <p className="text-xs text-red-400 mt-1">{errores.razon_emergencia}</p>}
          </div>
        </div>

        <div className="flex justify-end gap-3 px-6 pb-6">
          <button
            onClick={onClose}
            className="px-4 py-2 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-800 rounded-lg"
          >
            {t('common.cancelar', 'Cancelar')}
          </button>
          <button
            onClick={handleSubmit}
            disabled={isCreating}
            className="flex items-center gap-2 px-5 py-2 bg-blue-600 text-white rounded-lg text-sm font-medium hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed active:scale-95 transition-all"
          >
            {isCreating ? (
              <ArrowLeftRight size={14} className="animate-spin" />
            ) : (
              <Plus size={14} />
            )}
            {isCreating
              ? t('paveros.prestamos.creando', 'Creando...')
              : t('paveros.prestamos.crearPrestamo', 'Crear préstamo')}
          </button>
        </div>
      </div>
    </div>
  )
}

// ─── Acciones por estado ──────────────────────────────────────────────────────

function AccionesEstado({
  prestamo,
  onAction,
  isUpdating,
}: {
  prestamo: InterCompanyLoan
  onAction: (id: string, accion: LoanStatusAction['accion']) => void
  isUpdating: boolean
}) {
  const { t } = useTranslation()

  const botonesMap: Partial<Record<EstadoPrestamo, Array<{ accion: LoanStatusAction['accion']; label: string; icon: typeof Check; color: string }>>> = {
    requested: [{ accion: 'approve', label: t('paveros.prestamos.accionAprobar', 'Aprobar'), icon: Check, color: 'text-green-300 border-green-700/50 bg-green-600/20 hover:bg-green-600/30' }],
    approved:  [{ accion: 'mark_sent', label: t('paveros.prestamos.accionEnviar', 'Marcar enviado'), icon: Truck, color: 'text-yellow-300 border-yellow-700/50 bg-yellow-600/20 hover:bg-yellow-600/30' }],
    in_transit: [{ accion: 'mark_received', label: t('paveros.prestamos.accionRecibir', 'Marcar recibido'), icon: Check, color: 'text-cyan-300 border-cyan-700/50 bg-cyan-600/20 hover:bg-cyan-600/30' }],
    received: [
      { accion: 'mark_returned', label: t('paveros.prestamos.accionDevolver', 'Marcar devuelto'), icon: RotateCcw, color: 'text-gray-300 border-gray-700/50 bg-gray-600/20 hover:bg-gray-600/30' },
      { accion: 'mark_consumed', label: t('paveros.prestamos.accionConsumir', 'Consumido'), icon: Trash2, color: 'text-purple-300 border-purple-700/50 bg-purple-600/20 hover:bg-purple-600/30' },
    ],
    overdue: [
      { accion: 'mark_returned', label: t('paveros.prestamos.accionDevolver', 'Marcar devuelto'), icon: RotateCcw, color: 'text-gray-300 border-gray-700/50 bg-gray-600/20 hover:bg-gray-600/30' },
      { accion: 'mark_consumed', label: t('paveros.prestamos.accionConsumir', 'Consumido'), icon: Trash2, color: 'text-purple-300 border-purple-700/50 bg-purple-600/20 hover:bg-purple-600/30' },
    ],
  }

  const botones = botonesMap[prestamo.estado] ?? []
  if (botones.length === 0) return null

  return (
    <div className="flex gap-1 flex-wrap">
      {botones.map(b => {
        const Icon = b.icon
        return (
          <button
            key={b.accion}
            onClick={() => onAction(prestamo.id, b.accion)}
            disabled={isUpdating}
            className={`flex items-center gap-1 px-2.5 py-1 text-xs border rounded-lg disabled:opacity-50 active:scale-95 transition-all ${b.color}`}
          >
            <Icon size={11} />
            {b.label}
          </button>
        )
      })}
    </div>
  )
}

// ─── Componente principal ─────────────────────────────────────────────────────

export default function InterCompanyLoansPanel() {
  const { t } = useTranslation()
  const [filtroEstado, setFiltroEstado] = useState<EstadoPrestamo | 'all'>('all')
  const [filtroEmpresaPrestamista, setFiltroEmpresaPrestamista] = useState<EmpresaPaverOS | 'all'>('all')
  const [filtroEmpresaPrestataria, setFiltroEmpresaPrestataria] = useState<EmpresaPaverOS | 'all'>('all')
  const [mostrarRetornados, setMostrarRetornados] = useState(false)
  const [modalNuevo, setModalNuevo] = useState(false)

  const {
    data,
    isLoading,
    error,
    crearPrestamo,
    isCreating,
    actualizarEstado,
    isUpdating,
  } = useLoansPanel({
    estado: filtroEstado !== 'all' ? filtroEstado : undefined,
    empresa_prestamista: filtroEmpresaPrestamista !== 'all' ? filtroEmpresaPrestamista : undefined,
    empresa_prestataria: filtroEmpresaPrestataria !== 'all' ? filtroEmpresaPrestataria : undefined,
    incluir_retornados: mostrarRetornados,
  })

  const prestamos = data?.items ?? []
  const overdueCount = data?.overdue_count ?? 0

  const handleCrear = (formData: Parameters<typeof crearPrestamo>[0]) => {
    crearPrestamo(formData, {
      onSuccess: () => {
        message.success(t('paveros.prestamos.toastCreado', 'Préstamo creado correctamente'))
        setModalNuevo(false)
      },
      onError: (err) => {
        message.error(err instanceof Error ? err.message : t('paveros.prestamos.toastErrorCrear', 'Error al crear préstamo'))
      },
    })
  }

  const handleAccion = (id: string, accion: LoanStatusAction['accion']) => {
    actualizarEstado(
      { id, action: { accion } },
      {
        onSuccess: () => {
          message.success(t('paveros.prestamos.toastActualizado', 'Estado actualizado'))
        },
        onError: (err) => {
          message.error(err instanceof Error ? err.message : t('paveros.prestamos.toastErrorActualizar', 'Error al actualizar'))
        },
      }
    )
  }

  return (
    <SectionErrorBoundary fallbackTitle={t('paveros.prestamos.errorCargando', 'Error cargando préstamos')}>
      <div className="space-y-4">
        {/* Cabecera */}
        <div className="flex items-center justify-between flex-wrap gap-3">
          <div className="flex items-center gap-3">
            <ArrowLeftRight size={20} className="text-blue-400" />
            <div>
              <h2 className="text-base font-bold text-white">
                {t('paveros.prestamos.titulo', 'Préstamos Cross-Empresa')}
                {overdueCount > 0 && (
                  <span className="ml-2 px-2 py-0.5 text-xs bg-red-500/20 text-red-300 rounded-full">
                    {overdueCount} {t('paveros.prestamos.vencidos', 'vencidos')}
                  </span>
                )}
              </h2>
              <p className="text-xs text-gray-600 dark:text-gray-300">
                {t('paveros.prestamos.subtitulo', 'Páver / Relem / Fontime — ADR-004 §17, §18')}
              </p>
            </div>
          </div>

          <button
            onClick={() => setModalNuevo(true)}
            className="flex items-center gap-2 px-4 py-2 bg-blue-600/20 text-blue-300 border border-blue-700/50 rounded-lg text-sm hover:bg-blue-600/30 active:scale-95 transition-all"
          >
            <Plus size={14} />
            {t('paveros.prestamos.nuevoPrestamo', 'Nuevo préstamo')}
          </button>
        </div>

        {/* Alerta vencidos */}
        {overdueCount > 0 && (
          <div className="bg-red-900/30 border border-red-500/40 rounded-xl p-3 flex items-center gap-3">
            <AlertTriangle size={18} className="text-red-400 flex-shrink-0" />
            <p className="text-sm text-red-300">
              {overdueCount} {t('paveros.prestamos.alertaVencidos', 'préstamos vencidos — requieren acción inmediata')}
            </p>
          </div>
        )}

        {/* Filtros */}
        <div className="flex gap-2 flex-wrap items-center">
          <select
            value={filtroEstado}
            onChange={e => setFiltroEstado(e.target.value as EstadoPrestamo | 'all')}
            className="text-xs bg-gray-800 border border-gray-700 text-gray-300 rounded-lg px-2 py-1.5"
          >
            <option value="all">{t('paveros.prestamos.filtroTodosEstados', 'Todos los estados')}</option>
            <option value="requested">{t('paveros.prestamos.estadoSolicitado', 'Solicitado')}</option>
            <option value="approved">{t('paveros.prestamos.estadoAprobado', 'Aprobado')}</option>
            <option value="in_transit">{t('paveros.prestamos.estadoEnTransito', 'En tránsito')}</option>
            <option value="received">{t('paveros.prestamos.estadoRecibido', 'Recibido')}</option>
            <option value="overdue">{t('paveros.prestamos.estadoVencido', 'Vencido')}</option>
            <option value="returned">{t('paveros.prestamos.estadoDevuelto', 'Devuelto')}</option>
          </select>

          <select
            value={filtroEmpresaPrestamista}
            onChange={e => setFiltroEmpresaPrestamista(e.target.value as EmpresaPaverOS | 'all')}
            className="text-xs bg-gray-800 border border-gray-700 text-gray-300 rounded-lg px-2 py-1.5"
          >
            <option value="all">{t('paveros.prestamos.filtroTodosOrigen', 'Origen: todas')}</option>
            {EMPRESAS.map(e => <option key={e} value={e}>{e}</option>)}
          </select>

          <select
            value={filtroEmpresaPrestataria}
            onChange={e => setFiltroEmpresaPrestataria(e.target.value as EmpresaPaverOS | 'all')}
            className="text-xs bg-gray-800 border border-gray-700 text-gray-300 rounded-lg px-2 py-1.5"
          >
            <option value="all">{t('paveros.prestamos.filtroTodosDestino', 'Destino: todas')}</option>
            {EMPRESAS.map(e => <option key={e} value={e}>{e}</option>)}
          </select>

          <label className="flex items-center gap-1.5 text-xs text-gray-500 dark:text-gray-400 cursor-pointer">
            <input
              type="checkbox"
              checked={mostrarRetornados}
              onChange={e => setMostrarRetornados(e.target.checked)}
              className="rounded border-gray-600 bg-gray-800"
            />
            {t('paveros.prestamos.mostrarRetornados', 'Mostrar devueltos')}
          </label>
        </div>

        {/* Tabla */}
        {isLoading ? (
          <div className="space-y-2">
            {[...Array(4)].map((_, i) => (
              <div key={i} className="h-16 bg-gray-900/50 rounded-xl border border-gray-800 animate-pulse" />
            ))}
          </div>
        ) : error ? (
          <div className="bg-red-900/30 border border-red-500/40 rounded-xl p-3 text-red-300 text-sm">
            {error instanceof Error ? error.message : t('paveros.prestamos.errorGenerico', 'Error al cargar préstamos')}
          </div>
        ) : (
          <div className="overflow-x-auto rounded-xl border border-gray-800">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-800 bg-gray-900/70">
                  <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    {t('paveros.prestamos.colFlujo', 'Flujo')}
                  </th>
                  <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                    {t('paveros.prestamos.colItem', 'Ítem')}
                  </th>
                  <th className="text-center px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden md:table-cell">
                    {t('paveros.prestamos.colCantidad', 'Cant.')}
                  </th>
                  <th className="text-left px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    {t('paveros.prestamos.colEstado', 'Estado')}
                  </th>
                  <th className="text-right px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase hidden lg:table-cell">
                    {t('paveros.prestamos.colDiasRestantes', 'Días')}
                  </th>
                  <th className="text-right px-4 py-3 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                    {t('paveros.prestamos.colAcciones', 'Acciones')}
                  </th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-800/50">
                {prestamos.map((p: InterCompanyLoan) => (
                  <tr
                    key={p.id}
                    className={`hover:bg-gray-800/30 transition-colors ${p.estado === 'overdue' ? 'bg-red-900/10' : ''}`}
                  >
                    <td className="px-4 py-3">
                      <div className="flex items-center gap-1.5 flex-wrap">
                        <EmpresaBadge empresa={p.empresa_prestamista} />
                        <ArrowLeftRight size={10} className="text-gray-600" />
                        <EmpresaBadge empresa={p.empresa_prestataria} />
                      </div>
                      <div className="text-xs text-gray-600 mt-0.5">{p.fecha_solicitud}</div>
                    </td>
                    <td className="px-4 py-3 hidden md:table-cell">
                      <span className="font-mono text-xs text-gray-300">{p.item_codigo}</span>
                      <div className="text-xs text-gray-600 dark:text-gray-300 mt-0.5 max-w-48 truncate">{p.item_descripcion}</div>
                    </td>
                    <td className="px-4 py-3 text-center text-gray-300 hidden md:table-cell">
                      {p.cantidad}
                    </td>
                    <td className="px-4 py-3">
                      <EstadoBadge estado={p.estado} />
                    </td>
                    <td className="px-4 py-3 text-right hidden lg:table-cell">
                      {p.dias_restantes === 0 ? (
                        <span className="text-xs text-gray-600 dark:text-gray-300">—</span>
                      ) : p.dias_restantes < 0 ? (
                        <span className="text-xs text-red-400 font-medium">
                          {Math.abs(p.dias_restantes)}d {t('paveros.prestamos.diasVencido', 'venció')}
                        </span>
                      ) : p.dias_restantes <= 3 ? (
                        <span className="text-xs text-orange-400 font-medium">{p.dias_restantes}d</span>
                      ) : (
                        <span className="text-xs text-gray-500 dark:text-gray-400">{p.dias_restantes}d</span>
                      )}
                    </td>
                    <td className="px-4 py-3 text-right">
                      <AccionesEstado
                        prestamo={p}
                        onAction={handleAccion}
                        isUpdating={isUpdating}
                      />
                    </td>
                  </tr>
                ))}
                {prestamos.length === 0 && (
                  <tr>
                    <td colSpan={6} className="text-center py-10 text-gray-600 dark:text-gray-300">
                      {t('paveros.prestamos.sinResultados', 'No hay préstamos con estos filtros')}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        )}

        <p className="text-xs text-gray-600">
          {t('paveros.prestamos.notaAdr', 'ADR-004 §17, §18 — Auditables e inmutables. Fecha límite obligatoria máx. 6 meses.')}
        </p>
      </div>

      {/* Modal nuevo préstamo */}
      {modalNuevo && (
        <NuevoPrestamoModal
          onClose={() => setModalNuevo(false)}
          onCrear={handleCrear}
          isCreating={isCreating}
        />
      )}
    </SectionErrorBoundary>
  )
}
