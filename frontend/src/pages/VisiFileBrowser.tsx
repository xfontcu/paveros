/**
 * VisiFileBrowser — Seleccionar archivo .wkf desde cualquier folder y disparar
 * import automático a la BD. Director navega filesystem server-side, click .wkf
 * crea trigger JSON, worker `visi_trigger_worker` procesa, preview en ImportVisi.
 *
 * V510 (2026-05-27) — sin upload, sin macro VBA, sin VISI abierto requerido
 * (excepto durante el extract real que sí necesita COM).
 */
import { useCallback, useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { Folder, FileBox, ArrowUp, HardDrive, RefreshCw, Loader2, CheckCircle, AlertCircle, Play } from 'lucide-react'
import { clsx } from 'clsx'
import api from '../services/api'

interface BrowseEntry {
  name: string
  full_path: string
  is_dir: boolean
  is_wkf: boolean
  size_mb: number | null
  modified_at: string | null
}

interface BrowseResponse {
  cwd: string
  parent: string | null
  drives: string[]
  entries: BrowseEntry[]
}

interface ActiveJob {
  id: string
  wkf_filename: string
  die_number_detected: string | null
  status: string
  total_bodies_visi: number | null
  total_proposed_import: number | null
  total_inserted: number | null
  created_at: string
}

export default function VisiFileBrowser() {
  const navigate = useNavigate()
  const [browse, setBrowse] = useState<BrowseResponse | null>(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [pathInput, setPathInput] = useState('F:\\Troquel')
  const [triggering, setTriggering] = useState<string | null>(null)
  const [activeJobs, setActiveJobs] = useState<ActiveJob[]>([])
  const [strictPosicion, setStrictPosicion] = useState(true)

  const loadFolder = useCallback(async (path?: string) => {
    setLoading(true)
    setError(null)
    try {
      const url = path ? `/api/v1/visi/browse-folder?path=${encodeURIComponent(path)}` : '/api/v1/visi/browse-folder'
      const resp = await api.get<BrowseResponse>(url)
      setBrowse(resp.data)
      setPathInput(resp.data.cwd)
    } catch (err: any) {
      setError(err.response?.data?.detail || err.message || 'Error navegando folder')
    } finally {
      setLoading(false)
    }
  }, [])

  const loadActiveJobs = useCallback(async () => {
    try {
      const resp = await api.get<ActiveJob[]>('/api/v1/visi/jobs/active')
      setActiveJobs(resp.data)
    } catch {
      // silencioso — polling background
    }
  }, [])

  useEffect(() => {
    loadFolder('F:\\Troquel')
    loadActiveJobs()
    const interval = setInterval(loadActiveJobs, 3000)
    return () => clearInterval(interval)
  }, [loadFolder, loadActiveJobs])

  const triggerImport = useCallback(async (wkfPath: string, filename: string) => {
    setTriggering(filename)
    setError(null)
    try {
      await api.post('/api/v1/visi/trigger-from-bd', {
        wkf_path: wkfPath,
        strict_posicion: strictPosicion,
      })
      await loadActiveJobs()
    } catch (err: any) {
      setError(err.response?.data?.detail || err.message || 'Error creando trigger')
    } finally {
      setTriggering(null)
    }
  }, [strictPosicion, loadActiveJobs])

  const goToPreview = (jobId: string) => {
    navigate(`/visi/import?job_id=${jobId}`)
  }

  const fmtSize = (mb: number | null) => mb === null ? '' : `${mb.toFixed(1)} MB`

  return (
    <div className="p-6 max-w-7xl mx-auto">
      <div className="flex items-center justify-between mb-4">
        <div>
          <h1 className="text-2xl font-semibold text-gray-900">Importar troquel desde VISI</h1>
          <p className="text-sm text-gray-600 mt-1">
            Selecciona un archivo .wkf de cualquier folder. Backend dispara extract automático.
          </p>
        </div>
        <div className="flex items-center gap-3">
          <label className="flex items-center gap-2 text-sm">
            <input
              type="checkbox"
              checked={strictPosicion}
              onChange={(e) => setStrictPosicion(e.target.checked)}
              className="rounded"
            />
            Solo bodies con Posición Recanvis
          </label>
        </div>
      </div>

      {/* Path input + navigate */}
      <div className="bg-white rounded-lg shadow border border-gray-100 p-4 mb-4">
        <div className="flex items-center gap-2">
          <HardDrive size={16} className="text-gray-600 dark:text-gray-300" />
          <input
            type="text"
            value={pathInput}
            onChange={(e) => setPathInput(e.target.value)}
            onKeyDown={(e) => { if (e.key === 'Enter') { loadFolder(pathInput) } }}
            placeholder="Ruta absoluta del folder (ej: F:\Troquel)"
            className="flex-1 px-3 py-2 border border-gray-300 rounded text-sm font-mono"
          />
          <button
            type="button"
            onClick={() => loadFolder(pathInput)}
            className="px-4 py-2 bg-paver-gold text-white text-sm rounded hover:bg-paver-gold/90"
          >
            Ir
          </button>
          <button
            type="button"
            onClick={() => loadFolder(browse?.cwd)}
            title="Refrescar"
            className="p-2 text-gray-600 hover:text-paver-gold"
            disabled={loading}
          >
            {loading ? <Loader2 size={16} className="animate-spin" /> : <RefreshCw size={16} />}
          </button>
        </div>
        {browse?.drives.length ? (
          <div className="mt-2 flex items-center gap-2 text-xs text-gray-600 dark:text-gray-300">
            <span>Drives:</span>
            {browse.drives.map((d) => (
              <button
                key={d}
                onClick={() => loadFolder(d)}
                className="px-2 py-0.5 rounded bg-gray-100 hover:bg-gray-200"
              >
                {d}
              </button>
            ))}
          </div>
        ) : null}
      </div>

      {error && (
        <div className="bg-red-50 border border-red-200 text-red-800 px-4 py-3 rounded mb-4 flex items-center gap-2">
          <AlertCircle size={16} />
          {error}
        </div>
      )}

      {/* File listing */}
      <div className="bg-white rounded-lg shadow border border-gray-100 mb-6">
        <div className="border-b border-gray-100 px-4 py-2 text-xs text-gray-600 dark:text-gray-300 flex items-center gap-2 font-mono">
          <Folder size={14} />
          {browse?.cwd ?? '...'}
        </div>
        <table className="w-full text-sm">
          <thead className="bg-gray-50 text-xs text-gray-600 uppercase">
            <tr>
              <th className="px-4 py-2 text-left">Nombre</th>
              <th className="px-4 py-2 text-right">Tamaño</th>
              <th className="px-4 py-2 text-left">Modificado</th>
              <th className="px-4 py-2 text-right">Acción</th>
            </tr>
          </thead>
          <tbody>
            {browse?.parent && (
              <tr className="border-t border-gray-50 hover:bg-gray-25 cursor-pointer" onClick={() => loadFolder(browse.parent!)}>
                <td className="px-4 py-2 flex items-center gap-2 text-gray-600"><ArrowUp size={14} /> .. (subir)</td>
                <td colSpan={3}></td>
              </tr>
            )}
            {browse?.entries.map((entry) => (
              <tr key={entry.full_path} className="border-t border-gray-50 hover:bg-gray-50">
                <td className="px-4 py-2">
                  <button
                    type="button"
                    onClick={() => entry.is_dir ? loadFolder(entry.full_path) : undefined}
                    className={clsx(
                      'flex items-center gap-2 text-left',
                      entry.is_dir ? 'text-gray-900 hover:text-paver-gold cursor-pointer' : 'text-gray-700 cursor-default'
                    )}
                  >
                    {entry.is_dir ? <Folder size={14} className="text-paver-gold" /> : <FileBox size={14} className="text-blue-600" />}
                    {entry.name}
                  </button>
                </td>
                <td className="px-4 py-2 text-right text-xs text-gray-600 dark:text-gray-300">
                  {fmtSize(entry.size_mb)}
                </td>
                <td className="px-4 py-2 text-xs text-gray-600 dark:text-gray-300">
                  {entry.modified_at ? new Date(entry.modified_at).toLocaleString('es-ES') : ''}
                </td>
                <td className="px-4 py-2 text-right">
                  {entry.is_wkf && (
                    <button
                      type="button"
                      onClick={() => triggerImport(entry.full_path, entry.name)}
                      disabled={triggering === entry.name}
                      className={clsx(
                        'inline-flex items-center gap-1 px-3 py-1 rounded text-xs font-medium',
                        triggering === entry.name
                          ? 'bg-gray-200 text-gray-600 dark:text-gray-300 cursor-wait'
                          : 'bg-paver-gold text-white hover:bg-paver-gold/90'
                      )}
                    >
                      {triggering === entry.name ? (
                        <>
                          <Loader2 size={12} className="animate-spin" />
                          Disparando
                        </>
                      ) : (
                        <>
                          <Play size={12} />
                          Importar
                        </>
                      )}
                    </button>
                  )}
                </td>
              </tr>
            ))}
            {!loading && browse && browse.entries.length === 0 && (
              <tr>
                <td colSpan={4} className="px-4 py-8 text-center text-sm text-gray-500 dark:text-gray-400">
                  Folder vacío (sin subcarpetas ni archivos .wkf)
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>

      {/* Active jobs */}
      {activeJobs.length > 0 && (
        <div className="bg-white rounded-lg shadow border border-gray-100">
          <div className="border-b border-gray-100 px-4 py-2 text-sm font-medium text-gray-700">
            Jobs activos ({activeJobs.length}) — auto-polling cada 3s
          </div>
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-xs text-gray-600 uppercase">
              <tr>
                <th className="px-4 py-2 text-left">Archivo</th>
                <th className="px-4 py-2 text-left">Troquel</th>
                <th className="px-4 py-2 text-left">Estado</th>
                <th className="px-4 py-2 text-right">Bodies/Propuestas</th>
                <th className="px-4 py-2 text-right">Acción</th>
              </tr>
            </thead>
            <tbody>
              {activeJobs.map((job) => (
                <tr key={job.id} className="border-t border-gray-50">
                  <td className="px-4 py-2 font-mono text-xs">{job.wkf_filename}</td>
                  <td className="px-4 py-2">{job.die_number_detected || '?'}</td>
                  <td className="px-4 py-2">
                    <span className={clsx(
                      'inline-flex items-center gap-1 px-2 py-0.5 rounded text-xs',
                      job.status === 'extracting' && 'bg-blue-100 text-blue-700',
                      job.status === 'ready_for_review' && 'bg-green-100 text-green-700',
                      job.status === 'confirming' && 'bg-amber-100 text-amber-700',
                    )}>
                      {job.status === 'extracting' && <Loader2 size={10} className="animate-spin" />}
                      {job.status === 'ready_for_review' && <CheckCircle size={10} />}
                      {job.status}
                    </span>
                  </td>
                  <td className="px-4 py-2 text-right text-xs text-gray-600">
                    {job.total_bodies_visi ?? '-'} / {job.total_proposed_import ?? '-'}
                  </td>
                  <td className="px-4 py-2 text-right">
                    {job.status === 'ready_for_review' && (
                      <button
                        type="button"
                        onClick={() => goToPreview(job.id)}
                        className="px-3 py-1 bg-green-600 text-white text-xs rounded hover:bg-green-700"
                      >
                        Revisar
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}
