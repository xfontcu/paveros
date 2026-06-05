/**
 * CamProgramImport - PaverBD
 * Import CAM programs from WorkNC / PEW (Hexagon Manufacturing Intelligence).
 * Allows importing CNC program metadata and linking to dies.
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { ArrowLeft, Upload, Cpu, Check, AlertTriangle } from 'lucide-react'
import { Button, Card } from '../components/ui'
import { engineeringWorkflowApi } from '../services/api'
import { useDies } from '../hooks/useApi'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'

const getMachineTypes = (t: any) => [
  { value: 'cnc_mill', label: t('camProgramImport.cnc_mill') },
  { value: 'cnc_lathe', label: t('camProgramImport.cnc_lathe') },
  { value: 'edm_wire', label: t('camProgramImport.edm_wire') },
  { value: 'edm_sink', label: t('camProgramImport.edm_sink') },
  { value: 'grinder', label: t('camProgramImport.grinder') },
  { value: 'press', label: t('camProgramImport.press') },
]

const getCamSoftwareOptions = (t: any) => [
  { value: 'worknc', label: t('camProgramImport.worknc') },
  { value: 'pew', label: t('camProgramImport.pew') },
]

interface ImportResult {
  id: string
  program_number: string
  action: 'created' | 'updated'
}

export default function CamProgramImport() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const preselectedDieId = searchParams.get('die_id') || ''

  const { data: diesData } = useDies()
  const diesList = normalizeApiList<Record<string, unknown>>(diesData)

  const [form, setForm] = useState({
    die_id: preselectedDieId,
    program_name: '',
    machine_type: 'cnc_mill',
    cam_software: 'worknc' as string,
    estimated_cycle_minutes: '',
    cutting_strategy: '',
    source_file_path: '',
    tool_list: '',
    version_id: 'v1.0',
    notes: '',
  })

  const [loading, setLoading] = useState(false)
  const [result, setResult] = useState<ImportResult | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    if (preselectedDieId) {
      setForm(f => ({ ...f, die_id: preselectedDieId }))
    }
  }, [preselectedDieId])

  const handleSubmit = async () => {
    if (!form.die_id || !form.program_name.trim()) {
      setError(t('camProgramImport.requiredDieAndName'))
      return
    }
    setLoading(true)
    setError('')
    setResult(null)
    try {
      const payload: Record<string, unknown> = {
        die_id: form.die_id,
        program_name: form.program_name.trim(),
        machine_type: form.machine_type,
        cam_software: form.cam_software,
        version_id: form.version_id || 'v1.0',
      }
      if (form.estimated_cycle_minutes) payload.estimated_cycle_minutes = Number(form.estimated_cycle_minutes)
      if (form.cutting_strategy) payload.cutting_strategy = form.cutting_strategy
      if (form.source_file_path) payload.source_file_path = form.source_file_path
      if (form.tool_list.trim()) payload.tool_list = form.tool_list.split(',').map(t => t.trim()).filter(Boolean)
      if (form.notes) payload.notes = form.notes

      const res = await engineeringWorkflowApi.importCamProgram(payload) as ImportResult
      setResult(res)
    } catch (e: unknown) {
      const msg = e instanceof Error ? e.message : t('camProgramImport.importError')
      setError(msg)
    } finally {
      setLoading(false)
    }
  }

  const machineTypes = getMachineTypes(t)
  const camSoftwareOptions = getCamSoftwareOptions(t)
  const camPrograms = useCamProgramsByDie(form.die_id)

  return (
    <div className="space-y-4 max-w-3xl mx-auto">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate(-1)}>
          <ArrowLeft size={16} /> {t('common.back')}
        </Button>
        <Cpu size={24} className="text-paver-blue" />
        <h1 className="text-2xl font-bold text-gray-800">{t('camProgramImport.title')}</h1>
      </div>

      <p className="text-sm text-gray-600 dark:text-gray-300">
        {t('camProgramImport.subtitle')}
      </p>

      {/* Form */}
      <Card title={t('camProgramImport.cardTitle')} icon={<Upload size={18} />}>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.dieLabel')}</label>
            {diesList.length === 0 ? (
              <EmptyDropdownNotice entity="troqueles" masterPath="/dies" hint="Crea troqueles antes de importar programas CAM" />
            ) : (
              <select
                className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
                value={form.die_id}
                onChange={e => setForm(f => ({ ...f, die_id: e.target.value }))}
              >
                <option value="">{t('camProgramImport.selectDiePlaceholder')}</option>
                {diesList.map(d => (
                  <option key={String(d.id)} value={String(d.id)}>
                    {String(d.die_number || d.id)}
                  </option>
                ))}
              </select>
            )}
          </div>

          <div>
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.camSoftwareLabel')}</label>
            <select
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              value={form.cam_software}
              onChange={e => setForm(f => ({ ...f, cam_software: e.target.value }))}
            >
              {camSoftwareOptions.map(o => (
                <option key={o.value} value={o.value}>{o.label}</option>
              ))}
            </select>
          </div>

          <div>
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.programNameLabel')}</label>
            <input
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              value={form.program_name}
              onChange={e => setForm(f => ({ ...f, program_name: e.target.value }))}
              placeholder={t('camProgramImport.programNamePlaceholder')}
            />
          </div>

          <div>
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.machineTypeLabel')}</label>
            <select
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              value={form.machine_type}
              onChange={e => setForm(f => ({ ...f, machine_type: e.target.value }))}
            >
              {machineTypes.map(m => (
                <option key={m.value} value={m.value}>{m.label}</option>
              ))}
            </select>
          </div>

          <div>
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.cyclTimeLabel')}</label>
            <input
              type="number"
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              value={form.estimated_cycle_minutes}
              onChange={e => setForm(f => ({ ...f, estimated_cycle_minutes: e.target.value }))}
              placeholder={t('camProgramImport.cyclTimePlaceholder')}
            />
          </div>

          <div>
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.versionLabel')}</label>
            <input
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              value={form.version_id}
              onChange={e => setForm(f => ({ ...f, version_id: e.target.value }))}
              placeholder={t('camProgramImport.versionPlaceholder')}
            />
          </div>

          <div>
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.cuttingStrategyLabel')}</label>
            <input
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              value={form.cutting_strategy}
              onChange={e => setForm(f => ({ ...f, cutting_strategy: e.target.value }))}
              placeholder={t('camProgramImport.cuttingStrategyPlaceholder')}
            />
          </div>

          <div>
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.sourceFilePathLabel')}</label>
            <input
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              value={form.source_file_path}
              onChange={e => setForm(f => ({ ...f, source_file_path: e.target.value }))}
              placeholder={t('camProgramImport.sourceFilePathPlaceholder')}
            />
          </div>

          <div className="md:col-span-2">
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.toolListLabel')}</label>
            <input
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              value={form.tool_list}
              onChange={e => setForm(f => ({ ...f, tool_list: e.target.value }))}
              placeholder={t('camProgramImport.toolListPlaceholder')}
            />
          </div>

          <div className="md:col-span-2">
            <label className="text-sm text-gray-600 block mb-1">{t('camProgramImport.notesLabel')}</label>
            <textarea
              className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              rows={2}
              value={form.notes}
              onChange={e => setForm(f => ({ ...f, notes: e.target.value }))}
            />
          </div>
        </div>

        {error && (
          <div className="mt-4 p-3 bg-red-50 border border-red-200 rounded-lg flex items-center gap-2 text-sm text-red-700">
            <AlertTriangle size={16} /> {error}
          </div>
        )}

        {result && (
          <div className="mt-4 p-3 bg-green-50 border border-green-200 rounded-lg flex items-center gap-2 text-sm text-green-700">
            <Check size={16} />
            {t(`camProgramImport.${result.action === 'created' ? 'programCreated' : 'programUpdated'}`)} <span className="font-mono font-medium">{result.program_number}</span>
          </div>
        )}

        <div className="mt-4 flex gap-2 justify-end">
          <Button variant="ghost" size="sm" onClick={() => navigate(-1)}>{t('common.cancel')}</Button>
          <Button
            variant="primary"
            size="sm"
            icon={<Upload size={14} />}
            loading={loading}
            disabled={!form.die_id || !form.program_name.trim()}
            onClick={handleSubmit}
          >
            {t('camProgramImport.importButton')}
          </Button>
        </div>
      </Card>

      {/* Existing CAM programs for selected die */}
      {form.die_id && camPrograms.length > 0 && (
        <Card title={t('camProgramImport.existingPrograms', { count: camPrograms.length })} icon={<Cpu size={18} />}>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-200">
                  <th className="py-2 px-2 text-left text-gray-600 dark:text-gray-300 text-xs font-medium">{t('camProgramImport.programCol')}</th>
                  <th className="py-2 px-2 text-left text-gray-600 dark:text-gray-300 text-xs font-medium">{t('camProgramImport.softwareCol')}</th>
                  <th className="py-2 px-2 text-left text-gray-600 dark:text-gray-300 text-xs font-medium">{t('camProgramImport.machineCol')}</th>
                  <th className="py-2 px-2 text-right text-gray-600 dark:text-gray-300 text-xs font-medium">Ciclo (min)</th>
                  <th className="py-2 px-2 text-left text-gray-600 dark:text-gray-300 text-xs font-medium">{t('camProgramImport.statusCol')}</th>
                </tr>
              </thead>
              <tbody>
                {camPrograms.map(p => (
                  <tr key={String(p.id)} className="border-b border-gray-50 hover:bg-gray-50/50">
                    <td className="py-2 px-2 font-mono text-xs">{String(p.program_number)}</td>
                    <td className="py-2 px-2 text-xs">
                      <span className="px-1.5 py-0.5 rounded bg-blue-50 text-blue-700 text-[10px] font-medium uppercase">
                        {String(p.cam_software || 'manual')}
                      </span>
                    </td>
                    <td className="py-2 px-2 text-xs text-gray-600">{String(p.machine_type)}</td>
                    <td className="py-2 px-2 text-right font-mono text-xs">{p.estimated_cycle_minutes != null ? Number(p.estimated_cycle_minutes).toFixed(0) : '-'}</td>
                    <td className="py-2 px-2 text-xs">{String(p.status)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </Card>
      )}
    </div>
  )
}

// Small hook to fetch CAM programs by die
function useCamProgramsByDie(dieId: string): Array<Record<string, unknown>> {
  const [programs, setPrograms] = useState<Array<Record<string, unknown>>>([])
  useEffect(() => {
    if (!dieId) { setPrograms([]); return }
    engineeringWorkflowApi.camProgramsByDie(dieId)
      .then((res: unknown) => {
        const data = res as { items?: unknown[] }
        setPrograms((data?.items || []) as Array<Record<string, unknown>>)
      })
      .catch(() => setPrograms([]))
  }, [dieId])
  return programs
}
