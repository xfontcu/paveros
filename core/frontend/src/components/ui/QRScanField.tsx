/**
 * QRScanField — PaverOS Zero-Typing Pilar 2
 *
 * Wrapper reutilizable para campos identificador (máquina, troquel, lote,
 * componente) que deben capturarse por scan QR/barcode en lugar de tecleo.
 *
 * Estrategia escáner (fallback chain):
 *   1. react-qr-reader o html5-qrcode si instaladas (PENDIENTE — TODO).
 *   2. Input type=file capture=environment (PWA móvil): el navegador abre
 *      cámara, el usuario captura QR como foto y se envía a
 *      decoderEndpoint (vision OCR backend) — patrón existente en
 *      IncidentCreateForm.tsx.
 *   3. Manual input opcional (allowManualInput=true) — EXEMPT del Zero-
 *      Typing por compatibilidad legacy (ej. códigos legibles a ojo).
 *
 * NOTA: cuando se instalen `html5-qrcode` o `react-qr-reader` se sustituye
 * el modal del paso 2 por uno con stream de vídeo en vivo. La firma
 * pública del componente NO cambia — el caller no se entera.
 */
import { useState, useRef, useCallback, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { QrCode, X, AlertCircle, Loader2 } from 'lucide-react'
import api from '../../services/api'

export interface QRScanFieldProps {
  value?: string
  /** Si el decoder devuelve objeto, decoded contiene el payload completo. */
  onChange?: (code: string, decoded?: unknown) => void
  placeholder?: string
  /** Endpoint POST que recibe la imagen QR y devuelve { code, ... } */
  decoderEndpoint?: string
  /** Si true: muestra input text como fallback. Default false (Zero-Typing strict). */
  allowManualInput?: boolean
  disabled?: boolean
  required?: boolean
  'data-testid'?: string
}

type ScanState = 'idle' | 'opening' | 'scanning' | 'decoding' | 'error'

const DEFAULT_DECODER = '/qr/decode'

/**
 * Detecta si hay librería de scanner JS instalada para usar stream live.
 * Por ahora siempre false (no instalada según package.json). Cuando se
 * instale `html5-qrcode` o `react-qr-reader`, este check pasa a true y
 * habilita el modo cámara live.
 */
function hasLiveScannerLib(): boolean {
  // TODO: cuando Director apruebe `pnpm add html5-qrcode`, cambiar a:
  //   try { return !!(await import('html5-qrcode')) } catch { return false }
  return false
}

export function QRScanField({
  value = '',
  onChange,
  placeholder,
  decoderEndpoint = DEFAULT_DECODER,
  allowManualInput = false,
  disabled = false,
  required = false,
  'data-testid': testId,
}: QRScanFieldProps) {
  const { t } = useTranslation()
  const [state, setState] = useState<ScanState>('idle')
  const [modalOpen, setModalOpen] = useState(false)
  const [errorMsg, setErrorMsg] = useState<string | null>(null)
  const [internalCode, setInternalCode] = useState<string>(value)
  const fileInputRef = useRef<HTMLInputElement | null>(null)
  const mountedRef = useRef(true)

  useEffect(() => {
    setInternalCode(value)
  }, [value])

  useEffect(() => {
    if (!hasLiveScannerLib()) {
      // eslint-disable-next-line no-console
      console.warn(
        '[QRScanField] QR scanner library missing, requires pnpm install html5-qrcode (or react-qr-reader). ' +
          'Falling back to camera-capture file input.'
      )
    }
    return () => {
      mountedRef.current = false
    }
  }, [])

  const applyCode = useCallback(
    (code: string, decoded?: unknown) => {
      if (!mountedRef.current) return
      setInternalCode(code)
      onChange?.(code, decoded)
      setState('idle')
      setErrorMsg(null)
      setModalOpen(false)
    },
    [onChange]
  )

  /**
   * Envía la imagen capturada al endpoint de decodificación QR (vision OCR).
   * Patrón extraído de IncidentCreateForm.tsx líneas 195-227.
   */
  const decodeImage = useCallback(
    async (file: File) => {
      setState('decoding')
      setErrorMsg(null)
      const fd = new FormData()
      fd.append('image', file)
      try {
        const r = await api.post(decoderEndpoint, fd, {
          headers: { 'Content-Type': 'multipart/form-data' },
        })
        const data = (r.data ?? {}) as { code?: string; value?: string; [k: string]: unknown }
        const code = (data.code ?? data.value ?? '') as string
        if (code) {
          applyCode(code, data)
        } else {
          setState('error')
          setErrorMsg(t('qr.error_decode'))
        }
      } catch (err) {
        if (!mountedRef.current) return
        setState('error')
        setErrorMsg(t('qr.error_decode'))
        // eslint-disable-next-line no-console
        console.warn('[QRScanField] decode error — zeroTypingExempt', err)
      }
    },
    [applyCode, decoderEndpoint, t]
  )

  const onFileCaptured = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      const file = e.target.files?.[0] ?? null
      // Reset para permitir re-capturas idénticas.
      if (fileInputRef.current) fileInputRef.current.value = ''
      if (!file) {
        setState('idle')
        setModalOpen(false)
        return
      }
      void decodeImage(file)
    },
    [decodeImage]
  )

  const openScanner = useCallback(() => {
    if (disabled) return
    setErrorMsg(null)
    setState('opening')
    setModalOpen(true)
    // Disparo inmediato del input capture: en móvil abre cámara trasera,
    // en desktop abre selector de fichero (degrada con gracia).
    // setTimeout 0 para asegurar que el ref esté montado.
    setTimeout(() => {
      if (mountedRef.current) fileInputRef.current?.click()
      setState('scanning')
    }, 0)
  }, [disabled])

  const closeScanner = useCallback(() => {
    setModalOpen(false)
    setState('idle')
  }, [])

  const handleManualChange = useCallback(
    (e: React.ChangeEvent<HTMLInputElement>) => {
      const next = e.target.value
      setInternalCode(next)
      onChange?.(next)
    },
    [onChange]
  )

  return (
    <div className="w-full space-y-2" data-testid={testId ?? 'qr-scan-field'}>
      <div className="flex items-center gap-2">
        {allowManualInput ? (
          <input
            type="text"
            value={internalCode}
            onChange={handleManualChange}
            placeholder={placeholder ?? t('qr.button_scan')}
            disabled={disabled}
            required={required}
            data-testid={`${testId ?? 'qr-scan-field'}-input`}
            className="flex-1 px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 disabled:bg-gray-50"
          />
        ) : (
          <div
            className="flex-1 px-3 py-2 border border-gray-200 rounded-lg text-sm bg-gray-50 text-gray-700 min-h-[2.5rem] flex items-center"
            data-testid={`${testId ?? 'qr-scan-field'}-display`}
          >
            {internalCode || <span className="text-gray-400">{placeholder ?? t('qr.button_scan')}</span>}
          </div>
        )}

        <button
          type="button"
          onClick={openScanner}
          disabled={disabled || state === 'decoding'}
          aria-label={t('qr.button_scan')}
          data-testid={`${testId ?? 'qr-scan-field'}-button`}
          className={`flex items-center gap-1 px-3 py-2 border border-paver-blue text-paver-blue rounded-lg text-sm hover:bg-paver-blue/5 disabled:opacity-50 disabled:cursor-not-allowed shrink-0`}
        >
          {state === 'decoding' ? (
            <Loader2 size={14} className="animate-spin" aria-hidden />
          ) : (
            <QrCode size={14} aria-hidden />
          )}
          <span>{state === 'decoding' ? t('qr.scanning') : t('qr.button_scan')}</span>
        </button>

        {/* Input file oculto: capture=environment abre cámara trasera en móvil. */}
        <input
          ref={fileInputRef}
          type="file"
          accept="image/*"
          capture="environment"
          className="hidden"
          onChange={onFileCaptured}
          data-testid={`${testId ?? 'qr-scan-field'}-file-input`}
        />
      </div>

      {errorMsg && (
        <div
          role="alert"
          data-testid={`${testId ?? 'qr-scan-field'}-error`}
          className="flex items-center gap-2 text-xs text-red-600 bg-red-50 border border-red-200 rounded-lg px-3 py-2"
        >
          <AlertCircle size={14} aria-hidden />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* Modal escáner — visible solo mientras se solicita captura.
         Cuando html5-qrcode esté instalado, este modal hospedará el
         <div id="qr-reader" /> con stream live. Por ahora, mientras el
         input file está abierto en el sistema, el modal queda como
         indicador de actividad + botón cancelar. */}
      {modalOpen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/50"
          role="dialog"
          aria-modal="true"
          aria-label={t('qr.modal_title')}
          data-testid={`${testId ?? 'qr-scan-field'}-modal`}
        >
          <div className="bg-white rounded-lg shadow-xl w-full max-w-md mx-4 p-4">
            <div className="flex items-center justify-between mb-3">
              <h3 className="text-sm font-semibold text-gray-800 flex items-center gap-2">
                <QrCode size={16} className="text-paver-blue" aria-hidden />
                {t('qr.modal_title')}
              </h3>
              <button
                type="button"
                onClick={closeScanner}
                aria-label="Close"
                className="text-gray-400 hover:text-gray-600"
                data-testid={`${testId ?? 'qr-scan-field'}-modal-close`}
              >
                <X size={18} />
              </button>
            </div>

            <div className="border-2 border-dashed border-gray-300 rounded-lg p-8 text-center text-sm text-gray-500">
              {state === 'decoding' ? (
                <div className="flex flex-col items-center gap-2">
                  <Loader2 size={32} className="animate-spin text-paver-blue" aria-hidden />
                  <span>{t('qr.scanning')}</span>
                </div>
              ) : (
                <div className="flex flex-col items-center gap-2">
                  <QrCode size={48} className="text-gray-400" aria-hidden />
                  <span>{t('qr.scanning')}</span>
                  <button
                    type="button"
                    onClick={() => fileInputRef.current?.click()}
                    className="mt-2 px-3 py-1 border border-paver-blue text-paver-blue rounded-md text-xs hover:bg-paver-blue/5"
                    data-testid={`${testId ?? 'qr-scan-field'}-modal-retry`}
                  >
                    {t('qr.button_scan')}
                  </button>
                </div>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

export default QRScanField
