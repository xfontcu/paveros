/**
 * useBehavioralTracking - Captura dinámicas de comportamiento del usuario
 *
 * Rastrea:
 * - Keystroke dynamics (velocidad, ritmo, intervalos)
 * - Mouse dynamics (velocidad, aceleración, patrones)
 * - Click patterns
 *
 * Envía datos cada 30 segundos al backend para entrenamiento de perfiles
 */

import { useEffect, useRef, useCallback } from 'react'
import api from '../services/api'
import { logger } from '../utils/logger'

// crypto.randomUUID() solo existe en secure contexts (https / localhost). Fallback para HTTP IP.
function generateSessionId(): string {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID()
  }
  return 'sid-' + Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 12)
}

interface KeystrokeMetrics {
  keypress_count: number
  avg_keystroke_interval_ms: number
  keystroke_speed_wpm: number
  keystroke_variance: number
  last_keystroke_ts: number
}

interface MouseMetrics {
  mouse_move_count: number
  avg_mouse_velocity: number
  avg_mouse_acceleration: number
  click_count: number
  last_move_ts: number
}

interface BehavioralData {
  session_id: string
  keystroke_metrics: KeystrokeMetrics
  mouse_metrics: MouseMetrics
  timestamp: string
  device_fingerprint: string
}

export function useBehavioralTracking(enabled: boolean = true) {
  // En dev mode el endpoint behavioral-data falla con 422/401 -> spam consola.
  // Tracking biometrico solo importa en produccion para anti-fraud.
  if (import.meta.env.DEV) enabled = false
  const metricsRef = useRef({
    keystroke_intervals: [] as number[],
    keystroke_count: 0,
    last_keystroke_ts: 0,

    mouse_positions: [] as Array<{x: number; y: number; ts: number}>,
    mouse_move_count: 0,
    last_mouse_ts: 0,

    click_count: 0,
  })

  const sessionIdRef = useRef<string>(generateSessionId())

  // Capturar keydown para medir velocidad de tecleo
  const handleKeyDown = useCallback((e: KeyboardEvent) => {
    if (!enabled) return

    const now = Date.now()
    const metrics = metricsRef.current

    // Ignorar teclas especiales (Ctrl, Alt, Shift, etc.)
    if (['Control', 'Alt', 'Shift', 'Meta'].includes(e.key)) return

    if (metrics.last_keystroke_ts > 0) {
      const interval = now - metrics.last_keystroke_ts
      metrics.keystroke_intervals.push(interval)
      // Mantener solo últimos 100 intervalos
      if (metrics.keystroke_intervals.length > 100) {
        metrics.keystroke_intervals.shift()
      }
    }

    metrics.keystroke_count++
    metrics.last_keystroke_ts = now
  }, [enabled])

  // Capturar mousemove para medir dinámicas de ratón
  const handleMouseMove = useCallback((e: MouseEvent) => {
    if (!enabled) return

    const now = Date.now()
    const metrics = metricsRef.current

    metrics.mouse_positions.push({
      x: e.clientX,
      y: e.clientY,
      ts: now,
    })

    // Mantener solo últimas 50 posiciones
    if (metrics.mouse_positions.length > 50) {
      metrics.mouse_positions.shift()
    }

    metrics.mouse_move_count++
    metrics.last_mouse_ts = now
  }, [enabled])

  // Capturar clicks
  const handleClick = useCallback(() => {
    if (!enabled) return
    metricsRef.current.click_count++
  }, [enabled])

  // Calcular velocidad de tecleo (palabras por minuto)
  const calculateKeystrokeSpeed = (): number => {
    const metrics = metricsRef.current
    if (metrics.keystroke_count < 5) return 0

    // Asumir ~5 caracteres por palabra
    const words = metrics.keystroke_count / 5
    const minutes = 1 / 60 // Asumiendo período de reporte es variable
    return Math.round(words / minutes)
  }

  // Calcular varianza en keystroke intervals
  const calculateKeystrokeVariance = (): number => {
    const intervals = metricsRef.current.keystroke_intervals
    if (intervals.length < 2) return 0

    const avg = intervals.reduce((a, b) => a + b, 0) / intervals.length
    const variance = intervals.reduce((sum, val) => sum + Math.pow(val - avg, 2), 0) / intervals.length
    return Math.sqrt(variance) // Standard deviation
  }

  // Calcular velocidad de ratón (pixels/ms)
  const calculateMouseVelocity = (): number => {
    const positions = metricsRef.current.mouse_positions
    if (positions.length < 2) return 0

    let totalDistance = 0
    let totalTime = 0

    for (let i = 1; i < positions.length; i++) {
      const dx = positions[i].x - positions[i - 1].x
      const dy = positions[i].y - positions[i - 1].y
      const distance = Math.sqrt(dx * dx + dy * dy)
      const time = positions[i].ts - positions[i - 1].ts

      totalDistance += distance
      totalTime += time
    }

    return totalTime > 0 ? totalDistance / totalTime : 0
  }

  // Calcular aceleración de ratón
  const calculateMouseAcceleration = (): number => {
    const positions = metricsRef.current.mouse_positions
    if (positions.length < 3) return 0

    let accelerations = []

    for (let i = 1; i < positions.length - 1; i++) {
      const v1 = Math.sqrt(
        Math.pow(positions[i].x - positions[i - 1].x, 2) +
        Math.pow(positions[i].y - positions[i - 1].y, 2)
      ) / (positions[i].ts - positions[i - 1].ts)

      const v2 = Math.sqrt(
        Math.pow(positions[i + 1].x - positions[i].x, 2) +
        Math.pow(positions[i + 1].y - positions[i].y, 2)
      ) / (positions[i + 1].ts - positions[i].ts)

      accelerations.push(Math.abs(v2 - v1))
    }

    return accelerations.length > 0
      ? accelerations.reduce((a, b) => a + b, 0) / accelerations.length
      : 0
  }

  // Obtener fingerprint del dispositivo (simplificado)
  const getDeviceFingerprint = (): string => {
    return [
      navigator.userAgent,
      navigator.language,
      new Date().getTimezoneOffset(),
      screen.width + 'x' + screen.height,
    ].join('|')
  }

  // Compilar datos comportamentales
  const compileBehavioralData = (): BehavioralData => {
    const metrics = metricsRef.current

    return {
      session_id: sessionIdRef.current,
      keystroke_metrics: {
        keypress_count: metrics.keystroke_count,
        avg_keystroke_interval_ms: metrics.keystroke_intervals.length > 0
          ? metrics.keystroke_intervals.reduce((a, b) => a + b, 0) / metrics.keystroke_intervals.length
          : 0,
        keystroke_speed_wpm: calculateKeystrokeSpeed(),
        keystroke_variance: calculateKeystrokeVariance(),
        last_keystroke_ts: metrics.last_keystroke_ts,
      },
      mouse_metrics: {
        mouse_move_count: metrics.mouse_move_count,
        avg_mouse_velocity: calculateMouseVelocity(),
        avg_mouse_acceleration: calculateMouseAcceleration(),
        click_count: metrics.click_count,
        last_move_ts: metrics.last_mouse_ts,
      },
      timestamp: new Date().toISOString(),
      device_fingerprint: getDeviceFingerprint(),
    }
  }

  // Enviar datos al backend cada 30 segundos
  useEffect(() => {
    if (!enabled) return

    // Listeners
    window.addEventListener('keydown', handleKeyDown)
    window.addEventListener('mousemove', handleMouseMove)
    window.addEventListener('click', handleClick)

    // Reportar cada 30 segundos
    const reportInterval = setInterval(async () => {
      try {
        const data = compileBehavioralData()
        await api.post('/security/behavioral-data', data)
        logger.dev.debug('[BehavioralTracking] Datos enviados:', {
          keystroke_speed: data.keystroke_metrics.keystroke_speed_wpm,
          mouse_velocity: data.mouse_metrics.avg_mouse_velocity,
        })
      } catch (error) {
        logger.warn('[BehavioralTracking] Error enviando datos:', error)
        // No bloquear si falla
      }
    }, 30000) // 30 segundos

    return () => {
      window.removeEventListener('keydown', handleKeyDown)
      window.removeEventListener('mousemove', handleMouseMove)
      window.removeEventListener('click', handleClick)
      clearInterval(reportInterval)
    }
    // `compileBehavioralData` se redefine cada render (lee de refs estables),
    // así que NO se añade a deps: hacerlo recrearía el setInterval de 30s en
    // cada render y romperia la cadencia de envío.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [enabled, handleKeyDown, handleMouseMove, handleClick])

  return {
    sessionId: sessionIdRef.current,
    getBehavioralData: compileBehavioralData,
  }
}
