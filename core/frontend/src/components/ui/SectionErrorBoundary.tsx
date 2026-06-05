import { Component, ErrorInfo, ReactNode } from 'react'
import { AlertTriangle, RefreshCw } from 'lucide-react'
import { logger } from '../../utils/logger'

interface Props {
  children: ReactNode
  fallbackTitle?: string
  onReset?: () => void
}

interface State {
  hasError: boolean
  error: Error | null
}

class SectionErrorBoundary extends Component<Props, State> {
  constructor(props: Props) {
    super(props)
    this.state = { hasError: false, error: null }
  }

  static getDerivedStateFromError(error: Error): State {
    return { hasError: true, error }
  }

  componentDidCatch(error: Error, errorInfo: ErrorInfo) {
    logger.error('SectionErrorBoundary caught:', error, errorInfo)
  }

  handleReset = () => {
    this.setState({ hasError: false, error: null })
    this.props.onReset?.()
  }

  render() {
    if (this.state.hasError) {
      return (
        <div className="bg-red-900/20 border border-red-700/50 rounded-lg p-4 text-center">
          <AlertTriangle className="w-8 h-8 text-red-400 mx-auto mb-2" />
          <p className="text-red-300 text-sm font-medium mb-1">
            {this.props.fallbackTitle || 'Error en esta seccion'}
          </p>
          <p className="text-red-400/70 text-xs mb-3">
            Esta seccion ha encontrado un error. El resto de la pagina sigue funcionando.
          </p>
          <button
            onClick={this.handleReset}
            className="inline-flex items-center gap-1 px-3 py-1 bg-red-800/50 hover:bg-red-800 text-red-200 text-xs rounded transition-colors"
          >
            <RefreshCw className="w-3 h-3" />
            Reintentar
          </button>
        </div>
      )
    }
    return this.props.children
  }
}

export default SectionErrorBoundary
