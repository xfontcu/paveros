/**
 * AiPanel - Navigation detection and smart suggestions
 */
import type { NavResult } from './types'

// Mapa de comandos de navegación -> rutas
// minLevel MUST match the RequireAuth minLevel in App.tsx (default 1 for unprotected routes)
const NAV_COMMANDS: Record<string, { route: string; label: string; minLevel: number }> = {
  'inicio': { route: '/', label: 'Portal principal', minLevel: 1 },
  'dashboard': { route: '/', label: 'Portal principal', minLevel: 1 },
  'troqueles': { route: '/dies', label: 'Lista de troqueles', minLevel: 1 },
  'troquel': { route: '/dies', label: 'Lista de troqueles', minLevel: 1 },
  'ordenes de trabajo': { route: '/work-orders', label: 'Órdenes de Trabajo', minLevel: 1 },
  'ot': { route: '/work-orders', label: 'Órdenes de Trabajo', minLevel: 1 },
  'ots': { route: '/work-orders', label: 'Órdenes de Trabajo', minLevel: 1 },
  'nueva ot': { route: '/work-orders/new', label: 'Nueva OT', minLevel: 1 },
  'ofertas': { route: '/quotations', label: 'Ofertas', minLevel: 2 },
  'oferta': { route: '/quotations', label: 'Ofertas', minLevel: 2 },
  'nueva oferta': { route: '/quotations/new', label: 'Nueva Oferta', minLevel: 2 },
  'pedidos': { route: '/orders', label: 'Pedidos', minLevel: 2 },
  'know how': { route: '/knowledge', label: 'Know-How', minLevel: 1 },
  'conocimiento': { route: '/knowledge', label: 'Know-How', minLevel: 1 },
  'Reuniónes': { route: '/meetings', label: 'Reuniónes', minLevel: 1 },
  'Reunión': { route: '/meetings', label: 'Reuniónes', minLevel: 1 },
  'nueva Reunión': { route: '/meetings/new', label: 'Nueva Reunión', minLevel: 1 },
  'acciónes': { route: '/actions', label: 'Acciónes Pendientes', minLevel: 1 },
  'acciónes pendientes': { route: '/actions', label: 'Acciónes Pendientes', minLevel: 1 },
  'proyectos externos': { route: '/external-projects', label: 'Proyectos Externos', minLevel: 1 },
  'materia prima': { route: '/raw-materials', label: 'Materia Prima', minLevel: 1 },
  'visi': { route: '/visi', label: 'VISI Dashboard', minLevel: 3 },
  'colores visi': { route: '/visi/colors', label: 'Colores VISI', minLevel: 3 },
  'maquinaria': { route: '/machines', label: 'Maquinaria', minLevel: 3 },
  'maquinas': { route: '/machines', label: 'Maquinaria', minLevel: 3 },
  'productos': { route: '/products', label: 'Productos', minLevel: 1 },
  'calidad': { route: '/quality', label: 'Calidad', minLevel: 2 },
  'calidad avanzada': { route: '/quality/advanced', label: 'Calidad Avanzada SPC/FMEA', minLevel: 2 },
  'amfe': { route: '/quality/amfe', label: 'AMFE', minLevel: 2 },
  'ncr': { route: '/quality/ncr', label: 'No Conformidades', minLevel: 2 },
  'no conformidades': { route: '/quality/ncr', label: 'No Conformidades', minLevel: 2 },
  'Homologación': { route: '/quality/homologation', label: 'Homologación', minLevel: 2 },
  'planes control': { route: '/quality/control-plans', label: 'Planes de Control', minLevel: 2 },
  'Producción': { route: '/production', label: 'Producción', minLevel: 1 },
  'ordenes Producción': { route: '/production/orders', label: 'Órdenes de Producción', minLevel: 1 },
  'centros trabajo': { route: '/production/workcenters', label: 'Centros de Trabajo', minLevel: 1 },
  'fichar': { route: '/time-entry', label: 'Fichar Tiempo', minLevel: 1 },
  'fichar tiempo': { route: '/time-entry', label: 'Fichar Tiempo', minLevel: 1 },
  'terminal taller': { route: '/kiosk', label: 'Terminal Taller', minLevel: 2 },
  'kiosk': { route: '/kiosk-3b', label: 'Kiosk 3 Botones', minLevel: 1 },
  'documentos': { route: '/documents', label: 'Gestor Documental', minLevel: 2 },
  'docvault': { route: '/documents', label: 'Gestor Documental', minLevel: 2 },
  'rrhh': { route: '/rrhh', label: 'RRHH', minLevel: 4 },
  'recursos humanos': { route: '/rrhh', label: 'RRHH', minLevel: 4 },
  'usuarios': { route: '/users', label: 'Usuarios', minLevel: 4 },
  'envios': { route: '/logistics/shipments', label: 'Envíos', minLevel: 2 },
  'albaranes': { route: '/logistics/delivery-notes', label: 'Albaranes', minLevel: 2 },
  'facturas': { route: '/financial/invoices', label: 'Facturas', minLevel: 3 },
  'cuentas por cobrar': { route: '/financial/accounts-receivable', label: 'Cuentas por Cobrar', minLevel: 3 },
  'controller financiero': { route: '/financial/controller', label: 'Controller Financiero', minLevel: 3 },
  'precio hora': { route: '/gct', label: 'Precio Hora GCT', minLevel: 3 },
  'gct': { route: '/gct', label: 'Precio Hora GCT', minLevel: 3 },
  'motor hermes': { route: '/costing', label: 'Motor Hermes', minLevel: 3 },
  'costes': { route: '/costing', label: 'Motor Hermes', minLevel: 3 },
  'Estimación mecanizado': { route: '/machining-estimate', label: 'Estimación Mecanizado', minLevel: 2 },
  'wire edm': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'edm hilo': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'edm': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'electroerosion': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'electroerosio': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'hilo': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'fil': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'calculo corte': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'calculo de corte': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'calcul tall': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'calculo tiempos hilo': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'calculo tiempos': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'tiempos corte': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'tiempos hilo': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'calculadora hilo': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'calculadora corte': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'corte hilo': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'tall fil': { route: '/machining/wire-edm', label: 'Calculadora EDM Hilo', minLevel: 2 },
  'diseno banda': { route: '/strip-designs', label: 'Diseño de Banda', minLevel: 2 },
  'propuesta ia banda': { route: '/strip-designs/ia-proposal', label: 'Propuesta IA Banda', minLevel: 3 },
  'dashboard gerencia': { route: '/management-dashboard', label: 'Dashboard Gerencia', minLevel: 4 },
  'gerencia': { route: '/management-dashboard', label: 'Dashboard Gerencia', minLevel: 4 },
  'dashboard economico': { route: '/finance-dashboard', label: 'Dashboard Económico', minLevel: 4 },
  'permisos ia': { route: '/ai/permissions', label: 'Permisos IA', minLevel: 4 },
  'analizador ia': { route: '/ai/analyzer', label: 'Analizador IA', minLevel: 2 },
  'consulta natural': { route: '/ai/natural-query', label: 'Consulta Natural IA', minLevel: 2 },
  'db admin': { route: '/ai/db-admin', label: 'DB Admin IA', minLevel: 3 },
  'Diagnóstico': { route: '/diagnostics', label: 'Diagnóstico', minLevel: 3 },
  'Simulación': { route: '/simulations', label: 'Simulación', minLevel: 3 },
  'cupula': { route: '/dome', label: 'Cúpula Cuántica', minLevel: 5 },
  'dome': { route: '/dome', label: 'Cúpula Cuántica', minLevel: 5 },
  'trazabilidad': { route: '/traceability', label: 'Trazabilidad', minLevel: 1 },
  'stock': { route: '/stock', label: 'Stock', minLevel: 1 },
  'oee': { route: '/oee-dashboard', label: 'OEE', minLevel: 1 },
  'iot': { route: '/iot-monitor', label: 'Monitor IoT', minLevel: 1 },
  'Telemetría': { route: '/telemetry', label: 'Telemetría', minLevel: 2 },
  'incidencias': { route: '/incidents', label: 'Incidencias', minLevel: 1 },
  'sugerencias': { route: '/suggestions', label: 'Buzón Sugerencias', minLevel: 1 },
  'sugerencia': { route: '/suggestions', label: 'Buzón Sugerencias', minLevel: 1 },
  'Buzón': { route: '/suggestions', label: 'Buzón Sugerencias', minLevel: 1 },
  'Buzón sugerencias': { route: '/suggestions', label: 'Buzón Sugerencias', minLevel: 1 },
  'compliance': { route: '/compliance', label: 'Compliance RGPD', minLevel: 3 },
  'rgpd': { route: '/compliance', label: 'Compliance RGPD', minLevel: 3 },
  'sostenibilidad': { route: '/sustainability', label: 'Sostenibilidad', minLevel: 2 },
  'esg': { route: '/esg', label: 'ESG Dashboard', minLevel: 2 },
  'seguridad': { route: '/security', label: 'Seguridad', minLevel: 4 },
  'compras': { route: '/procurement', label: 'Compras', minLevel: 2 },
  'aprovisionamiento': { route: '/procurement', label: 'Compras', minLevel: 2 },
  'Ingeniería': { route: '/engineering-ops', label: 'Ingeniería Ops', minLevel: 2 },
  'cadena suministro': { route: '/supply-chain', label: 'Cadena Suministro', minLevel: 2 },
  'supply chain': { route: '/supply-chain', label: 'Cadena Suministro', minLevel: 2 },
  'digital thread': { route: '/digital-thread', label: 'Hilo Digital', minLevel: 3 },
  'hilo digital': { route: '/digital-thread', label: 'Hilo Digital', minLevel: 3 },
  'proyectos': { route: '/projects', label: 'Proyectos', minLevel: 2 },
  'cola tareas': { route: '/task-queue', label: 'Cola de Tareas', minLevel: 1 },
  'manual Compañero': { route: '/manual-Compañero', label: 'Manual del Compañero', minLevel: 1 },
  'idi': { route: '/rdi', label: 'I+D+i', minLevel: 2 },
  'rdi': { route: '/rdi', label: 'I+D+i', minLevel: 2 },
  'monitor actividad': { route: '/activity-monitor', label: 'Monitor Actividad', minLevel: 3 },
  'Auditorías': { route: '/audit-portal', label: 'Portal Auditorías', minLevel: 2 },
  'audit portal': { route: '/audit-portal', label: 'Portal Auditorías', minLevel: 2 },
  'datos maestros': { route: '/master-data', label: 'Datos Maestros', minLevel: 4 },
  'cnc': { route: '/cnc-programs', label: 'Programas CNC', minLevel: 1 },
  'mecanizados': { route: '/cnc-programs', label: 'Programas CNC', minLevel: 1 },
  'him': { route: '/him', label: 'HIM Intervenciónes', minLevel: 1 },
  'intervenciónes': { route: '/him', label: 'HIM Intervenciónes', minLevel: 1 },
  'fases': { route: '/phases', label: 'Tipos de Fase', minLevel: 3 },
  'cambiar Contraseña': { route: '/change-password', label: 'Cambiar Contraseña', minLevel: 1 },
}

export function detectNavigation(text: string, userLevel: number): NavResult | null {
  const lower = text.toLowerCase().trim()

  // QUESTION patterns — if the user is ASKING about something, do NOT navigate
  const questionPatterns = [
    /^(que|qué)\s+(es|son|significa|hace|hacen)\b/,  // "que es OEE", "que son las NC"
    /^(como|cómo)\s+(funcióna|se\s+usa|se\s+hace|se\s+crea|se\s+calcula)\b/,  // "como funcióna el OEE"
    /^(para\s+que|para\s+qué)\s+(sirve|se\s+usa)\b/,  // "para que sirve el SPC"
    /^(explica|explicame|dime|cuéntame|cuentame)\b/,  // "explicame el GMAO"
    /^(cuando|cuándo|donde|dónde|quien|quién|cuanto|cuánto|por\s+que|por\s+qué)\b/,  // preguntas generales
    /\?$/,  // cualquier cosa que termine en ?
    /^(ayuda|help|en\s+que\s+me\s+puedes|que\s+puedes\s+hacer)\b/,  // preguntas de ayuda
    /^(tengo|hay|existe|tiene|tienen)\b/,  // "tengo un problema", "hay stock"
    /^(puedo|puedes|se\s+puede|es\s+posible)\b/,  // "puedo crear", "se puede ver"
  ]
  for (const pattern of questionPatterns) {
    if (pattern.test(lower)) return null  // Es una pregunta → la IA debe responder, no navegar
  }

  // NAVIGATION prefixes — explicit intent to navigate
  const prefixes = ['abre ', 'abrir ', 'llevame a ', 'ir a ', 've a ', 'muestrame ', 'quiero ver ',
    'abre la ', 'abre el ', 'abre los ', 'abre las ', 'abrir la ', 'abrir el ',
    'navega a ', 'entra en ', 'accede a ', 'acceder a ', 'ves a ', 'vamos a ']

  let target = lower
  let hasNavPrefix = false
  for (const prefix of prefixes) {
    if (lower.startsWith(prefix)) {
      target = lower.slice(prefix.length).trim()
      hasNavPrefix = true
      break
    }
  }

  // If no explicit nav prefix and text is longer than 3 words, it's probably a question
  const wordCount = lower.split(/\s+/).length
  if (!hasNavPrefix && wordCount > 3) return null

  const dieMatch = target.match(/m-?\d{4}/i)
  if (dieMatch) {
    return userLevel >= 1
      ? { type: 'allowed', route: '/dies', label: `Troqueles (buscar ${dieMatch[0].toUpperCase()})`, minLevel: 1 }
      : { type: 'denied', route: '/dies', label: `Troqueles (buscar ${dieMatch[0].toUpperCase()})`, minLevel: 1 }
  }

  // Sort by key length descending to match longer commands first (e.g. "dashboard gerencia" before "dashboard")
  const sorted = Object.entries(NAV_COMMANDS).sort((a, b) => b[0].length - a[0].length)
  for (const [cmd, nav] of sorted) {
    // For single-word commands without nav prefix, require EXACT match (not includes)
    const match = hasNavPrefix ? target.includes(cmd) : (target === cmd || target === cmd + 's')
    if (match) {
      return userLevel >= nav.minLevel
        ? { type: 'allowed', ...nav }
        : { type: 'denied', ...nav }
    }
  }
  return null
}

/** Given a topic keyword, find related pages the user CAN access */
export function getSmartSuggestions(topic: string, userLevel: number, currentRoute: string): { route: string; label: string }[] {
  const lower = topic.toLowerCase()
  // Define topic -> related nav commands mapping
  const topicKeywords: Record<string, string[]> = {
    'troquel': ['troqueles', 'him', 'cnc', 'calidad'],
    'die': ['troqueles', 'him', 'cnc', 'calidad'],
    'calidad': ['calidad', 'amfe', 'ncr', 'Homologación', 'calidad avanzada', 'planes control'],
    'quality': ['calidad', 'amfe', 'ncr', 'Homologación', 'calidad avanzada'],
    'Producción': ['Producción', 'ordenes Producción', 'oee', 'centros trabajo', 'fichar'],
    'production': ['Producción', 'ordenes Producción', 'oee', 'centros trabajo'],
    'oee': ['oee', 'Producción', 'Telemetría', 'iot'],
    'maquina': ['maquinaria', 'Telemetría', 'iot', 'oee'],
    'machine': ['maquinaria', 'Telemetría', 'iot', 'oee'],
    'logistic': ['envios', 'albaranes', 'stock'],
    'envio': ['envios', 'albaranes', 'stock'],
    'finanz': ['facturas', 'cuentas por cobrar', 'dashboard economico', 'controller financiero'],
    'financ': ['facturas', 'cuentas por cobrar', 'dashboard economico', 'controller financiero'],
    'coste': ['costes', 'gct', 'Estimación mecanizado'],
    'cost': ['costes', 'gct', 'Estimación mecanizado'],
    'rrhh': ['rrhh', 'usuarios'],
    'recurso': ['rrhh', 'usuarios'],
    'document': ['documentos', 'Auditorías'],
    'seguridad': ['seguridad', 'compliance', 'Auditorías'],
    'security': ['seguridad', 'compliance', 'Auditorías'],
    'ia': ['analizador ia', 'consulta natural', 'propuesta ia banda'],
    'proyecto': ['proyectos', 'proyectos externos', 'idi'],
    'suministro': ['cadena suministro', 'compras'],
    'supply': ['cadena suministro', 'compras'],
    'sostenib': ['sostenibilidad', 'esg'],
  }

  const matchedCmds = new Set<string>()
  for (const [keyword, cmds] of Object.entries(topicKeywords)) {
    if (lower.includes(keyword)) {
      for (const cmd of cmds) matchedCmds.add(cmd)
    }
  }

  if (matchedCmds.size === 0) return []

  const seen = new Set<string>()
  const suggestions: { route: string; label: string }[] = []
  for (const cmd of matchedCmds) {
    const nav = NAV_COMMANDS[cmd]
    if (nav && userLevel >= nav.minLevel && nav.route !== currentRoute && !seen.has(nav.route)) {
      seen.add(nav.route)
      suggestions.push({ route: nav.route, label: nav.label })
    }
  }
  return suggestions.slice(0, 4)
}
