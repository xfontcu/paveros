/**
 * NetworkStatusBar - Componente para mostrar estado de conexión
 *
 * Características:
 * - Muestra barra flotante cuando desconectado
 * - Botón "Reconectar Ahora" para reintentos manuales
 * - Cuenta regresiva de reintentos automáticos
 * - Desaparece automáticamente cuando reconecta
 *
 * Uso (en App.tsx):
 * import { NetworkStatusBar } from './components/NetworkStatusBar';
 *
 * export function App() {
 *   return (
 *     <>
 *       <NetworkStatusBar />
 *       ... resto de la app ...
 *     </>
 *   );
 * }
 */

import { useState, useEffect } from "react";
import { Alert, Button, Space, Spin } from "antd";
import { ReloadOutlined, WifiOutlined } from "@ant-design/icons";
import { useReconnection } from "../hooks/useReconnection";

interface NetworkStatusBarProps {
    /**
     * Callback ejecutado cuando reconecta exitosamente
     */
    onReconnected?: () => void;

    /**
     * Callback ejecutado cuando todos los reintentos fallan
     */
    onGiveUp?: () => void;
}

export function NetworkStatusBar({
    onReconnected,
    onGiveUp
}: NetworkStatusBarProps) {
    const { isConnected, lastError, reconnect, retryCount } = useReconnection({
        maxRetries: 5,
        baseDelay: 1000,
        maxDelay: 30000,
        heartbeatInterval: 30000
    });

    const [nextRetryIn, setNextRetryIn] = useState<number>(0);
    const [countdownInterval, setCountdownInterval] = useState<ReturnType<typeof setTimeout>>();

    // Si ya conectado, ejecutar callback y no mostrar nada
    useEffect(() => {
        if (isConnected) {
            if (countdownInterval) {
                clearInterval(countdownInterval);
            }
            if (onReconnected) {
                onReconnected();
            }
        }
    }, [isConnected, countdownInterval, onReconnected]);

    // Si max retries alcanzado, ejecutar callback
    useEffect(() => {
        if (!isConnected && retryCount >= 5) {
            if (countdownInterval) {
                clearInterval(countdownInterval);
            }
            if (onGiveUp) {
                onGiveUp();
            }
        }
    }, [isConnected, retryCount, countdownInterval, onGiveUp]);

    // Si desconectado, mostrar countdown
    useEffect(() => {
        if (!isConnected && retryCount < 5) {
            // Calcular próximo retry basado en exponential backoff
            const delay = Math.min(1000 * Math.pow(2, retryCount), 30000);
            setNextRetryIn(Math.ceil(delay / 1000));

            const interval = setInterval(() => {
                setNextRetryIn(prev => {
                    if (prev <= 1) {
                        clearInterval(interval);
                        return 0;
                    }
                    return prev - 1;
                });
            }, 1000);

            setCountdownInterval(interval);

            return () => {
                clearInterval(interval);
            };
        }
    }, [isConnected, retryCount]);

    if (isConnected) {
        return null;
    }

    return (
        <div
            style={{
                position: "fixed",
                top: 0,
                left: 0,
                right: 0,
                zIndex: 9999,
                padding: "12px 16px",
                background: "linear-gradient(90deg, #fff7e6 0%, #ffe7ba 100%)",
                borderBottom: "2px solid #ffa940",
                boxShadow: "0 2px 8px rgba(0, 0, 0, 0.15)"
            }}
        >
            <Alert
                message={
                    <div style={{ display: "flex", alignItems: "center", gap: "8px" }}>
                        <WifiOutlined style={{ fontSize: "18px" }} />
                        <span>Network Connection Lost</span>
                    </div>
                }
                description={
                    <div>
                        <p style={{ marginBottom: "8px" }}>
                            Desconectado del servidor. Intentando reconectar automáticamente...
                        </p>
                        {retryCount < 5 ? (
                            <p style={{ fontSize: "12px", color: "#666", marginBottom: "8px" }}>
                                <Spin size="small" style={{ marginRight: "8px" }} />
                                Intento {retryCount + 1}/5 — Próximo en {nextRetryIn}s
                            </p>
                        ) : (
                            <p style={{ fontSize: "12px", color: "#d4380d", marginBottom: "8px" }}>
                                ⚠️ Máximo de reintentos alcanzado. Intenta manualmente.
                            </p>
                        )}
                        {lastError && (
                            <p style={{ fontSize: "11px", color: "#999", marginBottom: "0" }}>
                                Error: {lastError}
                            </p>
                        )}
                    </div>
                }
                type="warning"
                showIcon={false}
                closable={false}
                action={
                    <Space size="small">
                        <Button
                            size="small"
                            type="primary"
                            onClick={() => reconnect()}
                            icon={<ReloadOutlined />}
                            loading={false}
                        >
                            Reconectar Ahora
                        </Button>
                    </Space>
                }
                style={{ marginBottom: "0" }}
            />
        </div>
    );
}
