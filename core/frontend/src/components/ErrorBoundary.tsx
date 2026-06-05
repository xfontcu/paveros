/**
 * ErrorBoundary global — PaverBD
 * Captura errores no controlados en el árbol React y muestra fallback limpio.
 * Seguimiento PGO: reporta al endpoint /api/v1/dome/error-report si disponible.
 */
import React from 'react';
import { AlertTriangle, RefreshCw, Home, ChevronDown, ChevronUp } from 'lucide-react';
import { logger } from '../utils/logger';

interface ErrorBoundaryState {
  hasError: boolean;
  error: Error | null;
  errorInfo: React.ErrorInfo | null;
  showDetails: boolean;
}

interface ErrorBoundaryProps {
  children: React.ReactNode;
  fallback?: React.ReactNode;
  onError?: (error: Error, info: React.ErrorInfo) => void;
  /** Texto opcional para identificar la zona protegida en logs */
  boundary?: string;
}

export class ErrorBoundary extends React.Component<ErrorBoundaryProps, ErrorBoundaryState> {
  constructor(props: ErrorBoundaryProps) {
    super(props);
    this.state = { hasError: false, error: null, errorInfo: null, showDetails: false };
  }

  static getDerivedStateFromError(error: Error): Partial<ErrorBoundaryState> {
    return { hasError: true, error };
  }

  componentDidCatch(error: Error, errorInfo: React.ErrorInfo) {
    this.setState({ errorInfo });
    const boundary = this.props.boundary || 'global';
    logger.error(`[ErrorBoundary:${boundary}]`, error, errorInfo);
    this.props.onError?.(error, errorInfo);

    // Reporte silencioso al backend (best-effort, no bloquea UI)
    // JWT es httpOnly — la cookie se envía automáticamente con credentials: 'include'
    fetch('/api/v1/dome/error-report', {
      method: 'POST',
      credentials: 'include',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: error.message,
        stack: error.stack?.slice(0, 2000),
        component_stack: errorInfo.componentStack?.slice(0, 2000),
        url: window.location.pathname,
        boundary,
        timestamp: new Date().toISOString(),
      }),
    }).catch(() => {/* silencioso */});
  }

  handleReload = () => {
    window.location.reload();
  };

  handleGoHome = () => {
    window.location.href = '/';
  };

  toggleDetails = () => {
    this.setState(prev => ({ showDetails: !prev.showDetails }));
  };

  render() {
    if (!this.state.hasError) {
      return this.props.children;
    }

    if (this.props.fallback) {
      return this.props.fallback;
    }

    const { error, errorInfo, showDetails } = this.state;

    return (
      <div className="min-h-screen bg-paver-dark flex items-center justify-center p-4">
        <div className="max-w-lg w-full bg-gray-900 rounded-xl border border-red-500/30 p-8 shadow-2xl">
          {/* Header */}
          <div className="flex items-center gap-3 mb-6">
            <div className="w-12 h-12 rounded-full bg-red-500/20 flex items-center justify-center flex-shrink-0">
              <AlertTriangle className="w-6 h-6 text-red-500" />
            </div>
            <div>
              <h1 className="text-xl font-bold text-white">Algo ha ido mal</h1>
              <p className="text-sm text-gray-500 dark:text-gray-400">PaverBD ha encontrado un error inesperado</p>
            </div>
          </div>

          {/* Mensaje */}
          <p className="text-gray-300 text-sm mb-6">
            El componente ha fallado y no puede continuar. Puedes intentar recargar la página
            o volver al inicio para seguir trabajando.
          </p>

          {/* Botones principales */}
          <div className="flex gap-3 mb-6">
            <button
              onClick={this.handleReload}
              className="flex items-center gap-2 px-4 py-2.5 bg-paver-gold hover:bg-paver-gold/90
                         text-gray-900 text-sm font-semibold rounded-lg transition-colors"
            >
              <RefreshCw className="w-4 h-4" />
              Recargar
            </button>
            <button
              onClick={this.handleGoHome}
              className="flex items-center gap-2 px-4 py-2.5 bg-gray-700 hover:bg-gray-600
                         text-white text-sm rounded-lg transition-colors"
            >
              <Home className="w-4 h-4" />
              Volver al inicio
            </button>
          </div>

          {/* Detalles colapsables (para desarrolladores) */}
          {error && (
            <div className="border-t border-gray-700 pt-4">
              <button
                onClick={this.toggleDetails}
                className="flex items-center gap-2 text-xs text-gray-600 dark:text-gray-300 hover:text-paver-gold transition-colors w-full"
              >
                {showDetails ? <ChevronUp className="w-3.5 h-3.5" /> : <ChevronDown className="w-3.5 h-3.5" />}
                Detalles del error (desarrolladores)
              </button>

              {showDetails && (
                <div className="mt-3 space-y-3">
                  {/* Error message */}
                  <div className="p-3 bg-red-950/50 border border-red-800/50 rounded-lg">
                    <p className="text-xs font-mono text-red-300 break-all">
                      {error.message}
                    </p>
                  </div>

                  {/* Stack trace */}
                  {error.stack && (
                    <div className="p-3 bg-gray-800 border border-gray-700 rounded-lg max-h-48 overflow-y-auto">
                      <p className="text-[10px] font-mono text-gray-500 dark:text-gray-400 whitespace-pre-wrap break-all">
                        {error.stack}
                      </p>
                    </div>
                  )}

                  {/* Component stack */}
                  {errorInfo?.componentStack && (
                    <div className="p-3 bg-gray-800 border border-gray-700 rounded-lg max-h-36 overflow-y-auto">
                      <p className="text-[10px] text-gray-600 dark:text-gray-300 mb-1 font-semibold">Component Stack:</p>
                      <p className="text-[10px] font-mono text-gray-500 dark:text-gray-400 whitespace-pre-wrap break-all">
                        {errorInfo.componentStack}
                      </p>
                    </div>
                  )}
                </div>
              )}
            </div>
          )}
        </div>
      </div>
    );
  }
}

export default ErrorBoundary;
