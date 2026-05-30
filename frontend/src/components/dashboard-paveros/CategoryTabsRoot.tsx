/**
 * CategoryTabsRoot.tsx
 * Tabs de 4 categorías superiores para PaverOS Recambios.
 * ADR-004 Decisión 2: 4 categorías formales — recambio/consumible/herramienta/utillaje_control.
 * ADR-004 Decisión 17: tab Préstamos cross-empresa siempre visible.
 * ADR-004 Decisión 19: tab IA Proposals siempre visible.
 *
 * Cuando activeCategory = 'all' o 'recambio': renderiza {children} (dashboard actual sin cambios).
 * Para otras categorías: renderiza el panel KPI específico + AIProposalsInbox filtrado.
 * Tab IA y Tab Préstamos son transversales e independientes de categoría activa.
 */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Package, Droplets, Wrench, Ruler, Brain, ArrowLeftRight
} from 'lucide-react'
import SectionErrorBoundary from '../ui/SectionErrorBoundary'
import ConsumibleKPIs from './kpis/ConsumibleKPIs'
import HerramientaKPIs from './kpis/HerramientaKPIs'
import UtillajeControlKPIs from './kpis/UtillajeControlKPIs'
import AIProposalsInbox from './AIProposalsInbox'
import InterCompanyLoansPanel from './InterCompanyLoansPanel'
import type { CategoriaRecambio } from '../../mocks/paverosDashboardMocks'

// ─── Tipos ───────────────────────────────────────────────────────────────────

type TabPrincipal = 'all' | CategoriaRecambio
type TabTransversal = 'ia_proposals' | 'prestamos'
type TabActiva = TabPrincipal | TabTransversal

// ─── Configuración tabs ───────────────────────────────────────────────────────

interface TabConfig {
  id: TabActiva
  labelKey: string
  labelDefault: string
  icon: typeof Package
  grupo: 'categoria' | 'transversal'
  color: string
  activeColor: string
}

const TABS: TabConfig[] = [
  {
    id: 'all',
    labelKey: 'paveros.tabs.todos',
    labelDefault: 'Todos',
    icon: Package,
    grupo: 'categoria',
    color: 'text-gray-400',
    activeColor: 'border-blue-400 text-blue-400',
  },
  {
    id: 'recambio',
    labelKey: 'paveros.tabs.recambio',
    labelDefault: 'Recambios',
    icon: Package,
    grupo: 'categoria',
    color: 'text-gray-400',
    activeColor: 'border-blue-400 text-blue-400',
  },
  {
    id: 'consumible',
    labelKey: 'paveros.tabs.consumible',
    labelDefault: 'Consumibles',
    icon: Droplets,
    grupo: 'categoria',
    color: 'text-gray-400',
    activeColor: 'border-cyan-400 text-cyan-400',
  },
  {
    id: 'herramienta',
    labelKey: 'paveros.tabs.herramienta',
    labelDefault: 'Herramientas',
    icon: Wrench,
    grupo: 'categoria',
    color: 'text-gray-400',
    activeColor: 'border-yellow-400 text-yellow-400',
  },
  {
    id: 'utillaje_control',
    labelKey: 'paveros.tabs.utillajeControl',
    labelDefault: 'Utillaje Control',
    icon: Ruler,
    grupo: 'categoria',
    color: 'text-gray-400',
    activeColor: 'border-purple-400 text-purple-400',
  },
  {
    id: 'ia_proposals',
    labelKey: 'paveros.tabs.iaProposals',
    labelDefault: 'IA Proposals',
    icon: Brain,
    grupo: 'transversal',
    color: 'text-gray-400',
    activeColor: 'border-purple-500 text-purple-400',
  },
  {
    id: 'prestamos',
    labelKey: 'paveros.tabs.prestamos',
    labelDefault: 'Prestamos',
    icon: ArrowLeftRight,
    grupo: 'transversal',
    color: 'text-gray-400',
    activeColor: 'border-green-400 text-green-400',
  },
]

// ─── Props ────────────────────────────────────────────────────────────────────

interface CategoryTabsRootProps {
  /** El dashboard actual de SparePartsDashboard (categoría 'all' y 'recambio') */
  children: React.ReactNode
}

// ─── Componente principal ─────────────────────────────────────────────────────

export default function CategoryTabsRoot({ children }: CategoryTabsRootProps) {
  const { t } = useTranslation()
  const [tabActiva, setTabActiva] = useState<TabActiva>('all')

  const tabs_categoria = TABS.filter(t => t.grupo === 'categoria')
  const tabs_transversal = TABS.filter(t => t.grupo === 'transversal')

  // Determina la categoría IA para filtrar propuestas según tab activa
  const categoriaIA: CategoriaRecambio | undefined =
    tabActiva === 'all' || tabActiva === 'ia_proposals' || tabActiva === 'prestamos'
      ? undefined
      : tabActiva as CategoriaRecambio

  return (
    <div className="w-full">
      {/* Barra de tabs superior */}
      <div className="border-b border-gray-800 mb-6">
        <div className="flex items-end gap-0 overflow-x-auto">
          {/* Grupo: categorías */}
          <div className="flex items-end">
            {tabs_categoria.map(tab => {
              const Icon = tab.icon
              const isActive = tabActiva === tab.id
              return (
                <button
                  key={tab.id}
                  onClick={() => setTabActiva(tab.id)}
                  className={`
                    flex items-center gap-2 px-4 py-3 text-sm font-medium border-b-2 transition-colors whitespace-nowrap
                    ${isActive
                      ? tab.activeColor
                      : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-300 hover:border-gray-600'}
                  `}
                >
                  <Icon size={14} />
                  {t(tab.labelKey, tab.labelDefault)}
                </button>
              )
            })}
          </div>

          {/* Separador visual */}
          <div className="flex-1" />

          {/* Grupo: transversales (siempre visibles, a la derecha) */}
          <div className="flex items-end border-l border-gray-800 ml-2">
            {tabs_transversal.map(tab => {
              const Icon = tab.icon
              const isActive = tabActiva === tab.id
              return (
                <button
                  key={tab.id}
                  onClick={() => setTabActiva(tab.id)}
                  className={`
                    flex items-center gap-2 px-4 py-3 text-sm font-medium border-b-2 transition-colors whitespace-nowrap
                    ${isActive
                      ? tab.activeColor
                      : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-300 hover:border-gray-600'}
                  `}
                >
                  <Icon size={14} />
                  {t(tab.labelKey, tab.labelDefault)}
                </button>
              )
            })}
          </div>
        </div>
      </div>

      {/* Contenido según tab activa */}
      <SectionErrorBoundary fallbackTitle={t('paveros.tabs.errorContenido', 'Error cargando contenido del panel')}>

        {/* TODOS: dashboard completo actual */}
        {tabActiva === 'all' && (
          <>{children}</>
        )}

        {/* RECAMBIO: también usa dashboard actual (herencia ADR-004) */}
        {tabActiva === 'recambio' && (
          <div className="space-y-6">
            <div className="bg-blue-900/10 border border-blue-800/30 rounded-xl p-3">
              <p className="text-xs text-blue-400">
                {t('paveros.tabs.recambioNotaHerencia',
                  'Vista de Recambios — Dashboard V6.4 heredado de PaverBD (ADR-004 principio 80% reutilización).')}
              </p>
            </div>
            {children}
          </div>
        )}

        {/* CONSUMIBLE */}
        {tabActiva === 'consumible' && (
          <div className="grid grid-cols-1 xl:grid-cols-3 gap-6">
            <div className="xl:col-span-2">
              <ConsumibleKPIs />
            </div>
            <div className="xl:col-span-1">
              <AIProposalsInbox category="consumible" maxHeight="700px" />
            </div>
          </div>
        )}

        {/* HERRAMIENTA */}
        {tabActiva === 'herramienta' && (
          <div className="grid grid-cols-1 xl:grid-cols-3 gap-6">
            <div className="xl:col-span-2">
              <HerramientaKPIs />
            </div>
            <div className="xl:col-span-1">
              <AIProposalsInbox category="herramienta" maxHeight="700px" />
            </div>
          </div>
        )}

        {/* UTILLAJE_CONTROL */}
        {tabActiva === 'utillaje_control' && (
          <div className="grid grid-cols-1 xl:grid-cols-3 gap-6">
            <div className="xl:col-span-2">
              <UtillajeControlKPIs />
            </div>
            <div className="xl:col-span-1">
              <AIProposalsInbox category="utillaje_control" maxHeight="700px" />
            </div>
          </div>
        )}

        {/* IA PROPOSALS — transversal: muestra todas las categorías */}
        {tabActiva === 'ia_proposals' && (
          <div className="max-w-4xl">
            <AIProposalsInbox category={categoriaIA} maxHeight="800px" />
          </div>
        )}

        {/* PRÉSTAMOS CROSS-EMPRESA — transversal */}
        {tabActiva === 'prestamos' && (
          <InterCompanyLoansPanel />
        )}

      </SectionErrorBoundary>
    </div>
  )
}
