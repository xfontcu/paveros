/**
 * SparePartsNew — Wizard 3 pasos para crear un Recambio
 *
 * Flujo: Paso 1 (Troquel) → Paso 2 (Componente) → Paso 3 (Formulario)
 *
 * - Estado persistente en sessionStorage (resistente a refresh)
 * - RLS automático: company_id proviene del AuthContext (nunca del formulario)
 * - Componentes reutilizados: DiesSelector, ComponentSelector, SparePartForm
 * - i18n: es / en / ca / pt
 * - Accessible: aria-*, roles, labels
 * - Mobile responsive: grid adaptativo
 */

import React, { useState, useEffect, useCallback } from 'react';
import { useNavigate, Link } from 'react-router-dom';
import { useTranslation } from 'react-i18next';
import { ChevronRight, ChevronLeft, Home, ArrowLeft, CheckCircle, X } from 'lucide-react';

import { DiesSelector } from '../components/DiesSelector';
import { ComponentSelector } from '../components/ComponentSelector';
import { SparePartForm } from '../components/SparePartsForm';
import type { Die } from '../services/types';

// ─── Constantes ──────────────────────────────────────────────────────────────

const STORAGE_KEY = 'sparePartsNew_wizard';
const TOTAL_STEPS = 3;

// ─── Tipos ────────────────────────────────────────────────────────────────────

interface WizardState {
  step: number;
  dieId: string | null;
  dieName: string | null;
  componentDefId: string | null;
  positionCode: string | null;
}

const INITIAL_STATE: WizardState = {
  step: 1,
  dieId: null,
  dieName: null,
  componentDefId: null,
  positionCode: null,
};

// ─── Persistencia sessionStorage ──────────────────────────────────────────────

function loadWizardState(): WizardState {
  try {
    const raw = sessionStorage.getItem(STORAGE_KEY);
    if (!raw) return INITIAL_STATE;
    const parsed = JSON.parse(raw) as Partial<WizardState>;
    return {
      step: parsed.step ?? 1,
      dieId: parsed.dieId ?? null,
      dieName: parsed.dieName ?? null,
      componentDefId: parsed.componentDefId ?? null,
      positionCode: parsed.positionCode ?? null,
    };
  } catch {
    return INITIAL_STATE;
  }
}

function saveWizardState(state: WizardState): void {
  try {
    sessionStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    // sessionStorage unavailable — continuar sin persistencia
  }
}

function clearWizardState(): void {
  try {
    sessionStorage.removeItem(STORAGE_KEY);
  } catch {
    // ignore
  }
}

// ─── Componente ───────────────────────────────────────────────────────────────

export const SparePartsNew: React.FC = () => {
  const { t } = useTranslation();
  const navigate = useNavigate();

  const [wizard, setWizard] = useState<WizardState>(loadWizardState);
  const [stepError, setStepError] = useState<string | null>(null);
  const [createdId, setCreatedId] = useState<string | null>(null);

  // Persistir estado cada vez que cambia
  useEffect(() => {
    saveWizardState(wizard);
  }, [wizard]);

  // ─── Navegación entre pasos ──────────────────────────────────────────────

  const canAdvance = useCallback((): boolean => {
    if (wizard.step === 1) return !!wizard.dieId;
    if (wizard.step === 2) return !!wizard.componentDefId;
    return true;
  }, [wizard]);

  const goNext = useCallback(() => {
    if (!canAdvance()) {
      setStepError(
        wizard.step === 1
          ? t('sparePartsNew.error.selectDie')
          : t('sparePartsNew.error.selectComponent')
      );
      return;
    }
    setStepError(null);
    setWizard((prev) => ({ ...prev, step: Math.min(prev.step + 1, TOTAL_STEPS) }));
  }, [canAdvance, wizard.step, t]);

  const goPrev = useCallback(() => {
    setStepError(null);
    setWizard((prev) => ({ ...prev, step: Math.max(prev.step - 1, 1) }));
  }, []);

  const handleCancel = useCallback(() => {
    clearWizardState();
    navigate('/spare-parts');
  }, [navigate]);

  // ─── Callbacks de selección ──────────────────────────────────────────────

  const handleDieSelect = useCallback((dieId: string, die: Die) => {
    const label =
      die.die_number
        ? `[${die.die_number}]${die.process_type_name ? ` — ${die.process_type_name}` : ''}`
        : dieId;
    setWizard((prev) => ({
      ...prev,
      dieId,
      dieName: label,
      // Limpiar selección de componente si cambia el troquel
      componentDefId: null,
      positionCode: null,
    }));
    setStepError(null);
  }, []);

  const handleComponentSelect = useCallback(
    (componentDefId: string, positionCode: string) => {
      setWizard((prev) => ({ ...prev, componentDefId, positionCode }));
      setStepError(null);
    },
    []
  );

  const handleFormSuccess = useCallback(
    (created: { id: string }) => {
      clearWizardState();
      setCreatedId(created.id);
    },
    []
  );

  const handleFormCancel = useCallback(() => {
    handleCancel();
  }, [handleCancel]);

  // ─── Pantalla de éxito ────────────────────────────────────────────────────

  if (createdId) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center px-4">
        <div className="bg-white rounded-xl shadow-sm border border-gray-200 p-8 max-w-md w-full text-center">
          <div className="w-14 h-14 rounded-full bg-green-100 flex items-center justify-center mx-auto mb-4">
            <CheckCircle className="text-green-600" size={28} />
          </div>
          <h2 className="text-xl font-bold text-gray-900 mb-2">
            {t('sparePartsNew.success.title')}
          </h2>
          <p className="text-sm text-gray-600 mb-6">
            {t('sparePartsNew.success.body')}
          </p>
          <div className="flex gap-3 justify-center">
            <Link
              to={`/spare-parts/${createdId}`}
              className="px-4 py-2 text-sm font-semibold text-white bg-blue-600 rounded-lg hover:bg-blue-700 transition-colors"
            >
              {t('sparePartsNew.success.viewDetail')}
            </Link>
            <button
              onClick={() => {
                setCreatedId(null);
                setWizard(INITIAL_STATE);
              }}
              className="px-4 py-2 text-sm font-semibold text-gray-700 bg-gray-100 rounded-lg hover:bg-gray-200 transition-colors"
            >
              {t('sparePartsNew.success.createAnother')}
            </button>
          </div>
        </div>
      </div>
    );
  }

  // ─── Indicador de pasos ───────────────────────────────────────────────────

  const steps = [
    { key: 'step1', label: t('sparePartsNew.steps.selectDie') },
    { key: 'step2', label: t('sparePartsNew.steps.selectComponent') },
    { key: 'step3', label: t('sparePartsNew.steps.fillForm') },
  ];

  // ─── Render ───────────────────────────────────────────────────────────────

  return (
    <div className="min-h-screen bg-gray-50">
      {/* ── Breadcrumb ── */}
      <nav
        aria-label={t('common.breadcrumb')}
        className="bg-white border-b border-gray-200 px-4 sm:px-6 py-3"
      >
        <ol className="flex items-center gap-1.5 text-sm text-gray-500 flex-wrap">
          <li>
            <Link
              to="/"
              className="flex items-center gap-1 hover:text-gray-700 transition-colors"
              aria-label={t('nav.home')}
            >
              <Home size={13} />
              <span>{t('nav.home')}</span>
            </Link>
          </li>
          <li aria-hidden>
            <ChevronRight size={13} className="text-gray-400" />
          </li>
          <li>
            <Link
              to="/spare-parts"
              className="hover:text-gray-700 transition-colors"
            >
              {t('nav.spareParts')}
            </Link>
          </li>
          <li aria-hidden>
            <ChevronRight size={13} className="text-gray-400" />
          </li>
          <li aria-current="page" className="font-semibold text-gray-800">
            {t('sparePartsNew.breadcrumb')}
          </li>
        </ol>
      </nav>

      {/* ── Cabecera de la página ── */}
      <div className="bg-white border-b border-gray-200 px-4 sm:px-6 py-4">
        <div className="max-w-3xl mx-auto flex items-center justify-between gap-4">
          <div>
            <h1 className="text-xl font-bold text-gray-900">
              {t('sparePartsNew.title')}
            </h1>
            <p className="text-sm text-gray-500 mt-0.5">
              {t('sparePartsNew.subtitle')}
            </p>
          </div>
          <button
            type="button"
            onClick={handleCancel}
            aria-label={t('common.cancel')}
            className="flex items-center gap-1.5 text-sm text-gray-600 hover:text-gray-800 px-3 py-1.5 rounded-lg hover:bg-gray-100 transition-colors"
          >
            <X size={15} />
            <span className="hidden sm:inline">{t('common.cancel')}</span>
          </button>
        </div>
      </div>

      {/* ── Progress bar ── */}
      <div
        className="bg-white border-b border-gray-200 px-4 sm:px-6 py-4"
        role="navigation"
        aria-label={t('sparePartsNew.wizard.progressLabel')}
      >
        <div className="max-w-3xl mx-auto">
          <ol className="flex items-center">
            {steps.map((step, idx) => {
              const num = idx + 1;
              const isCompleted = wizard.step > num;
              const isCurrent = wizard.step === num;

              return (
                <React.Fragment key={step.key}>
                  <li
                    className="flex items-center gap-2 flex-shrink-0"
                    aria-current={isCurrent ? 'step' : undefined}
                  >
                    {/* Circulo de paso */}
                    <span
                      className={[
                        'w-7 h-7 rounded-full flex items-center justify-center text-xs font-bold transition-colors',
                        isCompleted
                          ? 'bg-green-500 text-white'
                          : isCurrent
                          ? 'bg-blue-600 text-white ring-2 ring-blue-200'
                          : 'bg-gray-200 text-gray-400',
                      ].join(' ')}
                      aria-hidden="true"
                    >
                      {isCompleted ? (
                        <CheckCircle size={14} />
                      ) : (
                        <span>{num}</span>
                      )}
                    </span>
                    {/* Etiqueta de paso */}
                    <span
                      className={[
                        'text-xs font-semibold hidden sm:inline',
                        isCurrent ? 'text-blue-700' : isCompleted ? 'text-green-700' : 'text-gray-400',
                      ].join(' ')}
                    >
                      {step.label}
                    </span>
                  </li>
                  {/* Conector entre pasos */}
                  {idx < steps.length - 1 && (
                    <div
                      className={[
                        'flex-1 h-0.5 mx-2 sm:mx-3 transition-colors',
                        wizard.step > num ? 'bg-green-400' : 'bg-gray-200',
                      ].join(' ')}
                      aria-hidden="true"
                    />
                  )}
                </React.Fragment>
              );
            })}
          </ol>

          {/* Barra de progreso numérica (mobile) */}
          <p className="mt-2 text-xs text-gray-500 sm:hidden text-center" aria-live="polite">
            {t('sparePartsNew.wizard.stepOf', { current: wizard.step, total: TOTAL_STEPS })}
          </p>
        </div>
      </div>

      {/* ── Resumen de selecciones anteriores (contexto visual) ── */}
      {wizard.step > 1 && (
        <div className="max-w-3xl mx-auto px-4 sm:px-6 mt-4">
          <div className="bg-blue-50 border border-blue-200 rounded-lg px-4 py-2 text-sm text-blue-700 flex flex-wrap gap-x-4 gap-y-1">
            {wizard.dieName && (
              <span>
                <strong>{t('sparePartsNew.context.die')}:</strong> {wizard.dieName}
              </span>
            )}
            {wizard.positionCode && wizard.step > 2 && (
              <span>
                <strong>{t('sparePartsNew.context.position')}:</strong> {wizard.positionCode}
              </span>
            )}
          </div>
        </div>
      )}

      {/* ── Mensaje de error de paso ── */}
      {stepError && (
        <div
          role="alert"
          className="max-w-3xl mx-auto px-4 sm:px-6 mt-3"
        >
          <div className="bg-red-50 border border-red-300 rounded-lg px-4 py-2 text-sm text-red-700 flex items-center gap-2">
            <X size={14} className="flex-shrink-0" />
            {stepError}
          </div>
        </div>
      )}

      {/* ── Contenido del paso actual ── */}
      <main
        className="max-w-3xl mx-auto px-4 sm:px-6 py-6"
        aria-label={`${t('sparePartsNew.wizard.stepOf', { current: wizard.step, total: TOTAL_STEPS })} — ${steps[wizard.step - 1].label}`}
      >
        {/* PASO 1: Selector de Troquel */}
        {wizard.step === 1 && (
          <section aria-labelledby="step1-heading">
            <h2
              id="step1-heading"
              className="text-base font-bold text-gray-900 mb-4"
            >
              {t('sparePartsNew.steps.selectDie')}
            </h2>
            <p className="text-sm text-gray-600 mb-4">
              {t('sparePartsNew.steps.selectDieHelp')}
            </p>
            <DiesSelector
              onDieSelect={handleDieSelect}
              selectedDieId={wizard.dieId}
              allowEdit
            />
          </section>
        )}

        {/* PASO 2: Selector de Componente */}
        {wizard.step === 2 && (
          <section aria-labelledby="step2-heading">
            <h2
              id="step2-heading"
              className="text-base font-bold text-gray-900 mb-4"
            >
              {t('sparePartsNew.steps.selectComponent')}
            </h2>
            <p className="text-sm text-gray-600 mb-4">
              {t('sparePartsNew.steps.selectComponentHelp')}
            </p>
            <div className="bg-white rounded-lg border border-gray-200 shadow-sm p-5">
              <ComponentSelector
                dieId={wizard.dieId}
                onComponentSelect={handleComponentSelect}
                allowEdit
                selectedId={wizard.componentDefId}
              />
            </div>
          </section>
        )}

        {/* PASO 3: Formulario de Recambio */}
        {wizard.step === 3 && wizard.componentDefId && (
          <section aria-labelledby="step3-heading">
            <h2
              id="step3-heading"
              className="text-base font-bold text-gray-900 mb-4"
            >
              {t('sparePartsNew.steps.fillForm')}
            </h2>
            <SparePartForm
              componentDefId={wizard.componentDefId}
              onSuccess={handleFormSuccess}
              onCancel={handleFormCancel}
            />
          </section>
        )}
      </main>

      {/* ── Botonera de navegación (pasos 1 y 2) ── */}
      {wizard.step < 3 && (
        <div className="max-w-3xl mx-auto px-4 sm:px-6 pb-8">
          <div className="flex items-center justify-between gap-3">
            {/* Botón Anterior / Cancelar */}
            {wizard.step > 1 ? (
              <button
                type="button"
                onClick={goPrev}
                className="flex items-center gap-1.5 px-4 py-2 text-sm font-semibold text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors"
                aria-label={t('sparePartsNew.wizard.prev')}
              >
                <ChevronLeft size={15} />
                {t('sparePartsNew.wizard.prev')}
              </button>
            ) : (
              <button
                type="button"
                onClick={handleCancel}
                className="flex items-center gap-1.5 px-4 py-2 text-sm font-semibold text-gray-600 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors"
              >
                <ArrowLeft size={15} />
                {t('common.cancel')}
              </button>
            )}

            {/* Botón Siguiente */}
            <button
              type="button"
              onClick={goNext}
              disabled={!canAdvance()}
              className="flex items-center gap-1.5 px-5 py-2 text-sm font-semibold text-white bg-blue-600 rounded-lg hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
              aria-label={t('sparePartsNew.wizard.next')}
              aria-disabled={!canAdvance()}
            >
              {t('sparePartsNew.wizard.next')}
              <ChevronRight size={15} />
            </button>
          </div>
        </div>
      )}
    </div>
  );
};

export default SparePartsNew;
