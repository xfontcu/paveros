/**
 * InterchangeabilityGroupsAdmin — PaverOS Admin
 * Lista engineering.interchangeability_groups con drawer de miembros.
 */
import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Boxes, CheckCircle2, XCircle, Users } from 'lucide-react'
import { Badge, Modal } from '../components/ui'
import { masterApi } from '../services/api'

// ── Types ────────────────────────────────────────────────────────────────────

interface InterchangeabilityGroup {
  id: string
  group_code: string
  name_es: string
  category: string | null
  min_compatibility_score: number | null
  requires_customer_approval: boolean | number
  approved_at: string | null
  members_count: number
}

interface GroupMember {
  component_def_id: string
  position_code?: string
  smart_code?: string
  name_es?: string
  joined_at?: string
  [key: string]: unknown
}

// ── Helpers ──────────────────────────────────────────────────────────────────

function fmtDate(iso: string | null): string {
  if (!iso) return '—'
  try {
    return new Date(iso).toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric' })
  } catch {
    return iso
  }
}

function fmtScore(score: number | null): string {
  if (score == null) return '—'
  return `${(score * 100).toFixed(0)}%`
}

// ── Members Drawer ────────────────────────────────────────────────────────────

function MembersDrawer({ group, onClose }: { group: InterchangeabilityGroup | null; onClose: () => void }) {
  const { data, isLoading, isError } = useQuery({
    queryKey: ['interchange-group-members', group?.id],
    queryFn: () => masterApi.interchangeabilityGroupMembers(group!.id),
    enabled: !!group,
  })

  const members: GroupMember[] = (data as { members?: GroupMember[] } | undefined)?.members ??
    (Array.isArray(data) ? (data as GroupMember[]) : [])

  if (!group) return null

  return (
    <Modal isOpen={!!group} onClose={onClose} title={`Miembros — ${group.group_code}`} size="xl">
      <div className="space-y-3">
        <div className="flex items-center gap-2 flex-wrap">
          <Badge variant="primary" size="sm">{group.name_es}</Badge>
          {group.category && <Badge variant="secondary" size="sm">{group.category}</Badge>}
          <span className="text-xs text-gray-500 ml-auto">
            {group.members_count} miembro{group.members_count !== 1 ? 's' : ''}
          </span>
        </div>

        {isLoading ? (
          <div className="animate-pulse h-32 bg-gray-50 rounded-lg" />
        ) : isError ? (
          <p className="text-sm text-red-500 py-4 text-center">Error al cargar miembros.</p>
        ) : members.length === 0 ? (
          <p className="text-sm text-gray-400 py-6 text-center">Sin componentes en este grupo.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-xs text-gray-500 uppercase tracking-wide border-b bg-gray-50/60">
                  <th className="py-2 px-3">Código</th>
                  <th className="py-2 px-3 hidden sm:table-cell">Nombre</th>
                  <th className="py-2 px-3 hidden md:table-cell">Alta en grupo</th>
                </tr>
              </thead>
              <tbody>
                {members.map((m, idx) => (
                  <tr key={m.component_def_id ?? idx} className="border-b border-gray-50 hover:bg-gray-50/50 transition-colors">
                    <td className="py-2 px-3 font-mono text-xs text-blue-700">
                      {m.position_code ?? m.smart_code ?? m.component_def_id}
                    </td>
                    <td className="py-2 px-3 text-gray-700 hidden sm:table-cell text-xs">
                      {m.name_es ?? '—'}
                    </td>
                    <td className="py-2 px-3 text-gray-500 hidden md:table-cell text-xs">
                      {fmtDate(m.joined_at as string | null)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </Modal>
  )
}

// ── Group Detail Modal ────────────────────────────────────────────────────────

function GroupDetailModal({ group, onClose }: { group: InterchangeabilityGroup | null; onClose: () => void }) {
  if (!group) return null
  const needsApproval = !!group.requires_customer_approval
  return (
    <Modal isOpen={!!group} onClose={onClose} title={`Grupo — ${group.group_code}`} size="lg">
      <div className="space-y-4">
        <div className="flex items-center gap-2 flex-wrap">
          {group.category && <Badge variant="primary" size="sm">{group.category}</Badge>}
          <Badge variant={needsApproval ? 'warning' : 'success'} size="sm">
            {needsApproval ? 'Aprobación cliente requerida' : 'Sin aprobación cliente'}
          </Badge>
        </div>

        <div className="grid grid-cols-2 gap-x-6 gap-y-3 text-sm">
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Código</p>
            <p className="font-mono font-semibold text-gray-800">{group.group_code}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Nombre</p>
            <p className="text-gray-800">{group.name_es}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Categoría</p>
            <p className="text-gray-700">{group.category ?? '—'}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Score mínimo compatibilidad</p>
            <p className="text-gray-800 font-medium">{fmtScore(group.min_compatibility_score)}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Aprobado en</p>
            <p className="text-gray-800">{fmtDate(group.approved_at)}</p>
          </div>
          <div>
            <p className="text-xs text-gray-500 uppercase tracking-wide mb-0.5">Miembros activos</p>
            <p className="text-gray-800 font-semibold">{group.members_count}</p>
          </div>
        </div>
      </div>
    </Modal>
  )
}

// ── Page ─────────────────────────────────────────────────────────────────────

export default function InterchangeabilityGroupsAdmin() {
  const [membersGroup, setMembersGroup] = useState<InterchangeabilityGroup | null>(null)
  const [detailGroup, setDetailGroup] = useState<InterchangeabilityGroup | null>(null)

  const { data, isLoading, isError, error } = useQuery({
    queryKey: ['interchangeability-groups'],
    queryFn: masterApi.interchangeabilityGroups,
  })

  const items: InterchangeabilityGroup[] = (data as { items?: InterchangeabilityGroup[] } | undefined)?.items ??
    (Array.isArray(data) ? (data as InterchangeabilityGroup[]) : [])

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex items-center gap-3">
        <div className="w-9 h-9 rounded-lg bg-indigo-100 flex items-center justify-center flex-shrink-0">
          <Boxes size={18} className="text-indigo-600" />
        </div>
        <div>
          <h1 className="text-xl font-bold text-gray-800">Grupos Intercambiabilidad</h1>
          <p className="text-xs text-gray-500">engineering.interchangeability_groups — ADR-015 Caja 15</p>
        </div>
        <span className="ml-auto text-xs text-gray-400">{items.length} grupo{items.length !== 1 ? 's' : ''}</span>
      </div>

      {/* Tabla */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
        {isLoading ? (
          <div className="animate-pulse h-48 bg-gray-50" />
        ) : isError ? (
          <div className="py-10 text-center">
            <p className="text-sm text-red-500">Error al cargar grupos.</p>
            <p className="text-xs text-gray-400 mt-1">{String(error)}</p>
          </div>
        ) : items.length === 0 ? (
          <p className="py-10 text-center text-sm text-gray-400">No hay grupos de intercambiabilidad activos.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-xs text-gray-500 uppercase tracking-wide border-b bg-gray-50/60">
                  <th className="py-2.5 px-4">Código</th>
                  <th className="py-2.5 px-4 hidden md:table-cell">Nombre</th>
                  <th className="py-2.5 px-4 hidden lg:table-cell">Categoría</th>
                  <th className="py-2.5 px-4 hidden lg:table-cell">Score mín.</th>
                  <th className="py-2.5 px-4">Aprobación cliente</th>
                  <th className="py-2.5 px-4 hidden xl:table-cell">Aprobado en</th>
                  <th className="py-2.5 px-4 text-center">Miembros</th>
                  <th className="py-2.5 px-3 text-right">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {items.map(row => {
                  const needsApproval = !!row.requires_customer_approval
                  return (
                    <tr
                      key={row.id}
                      className="border-b border-gray-50 hover:bg-indigo-50/20 transition-colors cursor-pointer"
                      onClick={() => setDetailGroup(row)}
                    >
                      <td className="py-2.5 px-4 font-mono font-semibold text-indigo-700">{row.group_code}</td>
                      <td className="py-2.5 px-4 text-gray-700 hidden md:table-cell max-w-xs truncate">{row.name_es}</td>
                      <td className="py-2.5 px-4 hidden lg:table-cell">
                        {row.category ? (
                          <Badge variant="secondary" size="sm">{row.category}</Badge>
                        ) : (
                          <span className="text-gray-400 text-xs">—</span>
                        )}
                      </td>
                      <td className="py-2.5 px-4 text-gray-700 hidden lg:table-cell text-xs font-medium">
                        {fmtScore(row.min_compatibility_score)}
                      </td>
                      <td className="py-2.5 px-4">
                        {needsApproval ? (
                          <span className="inline-flex items-center gap-1 text-xs text-amber-600">
                            <CheckCircle2 size={13} /> Sí
                          </span>
                        ) : (
                          <span className="inline-flex items-center gap-1 text-xs text-gray-400">
                            <XCircle size={13} /> No
                          </span>
                        )}
                      </td>
                      <td className="py-2.5 px-4 text-gray-500 hidden xl:table-cell text-xs whitespace-nowrap">
                        {fmtDate(row.approved_at)}
                      </td>
                      <td className="py-2.5 px-4 text-center">
                        <span className="inline-flex items-center gap-1 text-xs font-medium text-gray-700">
                          <Users size={12} className="text-gray-400" />
                          {row.members_count}
                        </span>
                      </td>
                      <td className="py-2.5 px-3 text-right">
                        <div className="flex items-center justify-end gap-2">
                          <button
                            onClick={e => { e.stopPropagation(); setMembersGroup(row) }}
                            className="text-xs text-indigo-600 hover:text-indigo-800 font-medium hover:underline"
                          >
                            Miembros
                          </button>
                          <span className="text-gray-300">|</span>
                          <button
                            onClick={e => { e.stopPropagation(); setDetailGroup(row) }}
                            className="text-xs text-blue-600 hover:text-blue-800 font-medium hover:underline"
                          >
                            Ver
                          </button>
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <GroupDetailModal group={detailGroup} onClose={() => setDetailGroup(null)} />
      <MembersDrawer group={membersGroup} onClose={() => setMembersGroup(null)} />
    </div>
  )
}
