/**
 * MdctCodificationPanel — desglose codificación Manual MDCT v6.4 + rango funcional.
 *
 * Director 2026-05-31: en componentes troqueles debe verse la codificación según
 * Manual MDCT v6.4 (POSICIÓN-DESCAMEL-REVISIÓN-NºTROQUEL). La POSICIÓN clasifica
 * el componente en una familia funcional (capa INFERIOR/INTERMEDIA/SUPERIOR +
 * subcategoría: BASES, GUIAS, PUNZONES, MATRICES, RESORTES, etc).
 *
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
 * Rangos POSICIÓN MDCT v6.4 (10 rangos canónicos, fn_mdct_classify_position).
 * Mapea prefijo letra → familia funcional + capa.
 * Fuente: F:/PaverOS/docs/manuals/MDCT-v6.4-codificacion.md
 */
const MDCT_RANGES: Array<{
  prefix: RegExp
  family: string
  layer: 'INFERIOR' | 'INTERMEDIA' | 'SUPERIOR'
  description: string
}> = [
  { prefix: /^A\d{3}/, family: 'BASES INFERIORES', layer: 'INFERIOR', description: 'Placas base, soporte estructural' },
  { prefix: /^B\d{3}/, family: 'TOPES Y CENTRADORES', layer: 'INFERIOR', description: 'Topes mecánicos posición tira' },
  { prefix: /^C\d{3}/, family: 'GUÍAS COLUMNA', layer: 'INFERIOR', description: 'Columnas + casquillos guía' },
  { prefix: /^D\d{3}/, family: 'MATRICES', layer: 'INTERMEDIA', description: 'Insertos matriz corte/embutición' },
  { prefix: /^E\d{3}/, family: 'PISADORES', layer: 'INTERMEDIA', description: 'Sujetachapas, resortes pisada' },
  { prefix: /^F\d{3}/, family: 'PUNZONES', layer: 'SUPERIOR', description: 'Punzones corte, embutir, doblar' },
  { prefix: /^G\d{3}/, family: 'PORTA-PUNZONES', layer: 'SUPERIOR', description: 'Placas porta + sujeción punzones' },
  { prefix: /^H\d{3}/, family: 'BASES SUPERIORES', layer: 'SUPERIOR', description: 'Placa superior estructura' },
  { prefix: /^I\d{3}/, family: 'EXPULSORES', layer: 'SUPERIOR', description: 'Sistema expulsión pieza' },
  { prefix: /^J\d{3}/, family: 'NORMALIZADOS', layer: 'INTERMEDIA', description: 'Tornillería, resortes, pasadores DIN/ISO' },
]

function classifyPosition(positionCode?: string | null) {
  if (!positionCode) return null
  const code = positionCode.trim().toUpperCase()
  for (const r of MDCT_RANGES) {
    if (r.prefix.test(code)) {
      return { ...r, prefixLetter: code[0] }
    }
  }
  return null
}

const layerColor = {
  INFERIOR: 'bg-amber-100 text-amber-800 border-amber-300',
  INTERMEDIA: 'bg-purple-100 text-purple-800 border-purple-300',
  SUPERIOR: 'bg-sky-100 text-sky-800 border-sky-300',
}

export function MdctCodificationPanel(props: MdctPanelProps) {
  const range = classifyPosition(props.positionCode)
  const smartCode =
    props.smartCodeCanonical ||
    [props.positionCode, props.revisionCode, props.dieNumber].filter(Boolean).join('-')

  if (props.compact) {
    return range ? (
      <span
        className={`inline-flex items-center px-2 py-0.5 rounded text-[10px] font-medium border ${layerColor[range.layer]}`}
        title={`${range.family} — ${range.description}`}
      >
        {range.prefixLetter} · {range.family}
      </span>
    ) : null
  }

  return (
    <div className="my-3 p-3 border-2 border-paver-gold/40 rounded-lg bg-paver-gold/5 dark:bg-paver-gold/10">
      <div className="flex items-center gap-2 mb-3">
        <Hash className="w-4 h-4 text-paver-gold" />
        <h4 className="font-bold text-sm text-paver-gold-dark dark:text-paver-gold">
          Codificación Manual MDCT v6.4
        </h4>
        <span
          className="text-xs text-gray-600 dark:text-gray-400 inline-flex items-center gap-1"
          title="POSICIÓN-DESCAMEL-REVISIÓN-NºTROQUEL"
        >
          <Info className="w-3 h-3" /> spec contractual proveedores
        </span>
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
            <div className="font-mono text-[10px] mt-0.5">prefijo {range.prefixLetter}xxx</div>
          </div>
          <div className="flex-1 text-xs">
            <div className="font-semibold text-gray-900 dark:text-gray-100">{range.family}</div>
            <div className="text-gray-600 dark:text-gray-400 mt-0.5">{range.description}</div>
            {props.mdctSubcategory && props.mdctSubcategory !== range.family && (
              <div className="text-[10px] text-amber-700 dark:text-amber-300 mt-1">
                BD subcategoría: {props.mdctSubcategory}
              </div>
            )}
          </div>
        </div>
      ) : (
        <div className="text-xs text-amber-700 dark:text-amber-300">
          ⚠️ Posición <code className="font-mono">{props.positionCode}</code> no encaja en ningún
          rango MDCT v6.4 canónico (A-J xxx). Revisar codificación contra Manual MDCT v6.4.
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
