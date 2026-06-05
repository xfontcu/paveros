/**
 * WireEdmCalculator - PaverBD
 * Calculadora de tiempos y costes de mecanizado per electroerosio de fil (Wire EDM).
 * TODO ZeroTyping: machines/materials selects son opcionales (calculadora funciona sin preset) — no bloqueantes
 *
 * Paleta corporativa Paver:
 *   paver-blue (#1e3a5f) — fons seccions, headers
 *   paver-gold (#d4a843) — accents, totals, CTA primari
 *   paver-dark (#0f1923) — modal backdrops
 *   bg-white / bg-slate-50 — fons formulari (light theme coherent amb MainLayout bg-gray-50)
 *   text-slate-700/800/900 — text principal (contrast WCAG AA)
 *   border-slate-200 — separadors suaus
 *
 * Expertos: Rol 26 (Mecanitzacio), Rol 46 (Ergonomia Visual), Rol 30 (Organitzacio).
 */
import { useState, useMemo, useCallback, useEffect, useRef } from 'react'
import { logger } from '../utils/logger'
import { Zap, Save, RotateCcw, Trash2, Settings, X, Edit3, Upload, FileText, CheckCircle, AlertCircle, Loader2, ArrowRight, Plus, Copy } from 'lucide-react'
import {
  useWireEdmCalculations,
  useWireEdmMaterials,
  useWireEdmMachines,
  useWireEdmPresets,
  useCreateWireEdmCalc,
  useDeleteWireEdmCalc,
  useWireEdmMachineSpeeds,
  useUpdateWireEdmMachineSpeeds,
  useInterpolateSpeed,
  useAnalyzeWireEdmFiles,
} from '../hooks/useApi'
import { normalizeApiList } from '../utils/normalizeApiList'
import { safeCast } from '../utils/typeAdapters'
import clsx from 'clsx'

// ---- Types ----
interface WireEdmMaterial { id: string; name: string; density_kg_m3: number }
interface WireEdmMachine { id: string; name: string; rate_eur_h: number }
interface WireEdmPreset {
  id: string; name: string; description: string; speed_mm2_min: number; material_group: string
  steel_grade?: string | null; hardness_hrc_min?: number | null; hardness_hrc_max?: number | null
  speed_rough_mm2_min?: number | null; speed_skim_mm2_min?: number | null
  wire_diameter_mm?: number | null; num_passes_typical?: number | null; source?: string | null
}
interface WireEdmCalcRecord {
  id: string; name: string; die_reference: string | null; component_reference: string | null
  material_name: string; height_mm: number; perimeter_mm: number
  cut_area_mm2: number; cut_time_min: number; total_time_min: number
  material_cost_eur: number; machine_cost_eur: number; total_cost_eur: number
  created_at: string
}

// ---- Helpers ----
const fmt = (v: number | null | undefined, d = 2): string =>
  v != null && !isNaN(v) ? Number(v).toFixed(d) : '—'

const fmtTime = (min: number | null | undefined): string => {
  if (min == null || min <= 0 || isNaN(min)) return '—'
  const m = Math.round(min)
  if (m < 60) return `${m} min`
  return `${Math.floor(m / 60)}h ${m % 60 > 0 ? `${m % 60}min` : ''}`
}

// ---- Geometry cut row (one per contour to cut) ----
interface CutRow {
  id: number               // auto-increment for React key
  vista: number            // estacada/setup number (1, 2, 3...)
  description: string      // e.g. "Perfil exterior", "Forat interior 1"
  height_mm: number        // cut height for this contour
  perimeter_mm: number     // perimeter of this contour
  wireEntry_mm: number     // wire entry distance for this start
}

let _cutRowId = 1
const newCutRow = (vista: number): CutRow => ({
  id: _cutRowId++, vista, description: '', height_mm: 0, perimeter_mm: 0, wireEntry_mm: 6,
})

// ---- Form state ----
interface FormState {
  name: string; dieRef: string; componentRef: string
  materialId: string; materialName: string; density: number; materialPrice: number
  weightOverride: number | null; length: number | null; width: number | null
  volumeFromFile: number | null  // mm³ real del archivo STEP/WKF (para peso exacto)
  presetId: string; speed: number; speedDesc: string
  machineId: string; machineName: string; machineRate: number
  setupTime: number; threadingTime: number; wasteFactor: number
  cuts: CutRow[]
}

const INIT: FormState = {
  name: '', dieRef: '', componentRef: '',
  materialId: '', materialName: '', density: 7850, materialPrice: 0,
  weightOverride: null, length: null, width: null, volumeFromFile: null,
  presetId: '', speed: 0, speedDesc: '',
  machineId: '', machineName: '', machineRate: 0,
  setupTime: 15, threadingTime: 3, wasteFactor: 1.8,
  cuts: [newCutRow(1)],
}

// ---- Compact input (light theme) ----
const Inp = ({ label, value, onChange, type = 'text', required, accent, unit, placeholder, step, min, className = '' }: {
  label: string; value: string | number; onChange: (v: string) => void
  type?: string; required?: boolean; accent?: boolean; unit?: string; placeholder?: string
  step?: string; min?: string; className?: string
}) => (
  <div className={className}>
    <label className="block text-[11px] text-slate-500 mb-0.5 truncate">
      {label}{required && <span className="text-red-500 ml-0.5">*</span>}
    </label>
    <div className="relative">
      <input
        type={type} value={value} onChange={e => onChange(e.target.value)}
        placeholder={placeholder} step={step} min={min} required={required}
        className={clsx(
          'w-full bg-white border rounded px-2 py-1.5 text-sm text-slate-800 focus:outline-none focus:ring-1',
          accent
            ? 'border-paver-gold/50 focus:border-paver-gold focus:ring-paver-gold/30 font-semibold'
            : 'border-slate-200 focus:border-paver-blue focus:ring-paver-blue/20',
          unit && 'pr-12'
        )}
      />
      {unit && <span className="absolute right-2 top-1/2 -translate-y-1/2 text-slate-400 text-[10px]">{unit}</span>}
    </div>
  </div>
)

const Sel = ({ label, value, onChange, children, extra }: {
  label: string; value: string; onChange: (v: string) => void; children: React.ReactNode; extra?: React.ReactNode
}) => (
  <div>
    <label className="block text-[11px] text-slate-500 mb-0.5 truncate">{label}</label>
    <div className="flex gap-1 items-center">
      <select value={value} onChange={e => onChange(e.target.value)}
        className="flex-1 bg-white border border-slate-200 text-slate-800 rounded px-2 py-1.5 text-sm appearance-none focus:outline-none focus:border-paver-blue focus:ring-1 focus:ring-paver-blue/20"
      >
        {children}
      </select>
      {extra}
    </div>
  </div>
)

// ---- Speed Table Modal ----
interface SpeedRow { height_mm: number; cut: number | null; pass1: number | null; pass2: number | null; pass3: number | null; cut2pass: number | null }
const HEIGHTS = [5, 10, 15, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120, 130, 150]

function SpeedTableModal({ machineId, machineName, onClose }: { machineId: string; machineName: string; onClose: () => void }) {
  const { data: raw } = useWireEdmMachineSpeeds(machineId)
  const update = useUpdateWireEdmMachineSpeeds()
  const [rows, setRows] = useState<SpeedRow[]>([])

  useEffect(() => {
    const map = new Map<number, SpeedRow>()
    HEIGHTS.forEach(h => map.set(h, { height_mm: h, cut: null, pass1: null, pass2: null, pass3: null, cut2pass: null }))
    if (raw && Array.isArray(raw)) {
      (raw as SpeedRow[]).forEach(r => map.set(r.height_mm, { ...r }))
    }
    setRows(HEIGHTS.map(h => map.get(h)!))
  }, [raw])

  const cell = (i: number, f: keyof SpeedRow, v: string) =>
    setRows(p => { const c = [...p]; c[i] = { ...c[i], [f]: v ? Number(v) : null }; return c })

  const cols: { key: keyof SpeedRow; label: string }[] = [
    { key: 'cut', label: 'Corte' }, { key: 'pass1', label: '+1 Rep' },
    { key: 'pass2', label: '+2 Rep' }, { key: 'pass3', label: '+3 Rep' },
    { key: 'cut2pass', label: 'C+2R' },
  ]

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-paver-dark/70" onClick={onClose}>
      <div className="bg-white border border-slate-200 rounded-xl shadow-2xl w-[700px] max-h-[85vh] overflow-auto" onClick={e => e.stopPropagation()}>
        <div className="flex items-center justify-between px-4 py-2.5 border-b border-slate-200 bg-paver-blue">
          <h3 className="text-white font-bold text-sm">Velocitats — {machineName}</h3>
          <button onClick={onClose} className="text-white/60 hover:text-white"><X size={16} /></button>
        </div>
        <div className="p-3">
          <table className="w-full text-xs">
            <thead>
              <tr className="border-b border-slate-200">
                <th className="text-left px-1.5 py-1.5 text-slate-500 w-16 font-medium">Alt. mm</th>
                {cols.map(c => <th key={c.key} className="text-center px-1 py-1.5 text-slate-500 font-medium">{c.label}</th>)}
              </tr>
            </thead>
            <tbody>
              {rows.map((r, i) => (
                <tr key={r.height_mm} className={clsx('border-b border-slate-100', i % 2 === 0 && 'bg-slate-50/50')}>
                  <td className="px-1.5 py-1 text-paver-blue font-mono font-bold">{r.height_mm}</td>
                  {cols.map(c => (
                    <td key={c.key} className="px-0.5 py-0.5">
                      <input type="number" value={r[c.key] ?? ''} onChange={e => cell(i, c.key, e.target.value)}
                        step="1" min="0"
                        className="w-full bg-white border border-slate-200 text-slate-700 rounded px-1 py-0.5 text-xs text-center focus:outline-none focus:border-paver-blue focus:ring-1 focus:ring-paver-blue/20" />
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
          <p className="text-slate-400 text-[10px] mt-2 italic">Unitats: mm²/min</p>
        </div>
        <div className="flex justify-end gap-2 px-4 py-2.5 border-t border-slate-200 bg-slate-50">
          <button onClick={onClose} className="px-3 py-1.5 text-xs text-slate-500 hover:text-slate-700 rounded border border-slate-300 bg-white">Tancar</button>
          <button onClick={async () => { await update.mutateAsync({ machineId, data: safeCast<Record<string, unknown>[]>(rows) }); onClose() }}
            disabled={update.isPending}
            className="px-3 py-1.5 text-xs text-white bg-paver-blue hover:bg-paver-blue/90 rounded font-medium disabled:opacity-50">
            {update.isPending ? 'Guardant...' : 'Guardar'}
          </button>
        </div>
      </div>
    </div>
  )
}

// ---- File Analysis types ----
interface FileAnalysisResult {
  filename: string
  status: 'completed' | 'partial' | 'failed' | 'error' | 'pending'
  bbox_length_mm: number | null
  bbox_width_mm: number | null
  bbox_height_mm: number | null
  total_volume_mm3: number | null
  total_surface_area_mm2: number | null
  num_holes: number
  num_faces: number
  num_edges: number
  die_reference: string | null
  estimated_perimeter_mm: number | null
  perimeter_source?: 'strip_study_tag' | '2d_entities' | 'bbox_estimate' | null
  engine: string
  analysis_duration_ms?: number
  error?: string
  warning?: string
  holes?: { diameter_mm: number; type: string }[]
}

// ---- Machine Speed Summary Row (for machine panel) ----
function MachineSpeedSummaryRow({ machine, onEditSpeeds }: { machine: WireEdmMachine; onEditSpeeds: () => void }) {
  const { data: raw } = useWireEdmMachineSpeeds(machine.id)
  const speeds = useMemo(() => {
    if (!raw || !Array.isArray(raw)) return []
    return (raw as { height_mm: number; speed_cut_mm2_min: number | null; speed_cut2pass_mm2_min: number | null }[])
      .sort((a, b) => a.height_mm - b.height_mm)
  }, [raw])

  const filledCount = useMemo(() =>
    speeds.filter(s => s.speed_cut_mm2_min != null || s.speed_cut2pass_mm2_min != null).length
  , [speeds])

  return (
    <div className="flex items-center justify-between px-4 py-3 hover:bg-slate-50 transition-colors">
      <div className="flex-1 min-w-0">
        <div className="flex items-center gap-2 mb-0.5">
          <Zap size={13} className="text-paver-gold flex-shrink-0" />
          <span className="text-slate-800 text-sm font-semibold">{machine.name}</span>
          {machine.rate_eur_h > 0 && <span className="text-slate-400 text-[11px]">{machine.rate_eur_h} €/h</span>}
        </div>
        <div className="flex items-center gap-3 text-[11px] ml-5">
          <span className="text-slate-500">
            Velocitats: <span className={clsx('font-mono font-semibold', filledCount > 0 ? 'text-paver-green' : 'text-paver-red/70')}>
              {filledCount}/{speeds.length || 16}
            </span>
          </span>
          {filledCount > 0 && speeds.length > 0 && (
            <span className="text-slate-400 font-mono">
              {speeds.filter(s => s.speed_cut2pass_mm2_min != null).slice(0, 3).map(s =>
                `${s.height_mm}mm→${s.speed_cut2pass_mm2_min}`
              ).join(' | ')}
              {filledCount > 3 && ' ...'}
            </span>
          )}
          {filledCount === 0 && (
            <span className="text-paver-orange text-[10px]">Sense velocitats — fes clic per configurar</span>
          )}
        </div>
      </div>
      <button onClick={onEditSpeeds}
        className="flex items-center gap-1.5 px-3 py-1.5 text-xs text-paver-blue border border-paver-blue/30 hover:bg-paver-blue/5 rounded font-medium flex-shrink-0 transition-colors">
        <Settings size={12} /> Editar
      </button>
    </div>
  )
}

// ════════════════════════════════════════════════════════════════
// MAIN COMPONENT
// ════════════════════════════════════════════════════════════════
export default function WireEdmCalculator() {
  const [form, setForm] = useState<FormState>({ ...INIT })
  const [editId, setEditId] = useState<string | null>(null)
  const [showSpeedTable, setShowSpeedTable] = useState(false)
  const [speedTableMachineId, setSpeedTableMachineId] = useState<string | null>(null)
  const [speedTableMachineName, setSpeedTableMachineName] = useState('')
  const [showMachinePanel, setShowMachinePanel] = useState(false)
  const [showFileAnalysis, setShowFileAnalysis] = useState(false)
  const [fileAnalyses, setFileAnalyses] = useState<FileAnalysisResult[]>([])
  const fileInputRef = useRef<HTMLInputElement>(null)

  // API data
  const { data: calcsRaw } = useWireEdmCalculations()
  const calcs = useMemo(() => normalizeApiList<WireEdmCalcRecord>(calcsRaw), [calcsRaw])
  const { data: matsRaw } = useWireEdmMaterials()
  const materials = useMemo(() => normalizeApiList<WireEdmMaterial>(matsRaw), [matsRaw])
  const { data: machRaw } = useWireEdmMachines()
  const machines = useMemo(() => normalizeApiList<WireEdmMachine>(machRaw), [machRaw])
  const { data: presRaw } = useWireEdmPresets()
  const presets = useMemo(() => normalizeApiList<WireEdmPreset>(presRaw), [presRaw])

  const createCalc = useCreateWireEdmCalc()
  const deleteCalc = useDeleteWireEdmCalc()
  const analyzeFiles = useAnalyzeWireEdmFiles()

  // Speed interpolation — use max height from cuts for table lookup
  const maxCutHeight = useMemo(() => Math.max(...form.cuts.map(c => c.height_mm || 0), 0), [form.cuts])
  const { data: interpData } = useInterpolateSpeed(form.machineId || null, maxCutHeight, 'cut2pass')
  const [speedFromTable, setSpeedFromTable] = useState(false)

  useEffect(() => {
    if (interpData && typeof interpData === 'object' && 'speed' in interpData) {
      const d = interpData as { speed: number; interpolated: boolean }
      if (d.speed > 0) { setForm(p => ({ ...p, speed: d.speed })); setSpeedFromTable(true) }
    }
  }, [interpData])

  // Field helpers
  const sf = useCallback(<K extends keyof FormState>(k: K, v: FormState[K]) => setForm(p => ({ ...p, [k]: v })), [])

  const onMaterial = useCallback((id: string) => {
    const m = materials.find(x => x.id === id)
    setForm(p => ({ ...p, materialId: id, materialName: m?.name ?? p.materialName, density: m?.density_kg_m3 ?? p.density }))
  }, [materials])

  const onMachine = useCallback((id: string) => {
    const m = machines.find(x => x.id === id)
    setForm(p => ({ ...p, machineId: id, machineName: m?.name ?? '', machineRate: m?.rate_eur_h ?? p.machineRate }))
  }, [machines])

  const onPreset = useCallback((id: string) => {
    const p = presets.find(x => x.id === id)
    if (!p) { setForm(f => ({ ...f, presetId: id })); return }
    // Build enriched speed description from Meusburger data
    const hrcStr = p.hardness_hrc_min && p.hardness_hrc_max
      ? ` ${p.hardness_hrc_min}-${p.hardness_hrc_max}HRC`
      : ''
    const gradeStr = p.steel_grade ? `[${p.steel_grade}] ` : ''
    const roughStr = p.speed_rough_mm2_min ? ` | Desbaste: ${p.speed_rough_mm2_min}mm²/min` : ''
    const skimStr = p.speed_skim_mm2_min ? ` | Repaso: ${p.speed_skim_mm2_min}mm²/min` : ''
    const passStr = p.num_passes_typical ? ` | ${p.num_passes_typical} pasades` : ''
    const autoDesc = `${gradeStr}${hrcStr}${roughStr}${skimStr}${passStr}`.trim() || p.description || ''
    setForm(f => ({
      ...f, presetId: id,
      speed: p.speed_mm2_min ?? f.speed,
      speedDesc: p.description ? `${p.name}${hrcStr}${roughStr}${skimStr}` : autoDesc,
    }))
  }, [presets])

  // ---- Cut row helpers ----
  const addCutRow = useCallback((vista?: number) => {
    setForm(p => {
      const v = vista ?? (p.cuts.length > 0 ? p.cuts[p.cuts.length - 1].vista : 1)
      return { ...p, cuts: [...p.cuts, newCutRow(v)] }
    })
  }, [])

  const addVista = useCallback(() => {
    setForm(p => {
      const maxVista = p.cuts.reduce((mx, c) => Math.max(mx, c.vista), 0)
      return { ...p, cuts: [...p.cuts, newCutRow(maxVista + 1)] }
    })
  }, [])

  const removeCutRow = useCallback((id: number) => {
    setForm(p => ({ ...p, cuts: p.cuts.length > 1 ? p.cuts.filter(c => c.id !== id) : p.cuts }))
  }, [])

  const updateCutRow = useCallback(<K extends keyof CutRow>(id: number, field: K, value: CutRow[K]) => {
    setForm(p => ({ ...p, cuts: p.cuts.map(c => c.id === id ? { ...c, [field]: value } : c) }))
  }, [])

  const duplicateCutRow = useCallback((row: CutRow) => {
    setForm(p => ({ ...p, cuts: [...p.cuts, { ...row, id: _cutRowId++, description: row.description ? `${row.description} (copia)` : '' }] }))
  }, [])

  // ---- Real-time calc ----
  const r = useMemo(() => {
    const spd = form.speed || 0, wf = form.wasteFactor ?? 1.8
    const cuts = form.cuts.filter(c => c.height_mm > 0 || c.perimeter_mm > 0)

    // Per-cut calculations
    const cutDetails = cuts.map(c => {
      const effPer = c.perimeter_mm + c.wireEntry_mm
      const area = effPer * c.height_mm
      const tCut = spd > 0 ? area / spd : 0
      return { ...c, effPer, area, tCut }
    })

    // Aggregates
    const totalArea = cutDetails.reduce((s, c) => s + c.area, 0)
    const totalCutTime = cutDetails.reduce((s, c) => s + c.tCut, 0)
    const totalPerimeter = cuts.reduce((s, c) => s + c.perimeter_mm, 0)
    const numStarts = cuts.length  // each cut = 1 wire threading
    const numVistas = new Set(cuts.map(c => c.vista)).size

    // Threading = 1 per geometry, Setup = 1 per vista change
    const tThread = numStarts * form.threadingTime
    const tSetup = numVistas * form.setupTime
    const tTotal = totalCutTime + tThread + tSetup

    // Weight: prefer real volume from file, fallback to bbox approximation
    const maxH = Math.max(...form.cuts.map(c => c.height_mm || 0), 0)
    let autoW: number | null = null
    if (form.volumeFromFile && form.density) {
      // Volumen real del archivo STEP/WKF → peso exacto
      autoW = (form.volumeFromFile * form.density) / 1e9
    } else if (form.length && form.width && maxH && form.density) {
      // Fallback: aproximacion bbox rectangular
      autoW = (form.length * form.width * maxH * form.density) / 1e9
    }
    const baseW = form.weightOverride ?? autoW

    const matW = (baseW ?? 0) * wf
    const cMat = matW * form.materialPrice
    const cMach = (tTotal / 60) * form.machineRate

    return {
      cutDetails, totalArea, totalCutTime, totalPerimeter, numStarts, numVistas,
      tThread, tSetup, tTotal,
      cMat, cMach, cTotal: cMat + cMach,
      baseW, matW, wf, spd, maxH,
    }
  }, [form])

  // Save — flatten multi-cut into single record (aggregated totals)
  const handleSave = useCallback(async () => {
    if (!form.name || r.totalArea <= 0) return
    await createCalc.mutateAsync({
      id: editId ?? undefined, name: form.name,
      die_reference: form.dieRef || null, component_reference: form.componentRef || null,
      material_name: form.materialName, density_kg_m3: form.density,
      material_price_eur_kg: form.materialPrice, weight_kg: r.baseW,
      length_mm: form.length, width_mm: form.width,
      height_mm: r.maxH,
      perimeter_mm: r.totalPerimeter, starts: r.numStarts, speed_mm2_min: form.speed,
      speed_description: form.speedDesc, machine_rate_eur_h: form.machineRate,
      setup_time_min: r.tSetup, threading_time_min: r.tThread,
      cut_area_mm2: r.totalArea, cut_time_min: r.totalCutTime, total_time_min: r.tTotal,
      material_cost_eur: r.cMat, machine_cost_eur: r.cMach, total_cost_eur: r.cTotal,
    })
    setEditId(null)
  }, [form, editId, r, createCalc])

  const handleLoad = useCallback((c: WireEdmCalcRecord) => {
    setEditId(c.id)
    const row = newCutRow(1)
    row.height_mm = c.height_mm; row.perimeter_mm = c.perimeter_mm
    setForm({ ...INIT, name: c.name, dieRef: c.die_reference ?? '', componentRef: c.component_reference ?? '',
      materialName: c.material_name, cuts: [row] })
  }, [])

  // File analysis handlers
  const handleFileSelect = useCallback(async (e: React.ChangeEvent<HTMLInputElement>) => {
    const selectedFiles = e.target.files
    if (!selectedFiles || selectedFiles.length === 0) return
    const fileList = Array.from(selectedFiles)
    setShowFileAnalysis(true)
    // Mostrar placeholder mientras analiza
    setFileAnalyses(fileList.map(f => ({
      filename: f.name, status: 'pending' as const,
      bbox_length_mm: null, bbox_width_mm: null, bbox_height_mm: null,
      total_volume_mm3: null, total_surface_area_mm2: null,
      num_holes: 0, num_faces: 0, num_edges: 0,
      die_reference: null, estimated_perimeter_mm: null, engine: 'analyzing',
    })))
    try {
      const result = await analyzeFiles.mutateAsync(fileList)
      if (result?.analyses && result.analyses.length > 0) {
        setFileAnalyses(result.analyses)
      } else {
        // Respuesta vacía — mostrar error genérico
        setFileAnalyses(fileList.map(f => ({
          filename: f.name, status: 'error' as const,
          bbox_length_mm: null, bbox_width_mm: null, bbox_height_mm: null,
          total_volume_mm3: null, total_surface_area_mm2: null,
          num_holes: 0, num_faces: 0, num_edges: 0,
          die_reference: null, estimated_perimeter_mm: null, engine: 'none',
          error: 'El servidor no ha retornat resultats. Comprova la consola del backend.',
        })))
      }
    } catch (err: unknown) {
      logger.error('Error analyzing files:', err)
      const msg = err instanceof Error ? err.message : String(err)
      setFileAnalyses(fileList.map(f => ({
        filename: f.name, status: 'error' as const,
        bbox_length_mm: null, bbox_width_mm: null, bbox_height_mm: null,
        total_volume_mm3: null, total_surface_area_mm2: null,
        num_holes: 0, num_faces: 0, num_edges: 0,
        die_reference: null, estimated_perimeter_mm: null, engine: 'none',
        error: `Error de connexio: ${msg.slice(0, 200)}`,
      })))
    }
    if (fileInputRef.current) fileInputRef.current.value = ''
  }, [analyzeFiles])

  const handleApplyAnalysis = useCallback((a: FileAnalysisResult) => {
    setForm(prev => {
      // Apply analysis to first cut row, or add a new one
      const row = prev.cuts.length > 0 && prev.cuts[0].height_mm === 0 && prev.cuts[0].perimeter_mm === 0
        ? { ...prev.cuts[0], height_mm: a.bbox_height_mm || 0, perimeter_mm: a.estimated_perimeter_mm || 0 }
        : { ...newCutRow(prev.cuts.length > 0 ? prev.cuts[prev.cuts.length - 1].vista : 1), height_mm: a.bbox_height_mm || 0, perimeter_mm: a.estimated_perimeter_mm || 0 }
      const cuts = prev.cuts[0]?.height_mm === 0 && prev.cuts[0]?.perimeter_mm === 0
        ? [row, ...prev.cuts.slice(1)]
        : [...prev.cuts, row]
      return {
        ...prev, cuts,
        name: prev.name || a.filename.replace(/\.(step|stp|iges|igs|wkf)$/i, ''),
        dieRef: a.die_reference || prev.dieRef,
        length: a.bbox_length_mm || prev.length,
        width: a.bbox_width_mm || prev.width,
        volumeFromFile: a.total_volume_mm3 || prev.volumeFromFile,
      }
    })
  }, [])

  const openSpeedTable = useCallback((machineId: string, machineName: string) => {
    setSpeedTableMachineId(machineId)
    setSpeedTableMachineName(machineName)
    setShowSpeedTable(true)
  }, [])

  // Preset groups
  const presetGroups = useMemo(() => {
    const g: Record<string, WireEdmPreset[]> = {}
    presets.forEach(p => { const k = p.material_group || 'other'; if (!g[k]) g[k] = []; g[k].push(p) })
    return g
  }, [presets])

  return (
    <div className="space-y-4 max-w-[1400px]">
      {/* ═══ HEADER ═══ */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className="p-2 bg-paver-blue rounded-lg">
            <Zap className="text-paver-gold" size={20} />
          </div>
          <div>
            <h1 className="text-lg font-bold text-slate-800">Calculadora EDM Hilo</h1>
            <p className="text-[11px] text-slate-400">Temps i costos de tall per electroerosio de fil</p>
          </div>
        </div>
        <div className="flex items-center gap-2">
          <button onClick={() => setShowMachinePanel(!showMachinePanel)}
            className={clsx(
              'flex items-center gap-1.5 px-3 py-1.5 text-sm border rounded-lg transition-colors font-medium',
              showMachinePanel
                ? 'text-white bg-paver-blue border-paver-blue'
                : 'text-paver-blue border-paver-blue/30 hover:bg-paver-blue/5'
            )}>
            <Settings size={14} /> Maquines
          </button>
          <input ref={fileInputRef} type="file" multiple accept=".step,.stp,.iges,.igs,.wkf"
            onChange={handleFileSelect} className="hidden" />
          <button onClick={() => fileInputRef.current?.click()}
            disabled={analyzeFiles.isPending}
            className="flex items-center gap-1.5 px-3 py-1.5 text-sm text-paver-blue border border-paver-blue/30 hover:bg-paver-blue/5 rounded-lg transition-colors disabled:opacity-50 font-medium">
            {analyzeFiles.isPending ? <Loader2 size={14} className="animate-spin" /> : <Upload size={14} />}
            Analitzar fitxers
          </button>
          {fileAnalyses.length > 0 && (
            <button onClick={() => setShowFileAnalysis(!showFileAnalysis)}
              className="flex items-center gap-1 px-2 py-1.5 text-xs text-slate-500 hover:text-slate-700 border border-slate-200 rounded-lg">
              <FileText size={12} />
              {fileAnalyses.length} {fileAnalyses.length === 1 ? 'analisi' : 'analisis'}
            </button>
          )}
        </div>
      </div>

      {/* ═══ FILE ANALYSIS PANEL ═══ */}
      {showFileAnalysis && (
        <div className="bg-white rounded-lg border border-slate-200 shadow-sm overflow-hidden">
          <div className="flex items-center justify-between px-4 py-2 border-b border-slate-100 bg-paver-blue/5">
            <div className="flex items-center gap-2">
              <FileText size={14} className="text-paver-blue" />
              <span className="text-paver-blue text-xs font-bold uppercase tracking-wider">Analisi de fitxers</span>
              {analyzeFiles.isPending && <Loader2 size={12} className="animate-spin text-paver-blue" />}
            </div>
            <div className="flex items-center gap-2">
              <button onClick={() => fileInputRef.current?.click()} disabled={analyzeFiles.isPending}
                className="text-[10px] text-slate-400 hover:text-paver-blue flex items-center gap-1">
                <Upload size={10} /> Afegir mes
              </button>
              <button onClick={() => { setShowFileAnalysis(false); setFileAnalyses([]) }}
                className="text-slate-400 hover:text-slate-600"><X size={14} /></button>
            </div>
          </div>

          {fileAnalyses.length === 0 && !analyzeFiles.isPending && (
            <div className="px-4 py-6 text-center text-slate-400 text-sm">
              <Upload size={24} className="mx-auto mb-2 text-slate-300" />
              Selecciona fitxers STEP/STP/WKF (VISI) per analitzar la geometria automaticament
            </div>
          )}

          {fileAnalyses.length > 0 && (
            <div className="divide-y divide-slate-100">
              {fileAnalyses.map((a, idx) => (
                <div key={idx} className="px-4 py-2.5 hover:bg-slate-50 transition-colors">
                  <div className="flex items-start justify-between gap-3">
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2 mb-1">
                        {a.status === 'pending' ? (
                          <Loader2 size={13} className="text-paver-blue flex-shrink-0 animate-spin" />
                        ) : a.status === 'completed' ? (
                          <CheckCircle size={13} className="text-paver-green flex-shrink-0" />
                        ) : a.status === 'partial' ? (
                          <AlertCircle size={13} className="text-paver-orange flex-shrink-0" />
                        ) : (
                          <AlertCircle size={13} className="text-paver-red flex-shrink-0" />
                        )}
                        <span className="text-slate-800 text-sm font-medium truncate">{a.filename}</span>
                        {a.die_reference && (
                          <span className="text-paver-blue text-[10px] font-mono bg-paver-blue/10 px-1.5 py-0.5 rounded">{a.die_reference}</span>
                        )}
                        {a.engine && <span className="text-slate-400 text-[10px]">{a.engine}</span>}
                        {a.analysis_duration_ms != null && (
                          <span className="text-slate-400 text-[10px]">{a.analysis_duration_ms}ms</span>
                        )}
                      </div>

                      {a.error && <p className="text-paver-red text-[11px] mb-1">{a.error}</p>}
                      {a.warning && <p className="text-paver-orange text-[11px] mb-1">{a.warning}</p>}

                      {(a.status === 'completed' || a.status === 'partial') && (
                        <div className="flex flex-wrap gap-x-4 gap-y-0.5 text-[11px] ml-5">
                          {a.bbox_height_mm != null && (
                            <span className="text-slate-500">
                              Alcada: <span className="text-slate-700 font-mono font-medium">{a.bbox_height_mm.toFixed(2)} mm</span>
                            </span>
                          )}
                          {a.estimated_perimeter_mm != null && (
                            <span className="text-slate-500 flex items-center gap-1">
                              {a.perimeter_source === '2d_entities'
                                ? 'Perimetre real:'
                                : a.perimeter_source === 'strip_study_tag'
                                ? 'Perimetre tall:'
                                : 'Perimetre est.:'
                              }
                              <span className={clsx(
                                'font-mono font-medium',
                                a.perimeter_source === 'bbox_estimate' ? 'text-amber-600' : 'text-paver-blue'
                              )}>
                                {a.estimated_perimeter_mm.toFixed(2)} mm
                              </span>
                              {a.perimeter_source === '2d_entities' && (
                                <span className="text-[9px] text-emerald-600 font-medium bg-emerald-50 px-1 rounded">2D</span>
                              )}
                              {a.perimeter_source === 'strip_study_tag' && (
                                <span className="text-[9px] text-paver-blue font-medium bg-paver-blue/10 px-1 rounded">Strip</span>
                              )}
                              {a.perimeter_source === 'bbox_estimate' && (
                                <span className="text-[9px] text-amber-600 font-medium bg-amber-50 px-1 rounded" title="Estimació rectangular — corregeix si el perfil no és quadrat">⚠ BBox</span>
                              )}
                            </span>
                          )}
                          {a.bbox_length_mm != null && a.bbox_width_mm != null && (
                            <span className="text-slate-500">
                              BBox: <span className="text-slate-700 font-mono">{a.bbox_length_mm.toFixed(1)} x {a.bbox_width_mm.toFixed(1)} x {a.bbox_height_mm?.toFixed(1)} mm</span>
                            </span>
                          )}
                          {a.total_volume_mm3 != null && (
                            <span className="text-slate-500">
                              Volum: <span className="text-slate-700 font-mono">{(a.total_volume_mm3 / 1000).toFixed(1)} cm³</span>
                            </span>
                          )}
                          {a.num_holes > 0 && (
                            <span className="text-slate-500">Forats: <span className="text-slate-700 font-mono">{a.num_holes}</span></span>
                          )}
                        </div>
                      )}
                    </div>

                    {(a.status === 'completed' || a.status === 'partial') && (a.bbox_height_mm || a.estimated_perimeter_mm) && (
                      <button onClick={() => handleApplyAnalysis(a)}
                        title={a.perimeter_source === 'bbox_estimate'
                          ? 'Aplica les dades. ATENCIÓ: el perímetre és una estimació rectangular, revisa\'l!'
                          : 'Aplicar dades al formulari'}
                        className={clsx(
                          'flex items-center gap-1 px-2.5 py-1.5 text-xs text-white rounded font-medium flex-shrink-0 transition-colors',
                          a.perimeter_source === 'bbox_estimate'
                            ? 'bg-amber-500 hover:bg-amber-600'
                            : 'bg-paver-blue hover:bg-paver-blue/90'
                        )}>
                        <ArrowRight size={12} />
                        {a.perimeter_source === 'bbox_estimate' ? 'Aplicar ⚠' : 'Aplicar'}
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* ═══ FORMULARI (ample complet) ═══ */}
      <div className="space-y-3">

        {/* ROW 1: Peca + Maquina */}
        <div className="bg-white rounded-lg border border-slate-200 shadow-sm p-3">
          <div className="grid grid-cols-2 sm:grid-cols-4 xl:grid-cols-8 gap-2">
            <Inp label="Nom calcul" value={form.name} onChange={v => sf('name', v)} required placeholder="Ex: Punzon M-2395" className="xl:col-span-2" />
            <Inp label="Ref. troquel" value={form.dieRef} onChange={v => sf('dieRef', v)} placeholder="M-2395" />
            <Inp label="Ref. component" value={form.componentRef} onChange={v => sf('componentRef', v)} placeholder="POS01-00" />
            <Sel label="Maquina EDM" value={form.machineId} onChange={onMachine}
              extra={form.machineId ? (
                <button onClick={() => openSpeedTable(form.machineId, form.machineName || machines.find(m => m.id === form.machineId)?.name || '')} title="Editar velocitats"
                  className="p-1.5 text-paver-blue hover:bg-paver-blue/5 rounded border border-paver-blue/30">
                  <Settings size={14} />
                </button>
              ) : undefined}
            >
              <option value="">-- Seleccionar --</option>
              {machines.map(m => <option key={m.id} value={m.id}>{m.name}</option>)}
            </Sel>
            <Inp label="Tarifa maquina" value={form.machineRate || ''} onChange={v => sf('machineRate', Number(v) || 0)} type="number" unit="€/h" step="0.5" min="0" />
            {/* Extra: Preset + Velocitat inline per aprofitar l'ample */}
            <Sel label="Preset velocitat" value={form.presetId} onChange={onPreset}>
              <option value="">-- Seleccionar --</option>
              {Object.entries(presetGroups).map(([g, items]) => (
                <optgroup key={g} label={g.replace('steel_', 'ACER ').replace('hss', 'HSS').replace('carbide', 'CARBUR').replace('copper', 'COURE').replace('aluminum', 'ALUM').toUpperCase()}>
                  {items.map(p => {
                    const hrc = p.hardness_hrc_min && p.hardness_hrc_max
                      ? ` ${p.hardness_hrc_min}-${p.hardness_hrc_max}HRC`
                      : ''
                    const grade = p.steel_grade ? ` [${p.steel_grade}]` : ''
                    return (
                      <option key={p.id} value={p.id}>
                        {p.name}{grade}{hrc} · {p.speed_mm2_min}mm²/min
                      </option>
                    )
                  })}
                </optgroup>
              ))}
            </Sel>
            <div>
              <Inp label="Velocitat mitjana" value={form.speed || ''} onChange={v => { sf('speed', Number(v) || 0); setSpeedFromTable(false) }}
                type="number" unit="mm²/min" step="1" min="0" />
              {speedFromTable && form.speed > 0 && (
                <p className="text-paver-blue/50 text-[10px] italic mt-0.5">↑ De taula maquina</p>
              )}
            </div>
          </div>
        </div>

        {/* ROW 2: Geometries de tall — Taula dinamica per vistes/estacades */}
        <div className="bg-white rounded-lg border-2 border-paver-gold/30 shadow-sm overflow-hidden">
          <div className="flex items-center justify-between px-3 py-2 bg-paver-gold/5 border-b border-paver-gold/20">
            <div className="flex items-center gap-2">
              <Zap size={14} className="text-paver-gold" />
              <span className="text-paver-blue text-xs font-bold uppercase tracking-wider">Geometries de tall</span>
              <span className="text-slate-400 text-[10px]">
                {r.numVistas} {r.numVistas === 1 ? 'estacada' : 'estacades'} · {r.numStarts} {r.numStarts === 1 ? 'geometria' : 'geometries'}
              </span>
            </div>
            <div className="flex items-center gap-1.5">
              <button onClick={() => addCutRow()}
                className="flex items-center gap-1 px-2 py-1 text-[11px] text-paver-blue hover:bg-paver-blue/5 rounded border border-paver-blue/20 font-medium">
                <Plus size={11} /> Geometria
              </button>
              <button onClick={addVista}
                className="flex items-center gap-1 px-2 py-1 text-[11px] text-paver-gold hover:bg-paver-gold/5 rounded border border-paver-gold/30 font-medium">
                <Plus size={11} /> Estacada
              </button>
            </div>
          </div>
          <table className="w-full text-xs">
            <thead>
              <tr className="border-b border-slate-200 bg-slate-50/50">
                <th className="text-left px-2 py-1.5 text-slate-500 font-medium w-16">Vista</th>
                <th className="text-left px-2 py-1.5 text-slate-500 font-medium">Descripcio</th>
                <th className="text-right px-2 py-1.5 text-paver-gold font-semibold w-24">Alcada mm</th>
                <th className="text-right px-2 py-1.5 text-paver-gold font-semibold w-28">Perimetre mm</th>
                <th className="text-right px-2 py-1.5 text-slate-500 font-medium w-24">Entrada fil</th>
                <th className="text-right px-2 py-1.5 text-slate-400 font-medium w-24">Area mm²</th>
                <th className="text-right px-2 py-1.5 text-slate-400 font-medium w-20">Temps</th>
                <th className="w-16"></th>
              </tr>
            </thead>
            <tbody>
              {form.cuts.map((cut, idx) => {
                const detail = r.cutDetails.find(d => d.id === cut.id)
                const isNewVista = idx === 0 || form.cuts[idx - 1].vista !== cut.vista
                return (
                  <tr key={cut.id} className={clsx(
                    'border-b border-slate-100 hover:bg-slate-50/50',
                    isNewVista && idx > 0 && 'border-t-2 border-t-paver-blue/15'
                  )}>
                    <td className="px-2 py-1">
                      <input type="number" value={cut.vista} min={1} step={1}
                        onChange={e => updateCutRow(cut.id, 'vista', Math.max(1, parseInt(e.target.value) || 1))}
                        className="w-12 bg-white border border-slate-200 text-paver-blue font-bold rounded px-1.5 py-1 text-xs text-center focus:outline-none focus:border-paver-blue focus:ring-1 focus:ring-paver-blue/20" />
                    </td>
                    <td className="px-2 py-1">
                      <input type="text" value={cut.description} placeholder={`Contorn ${idx + 1}`}
                        onChange={e => updateCutRow(cut.id, 'description', e.target.value)}
                        className="w-full bg-white border border-slate-200 text-slate-700 rounded px-2 py-1 text-xs focus:outline-none focus:border-paver-blue focus:ring-1 focus:ring-paver-blue/20" />
                    </td>
                    <td className="px-2 py-1">
                      <input type="number" value={cut.height_mm || ''} step="0.1" min="0"
                        onChange={e => updateCutRow(cut.id, 'height_mm', Number(e.target.value) || 0)}
                        className="w-full bg-white border border-paver-gold/40 text-slate-800 font-mono rounded px-2 py-1 text-xs text-right focus:outline-none focus:border-paver-gold focus:ring-1 focus:ring-paver-gold/30 font-semibold" />
                    </td>
                    <td className="px-2 py-1">
                      <input type="number" value={cut.perimeter_mm || ''} step="0.1" min="0"
                        onChange={e => updateCutRow(cut.id, 'perimeter_mm', Number(e.target.value) || 0)}
                        className="w-full bg-white border border-paver-gold/40 text-slate-800 font-mono rounded px-2 py-1 text-xs text-right focus:outline-none focus:border-paver-gold focus:ring-1 focus:ring-paver-gold/30 font-semibold" />
                    </td>
                    <td className="px-2 py-1">
                      <input type="number" value={cut.wireEntry_mm} step="0.5" min="0"
                        onChange={e => updateCutRow(cut.id, 'wireEntry_mm', Number(e.target.value) || 0)}
                        className="w-full bg-white border border-slate-200 text-slate-600 font-mono rounded px-2 py-1 text-xs text-right focus:outline-none focus:border-paver-blue focus:ring-1 focus:ring-paver-blue/20" />
                    </td>
                    <td className="px-2 py-1 text-right text-slate-500 font-mono">
                      {detail && detail.area > 0 ? detail.area.toLocaleString('es-ES', { maximumFractionDigits: 0 }) : '—'}
                    </td>
                    <td className="px-2 py-1 text-right text-paver-blue font-mono font-medium">
                      {detail && detail.tCut > 0 ? fmtTime(detail.tCut) : '—'}
                    </td>
                    <td className="px-1 py-1 text-center">
                      <div className="flex items-center gap-0.5 justify-center">
                        <button onClick={() => duplicateCutRow(cut)} title="Duplicar"
                          className="text-slate-300 hover:text-paver-blue p-0.5 transition-colors"><Copy size={11} /></button>
                        <button onClick={() => removeCutRow(cut.id)} title="Eliminar"
                          className="text-slate-300 hover:text-paver-red p-0.5 transition-colors"><Trash2 size={11} /></button>
                      </div>
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>

        {/* ROW 3: Material + Temps base (ample complet, una sola fila horitzontal) */}
        <div className="bg-white rounded-lg border border-slate-200 shadow-sm p-3">
          <div className="grid grid-cols-2 sm:grid-cols-4 xl:grid-cols-11 gap-2">
            <Sel label="Material BD" value={form.materialId} onChange={onMaterial}>
              <option value="">-- Seleccionar --</option>
              {materials.map(m => <option key={m.id} value={m.id}>{m.name}</option>)}
            </Sel>
            <Inp label="Nom material" value={form.materialName} onChange={v => sf('materialName', v)} />
            <Inp label="Densitat" value={form.density} onChange={v => sf('density', Number(v) || 0)} type="number" unit="kg/m³" step="1" min="0" />
            <Inp label="Preu material" value={form.materialPrice || ''} onChange={v => sf('materialPrice', Number(v) || 0)} type="number" required unit="€/kg" step="0.01" min="0" />
            <Inp label="Pes peca" value={form.weightOverride ?? ''} onChange={v => sf('weightOverride', v ? Number(v) : null)}
              type="number" unit="kg" step="0.001" min="0"
              placeholder={r.baseW != null ? `${form.volumeFromFile ? 'fitxer' : 'bbox'}: ${r.baseW.toFixed(3)}` : 'auto'} />
            <Inp label="Longitud" value={form.length ?? ''} onChange={v => sf('length', v ? Number(v) : null)} type="number" unit="mm" step="0.1" min="0" />
            <Inp label="Amplada" value={form.width ?? ''} onChange={v => sf('width', v ? Number(v) : null)} type="number" unit="mm" step="0.1" min="0" />
            <Inp label="Setup/estacada" value={form.setupTime} onChange={v => sf('setupTime', Number(v) || 0)} type="number" unit="min" step="1" min="0" />
            <Inp label="Enfilat/geom." value={form.threadingTime} onChange={v => sf('threadingTime', Number(v) || 0)} type="number" unit="min" step="0.5" min="0" />
            <Inp label="Factor residu" value={form.wasteFactor} onChange={v => sf('wasteFactor', Number(v) || 0)} type="number" unit="×" step="0.1" min="1" />
            <Inp label="Descripcio vel." value={form.speedDesc} onChange={v => sf('speedDesc', v)} placeholder="Tall + 2 repasos" />
          </div>
        </div>
      </div>

      {/* ═══ RESULTATS (a sota, ample complet, horitzontal) ═══ */}
      <div className="bg-white rounded-lg border border-slate-200 shadow-sm overflow-hidden">
        <div className="bg-paver-blue px-4 py-2">
          <span className="text-white font-bold text-sm">Resultats</span>
        </div>
        <div className="px-4 py-3">
          {/* Fila principal: temps + costos */}
          <div className="grid grid-cols-2 sm:grid-cols-4 xl:grid-cols-8 gap-x-6 gap-y-2">
            <div>
              <span className="text-[10px] text-slate-400 uppercase tracking-wider block">Area total tall</span>
              <span className="text-sm text-slate-700 font-mono font-medium">{r.totalArea > 0 ? `${r.totalArea.toLocaleString('es-ES', { maximumFractionDigits: 0 })} mm²` : '—'}</span>
            </div>
            <div>
              <span className="text-[10px] text-slate-400 uppercase tracking-wider block">Temps de tall</span>
              <span className="text-sm text-slate-700 font-mono font-medium">{r.totalCutTime > 0 ? `${fmt(r.totalCutTime, 1)} min (${fmtTime(r.totalCutTime)})` : '—'}</span>
            </div>
            <div>
              <span className="text-[10px] text-slate-400 uppercase tracking-wider block">Enfilat ({r.numStarts}×)</span>
              <span className="text-sm text-slate-700 font-mono">{fmt(r.tThread, 0)} min</span>
            </div>
            <div>
              <span className="text-[10px] text-slate-400 uppercase tracking-wider block">Setup ({r.numVistas} est.)</span>
              <span className="text-sm text-slate-700 font-mono">{fmt(r.tSetup, 0)} min</span>
            </div>
            <div>
              <span className="text-[10px] text-paver-gold uppercase tracking-wider font-bold block">Temps total</span>
              <span className="text-sm text-paver-gold font-mono font-bold">{r.tTotal > 0 ? `${fmt(r.tTotal, 1)} min (${fmtTime(r.tTotal)})` : '—'}</span>
            </div>
            <div>
              <span className="text-[10px] text-slate-400 uppercase tracking-wider block">Cost mat. + maq.</span>
              <span className="text-sm text-slate-700 font-mono">{fmt(r.cMat)} + {fmt(r.cMach)} €</span>
            </div>
            <div>
              <span className="text-[10px] text-paver-gold uppercase tracking-wider font-bold block">Cost total</span>
              <span className="text-base text-paver-gold font-mono font-bold">{fmt(r.cTotal)} €</span>
            </div>
            <div className="flex items-end gap-2">
              <button onClick={handleSave} disabled={!form.name || r.totalArea <= 0 || createCalc.isPending}
                className="flex items-center gap-1.5 px-4 py-1.5 text-sm font-semibold text-white bg-paver-gold hover:bg-paver-gold/90 rounded-lg shadow-sm disabled:opacity-40 transition-colors">
                <Save size={14} /> {editId ? 'Actualitzar' : 'Guardar'}
              </button>
              <button onClick={() => { setForm({ ...INIT, cuts: [newCutRow(1)] }); setEditId(null) }}
                className="flex items-center gap-1 px-3 py-1.5 text-sm text-slate-500 hover:text-slate-700 border border-slate-200 rounded-lg bg-white">
                <RotateCcw size={14} />
              </button>
            </div>
          </div>
          {/* Detalls secundaris */}
          <div className="flex flex-wrap gap-x-6 gap-y-0.5 mt-2 pt-2 border-t border-slate-100 text-[10px] text-slate-400">
            <span>Perimetre total: <span className="text-slate-500 font-mono">{r.totalPerimeter > 0 ? `${fmt(r.totalPerimeter, 1)} mm` : '—'}</span></span>
            <span>Pes peca: <span className="text-slate-500 font-mono">{r.baseW != null ? `${r.baseW.toFixed(3)} kg` : '—'}</span></span>
            <span>Pes amb residu: <span className="text-slate-500 font-mono">{r.matW > 0 ? `${r.matW.toFixed(3)} kg (x${r.wf})` : '—'}</span></span>
            <span>Velocitat: <span className="text-slate-500 font-mono">{r.spd > 0 ? `${r.spd} mm²/min` : '—'}</span></span>
            <span>Factor residu: <span className="text-slate-500 font-mono">{form.wasteFactor}×</span></span>
          </div>
        </div>
      </div>

      {/* Speed Table Modal */}
      {showSpeedTable && speedTableMachineId && (
        <SpeedTableModal machineId={speedTableMachineId} machineName={speedTableMachineName} onClose={() => { setShowSpeedTable(false); setSpeedTableMachineId(null) }} />
      )}

      {/* ─── PANEL MAQUINES ─── */}
      {showMachinePanel && (
        <div className="bg-white rounded-lg border border-slate-200 shadow-sm overflow-hidden">
          <div className="flex items-center justify-between px-4 py-2.5 border-b border-slate-200 bg-paver-blue/5">
            <div className="flex items-center gap-2">
              <Settings size={14} className="text-paver-blue" />
              <span className="text-paver-blue text-xs font-bold uppercase tracking-wider">Maquines EDM — Taules de velocitat</span>
            </div>
            <button onClick={() => setShowMachinePanel(false)} className="text-slate-400 hover:text-slate-600"><X size={14} /></button>
          </div>
          <div className="divide-y divide-slate-100">
            {machines.length === 0 ? (
              <div className="px-4 py-4 text-center text-slate-400 text-sm">No hi ha maquines EDM de fil registrades</div>
            ) : machines.map(m => (
              <MachineSpeedSummaryRow key={m.id} machine={m} onEditSpeeds={() => openSpeedTable(m.id, m.name)} />
            ))}
          </div>
        </div>
      )}

      {/* ─── HISTORIAL ─── */}
      {calcs.length > 0 && (
        <div className="bg-white rounded-lg border border-slate-200 shadow-sm overflow-hidden">
          <div className="px-4 py-2.5 border-b border-slate-200 flex items-center gap-2 bg-slate-50">
            <Edit3 size={14} className="text-slate-400" />
            <span className="text-slate-600 text-xs font-bold uppercase tracking-wider">Historial</span>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-xs">
              <thead>
                <tr className="border-b border-slate-200 bg-slate-50/50 text-slate-500">
                  <th className="text-left px-3 py-2 font-medium">Data</th>
                  <th className="text-left px-3 py-2 font-medium">Nom</th>
                  <th className="text-left px-3 py-2 font-medium">Material</th>
                  <th className="text-right px-3 py-2 font-medium">Alt.</th>
                  <th className="text-right px-3 py-2 font-medium">Perim.</th>
                  <th className="text-right px-3 py-2 font-medium">Temps</th>
                  <th className="text-right px-3 py-2 font-medium">€ Mat.</th>
                  <th className="text-right px-3 py-2 font-medium">€ Maq.</th>
                  <th className="text-right px-3 py-2 font-medium text-paver-gold">€ Total</th>
                  <th className="w-8"></th>
                </tr>
              </thead>
              <tbody>
                {calcs.map(c => (
                  <tr key={c.id} onClick={() => handleLoad(c)}
                    className={clsx('border-b border-slate-100 hover:bg-paver-blue/5 cursor-pointer transition-colors', editId === c.id && 'bg-paver-gold/5')}>
                    <td className="px-3 py-2 text-slate-400">{new Date(c.created_at).toLocaleDateString('es-ES')}</td>
                    <td className="px-3 py-2 text-slate-800 font-medium">{c.name}</td>
                    <td className="px-3 py-2 text-slate-500">{c.material_name || '—'}</td>
                    <td className="px-3 py-2 text-right text-slate-700 font-mono">{fmt(c.height_mm, 1)}</td>
                    <td className="px-3 py-2 text-right text-slate-700 font-mono">{fmt(c.perimeter_mm, 1)}</td>
                    <td className="px-3 py-2 text-right text-paver-blue font-mono font-medium">{fmtTime(c.total_time_min)}</td>
                    <td className="px-3 py-2 text-right text-slate-600 font-mono">{fmt(c.material_cost_eur)} €</td>
                    <td className="px-3 py-2 text-right text-slate-600 font-mono">{fmt(c.machine_cost_eur)} €</td>
                    <td className="px-3 py-2 text-right text-paver-gold font-bold font-mono">{fmt(c.total_cost_eur)} €</td>
                    <td className="px-3 py-2 text-center">
                      <button onClick={e => { e.stopPropagation(); deleteCalc.mutate(c.id) }}
                        className="text-slate-300 hover:text-paver-red p-0.5 transition-colors"><Trash2 size={12} /></button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}
