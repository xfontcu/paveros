/**
 * V479 — ImportVisiTroquel
 * Wizard 3 pasos para importar componentes desde un .wkf VISI con validación
 * Director + audit completo.
 *   1. Selección archivo (ruta servidor o upload)
 *   2. Preview tabla editable (accepted/is_spare_part_override)
 *   3. Confirmación → POST batch a BD
 *
 * Filtro estricto V479: solo bodies con campo `Posición` Recanvis rellenado.
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { Upload, Loader2, CheckCircle, XCircle, AlertTriangle, FileCode, ArrowLeft } from 'lucide-react'
import { visi } from '../services/api'
import { Button, Card } from '../components/ui'
import clsx from 'clsx'

type Step = 'select' | 'uploading' | 'extracting' | 'review' | 'confirming' | 'done' | 'error'

interface ComponentRow {
  id: string
  body_index: number
  position_code: string
  position_source?: string
  visi_body_name?: string
  descripcion?: string
  tipo_componente?: string
  material?: string
  cantidad?: number
  proveedor?: string
  bbox_x_mm?: number
  bbox_y_mm?: number
  bbox_z_mm?: number
  accepted_by_director: boolean
  is_spare_part_override?: boolean | null
}

export default function ImportVisiTroquel() {
  useTranslation()
  const [step, setStep] = useState<Step>('select')
  const [wkfFile, setWkfFile] = useState<File | null>(null)
  const [dieOverride, setDieOverride] = useState('')
  const [jobId, setJobId] = useState<string | null>(null)
  const [jobStatus, setJobStatus] = useState<any>(null)
  const [components, setComponents] = useState<ComponentRow[]>([])
  const [errorMsg, setErrorMsg] = useState<string | null>(null)
  const [confirmResult, setConfirmResult] = useState<{ inserted: number; skipped: number } | null>(null)
  const [uploadPct, setUploadPct] = useState<number>(0)

  // Polling status mientras extracting
  useEffect(() => {
    if (step !== 'extracting' || !jobId) return
    const interval = setInterval(async () => {
      try {
        const data = await visi.previewImportStatus(jobId)
        setJobStatus(data)
        if (data.status === 'ready_for_review') {
          setComponents(data.components)
          setStep('review')
          clearInterval(interval)
        } else if (data.status === 'error') {
          setErrorMsg(data.error_message || 'Error desconocido')
          setStep('error')
          clearInterval(interval)
        }
      } catch (e: any) {
        setErrorMsg(e?.message || 'Polling error')
        setStep('error')
        clearInterval(interval)
      }
    }, 2000)
    return () => clearInterval(interval)
  }, [step, jobId])

  const handleStartImport = async () => {
    if (!wkfFile) return
    setErrorMsg(null)
    setUploadPct(0)
    setStep('uploading')
    try {
      const res = await visi.previewImportUpload(
        wkfFile,
        dieOverride.trim() || undefined,
        (pct) => setUploadPct(pct)
      )
      setJobId(res.job_id)
      setStep('extracting')
    } catch (e: any) {
      setErrorMsg(e?.response?.data?.detail || e?.message || 'No se pudo subir el archivo')
      setStep('error')
    }
  }

  const toggleAccept = (id: string) => {
    setComponents(prev => prev.map(c =>
      c.id === id ? { ...c, accepted_by_director: !c.accepted_by_director } : c
    ))
  }

  const toggleSparePart = (id: string) => {
    setComponents(prev => prev.map(c => {
      if (c.id !== id) return c
      // NULL → true → false → NULL (cycle override)
      const current = c.is_spare_part_override
      const next = current === null || current === undefined ? true : current === true ? false : null
      return { ...c, is_spare_part_override: next }
    }))
  }

  const handleAcceptAll = () => {
    setComponents(prev => prev.map(c => ({ ...c, accepted_by_director: true })))
  }
  const handleRejectAll = () => {
    setComponents(prev => prev.map(c => ({ ...c, accepted_by_director: false })))
  }

  const handleConfirm = async () => {
    if (!jobId) return
    setStep('confirming')
    try {
      const decisions = components.map(c => ({
        component_id: c.id,
        accepted: c.accepted_by_director,
        is_spare_part_override: c.is_spare_part_override,
      }))
      const res = await visi.confirmImport(jobId, decisions)
      setConfirmResult({ inserted: res.inserted, skipped: res.skipped })
      setStep('done')
    } catch (e: any) {
      setErrorMsg(e?.response?.data?.detail || e?.message || 'Error al confirmar')
      setStep('error')
    }
  }

  const handleCancel = async () => {
    if (jobId) {
      try { await visi.cancelImport(jobId) } catch {}
    }
    resetWizard()
  }

  const resetWizard = () => {
    setStep('select')
    setJobId(null)
    setJobStatus(null)
    setComponents([])
    setErrorMsg(null)
    setConfirmResult(null)
  }

  const acceptedCount = components.filter(c => c.accepted_by_director).length
  const totalCount = components.length

  return (
    <div className="container mx-auto p-6 max-w-7xl">
      <div className="flex items-center gap-3 mb-6">
        <FileCode className="w-8 h-8 text-blue-600" />
        <div>
          <h1 className="text-2xl font-bold">Importar Componentes desde VISI</h1>
          <p className="text-sm text-gray-600">
            V479: extract → preview → validar → import. Filtro estricto: solo bodies con campo Posición rellenado en VISI.
          </p>
        </div>
      </div>

      {/* Stepper visual */}
      <div className="flex items-center gap-2 mb-8">
        {['select', 'extracting', 'review', 'done'].map((s, i) => (
          <div key={s} className="flex items-center gap-2">
            <div className={clsx(
              'w-8 h-8 rounded-full flex items-center justify-center text-sm font-medium',
              step === s ? 'bg-blue-600 text-white' :
                ['done'].includes(step) || (['review','confirming','done'].includes(step) && ['select','extracting'].includes(s)) ||
                (['extracting','review','confirming','done'].includes(step) && s === 'select')
                  ? 'bg-green-500 text-white' : 'bg-gray-200 text-gray-600 dark:text-gray-300'
            )}>
              {i + 1}
            </div>
            <span className="text-sm">{s === 'select' ? 'Archivo' : s === 'extracting' ? 'Extraer' : s === 'review' ? 'Validar' : 'Importar'}</span>
            {i < 3 && <div className="w-8 h-px bg-gray-300" />}
          </div>
        ))}
      </div>

      {/* PASO 1: Selección con file picker */}
      {step === 'select' && (
        <Card>
          <div className="space-y-4 p-6">
            <h2 className="text-lg font-semibold">Selecciona el archivo .wkf de VISI</h2>
            <div>
              <label className="block text-sm font-medium mb-1">Archivo (.wkf)</label>
              <div className="flex items-center gap-3">
                <label className="cursor-pointer inline-flex items-center px-4 py-2 border border-blue-600 rounded text-blue-600 hover:bg-blue-50">
                  <Upload className="w-4 h-4 mr-2" />
                  Examinar Windows...
                  <input
                    type="file"
                    accept=".wkf"
                    onChange={e => setWkfFile(e.target.files?.[0] ?? null)}
                    className="hidden"
                  />
                </label>
                {wkfFile && (
                  <div className="text-sm">
                    <p className="font-mono">{wkfFile.name}</p>
                    <p className="text-xs text-gray-600 dark:text-gray-300">{(wkfFile.size / 1024 / 1024).toFixed(2)} MB</p>
                  </div>
                )}
              </div>
              <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">
                VISI debe tener el campo <b>Posición</b> Recanvis rellenado en cada body. Filtro estricto V479 — sin Posición no se importa.
              </p>
            </div>
            <div>
              <label className="block text-sm font-medium mb-1">Util Nº override (opcional)</label>
              <input
                type="text"
                value={dieOverride}
                onChange={e => setDieOverride(e.target.value)}
                placeholder="M-XXXX (vacío = autodetect)"
                className="w-full border rounded px-3 py-2"
              />
            </div>
            <div className="flex gap-2">
              <Button onClick={handleStartImport} disabled={!wkfFile}>
                <Upload className="w-4 h-4 mr-2" />Subir y analizar
              </Button>
            </div>
          </div>
        </Card>
      )}

      {/* PASO 1b: Uploading (progress bar) */}
      {step === 'uploading' && (
        <Card>
          <div className="flex flex-col items-center justify-center py-12 gap-3">
            <Upload className="w-12 h-12 text-blue-600" />
            <p className="text-lg">Subiendo {wkfFile?.name} al servidor…</p>
            <div className="w-full max-w-md">
              <div className="bg-gray-200 rounded-full h-3 overflow-hidden">
                <div
                  className="bg-blue-600 h-full transition-all duration-200 ease-out"
                  style={{ width: `${uploadPct}%` }}
                />
              </div>
              <p className="text-center text-sm text-gray-600 mt-2">
                {uploadPct}% · {wkfFile && (wkfFile.size / 1024 / 1024).toFixed(1)} MB total
              </p>
            </div>
            <p className="text-xs text-gray-500 dark:text-gray-400 mt-2">
              Archivos .wkf grandes (~300MB) tardan 1-2 min. Timeout 10 min.
            </p>
          </div>
        </Card>
      )}

      {/* PASO 2: Extracting (spinner + polling) */}
      {step === 'extracting' && (
        <Card>
          <div className="flex flex-col items-center justify-center py-12 gap-3">
            <Loader2 className="w-12 h-12 animate-spin text-blue-600" />
            <p className="text-lg">Extrayendo bodies de VISI + adaptando…</p>
            <p className="text-sm text-gray-600 dark:text-gray-300">
              Job ID: <code className="bg-gray-100 px-1">{jobId}</code>
            </p>
            <p className="text-xs text-gray-500 dark:text-gray-400">VISI tarda 1-4s/100 bodies. Espera mientras polling cada 2s.</p>
          </div>
        </Card>
      )}

      {/* PASO 3: Review tabla */}
      {step === 'review' && (
        <div className="space-y-4">
          <Card>
            <div className="p-4 bg-blue-50 border-l-4 border-blue-500">
              <div className="flex justify-between items-center">
                <div>
                  <p className="font-semibold">{jobStatus?.wkf_filename} · Troquel {jobStatus?.die_number_detected}</p>
                  <p className="text-sm text-gray-600">
                    {jobStatus?.total_bodies_visi} bodies VISI ·
                    {' '}<b>{jobStatus?.total_with_posicion}</b> con Posición rellenada ·
                    {' '}{jobStatus?.total_skipped_extract} descartados (sin Posición o no numérica 4d)
                  </p>
                </div>
                <div className="text-right">
                  <p className="text-2xl font-bold text-green-600">{acceptedCount}<span className="text-base text-gray-500 dark:text-gray-400">/{totalCount}</span></p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">aceptados</p>
                </div>
              </div>
            </div>
          </Card>

          <div className="flex gap-2">
            <Button onClick={handleAcceptAll} variant="secondary">Aceptar todos</Button>
            <Button onClick={handleRejectAll} variant="secondary">Rechazar todos</Button>
            <div className="flex-1" />
            <Button onClick={handleCancel} variant="secondary">
              <ArrowLeft className="w-4 h-4 mr-1" />Cancelar
            </Button>
            <Button onClick={handleConfirm} disabled={acceptedCount === 0}>
              <CheckCircle className="w-4 h-4 mr-2" />
              Importar {acceptedCount} componentes
            </Button>
          </div>

          <Card>
            <div className="overflow-x-auto">
              <table className="min-w-full text-sm">
                <thead className="bg-gray-50 border-b">
                  <tr>
                    <th className="px-3 py-2 text-left"><input type="checkbox"
                      checked={acceptedCount === totalCount && totalCount > 0}
                      onChange={e => e.target.checked ? handleAcceptAll() : handleRejectAll()} /></th>
                    <th className="px-3 py-2 text-left">Posición</th>
                    <th className="px-3 py-2 text-left">Origen</th>
                    <th className="px-3 py-2 text-left">Nombre VISI</th>
                    <th className="px-3 py-2 text-left">Tipo</th>
                    <th className="px-3 py-2 text-left">Material</th>
                    <th className="px-3 py-2 text-right">Cantidad</th>
                    <th className="px-3 py-2 text-left">Recambio</th>
                  </tr>
                </thead>
                <tbody>
                  {components.map(c => (
                    <tr key={c.id} className={clsx(
                      'border-b hover:bg-gray-50',
                      !c.accepted_by_director && 'opacity-40 bg-red-50'
                    )}>
                      <td className="px-3 py-2">
                        <input type="checkbox" checked={c.accepted_by_director}
                          onChange={() => toggleAccept(c.id)} />
                      </td>
                      <td className="px-3 py-2 font-mono font-semibold">{c.position_code}</td>
                      <td className="px-3 py-2 text-xs text-gray-600 dark:text-gray-300">{c.position_source}</td>
                      <td className="px-3 py-2">{c.visi_body_name || c.descripcion || '—'}</td>
                      <td className="px-3 py-2">{c.tipo_componente || '—'}</td>
                      <td className="px-3 py-2">{c.material || '—'}</td>
                      <td className="px-3 py-2 text-right">{c.cantidad ?? '—'}</td>
                      <td className="px-3 py-2">
                        <button
                          onClick={() => toggleSparePart(c.id)}
                          className={clsx(
                            'px-2 py-1 rounded text-xs font-medium',
                            c.is_spare_part_override === true ? 'bg-green-100 text-green-700' :
                            c.is_spare_part_override === false ? 'bg-red-100 text-red-700' :
                            'bg-gray-100 text-gray-600 dark:text-gray-300'
                          )}
                          title="Click para alternar override (auto MDCT / Sí / No)"
                        >
                          {c.is_spare_part_override === true ? '✓ Sí' :
                           c.is_spare_part_override === false ? '✗ No' :
                           'Auto MDCT'}
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {totalCount === 0 && (
                <div className="p-8 text-center text-gray-600 dark:text-gray-300">
                  <AlertTriangle className="w-10 h-10 mx-auto mb-2 text-yellow-500" />
                  Ningún body con campo Posición Recanvis rellenado. El operario VISI debe completar el campo antes de importar.
                </div>
              )}
            </div>
          </Card>
        </div>
      )}

      {/* PASO 4: Confirming */}
      {step === 'confirming' && (
        <Card>
          <div className="flex flex-col items-center justify-center py-12 gap-3">
            <Loader2 className="w-12 h-12 animate-spin text-blue-600" />
            <p className="text-lg">Insertando componentes en BD…</p>
          </div>
        </Card>
      )}

      {/* PASO 5: Done */}
      {step === 'done' && confirmResult && (
        <Card>
          <div className="flex flex-col items-center justify-center py-12 gap-4">
            <CheckCircle className="w-16 h-16 text-green-600" />
            <h2 className="text-2xl font-bold">Importación completada</h2>
            <div className="text-center space-y-1">
              <p className="text-lg"><b>{confirmResult.inserted}</b> componentes insertados en BD</p>
              {confirmResult.skipped > 0 && (
                <p className="text-sm text-yellow-600">{confirmResult.skipped} saltados (duplicados de posición+revisión)</p>
              )}
              <p className="text-xs text-gray-600 dark:text-gray-300">Job auditado en engineering.visi_import_jobs · audit_ledger</p>
            </div>
            <Button onClick={resetWizard}>Importar otro troquel</Button>
          </div>
        </Card>
      )}

      {/* ERROR */}
      {step === 'error' && (
        <Card>
          <div className="flex flex-col items-center justify-center py-12 gap-3">
            <XCircle className="w-16 h-16 text-red-600" />
            <h2 className="text-xl font-bold">Error</h2>
            <p className="text-sm text-red-700 max-w-2xl text-center">{errorMsg}</p>
            <Button onClick={resetWizard} variant="secondary">Volver al inicio</Button>
          </div>
        </Card>
      )}
    </div>
  )
}
