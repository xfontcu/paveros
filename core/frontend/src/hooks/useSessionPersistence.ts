/**
 * useSessionPersistence - Persistencia de sesión + caché offline
 *
 * Características:
 * - Guardar sesión en LocalStorage (con TTL 8h como JWT)
 * - Caché de queries en IndexedDB para modo offline básico
 * - Restaurar sesión al recargar la página
 * - Guardar estado justo antes de cerrar browser
 *
 * Uso:
 * useSessionPersistence();  // Solo llamar una vez en App root
 */

import { useEffect, useCallback } from "react";

const STORAGE_KEY = "paveros_session";
const INDEXEDDB_NAME = "PaverOS";
const INDEXEDDB_VERSION = 1;
const SESSION_TTL = 8 * 60 * 60 * 1000;  // 8 horas (mismo TTL que JWT)

export interface SessionData {
    token?: string;
    user?: {
        id: string;
        email: string;
        roles: string[];
    };
    savedAt: string;
    expiresAt?: string;
}

export function useSessionPersistence() {
    /**
     * Guardar sesión en LocalStorage
     */
    const saveSession = useCallback((sessionData: Partial<SessionData>) => {
        try {
            const now = new Date();
            const expiresAt = new Date(now.getTime() + SESSION_TTL);

            const dataToStore: SessionData = {
                ...sessionData,
                savedAt: now.toISOString(),
                expiresAt: expiresAt.toISOString()
            };

            localStorage.setItem(STORAGE_KEY, JSON.stringify(dataToStore));
            console.log("[SessionPersistence] Saved to localStorage", dataToStore);
        } catch (error) {
            console.error("[SessionPersistence] Failed to save:", error);
        }
    }, []);

    /**
     * Restaurar sesión desde LocalStorage
     */
    const restoreSession = useCallback((): SessionData | null => {
        try {
            const saved = localStorage.getItem(STORAGE_KEY);
            if (!saved) {
                console.log("[SessionPersistence] No saved session found");
                return null;
            }

            const session: SessionData = JSON.parse(saved);
            const now = new Date();
            const expiresAt = session.expiresAt ? new Date(session.expiresAt) : null;

            // Verificar que la sesión no expiró
            if (expiresAt && now > expiresAt) {
                console.log("[SessionPersistence] Session expired, removing");
                localStorage.removeItem(STORAGE_KEY);
                return null;
            }

            console.log("[SessionPersistence] Restored from localStorage", session);
            return session;
        } catch (error) {
            console.error("[SessionPersistence] Failed to restore:", error);
            localStorage.removeItem(STORAGE_KEY);
            return null;
        }
    }, []);

    /**
     * Guardar datos en IndexedDB (caché de queries)
     */
    const saveToIndexedDB = useCallback(
        async (key: string, data: any): Promise<boolean> => {
            try {
                const db = await new Promise<IDBDatabase>((resolve, reject) => {
                    const req = indexedDB.open(INDEXEDDB_NAME, INDEXEDDB_VERSION);

                    req.onupgradeneeded = (event) => {
                        const db = (event.target as IDBOpenDBRequest).result;
                        if (!db.objectStoreNames.contains("cache")) {
                            db.createObjectStore("cache");
                        }
                    };

                    req.onsuccess = () => resolve(req.result);
                    req.onerror = () => reject(req.error);
                });

                const tx = db.transaction("cache", "readwrite");
                const store = tx.objectStore("cache");

                return new Promise((resolve, reject) => {
                    const putReq = store.put(data, key);
                    putReq.onsuccess = () => {
                        console.log("[IndexedDB] Saved:", key);
                        resolve(true);
                    };
                    putReq.onerror = () => reject(putReq.error);
                });
            } catch (error) {
                console.error("[IndexedDB] Save failed:", error);
                return false;
            }
        },
        []
    );

    /**
     * Restaurar datos desde IndexedDB
     */
    const getFromIndexedDB = useCallback(
        async (key: string): Promise<any | null> => {
            try {
                const db = await new Promise<IDBDatabase>((resolve, reject) => {
                    const req = indexedDB.open(INDEXEDDB_NAME, INDEXEDDB_VERSION);
                    req.onsuccess = () => resolve(req.result);
                    req.onerror = () => reject(req.error);
                });

                const tx = db.transaction("cache", "readonly");
                const store = tx.objectStore("cache");

                return new Promise((resolve, reject) => {
                    const getReq = store.get(key);
                    getReq.onsuccess = () => {
                        console.log("[IndexedDB] Retrieved:", key);
                        resolve(getReq.result || null);
                    };
                    getReq.onerror = () => reject(getReq.error);
                });
            } catch (error) {
                console.error("[IndexedDB] Get failed:", error);
                return null;
            }
        },
        []
    );

    /**
     * Limpiar caché antiguo (>24h)
     */
    const cleanOldCache = useCallback(async () => {
        try {
            const db = await new Promise<IDBDatabase>((resolve, reject) => {
                const req = indexedDB.open(INDEXEDDB_NAME, INDEXEDDB_VERSION);
                req.onsuccess = () => resolve(req.result);
                req.onerror = () => reject(req.error);
            });

            const tx = db.transaction("cache", "readwrite");
            const store = tx.objectStore("cache");

            return new Promise<void>((resolve, reject) => {
                const clearReq = store.clear();
                clearReq.onsuccess = () => {
                    console.log("[IndexedDB] Cleared old cache");
                    resolve();
                };
                clearReq.onerror = () => reject(clearReq.error);
            });
        } catch (error) {
            console.error("[IndexedDB] Clean failed:", error);
        }
    }, []);

    /**
     * Hook principal: restaurar sesión y configurar listeners
     */
    useEffect(() => {
        // 1. Restaurar sesión al montar
        const restored = restoreSession();
        if (!restored) {
            // Verificar si tenemos sesión activa con el backend
            fetch("/api/v1/auth/me", { credentials: "include" })
                .then(res => {
                    if (!res.ok) {
                        console.log("[SessionPersistence] No active session on backend");
                    }
                })
                .catch(() => {
                    console.log("[SessionPersistence] Backend unreachable");
                });
        }

        // 2. Guardar sesión antes de cerrar
        const handleBeforeUnload = () => {
            try {
                // Intentar obtener token del cookie
                const tokenMatch = document.cookie.match(/auth_token=([^;]+)/);
                if (tokenMatch) {
                    saveSession({
                        token: tokenMatch[1],
                        savedAt: new Date().toISOString()
                    });
                }
            } catch (error) {
                console.error("[SessionPersistence] beforeunload error:", error);
            }
        };

        window.addEventListener("beforeunload", handleBeforeUnload);

        // 3. Limpiar caché antiguo periodicamente (cada 1h)
        const cleanupInterval = setInterval(cleanOldCache, 60 * 60 * 1000);

        return () => {
            window.removeEventListener("beforeunload", handleBeforeUnload);
            clearInterval(cleanupInterval);
        };
    }, [restoreSession, saveSession, cleanOldCache]);

    return {
        saveSession,
        restoreSession,
        saveToIndexedDB,
        getFromIndexedDB,
        cleanOldCache
    };
}
