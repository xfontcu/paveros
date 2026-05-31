/**
 * CsrRequirementsAdmin — PaverOS Admin
 * Lista master.csr_requirements con filtros, badge de severidad y modal detalle.
 * IATF 16949 §4.3.2 — Customer Specific Requirements.
 */
import { useState, useMemo } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Search, X, ShieldCheck } from 'lucide-react'
import { Badge, Modal } from '../components/ui'
import { masterApi } from '../services/api'

// ── Types ────────────────────────────────────────────────────────────────────

interface CsrRequirement {
  id: string
  requirement_code: string
  customer_name: string
  title: string
  severity: string
  norm_reference: string | null
  effective_from: string | null
  effective_until: string | null
  last_review_date: string | null
  is_active: number
}

// ── Helpers ──────────────────────────────────────────────────────────────────

function severityVariant(severity: string): 'danger' | 'warning' | 'info' | 'secondary' | 'primary' {
  switch ((severity ?? '').toUpperCase()) {
    case 'CRITICAL': return 'danger'
    case 'MAJOR':    return 'warning'
    case 'MINOR':    return 'info'
    default:         return 'secondary'
  }
}

function fmtDate(iso: string | null): string {
  if (!iso) return '—'
  try {
    return new Date(iso).toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric' })
  } catch {
    return iso
  }
}

// ── Detail Modal ─────────────────────────────────────────────────────────────

function CsrDetailModal({ item, onClose }: { item: CsrRequirement | null; onClose: () => void }) {
  if (!item) return null
  return (
    <Modal isOpen={!!item} onClose={onClose} title={`CSR — ${item.requirement_code}`} size="lg">
      <div className="space-y-4">
        <div className="flex items-center gap-2 flex-wrap">
          <Badge variant={severityVariant(item.severity)} size="md">{item.severity}</Badge>
          <span className="text-sm font-medium text-gray-700">{item.customer_name}</span>
        </div>

        <div className="grid grid-cols-2 gap-x-6 gap-y-3 text-sm">
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Código</p>
            <p className="font-mono font-semibold text-gray-800">{item.requirement_code}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Cliente</p>
            <p className="text-gray-800">{item.customer_name}</p>
          </div>
          <div className="col-span-2">
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Título</p>
            <p className="text-gray-800">{item.title}</p>
          </div>
          <div className="col-span-2">
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Referencia normativa</p>
            <p className="text-gray-700">{item.norm_reference ?? '—'}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Vigencia desde</p>
            <p className="text-gray-800">{fmtDate(item.effective_from)}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Vigencia hasta</p>
            <p className="text-gray-800">{fmtDate(item.effective_until)}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Última revisión</p>
            <p className="text-gray-800">{fmtDate(item.last_review_date)}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Estado</p>
            <Badge variant={item.is_active ? 'success' : 'secondary'} size="sm">
              {item.is_active ? 'Activo' : 'Inactivo'}
            </Badge>
          </div>
        </div>
      </div>
    </Modal>
  )
}

// ── Page ─────────────────────────────────────────────────────────────────────

export default function CsrRequirementsAdmin() {
  const [search, setSearch] = useState('')
  const [filterCustomer, setFilterCustomer] = useState('')
  const [filterSeverity, setFilterSeverity] = useState('')
  const [selected, setSelected] = useState<CsrRequirement | null>(null)

  const { data, isLoading, isError, error } = useQuery({
    queryKey: ['csr-requirements'],
    queryFn: masterApi.csrRequirements,
  })

  const items: CsrRequirement[] = (data as { items?: CsrRequirement[] } | undefined)?.items ?? []

  const customers = useMemo(() => [...new Set(items.map(r => r.customer_name))].sort(), [items])
  const severities = useMemo(() => [...new Set(items.map(r => r.severity))].sort(), [items])

  const filtered = useMemo(() => {
    let list = items
    if (search.trim()) {
      const q = search.toLowerCase()
      list = list.filter(
        r =>
          r.requirement_code.toLowerCase().includes(q) ||
          r.title.toLowerCase().includes(q) ||
          (r.norm_reference ?? '').toLowerCase().includes(q),
      )
    }
    if (filterCustomer) list = list.filter(r => r.customer_name === filterCustomer)
    if (filterSeverity) list = list.filter(r => r.severity === filterSeverity)
    return list
  }, [items, search, filterCustomer, filterSeverity])

  const hasFilters = !!(search || filterCustomer || filterSeverity)

  const clearFilters = () => {
    setSearch('')
    setFilterCustomer('')
    setFilterSeverity('')
  }

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex items-center gap-3">
        <div className="w-9 h-9 rounded-lg bg-blue-100 flex items-center justify-center flex-shrink-0">
          <ShieldCheck size={18} className="text-blue-600" />
        </div>
        <div>
          <h1 className="text-xl font-bold text-gray-800">Requisitos CSR</h1>
          <p className="text-xs text-gray-500">Customer Specific Requirements — IATF 16949 §4.3.2</p>
        </div>
        <span className="ml-auto text-xs text-gray-400">{filtered.length} / {items.length}</span>
      </div>

      {/* Filtros */}
      <div className="flex flex-wrap gap-3">
        <div className="relative flex-1 min-w-[180px]">
          <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-400" />
          <input
            className="w-full pl-8 pr-3 py-2 text-sm border border-gray-200 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-300"
            placeholder="Buscar código, título, norma..."
            value={search}
            onChange={e => setSearch(e.target.value)}
          />
        </div>

        <select
          className="text-sm border border-gray-200 rounded-lg px-3 py-2 focus:outline-none focus:ring-2 focus:ring-blue-300 bg-white"
          value={filterCustomer}
          onChange={e => setFilterCustomer(e.target.value)}
        >
          <option value="">Todos los clientes</option>
          {customers.map(c => (
            <option key={c} value={c}>{c}</option>
          ))}
        </select>

        <select
          className="text-sm border border-gray-200 rounded-lg px-3 py-2 focus:outline-none focus:ring-2 focus:ring-blue-300 bg-white"
          value={filterSeverity}
          onChange={e => setFilterSeverity(e.target.value)}
        >
          <option value="">Toda severidad</option>
          {severities.map(s => (
            <option key={s} value={s}>{s}</option>
          ))}
        </select>

        {hasFilters && (
          <button
            onClick={clearFilters}
            className="flex items-center gap-1.5 text-xs text-gray-500 hover:text-gray-700 px-3 py-2 border border-gray-200 rounded-lg transition-colors"
          >
            <X size={12} /> Limpiar
          </button>
        )}
      </div>

      {/* Tabla */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
        {isLoading ? (
          <div className="animate-pulse h-48 bg-gray-50" />
        ) : isError ? (
          <div className="py-10 text-center">
            <p className="text-sm text-red-500">Error al cargar requisitos CSR.</p>
            <p className="text-xs text-gray-400 mt-1">{String(error)}</p>
          </div>
        ) : filtered.length === 0 ? (
          <p className="py-10 text-center text-sm text-gray-400">
            {hasFilters ? 'Sin resultados para los filtros aplicados.' : 'No hay requisitos CSR activos.'}
          </p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-xs text-gray-500 uppercase tracking-wide border-b bg-gray-50/60">
                  <th className="py-2.5 px-4">Código</th>
                  <th className="py-2.5 px-4">Cliente</th>
                  <th className="py-2.5 px-4 hidden md:table-cell">Título</th>
                  <th className="py-2.5 px-4">Severidad</th>
                  <th className="py-2.5 px-4 hidden lg:table-cell">Norma</th>
                  <th className="py-2.5 px-4 hidden lg:table-cell">Vigencia desde</th>
                  <th className="py-2.5 px-4 hidden xl:table-cell">Última revisión</th>
                  <th className="py-2.5 px-3 text-right">Detalle</th>
                </tr>
              </thead>
              <tbody>
                {filtered.map(row => (
                  <tr
                    key={row.id}
                    className="border-b border-gray-50 hover:bg-blue-50/30 transition-colors cursor-pointer"
                    onClick={() => setSelected(row)}
                  >
                    <td className="py-2.5 px-4 font-mono font-semibold text-blue-700">
                      {row.requirement_code}
                    </td>
                    <td className="py-2.5 px-4 text-gray-700 whitespace-nowrap">{row.customer_name}</td>
                    <td className="py-2.5 px-4 text-gray-600 hidden md:table-cell max-w-xs truncate">{row.title}</td>
                    <td className="py-2.5 px-4">
                      <Badge variant={severityVariant(row.severity)} size="sm">{row.severity}</Badge>
                    </td>
                    <td className="py-2.5 px-4 text-gray-500 hidden lg:table-cell text-xs">{row.norm_reference ?? '—'}</td>
                    <td className="py-2.5 px-4 text-gray-500 hidden lg:table-cell text-xs whitespace-nowrap">
                      {fmtDate(row.effective_from)}
                    </td>
                    <td className="py-2.5 px-4 text-gray-500 hidden xl:table-cell text-xs whitespace-nowrap">
                      {fmtDate(row.last_review_date)}
                    </td>
                    <td className="py-2.5 px-3 text-right">
                      <button
                        onClick={e => { e.stopPropagation(); setSelected(row) }}
                        className="text-xs text-blue-600 hover:text-blue-800 font-medium hover:underline"
                      >
                        Ver
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <CsrDetailModal item={selected} onClose={() => setSelected(null)} />
    </div>
  )
}
