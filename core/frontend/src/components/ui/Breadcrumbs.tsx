/**
 * Breadcrumbs - Navegación contextual automática
 * PaverBD
 *
 * Lee la ruta actual con useLocation() y genera breadcrumbs:
 * Inicio > Sección > Detalle
 *
 * También actualiza el título de la pestaña del navegador.
 */
import { useEffect } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { ChevronRight, Home } from 'lucide-react'

/** Mapeo de segmentos de ruta a labels en español */
const ROUTE_LABELS: Record<string, string> = {
  '': 'Inicio',
  'dashboard': 'Dashboard',
  'dies': 'Troqueles',
  'products': 'Productos',
  'components': 'Catálogo Componentes',
  'work-orders': 'Órdenes de Trabajo',
  'manufacturing-orders': 'Órdenes Fabricación',
  'stock': 'Stock',
  'kpi': 'KPIs Avanzados',
  'dome': 'Cúpula Cuántica',
  'simulations': 'Simulación',
  'change-password': 'Cambiar Password',
  'users': 'Usuarios',
  'rrhh': 'RRHH',
  'phases': 'Fases Fabricación',
  'machines': 'Maquinaria',
  'telemetry': 'Telemetría',
  'kiosk': 'Terminal Taller',
  'diagnostics': 'Diagnóstico',
  'oee-dashboard': 'OEE',
  'iot-monitor': 'IoT Monitor',
  'incidents': 'Incidencias',
  'traceability': 'Trazabilidad',
  'cnc-programs': 'Mecanizados',
  'documents': 'Gestor Documental',
  'knowledge': 'Know-How',
  'meetings': 'Reuniones',
  'actions': 'Acciones Pendientes',
  'external-projects': 'Proyectos Externos',
  'raw-materials': 'Materia Prima',
  'visi': 'VISI CAD/CAM',
  'quotations': 'Ofertas',
  'orders': 'Pedidos',
  'quality': 'Calidad',
  'ncr': 'No Conformidades',
  'amfe': 'AMFE',
  'control-plans': 'Planes Control',
  'production': 'Producción',
  'time-entry': 'Fichar Tiempo',
  'workcenters': 'Workcenters',
  // Acciones
  'new': 'Nuevo',
  'upload': 'Subir',
}

interface BreadcrumbItem {
  label: string
  path: string
  isLast: boolean
}

function isUuidOrId(segment: string): boolean {
  // Detectar UUIDs, IDs numéricos o IDs alfanuméricos cortos
  return /^[0-9a-f-]{8,}$/i.test(segment) || /^\d+$/.test(segment)
}

export default function Breadcrumbs() {
  const location = useLocation()

  // Generar breadcrumbs desde la ruta
  const segments = location.pathname.split('/').filter(Boolean)

  const breadcrumbs: BreadcrumbItem[] = [
    { label: 'Inicio', path: '/', isLast: segments.length === 0 },
  ]

  let currentPath = ''
  segments.forEach((segment, index) => {
    currentPath += `/${segment}`
    const isLast = index === segments.length - 1

    let label: string
    if (isUuidOrId(segment)) {
      label = 'Detalle'
    } else {
      label = ROUTE_LABELS[segment] || segment.charAt(0).toUpperCase() + segment.slice(1).replace(/-/g, ' ')
    }

    breadcrumbs.push({ label, path: currentPath, isLast })
  })

  // Actualizar título de la pestaña del navegador.
  // `breadcrumbs` se recalcula cada render a partir de `location.pathname`, por lo
  // que su referencia siempre cambia; añadirlo al array dispararía el efecto en
  // cada render. `location.pathname` ya cubre todos los cambios reales de la
  // etiqueta.
  useEffect(() => {
    const lastCrumb = breadcrumbs[breadcrumbs.length - 1]
    const title = lastCrumb.label === 'Inicio'
      ? 'PaverBD'
      : `${lastCrumb.label} - PaverBD`
    document.title = title
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [location.pathname])

  // No mostrar breadcrumbs en la página de inicio (solo "Inicio")
  if (segments.length === 0) return null

  return (
    <nav aria-label="Breadcrumbs" className="mb-4">
      <ol className="flex items-center gap-1 text-sm text-gray-600 dark:text-gray-300 flex-wrap">
        {breadcrumbs.map((crumb, index) => (
          <li key={crumb.path} className="flex items-center gap-1">
            {index > 0 && (
              <ChevronRight size={14} className="text-gray-500 dark:text-gray-400 flex-shrink-0" />
            )}
            {crumb.isLast ? (
              <span className="font-medium text-gray-800 flex items-center gap-1.5">
                {index === 0 && <Home size={14} />}
                {crumb.label}
              </span>
            ) : (
              <Link
                to={crumb.path}
                className="hover:text-paver-blue transition-colors flex items-center gap-1.5"
              >
                {index === 0 && <Home size={14} />}
                {crumb.label}
              </Link>
            )}
          </li>
        ))}
      </ol>
    </nav>
  )
}
