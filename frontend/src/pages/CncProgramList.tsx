import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import { useNavigate } from 'react-router-dom'
import { Plus, Search, Cpu, X } from 'lucide-react'
import { Button, Badge, Input } from '../components/ui'
import Table, { type Column } from '../components/ui/Table'
import { useCncPrograms, useDies } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import { cncPrograms } from '../services/api'
import type { CncProgram } from '../services/types'
import EntityLink from '../components/ui/EntityLink'
import { DropdownWithAddButton } from '../components/ui/DropdownWithAddButton'

// Status and machine type options are defined inside the component now

export default function CncProgramList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  const statusOptions = [
    { value: '', label: t('cncProgramList.all') },
    { value: 'draft', label: t('cncProgramList.draft') },
    { value: 'approved', label: t('cncProgramList.approved') },
    { value: 'active', label: t('cncProgramList.active') },
    { value: 'retired', label: t('cncProgramList.retired') },
  ]

  const machineTypeOptions = [
    { value: '', label: t('cncProgramList.allMachines') },
    { value: 'edm_wire', label: t('cncProgramList.wireEdm') },
    { value: 'cnc_mill', label: t('cncProgramList.cncMill') },
    { value: 'cnc_lathe', label: t('cncProgramList.cncLathe') },
    { value: 'subcontract', label: t('cncProgramList.subcontract') },
    { value: 'edm_sink', label: t('cncProgramList.edmSink') },
    { value: 'grinder', label: t('cncProgramList.grinder') },
    { value: 'press', label: t('cncProgramList.press') },
  ]

  const machineLabels: Record<string, string> = {
    edm_wire: t('cncProgramList.wireEdm'),
    cnc_mill: t('cncProgramList.cncMill'),
    cnc_lathe: t('cncProgramList.cncLathe'),
    subcontract: t('cncProgramList.subcontract'),
    edm_sink: t('cncProgramList.edmSink'),
    grinder: t('cncProgramList.grinder'),
    press: t('cncProgramList.press'),
  }
  const [status, setStatus] = useState('')
  const [machineType, setMachineType] = useState('')
  const [search, setSearch] = useState('')
  const [debouncedSearch, setDebouncedSearch] = useState('')
  const [page, setPage] = useState(1)
  const [showCreate, setShowCreate] = useState(false)
  const [creating, setCreating] = useState(false)
  const [createError, setCreateError] = useState('')
  const [newProg, setNewProg] = useState({
    program_number: '', die_id: '', version_id: 'v1.0',
    machine_type: 'edm_wire', cutting_strategy: '', estimated_cycle_minutes: 0,
  })
  const { data: diesData } = useDies({ page_size: 200 })

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedSearch(search), 300)
    return () => clearTimeout(timer)
  }, [search])

  const { data, isLoading } = useCncPrograms({
    page,
    status: status || undefined,
    machine_type: machineType || undefined,
    search: debouncedSearch || undefined,
  })
  // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
  const items = (() => {
    const list = (data as { items: CncProgram[] })?.items || (data as CncProgram[]) || []
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    const filtered = list.filter(c => !c.deleted_at && (!c.company_id || c.company_id === currentCompanyId))
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} registros deleted en CncProgramList`)
    }
    return filtered
  })()
  const total = (data as { total: number })?.total || 0

  const columns: Column<CncProgram>[] = [
    {
      key: 'program_number',
      label: t('cncProgramList.program'),
      className: 'font-mono font-semibold',
    },
    {
      key: 'die_number',
      label: t('cncProgramList.die'),
      render: (d) => d.die_id ? (
        <EntityLink type="die" id={d.die_id} label={d.die_number || '-'} />
      ) : (
        <span className="font-mono text-sm text-gray-400">-</span>
      ),
    },
    {
      key: 'version_id',
      label: t('cncProgramList.version'),
      render: (d) => (
        <span className="inline-flex items-center px-2 py-0.5 rounded bg-indigo-50 text-indigo-700 text-xs font-mono font-medium">
          {d.version_id}
        </span>
      ),
    },
    {
      key: 'machine_type',
      label: t('cncProgramList.machine'),
      render: (d) => (
        <div className="flex items-center gap-1.5">
          <Cpu size={14} className="text-gray-400" />
          <span className="text-sm">{machineLabels[d.machine_type] || d.machine_type}</span>
        </div>
      ),
    },
    {
      key: 'status',
      label: t('cncProgramList.status'),
      render: (d) => <Badge value={d.status} type="cnc-status" />,
    },
    {
      key: 'approved_by_name',
      label: t('cncProgramList.approvedBy'),
      render: (d) => (
        <span className="text-sm text-gray-600">{d.approved_by_name || '-'}</span>
      ),
    },
    {
      key: 'file_hash_sha256' as string,
      label: t('cncProgramList.hash'),
      render: (d) => d.file_hash_sha256 ? (
        <span className="font-mono text-xs text-gray-400" title={d.file_hash_sha256 as string}>
          {(d.file_hash_sha256 as string).slice(0, 8)}...
        </span>
      ) : (
        <span className="text-xs text-amber-500">{t('cncProgramList.noHash')}</span>
      ),
    },
  ]

  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <Cpu size={28} className="text-paver-blue" />
          <div>
            <h1 className="text-2xl font-bold text-gray-800">{t('cncProgramList.title')}</h1>
            <p className="text-sm text-gray-500">{t('cncProgramList.subtitle')} · {total} {t('cncProgramList.records')}</p>
          </div>
        </div>
        {canWrite('gmao') && (
          <Button icon={<Plus size={16} />} onClick={() => setShowCreate(true)}>{t('cncProgramList.newProgram')}</Button>
        )}
      </div>

      <div className="flex flex-col sm:flex-row gap-3">
        <div className="relative flex-1">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-400" />
          <input
            className="w-full pl-9 pr-3 py-2 text-sm border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
            placeholder={t('cncProgramList.searchPlaceholder')}
            value={search}
            onChange={e => { setSearch(e.target.value); setPage(1) }}
          />
        </div>
        <Input
          variant="select"
          options={statusOptions}
          value={status}
          onChange={e => { setStatus(e.target.value); setPage(1) }}
          className="w-full sm:w-40"
        />
        <Input
          variant="select"
          options={machineTypeOptions}
          value={machineType}
          onChange={e => { setMachineType(e.target.value); setPage(1) }}
          className="w-full sm:w-48"
        />
      </div>

      <div className="bg-white rounded-xl shadow-sm border border-gray-100">
        <Table
          columns={columns}
          data={items}
          loading={isLoading}
          onRowClick={(d) => navigate(`/cnc-programs/${d.id}`)}
          emptyMessage={t('cncProgramList.emptyMessage')}
        />
      </div>

      <div className="flex justify-center gap-2">
        <Button variant="ghost" size="sm" disabled={page <= 1} onClick={() => setPage(p => p - 1)}>{t('common.previous')}</Button>
        <span className="px-3 py-1.5 text-sm text-gray-600">{t('common.page')} {page}</span>
        <Button variant="ghost" size="sm" disabled={items.length < 20} onClick={() => setPage(p => p + 1)}>{t('common.next')}</Button>
      </div>

      {/* Modal crear programa CNC */}
      {showCreate && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
          <div className="bg-white rounded-2xl shadow-2xl w-full max-w-lg p-6 relative">
            <button onClick={() => { setShowCreate(false); setCreateError('') }} className="absolute top-4 right-4 text-gray-400 hover:text-gray-600">
              <X size={20} />
            </button>
            <h2 className="text-xl font-bold text-gray-800 mb-4">{t('cncProgramList.newCncProgram')}</h2>
            {createError && <div className="mb-3 p-2 bg-red-50 border border-red-200 text-red-600 text-sm rounded">{createError}</div>}
            <div className="space-y-3">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('cncProgramList.programNumber')} *</label>
                <input className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-paver-blue/30 focus:outline-none"
                  placeholder="CNC-001" value={newProg.program_number}
                  onChange={e => setNewProg(p => ({ ...p, program_number: e.target.value }))} />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('cncProgramList.die')} *</label>
                <DropdownWithAddButton<{ id: string; die_number: string }>
                  items={((diesData as { items?: Array<{id: string; die_number: string}> })?.items || (diesData as Array<{id: string; die_number: string}>) || [])}
                  value={newProg.die_id}
                  onChange={v => setNewProg(p => ({ ...p, die_id: v }))}
                  getOptionId={d => d.id}
                  getOptionLabel={d => d.die_number}
                  placeholder={t('cncProgramList.selectDie')}
                  backLabel="Volver al programa CNC"
                  selectClassName="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-paver-blue/30 focus:outline-none"
                />
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('cncProgramList.version')}</label>
                  <input className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-paver-blue/30 focus:outline-none"
                    value={newProg.version_id} onChange={e => setNewProg(p => ({ ...p, version_id: e.target.value }))} />
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('cncProgramList.machineType')} *</label>
                  <select className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-paver-blue/30 focus:outline-none"
                    value={newProg.machine_type} onChange={e => setNewProg(p => ({ ...p, machine_type: e.target.value }))}>
                    {machineTypeOptions.filter(o => o.value).map(o => (
                      <option key={o.value} value={o.value}>{o.label}</option>
                    ))}
                  </select>
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('cncProgramList.cuttingStrategy')}</label>
                  <input className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-paver-blue/30 focus:outline-none"
                    placeholder="roughing, finishing..." value={newProg.cutting_strategy}
                    onChange={e => setNewProg(p => ({ ...p, cutting_strategy: e.target.value }))} />
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('cncProgramList.estimatedCycle')}</label>
                  <input type="number" className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-paver-blue/30 focus:outline-none"
                    value={newProg.estimated_cycle_minutes || ''} min={0}
                    onChange={e => setNewProg(p => ({ ...p, estimated_cycle_minutes: parseInt(e.target.value) || 0 }))} />
                </div>
              </div>
            </div>
            <div className="flex justify-end gap-3 mt-6">
              <Button variant="ghost" onClick={() => { setShowCreate(false); setCreateError('') }}>{t('common.cancel')}</Button>
              <Button disabled={creating || !newProg.program_number || !newProg.die_id}
                onClick={async () => {
                  setCreating(true); setCreateError('')
                  try {
                    const res = await cncPrograms.create(newProg as Record<string, unknown>)
                    setShowCreate(false)
                    setNewProg({ program_number: '', die_id: '', version_id: 'v1.0', machine_type: 'edm_wire', cutting_strategy: '', estimated_cycle_minutes: 0 })
                    navigate(`/cnc-programs/${res.id}`)
                  } catch (err: unknown) {
                    const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
                    setCreateError(msg || t('cncProgramList.createError'))
                  } finally { setCreating(false) }
                }}>
                {creating ? t('cncProgramList.creating') : t('cncProgramList.createProgram')}
              </Button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}


