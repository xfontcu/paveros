/**
 * PreAuditCard - Tarjeta compacta de "Preparacion auditoria" en el panel IA derecho.
 * Vistazo permanente: declarado vs REAL (evidencia viva) por norma + enlace a la pagina.
 * Solo visible para L5+ (si /preaudit/summary da 403/404, se oculta).
 */
import { useState, useEffect } from 'react'
import { ShieldCheck, ChevronDown, ChevronRight, ExternalLink } from 'lucide-react'
import { useNavigate } from 'react-router-dom'
import api from '../../services/api'

interface Row {
  standard_code: string
  declared_pct: number | null
  real_pct: number | null
  checks_total: number | null
  checks_pass: number | null
}

export default function PreAuditCard() {
  const [rows, setRows] = useState<Row[]>([])
  const [ok, setOk] = useState(false)
  const [open, setOpen] = useState(false)
  const navigate = useNavigate()

  useEffect(() => {
    let cancel = false
    api.get('/preaudit/summary')
      .then(r => {
        if (cancel) return
        const all = ((r.data?.standards as Row[]) || []).filter(s => (s.checks_total || 0) > 0)
        setRows(all)
        setOk(true)
      })
      .catch(() => { if (!cancel) setOk(false) })
    return () => { cancel = true }
  }, [])

  if (!ok || rows.length === 0) return null

  const avgReal = rows.reduce((a, r) => a + (r.real_pct || 0), 0) / rows.length
  const avgDecl = rows.reduce((a, r) => a + (r.declared_pct || 0), 0) / rows.length

  return (
    <div className="border-b border-gray-200 bg-amber-50/40 flex-shrink-0">
      <button
        onClick={() => setOpen(o => !o)}
        className="w-full flex items-center gap-2 px-3 py-2 text-left hover:bg-amber-50 transition-colors"
        title="Preparacion para auditoria: REAL (evidencia viva) vs declarado"
      >
        {open ? <ChevronDown size={13} className="text-gray-400" /> : <ChevronRight size={13} className="text-gray-400" />}
        <ShieldCheck size={14} className="text-paver-gold" />
        <span className="text-xs font-semibold text-gray-700">Preparación auditoría</span>
        <span className="ml-auto text-xs">
          <span className="text-red-600 font-bold">{avgReal.toFixed(0)}%</span>
          <span className="text-gray-400"> / {avgDecl.toFixed(0)}%</span>
        </span>
      </button>
      {open && (
        <div className="px-3 pb-2 space-y-1">
          {rows.map(r => (
            <div key={r.standard_code} className="flex items-center gap-2 text-[11px]">
              <span className="text-gray-600 w-24 truncate" title={r.standard_code}>{r.standard_code}</span>
              <div className="flex-1 h-1.5 bg-gray-200 rounded overflow-hidden">
                <div className="h-full bg-red-500" style={{ width: `${Math.max(0, Math.min(100, r.real_pct || 0))}%` }} />
              </div>
              <span className="text-red-600 font-medium w-9 text-right">{(r.real_pct || 0).toFixed(0)}%</span>
            </div>
          ))}
          <button
            onClick={() => navigate('/pre-auditoria')}
            className="mt-1 inline-flex items-center gap-1 text-[11px] text-paver-gold hover:underline"
          >
            <ExternalLink size={11} /> Ver pre-auditoría completa
          </button>
          <p className="text-[10px] text-gray-400 leading-tight">
            REAL (evidencia viva) vs declarado. Pregúntame "¿listos para IATF?".
          </p>
        </div>
      )}
    </div>
  )
}
