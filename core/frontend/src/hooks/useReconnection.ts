/**
 * useReconnection - Hook para reconexión automática con exponential backoff
 *
 * Características:
 * - Detecta desconexión automáticamente (heartbeat cada 30s)
 * - Reintentos con exponential backoff (1s → 2s → 4s → 8s → 16s → max 30s)
 * - Máximo 5 reintentos antes de rendirse
 * - Expone estado: isConnected, lastError, retryCount
 *
 * Uso:
 * const { isConnected, lastError, reconnect } = useReconnection({
 *   maxRetries: 5,
 *   baseDelay: 1000,
 *   heartbeatInterval: 30000
 * });
 */

import { useEffect, useRef, useState } from "react";

export interface ReconnectionConfig {
    maxRetries?: number;
    baseDelay?: number;     // ms, multiplicado por 2^intento
    maxDelay?: number;      // ms máximo entre reintentos
    heartbeatInterval?: number; // ms, verificar conexión
}

export interface ReconnectionState {
    isConnected: boolean;
    lastError: string | null;
    reconnect: () => Promise<boolean>;
    retryCount: number;
}

export function useReconnection(config: ReconnectionConfig = {}): ReconnectionState {
    const {
        maxRetries = 5,
        baseDelay = 1000,
        maxDelay = 30000,
        heartbeatInterval = 30000  // 30s
    } = config;

    const [isConnected, setIsConnected] = useState(true);
    const [lastError, setLastError] = useState<string | null>(null);
    const retryCountRef = useRef(0);
    const heartbeatTimeoutRef = useRef<ReturnType<typeof setTimeout>>();
    const reconnectRunningRef = useRef(false);

    const reconnect = async (): Promise<boolean> => {
        // Evitar múltiples intentos simultáneos
        if (reconnectRunningRef.current) {
            return false;
        }
        reconnectRunningRef.current = true;

        try {
            if (retryCountRef.current >= maxRetries) {
                setLastError(`Max retries (${maxRetries}) exceeded`);
                return false;
            }

            const delay = Math.min(
                baseDelay * Math.pow(2, retryCountRef.current),
                maxDelay
            );

            console.log(`[Reconnect] Attempt ${retryCountRef.current + 1}/${maxRetries}, waiting ${delay}ms`);

            await new Promise(resolve => setTimeout(resolve, delay));

            try {
                const controller = new AbortController();
                const timeoutId = setTimeout(() => controller.abort(), 10000);

                const response = await fetch("/api/v1/health", {
                    method: "GET",
                    credentials: "include",
                    signal: controller.signal
                });

                clearTimeout(timeoutId);

                if (response.ok) {
                    retryCountRef.current = 0;
                    setIsConnected(true);
                    setLastError(null);
                    console.log("[Reconnect] SUCCESS - connection restored");
                    return true;
                } else {
                    throw new Error(`Health check returned ${response.status}`);
                }
            } catch (error) {
                retryCountRef.current++;
                const errorMsg = error instanceof Error ? error.message : String(error);
                setLastError(errorMsg);
                setIsConnected(false);
                console.error("[Reconnect] FAILED:", errorMsg);

                if (retryCountRef.current < maxRetries) {
                    return reconnect();  // Recursivo hasta maxRetries
                }
                return false;
            }
        } finally {
            reconnectRunningRef.current = false;
        }
    };

    const startHeartbeat = () => {
        heartbeatTimeoutRef.current = setInterval(async () => {
            try {
                const controller = new AbortController();
                const timeoutId = setTimeout(() => controller.abort(), 5000);

                const response = await fetch("/api/v1/health", {
                    method: "GET",
                    credentials: "include",
                    signal: controller.signal
                });

                clearTimeout(timeoutId);

                if (!response.ok) {
                    throw new Error(`Health check failed: ${response.status}`);
                }

                // Connection OK
                if (!isConnected) {
                    setIsConnected(true);
                    setLastError(null);
                    retryCountRef.current = 0;
                    console.log("[Heartbeat] Connection restored");
                }
            } catch (error) {
                // Connection lost
                if (isConnected) {
                    const errorMsg = error instanceof Error ? error.message : String(error);
                    setIsConnected(false);
                    setLastError(errorMsg);
                    retryCountRef.current = 0;
                    console.warn("[Heartbeat] Connection lost:", errorMsg);
                    await reconnect();
                }
            }
        }, heartbeatInterval);
    };

    useEffect(() => {
        // Iniciar heartbeat al montar
        startHeartbeat();

        // Limpiar al desmontar
        return () => {
            if (heartbeatTimeoutRef.current) {
                clearInterval(heartbeatTimeoutRef.current);
            }
        };
    }, [isConnected]); // Re-run si isConnected cambia

    return {
        isConnected,
        lastError,
        reconnect,
        retryCount: retryCountRef.current
    };
}
