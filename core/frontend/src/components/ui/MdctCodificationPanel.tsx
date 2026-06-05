/**
 * MdctCodificationPanel — desglose codificación Manual MDCT v6.4 + rango funcional.
 *
 * Director 2026-05-31: la codificación según Manual MDCT v6.4 §4.3.1 debe
 * verse en componentes troqueles. POSICIÓN es numérica (1001-3999) y clasifica
 * el componente en una familia funcional (layer INFERIOR/INTERMEDIA/SUPERIOR
 * + sub-categoría: Placa, Postizo Corte, Postizo Doblado, Punzón, Normalizado).
 *
 * Fuente autoritativa: engineering.mdct_position_ranges (V476).
 * Aplica en ComponentDetail, ComponentList (badge), ComponentNew (preview).
 */
import { Hash, Layers, Info } from 'lucide-react'

interface MdctPanelProps {
  positionCode?: string | null
  revisionCode?: string | null
  dieNumber?: string | null
  smartCodeCanonical?: string | null
  smartCodeBase?: string | null
  mdctLayer?: string | null
  mdctSubcategory?: string | null
  lotId?: string | null
  /** modo compacto para ComponentList badge */
  compact?: boolean
}

/**
 * Rangos POSICIÓN MDCT v6.4 §4.3.1 (10 rangos canónicos, V476 BD).
 * Mapea position_code numérico (1001-3999) → layer + sub-categoría + material canon.
 * Espejo de engineering.mdct_position_ranges. Mantener sincronizado.
 */
export const MDCT_RANGES: Array<{
  min: number
  max: number
  layer: 'INFERIOR' | 'INTERMEDIA' | 'SUPERIOR'
  subcategory: string
  materialCanon: string
  hardness?: string
  description: string
  manualSection: string
}> = [
  { min: 1001, max: 1099, layer: 'INFERIOR',   subcategory: 'Placa',            materialCanon: 'ST-52',                description: 'Placas inferiores estructurales',                  manualSection: '4.3.5' },
  { min: 1100, max: 1199, layer: 'INFERIOR',   subcategory: 'Postizo Corte',    materialCanon: '1.2379', hardness: '60-62 HRc', description: 'Postizos corte inferior (placas matriz)',     manualSection: '4.3.7' },
  { min: 1200, max: 1499, layer: 'INFERIOR',   subcategory: 'Postizo Doblado',  materialCanon: '1.2379', hardness: '60-62 HRc', description: 'Postizos doblado inferior',                   manualSection: '4.3.24' },
  { min: 1500, max: 1999, layer: 'INFERIOR',   subcategory: 'Normalizado',      materialCanon: 'DIN 912 8.8/12.9',     description: 'Tornillería + pasadores + casquillos guiado',     manualSection: '4.3.28' },
  { min: 2000, max: 2199, layer: 'INTERMEDIA', subcategory: 'Placa',            materialCanon: 'ST-52',                description: 'Placa intermedia estructural',                    manualSection: '4.3.19' },
  { min: 2200, max: 2499, layer: 'INTERMEDIA', subcategory: 'Postizo Doblado',  materialCanon: '1.2379', hardness: '60-62 HRc', description: 'Postizos doblado intermedia',                manualSection: '4.3.24' },
  { min: 2500, max: 2999, layer: 'INTERMEDIA', subcategory: 'Normalizado',      materialCanon: 'DIN 912 8.8/12.9',     description: 'Tornillería + pasadores + guiado intermedia',     manualSection: '4.3.28' },
  { min: 3000, max: 3199, layer: 'SUPERIOR',   subcategory: 'Placa',            materialCanon: 'ST-52',                description: 'Placa superior / tapa troquel',                   manualSection: '4.3.20' },
  { min: 3200, max: 3499, layer: 'SUPERIOR',   subcategory: 'Punzón',           materialCanon: '1.2379', hardness: '60-62 HRc', description: 'Punzones corte + doblado',                    manualSection: '4.3.9' },
  { min: 3500, max: 3999, layer: 'SUPERIOR',   subcategory: 'Normalizado',      materialCanon: 'DIN 912 8.8/12.9',     description: 'Tornillería + punzones normalizados + guiado',    manualSection: '4.3.28' },
]

export function classifyPositionMdct(positionCode?: string | null) {
  if (!positionCode) return null
  const digits = String(positionCode).replace(/\D/g, '')
  if (!digits) return null
  const n = parseInt(digits, 10)
  if (isNaN(n)) return null
  return MDCT_RANGES.find((r) => n >= r.min && n <= r.max) || null
}

const layerColor = {
  INFERIOR: 'bg-amber-100 text-amber-800 border-amber-300 dark:bg-amber-900/30 dark:text-amber-200',
  INTERMEDIA: 'bg-purple-100 text-purple-800 border-purple-300 dark:bg-purple-900/30 dark:text-purple-200',
  SUPERIOR: 'bg-sky-100 text-sky-800 border-sky-300 dark:bg-sky-900/30 dark:text-sky-200',
}

export function MdctCodificationPanel(props: MdctPanelProps) {
  const range = classifyPositionMdct(props.positionCode)
  const smartCode =
    props.smartCodeCanonical ||
    [props.positionCode, props.revisionCode, props.dieNumber].filter(Boolean).join('-')

  if (props.compact) {
    return range ? (
      <span
        className={`inline-flex items-center px-2 py-0.5 rounded text-[10px] font-medium border ${layerColor[range.layer]}`}
        title={`${range.layer} · ${range.subcategory} (${range.min}-${range.max}) — Manual §${range.manualSection}`}
      >
        {range.layer.slice(0, 3)} · {range.subcategory}
      </span>
    ) : null
  }

  return (
    <div className="my-3 p-3 border-2 border-paver-gold/40 rounded-lg bg-paver-gold/5 dark:bg-paver-gold/10">
      <div className="flex items-center gap-2 mb-3 flex-wrap">
        <Hash className="w-4 h-4 text-paver-gold" />
        <h4 className="font-bold text-sm text-paver-gold-dark dark:text-paver-gold">
          Codificación Manual MDCT v6.4
        </h4>
        <span
          className="text-xs text-gray-600 dark:text-gray-400 inline-flex items-center gap-1"
          title="POSICIÓN-DESCAMEL-REVISIÓN-NºTROQUEL · spec contractual proveedores"
        >
          <Info className="w-3 h-3" /> spec contractual proveedores
        </span>
        {range && (
          <span className="text-[10px] text-gray-500 dark:text-gray-400 ml-auto">
            Manual §{range.manualSection}
          </span>
        )}
      </div>

      {/* Desglose smart-code en bloques */}
      <div className="flex items-stretch gap-1 mb-3 font-mono text-sm">
        <CodeBlock label="POSICIÓN" value={props.positionCode || '—'} accent={!!range} />
        <Separator />
        <CodeBlock label="REVISIÓN" value={props.revisionCode || '00'} />
        <Separator />
        <CodeBlock label="Nº TROQUEL" value={props.dieNumber || '—'} />
        {props.lotId && (
          <>
            <Separator />
            <CodeBlock label="LOTE" value={props.lotId} />
          </>
        )}
      </div>

      {/* Rango funcional MDCT */}
      {range ? (
        <div className="flex items-start gap-3">
          <div className={`px-3 py-2 rounded border ${layerColor[range.layer]} text-xs`}>
            <div className="flex items-center gap-1 font-semibold">
              <Layers className="w-3 h-3" />
              {range.layer}
            </div>
            <div className="font-mono text-[10px] mt-0.5">
              {range.min}-{range.max}
            </div>
          </div>
          <div className="flex-1 text-xs">
            <div className="font-semibold text-gray-900 dark:text-gray-100">
              {range.subcategory}
            </div>
            <div className="text-gray-600 dark:text-gray-400 mt-0.5">{range.description}</div>
            <div className="text-[10px] mt-1">
              <span className="text-gray-500 dark:text-gray-400">Material canon: </span>
              <code className="font-mono text-paver-gold-dark dark:text-paver-gold">
                {range.materialCanon}
              </code>
              {range.hardness && (
                <>
                  <span className="text-gray-500 dark:text-gray-400"> · Dureza: </span>
                  <code className="font-mono">{range.hardness}</code>
                </>
              )}
            </div>
            {props.mdctSubcategory &&
              props.mdctSubcategory !== range.subcategory &&
              props.mdctSubcategory !== 'UNKNOWN' && (
                <div className="text-[10px] text-amber-700 dark:text-amber-300 mt-1">
                  ⚠️ BD subcategoría difiere: {props.mdctSubcategory}
                </div>
              )}
          </div>
        </div>
      ) : (
        <div className="text-xs text-amber-700 dark:text-amber-300">
          ⚠️ Posición <code className="font-mono">{props.positionCode}</code> fuera de rangos MDCT
          v6.4 §4.3.1 (1001-3999). Drift codificación — revisar contra manual.
        </div>
      )}

      {/* Smart-code base vs canonical drift */}
      {props.smartCodeBase && props.smartCodeBase !== smartCode && (
        <div className="text-[10px] text-gray-500 dark:text-gray-400 mt-2 font-mono">
          base: {props.smartCodeBase}
        </div>
      )}
    </div>
  )
}

function CodeBlock({ label, value, accent }: { label: string; value: string; accent?: boolean }) {
  return (
    <div className="flex flex-col flex-1 min-w-0">
      <span className="text-[9px] uppercase tracking-wider text-gray-500 dark:text-gray-400">
        {label}
      </span>
      <span
        className={`px-2 py-1 rounded font-bold truncate ${
          accent
            ? 'bg-paver-gold/20 text-paver-gold-dark dark:text-paver-gold border border-paver-gold/40'
            : 'bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700'
        }`}
      >
        {value}
      </span>
    </div>
  )
}

function Separator() {
  return (
    <div className="flex items-end pb-1 text-gray-400 dark:text-gray-500 font-bold text-lg">
      ·
    </div>
  )
}

export default MdctCodificationPanel
