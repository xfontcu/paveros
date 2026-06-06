/**
 * DataExplorer — Apartado "Datos" tipo Access (#11, 2026-06-06).
 *
 * Explorador SOLO LECTURA de las 1001 tablas de PaverBD:
 *   - Izquierda: lista/busqueda de tablas (schema.table + MS_Description + nº filas).
 *   - Centro: datasheet paginado de la tabla seleccionada (RLS aplicada en backend).
 *   - Derecha: inspector (descripcion de tabla + columnas con tipo, PK/FK, MS_Description).
 *
 * Backend: /api/v1/db/{tables,table-meta,table-data} (L5+; read-only; binario marcado).
 * "Nostalgico de Access" — ver tabla, datasheet, relaciones (FKs) de un vistazo.
 */
import { useState, useEffect, useCallback, useMemo } from 'react'
import {
  Database, Table2, Search, KeyRound, Link2, ChevronLeft, ChevronRight, Loader2, RefreshCw,
} from 'lucide-react'
import { api } from '../api/common/httpClient'

interface TableInfo { schema_name: string; table_name: string; description: string; row_count: number }
interface ColumnMeta {
  column_id: number; column_name: string; data_type: string; max_length: number
  is_nullable: boolean; description: string; is_pk: number; is_fk: number; fk_references: string
}
interface TableMeta { schema: string; table: string; description: string; columns: ColumnMeta[]; referenced_by: string[] }
interface TableData { rows: Record<string, unknown>[]; total: number; page: number; page_size: number }

const PAGE_SIZE = 25

export default function DataExplorer() {
  const [tables, setTables] = useState<TableInfo[]>([])
  const [loadingTables, setLoadingTables] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [search, setSearch] = useState('')

  const [selected, setSelected] = useState<{ schema: string; table: string } | null>(null)
  const [meta, setMeta] = useState<TableMeta | null>(null)
  const [data, setData] = useState<TableData | null>(null)
  const [page, setPage] = useState(1)
  const [loadingData, setLoadingData] = useState(false)

  const loadTables = useCallback(async () => {
    setLoadingTables(true)
    setError(null)
    try {
      const r = await api.get<{ tables: TableInfo[] }>('/db/tables')
      setTables(r.data.tables || [])
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere nivel L5+ (Soberano/Admin).' : 'No se pudieron cargar las tablas.')
    } finally {
      setLoadingTables(false)
    }
  }, [])

  useEffect(() => { void loadTables() }, [loadTables])

  const selectTable = useCallback((schema: string, table: string) => {
    setSelected({ schema, table })
    setPage(1)
    setMeta(null)
    setData(null)
  }, [])

  // Cargar meta + data al seleccionar / cambiar pagina.
  useEffect(() => {
    if (!selected) return
    let cancelled = false
    setLoadingData(true)
    const { schema, table } = selected
    Promise.all([
      api.get<TableMeta>(`/db/table-meta/${schema}/${table}`).then(r => r.data).catch(() => null),
      api.get<TableData>(`/db/table-data/${schema}/${table}?page=${page}&page_size=${PAGE_SIZE}`).then(r => r.data).catch(() => null),
    ]).then(([m, d]) => {
      if (cancelled) return
      if (m) setMeta(m)
      setData(d)
      setLoadingData(false)
    })
    return () => { cancelled = true }
  }, [selected, page])

  const filtered = useMemo(() => {
    const s = search.trim().toLowerCase()
    if (!s) return tables
    return tables.filter(t =>
      `${t.schema_name}.${t.table_name}`.toLowerCase().includes(s) ||
      (t.description || '').toLowerCase().includes(s)
    )
  }, [tables, search])

  const columns = useMemo(() => (data?.rows?.length ? Object.keys(data.rows[0]) : []), [data])
  const totalPages = data ? Math.max(1, Math.ceil(data.total / PAGE_SIZE)) : 1

  return (
    <div className="h-full flex flex-col p-3 gap-3">
      <div className="flex items-center gap-2">
        <Database size={20} className="text-paver-gold" />
        <h1 className="text-lg font-semibold">Datos · Explorador de tablas</h1>
        <span className="text-xs text-gray-400">({tables.length} tablas · solo lectura)</span>
        <button onClick={() => void loadTables()} className="ml-auto inline-flex items-center gap-1 text-xs text-gray-500 hover:text-paver-gold">
          <RefreshCw size={13} /> Recargar
        </button>
      </div>

      <div className="flex-1 grid grid-cols-12 gap-3 min-h-0">
        {/* IZQUIERDA: lista de tablas */}
        <aside className="col-span-3 flex flex-col border border-gray-200 rounded-lg bg-white min-h-0">
          <div className="p-2 border-b border-gray-100">
            <div className="relative">
              <Search size={14} className="absolute left-2 top-2.5 text-gray-400" />
              <input
                value={search}
                onChange={e => setSearch(e.target.value)}
                placeholder="Buscar tabla o descripción…"
                className="w-full text-xs border border-gray-200 rounded-md pl-7 pr-2 py-1.5 focus:outline-none focus:ring-1 focus:ring-paver-gold/30"
              />
            </div>
          </div>
          <div className="flex-1 overflow-y-auto">
            {loadingTables ? (
              <div className="p-4 text-center text-gray-400"><Loader2 className="animate-spin inline" size={16} /></div>
            ) : error ? (
              <div className="p-3 text-xs text-red-600">{error}</div>
            ) : (
              filtered.map(t => {
                const isSel = selected?.schema === t.schema_name && selected?.table === t.table_name
                return (
                  <button
                    key={`${t.schema_name}.${t.table_name}`}
                    onClick={() => selectTable(t.schema_name, t.table_name)}
                    className={`w-full text-left px-2.5 py-1.5 border-b border-gray-50 hover:bg-paver-gold/5 ${isSel ? 'bg-paver-gold/10' : ''}`}
                    title={t.description}
                  >
                    <div className="flex items-center gap-1.5">
                      <Table2 size={12} className="text-gray-400 flex-shrink-0" />
                      <span className="text-xs font-medium truncate">{t.table_name}</span>
                      <span className="ml-auto text-[10px] text-gray-400 flex-shrink-0">{t.row_count}</span>
                    </div>
                    <div className="text-[10px] text-gray-400 truncate pl-4">{t.schema_name}</div>
                  </button>
                )
              })
            )}
          </div>
        </aside>

        {/* CENTRO: datasheet */}
        <section className="col-span-6 flex flex-col border border-gray-200 rounded-lg bg-white min-h-0">
          {!selected ? (
            <div className="flex-1 flex items-center justify-center text-gray-400 text-sm">Selecciona una tabla</div>
          ) : (
            <>
              <div className="px-3 py-2 border-b border-gray-100 flex items-center gap-2">
                <Table2 size={14} className="text-paver-gold" />
                <span className="text-sm font-medium">{selected.schema}.{selected.table}</span>
                {data && <span className="text-xs text-gray-400">· {data.total} filas</span>}
                {loadingData && <Loader2 className="animate-spin text-gray-400" size={14} />}
              </div>
              <div className="flex-1 overflow-auto">
                {data && data.rows.length > 0 ? (
                  <table className="text-[11px] w-full border-collapse">
                    <thead className="sticky top-0 bg-gray-50">
                      <tr>{columns.map(c => <th key={c} className="text-left font-semibold px-2 py-1 border-b border-gray-200 whitespace-nowrap">{c}</th>)}</tr>
                    </thead>
                    <tbody>
                      {data.rows.map((row, i) => (
                        <tr key={i} className="hover:bg-gray-50">
                          {columns.map(c => (
                            <td key={c} className="px-2 py-1 border-b border-gray-100 whitespace-nowrap max-w-[260px] truncate" title={String(row[c] ?? '')}>
                              {row[c] === null || row[c] === undefined ? <span className="text-gray-300">NULL</span> : String(row[c])}
                            </td>
                          ))}
                        </tr>
                      ))}
                    </tbody>
                  </table>
                ) : !loadingData ? (
                  <div className="p-4 text-center text-gray-400 text-xs">Sin filas visibles (vacía o filtrada por RLS).</div>
                ) : null}
              </div>
              <div className="px-3 py-1.5 border-t border-gray-100 flex items-center justify-center gap-3 text-xs">
                <button disabled={page <= 1} onClick={() => setPage(p => Math.max(1, p - 1))} className="inline-flex items-center disabled:opacity-30 hover:text-paver-gold"><ChevronLeft size={14} /></button>
                <span className="text-gray-500">Página {page} / {totalPages}</span>
                <button disabled={page >= totalPages} onClick={() => setPage(p => p + 1)} className="inline-flex items-center disabled:opacity-30 hover:text-paver-gold"><ChevronRight size={14} /></button>
              </div>
            </>
          )}
        </section>

        {/* DERECHA: inspector */}
        <aside className="col-span-3 flex flex-col border border-gray-200 rounded-lg bg-white min-h-0">
          {!meta ? (
            <div className="flex-1 flex items-center justify-center text-gray-400 text-xs">Inspector</div>
          ) : (
            <div className="flex-1 overflow-y-auto p-3 space-y-3">
              <div>
                <div className="text-xs font-semibold text-gray-700">📋 Descripción</div>
                <p className="text-[11px] text-gray-500 mt-0.5">{meta.description || <span className="italic text-gray-300">(sin descripción)</span>}</p>
              </div>
              <div>
                <div className="text-xs font-semibold text-gray-700">🧩 Columnas ({meta.columns.length})</div>
                <div className="mt-1 space-y-1">
                  {meta.columns.map(c => (
                    <div key={c.column_id} className="text-[11px] border-b border-gray-50 pb-1">
                      <div className="flex items-center gap-1">
                        {c.is_pk ? <KeyRound size={11} className="text-amber-500" /> : null}
                        {c.is_fk ? <Link2 size={11} className="text-blue-500" /> : null}
                        <span className="font-medium">{c.column_name}</span>
                        <span className="text-gray-400">{c.data_type}{c.is_nullable ? '' : ' ·NN'}</span>
                      </div>
                      {c.is_fk && c.fk_references ? <div className="pl-4 text-[10px] text-blue-500">→ {c.fk_references}</div> : null}
                      {c.description ? <div className="pl-4 text-[10px] text-gray-400">{c.description}</div> : null}
                    </div>
                  ))}
                </div>
              </div>
              {meta.referenced_by?.length > 0 && (
                <div>
                  <div className="text-xs font-semibold text-gray-700">🔗 Referenciada por</div>
                  <ul className="mt-1 text-[10px] text-gray-500 list-disc pl-4">
                    {meta.referenced_by.map(r => <li key={r} className="truncate">{r}</li>)}
                  </ul>
                </div>
              )}
            </div>
          )}
        </aside>
      </div>
    </div>
  )
}
