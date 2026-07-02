/**
 * ComponentSelector Component
 * Selector de Componentes dentro de un Troquel
 *
 * Carga la lista de componentes del troquel via:
 *   GET /api/v1/engineering/dies/{die_id}/components
 *
 * Integrado con: AuthContext (RLS automático via cookie httpOnly) + i18n
 *
 * RLS: el backend filtra por company_id del usuario autenticado.
 * El frontend NO necesita pasar company_id explícitamente — la cookie httpOnly
 * garantiza el scope correcto en cada petición.
 */

import React, { useState, useContext, useEffect, useCallback } from 'react';
import { useTranslation } from 'react-i18next';
import { AuthContext } from '../contexts/AuthContext';
import { api } from '../api/common/httpClient';

// ============================================================================
// TIPOS
// ============================================================================

export interface DieComponent {
  /** UUID del componente definición (component_def_id) */
  id: string;
  /** Código de posición dentro del troquel, ej. "R002", "G001" */
  position_code: string;
  /** Categoría funcional del componente */
  component_category: string;
  /** Clase de desgaste IATF: A, B, C… */
  wear_class: string;
  /** Nombre descriptivo opcional */
  name?: string;
}

export interface ComponentSelectorProps {
  /** UUID del troquel seleccionado. Si es null/undefined, el selector queda deshabilitado. */
  dieId: string | null | undefined;
  /**
   * Callback al seleccionar un componente.
   * @param componentDefId UUID del componente (component_def_id)
   * @param positionCode   Código de posición, ej. "R002"
   */
  onComponentSelect: (componentDefId: string, positionCode: string) => void;
  /** Permite interacción con el selector. Default: true */
  allowEdit?: boolean;
  /** Valor actualmente seleccionado (para modo controlado externo) */
  selectedId?: string | null;
  /** Texto del placeholder de la opción vacía */
  placeholderKey?: string;
}

// ============================================================================
// HELPERS
// ============================================================================

/**
 * Formatea la etiqueta visible de un componente.
 * Ejemplo: "[R002] - Posición R002 (Wear Class B)"
 */
function formatComponentLabel(comp: DieComponent, t: (k: string) => string): string {
  const posLabel = `${t('componentSelector.positionPrefix')} ${comp.position_code}`;
  const wearLabel = `${t('componentSelector.wearClass')} ${comp.wear_class}`;
  return `[${comp.position_code}] - ${posLabel} (${wearLabel})`;
}

// ============================================================================
// COMPONENTE
// ============================================================================

export const ComponentSelector: React.FC<ComponentSelectorProps> = ({
  dieId,
  onComponentSelect,
  allowEdit = true,
  selectedId = null,
  placeholderKey = 'componentSelector.placeholder',
}) => {
  const { t } = useTranslation();
  const authContext = useContext(AuthContext);
  const user = authContext?.user;

  const [components, setComponents] = useState<DieComponent[]>([]);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [internalSelected, setInternalSelected] = useState<string>(selectedId ?? '');

  // Sincronizar prop controlada → estado interno
  useEffect(() => {
    setInternalSelected(selectedId ?? '');
  }, [selectedId]);

  // -------------------------------------------------------------------------
  // Cargar componentes cada vez que cambia el troquel
  // -------------------------------------------------------------------------
  const loadComponents = useCallback(async (id: string) => {
    setIsLoading(true);
    setError(null);
    setComponents([]);
    setInternalSelected('');

    try {
      // RLS aplicado por el backend via cookie httpOnly (company_id del usuario)
      const response = await api.get<DieComponent[]>(
        `/engineering/dies/${id}/components`
      );
      setComponents(response.data ?? []);
    } catch (err: unknown) {
      const axiosErr = err as { response?: { status?: number; data?: { detail?: string } } };
      const status = axiosErr?.response?.status;

      if (status === 403 || status === 401) {
        // RLS: el backend rechazó el acceso a este troquel
        setError(t('componentSelector.error.unauthorized'));
      } else if (status === 404) {
        setError(t('componentSelector.error.notFound'));
      } else {
        setError(t('componentSelector.error.generic'));
      }
      console.error('[ComponentSelector] Error loading die components:', err);
    } finally {
      setIsLoading(false);
    }
  }, [t]);

  useEffect(() => {
    if (dieId) {
      loadComponents(dieId);
    } else {
      // Resetear cuando se deselecciona el troquel
      setComponents([]);
      setError(null);
      setIsLoading(false);
      setInternalSelected('');
    }
  }, [dieId, loadComponents]);

  // -------------------------------------------------------------------------
  // Handlers
  // -------------------------------------------------------------------------
  const handleChange = (e: React.ChangeEvent<HTMLSelectElement>) => {
    const value = e.target.value;
    setInternalSelected(value);

    if (value) {
      const found = components.find((c) => c.id === value);
      if (found) {
        onComponentSelect(found.id, found.position_code);
      }
    }
  };

  // -------------------------------------------------------------------------
  // Estado derivado
  // -------------------------------------------------------------------------
  const isDisabled = !allowEdit || !dieId || isLoading;
  const hasComponents = components.length > 0;

  // -------------------------------------------------------------------------
  // Render
  // -------------------------------------------------------------------------
  return (
    <div className="w-full">
      <label className="block text-xs font-semibold text-gray-700 mb-1">
        {t('componentSelector.label')}
        {user?.cupula_scope && (
          <span className="ml-2 text-xs font-normal text-gray-400">
            ({t('cascade.cupula')}: {user.cupula_scope})
          </span>
        )}
      </label>

      <div className="relative">
        <select
          value={internalSelected}
          onChange={handleChange}
          disabled={isDisabled}
          aria-label={t('componentSelector.label')}
          aria-busy={isLoading}
          className={[
            'w-full px-3 py-2 text-sm border rounded',
            'focus:outline-none focus:ring-2 focus:ring-blue-500',
            'disabled:bg-gray-100 disabled:cursor-not-allowed',
            error ? 'border-red-400' : 'border-gray-300',
          ].join(' ')}
        >
          {/* Opción vacía / placeholder */}
          <option value="">
            {!dieId
              ? t('componentSelector.requiresDie')
              : isLoading
              ? t('common.loading')
              : !hasComponents
              ? t('componentSelector.empty')
              : t(placeholderKey)}
          </option>

          {/* Lista de componentes del troquel */}
          {hasComponents &&
            components.map((comp) => (
              <option key={comp.id} value={comp.id}>
                {formatComponentLabel(comp, t)}
              </option>
            ))}
        </select>

        {/* Spinner inline mientras carga */}
        {isLoading && (
          <div
            className="absolute right-8 top-1/2 -translate-y-1/2 w-4 h-4 border-2 border-blue-500 border-t-transparent rounded-full animate-spin"
            aria-hidden="true"
          />
        )}
      </div>

      {/* Mensajes de estado */}
      {error && (
        <p className="mt-1 text-xs text-red-600" role="alert">
          {error}
        </p>
      )}

      {!isLoading && !error && dieId && hasComponents && (
        <p className="mt-1 text-xs text-gray-500">
          {t('componentSelector.count', { count: components.length })}
        </p>
      )}

      {!isLoading && !error && dieId && !hasComponents && (
        <p className="mt-1 text-xs text-gray-400">
          {t('componentSelector.noComponentsForDie')}
        </p>
      )}
    </div>
  );
};

export default ComponentSelector;
