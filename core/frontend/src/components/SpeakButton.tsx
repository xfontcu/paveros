/**
 * SpeakButton — Botón "Escuchar respuesta IA" (V501 fase F5).
 *
 * Usa useSpeakResponse hook. Estados visuales:
 *   - idle:         botón ▶ "Escuchar"
 *   - synthesizing: spinner + "Generando..."
 *   - ready/playing: <audio controls> autoplay
 *   - error:        ⚠ + tooltip con mensaje
 *
 * Director #44 zero-typing: botón sin escritura de usuario.
 */
import { useEffect, useRef } from 'react'
import { Volume2, Loader2, AlertTriangle } from 'lucide-react'
import { clsx } from 'clsx'
import useSpeakResponse, { type SpeakOptions } from '../hooks/useSpeakResponse'

interface SpeakButtonProps {
  text: string
  options?: SpeakOptions
  className?: string
  size?: number
  /** 'full' = icono + texto ("Escuchar"). 'icon' = solo icono (top-right discreto). */
  variant?: 'full' | 'icon'
}

export default function SpeakButton({ text, options, className, size = 14, variant = 'full' }: SpeakButtonProps) {
  const { status, audioUrl, error, speak } = useSpeakResponse()
  const audioRef = useRef<HTMLAudioElement | null>(null)
  const isIcon = variant === 'icon'

  useEffect(() => {
    if (audioUrl && audioRef.current) {
      audioRef.current.load()
      audioRef.current.play().catch(() => {
        // Autoplay puede bloquearse; el usuario clica el control nativo.
      })
    }
  }, [audioUrl])

  if (status === 'error') {
    return (
      <span
        title={error ?? 'Error TTS'}
        className={clsx('inline-flex items-center gap-1 text-red-500', isIcon ? '' : 'text-[10px]', className)}
      >
        <AlertTriangle size={size} />
        {!isIcon && 'TTS'}
      </span>
    )
  }

  if (status === 'synthesizing') {
    return (
      <span
        title={isIcon ? 'Generando audio...' : undefined}
        className={clsx('inline-flex items-center gap-1 text-paver-gold', isIcon ? '' : 'text-[10px]', className)}
      >
        <Loader2 size={size} className="animate-spin" />
        {!isIcon && 'Generando...'}
      </span>
    )
  }

  if (status === 'ready' && audioUrl) {
    // En modo icon: audio con autoPlay attribute + key={audioUrl} forces remount → reproduce sin race.
    if (isIcon) {
      return (
        <>
          <audio key={audioUrl} ref={audioRef} src={audioUrl} className="hidden" autoPlay />
          <button
            type="button"
            onClick={() => { audioRef.current?.load(); audioRef.current?.play().catch(() => {}) }}
            title="Reproducir audio"
            className={clsx(
              'inline-flex items-center justify-center text-paver-gold hover:text-paver-gold/80 transition-colors',
              className
            )}
          >
            <Volume2 size={size} />
          </button>
        </>
      )
    }
    return (
      <audio
        ref={audioRef}
        controls
        className={clsx('h-6', className)}
        src={audioUrl}
      />
    )
  }

  return (
    <button
      type="button"
      onClick={() => speak(text, options)}
      title="Escuchar respuesta"
      className={clsx(
        'inline-flex items-center text-paver-gold hover:text-paver-gold/80 transition-colors disabled:opacity-50',
        isIcon ? 'justify-center' : 'gap-1 text-[10px]',
        className
      )}
      disabled={!text.trim()}
    >
      <Volume2 size={size} />
      {!isIcon && 'Escuchar'}
    </button>
  )
}
