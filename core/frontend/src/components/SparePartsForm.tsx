/**
 * SparePartForm Component
 * Formulario para crear un Recambio para un componente específico.
 * Recibe component_def_id desde ComponentSelector y hace POST a /api/v1/spare-parts.
 * RLS automático: company_id se inyecta desde AuthContext (nunca desde el formulario).
 */

import React, { useState, useEffect, useContext, useCallback } from 'react';
import { useTranslation } from 'react-i18next';
import { AuthContext } from '../contexts/AuthContext';
import api from '../services/api/auth';

// ─── Tipos ────────────────────────────────────────────────────────────────────

type PartType = 'fabricado' | 'comprado';

interface WarehouseLocation {
  id: string;
  location_code: string;
  zone?: string;
  shelf?: string;
  description?: string;
}

interface SparePartCreatePayload {
  component_def_id: string;
  company_id: number;
  part_type: PartType;
  material_spec?: string;
  hardness_spec?: string;
  hardness_hrc?: number | null;
  coating?: string;
  weight_kg?: number | null;
  units_per_die: number;
  max_strokes?: number | null;
  max_strokes_before_sharpening?: number | null;
  max_sharpenings?: number | null;
  location_id?: string | null;
  fabrication_cost_eur?: number | null;
  purchase_cost_eur?: number | null;
  replacement_value_eur?: number | null;
}

interface SparePartCreated {
  id: string;
  component_def_id: string;
  part_type: PartType;
  [key: string]: unknown;
}

interface FormValues {
  part_type: PartType;
  material_spec: string;
  hardness_spec: string;
  hardness_hrc: string;
  coating: string;
  weight_kg: string;
  units_per_die: string;
  max_strokes: string;
  max_strokes_before_sharpening: string;
  max_sharpenings: string;
  location_id: string;
  fabrication_cost_eur: string;
  purchase_cost_eur: string;
  replacement_value_eur: string;
}

type FieldErrors = Partial<Record<keyof FormValues, string>>;

// ─── Props ────────────────────────────────────────────────────────────────────

export interface SparePartFormProps {
  componentDefId: string;
  onSuccess?: (created: SparePartCreated) => void;
  onCancel?: () => void;
  isLoading?: boolean;
}

// ─── Utilidades ───────────────────────────────────────────────────────────────

const INITIAL_VALUES: FormValues = {
  part_type: 'fabricado',
  material_spec: '',
  hardness_spec: '',
  hardness_hrc: '',
  coating: '',
  weight_kg: '',
  units_per_die: '1',
  max_strokes: '',
  max_strokes_before_sharpening: '',
  max_sharpenings: '',
  location_id: '',
  fabrication_cost_eur: '',
  purchase_cost_eur: '',
  replacement_value_eur: '',
};

function parsePositiveFloat(raw: string): number | null {
  if (!raw.trim()) return null;
  const n = parseFloat(raw);
  return isNaN(n) ? null : n;
}

function parsePositiveInt(raw: string): number | null {
  if (!raw.trim()) return null;
  const n = parseInt(raw, 10);
  return isNaN(n) ? null : n;
}

// ─── Componente ───────────────────────────────────────────────────────────────

export const SparePartForm: React.FC<SparePartFormProps> = ({
  componentDefId,
  onSuccess,
  onCancel,
  isLoading: externalIsLoading = false,
}) => {
  const { t } = useTranslation();
  const authContext = useContext(AuthContext);
  const user = authContext?.user;

  const [values, setValues] = useState<FormValues>(INITIAL_VALUES);
  const [fieldErrors, setFieldErrors] = useState<FieldErrors>({});
  const [globalError, setGlobalError] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [locations, setLocations] = useState<WarehouseLocation[]>([]);
  const [locationsLoading, setLocationsLoading] = useState(false);

  // ─── Carga de ubicaciones de almacén ────────────────────────────────────────
  const loadLocations = useCallback(async () => {
    setLocationsLoading(true);
    try {
      const response = await api.get('/api/v1/spare-parts/locations');
      const data = response.data;
      // El endpoint devuelve directamente un array o { items: [...] }
      setLocations(Array.isArray(data) ? data : (data.items ?? []));
    } catch {
      // No bloqueamos el formulario si falla cargar ubicaciones; solo dejamos el select vacío.
      console.warn('[SparePartForm] Could not load warehouse locations');
    } finally {
      setLocationsLoading(false);
    }
  }, []);

  useEffect(() => {
    loadLocations();
  }, [loadLocations]);

  // ─── Control de campos ───────────────────────────────────────────────────────
  const handleChange = (
    e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>
  ) => {
    const { name, value } = e.target;
    setValues((prev) => ({ ...prev, [name]: value }));
    // Limpiar error del campo que el usuario está editando
    if (fieldErrors[name as keyof FormValues]) {
      setFieldErrors((prev) => {
        const next = { ...prev };
        delete next[name as keyof FormValues];
        return next;
      });
    }
    setGlobalError(null);
    setSuccessMessage(null);
  };

  // ─── Validación cliente ──────────────────────────────────────────────────────
  const validate = (): FieldErrors => {
    const errors: FieldErrors = {};

    // part_type: requerido (siempre tiene valor por default, pero proteger igual)
    if (!values.part_type) {
      errors.part_type = t('spareParts.form.validation.partTypeRequired');
    }

    // units_per_die: requerido, >= 1
    const unitsPerDie = parsePositiveInt(values.units_per_die);
    if (unitsPerDie === null || unitsPerDie < 1) {
      errors.units_per_die = t('spareParts.form.validation.unitsPerDieMin');
    }

    // hardness_hrc: si tiene valor, debe estar entre 0 y 100
    if (values.hardness_hrc.trim()) {
      const hrc = parseFloat(values.hardness_hrc);
      if (isNaN(hrc) || hrc < 0 || hrc > 100) {
        errors.hardness_hrc = t('spareParts.form.validation.hardnessHrcRange');
      }
    }

    // weight_kg: si tiene valor, debe ser > 0
    if (values.weight_kg.trim()) {
      const w = parseFloat(values.weight_kg);
      if (isNaN(w) || w <= 0) {
        errors.weight_kg = t('spareParts.form.validation.weightPositive');
      }
    }

    // max_strokes: si tiene valor, debe ser > 0
    if (values.max_strokes.trim()) {
      const ms = parseInt(values.max_strokes, 10);
      if (isNaN(ms) || ms <= 0) {
        errors.max_strokes = t('spareParts.form.validation.maxStrokesPositive');
      }
    }

    // max_strokes_before_sharpening: si tiene valor, debe ser > 0
    if (values.max_strokes_before_sharpening.trim()) {
      const msbs = parseInt(values.max_strokes_before_sharpening, 10);
      if (isNaN(msbs) || msbs <= 0) {
        errors.max_strokes_before_sharpening = t('spareParts.form.validation.maxStrokesPositive');
      }
    }

    // max_sharpenings: si tiene valor, debe ser > 0
    if (values.max_sharpenings.trim()) {
      const msh = parseInt(values.max_sharpenings, 10);
      if (isNaN(msh) || msh <= 0) {
        errors.max_sharpenings = t('spareParts.form.validation.maxStrokesPositive');
      }
    }

    // costes: si tienen valor, deben ser >= 0
    const costFields: Array<keyof FormValues> = [
      'fabrication_cost_eur',
      'purchase_cost_eur',
      'replacement_value_eur',
    ];
    for (const field of costFields) {
      const raw = values[field];
      if (typeof raw === 'string' && raw.trim()) {
        const cost = parseFloat(raw);
        if (isNaN(cost) || cost < 0) {
          errors[field] = t('spareParts.form.validation.costPositive');
        }
      }
    }

    return errors;
  };

  // ─── Submit ──────────────────────────────────────────────────────────────────
  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setGlobalError(null);
    setSuccessMessage(null);

    // Validar
    const errors = validate();
    if (Object.keys(errors).length > 0) {
      setFieldErrors(errors);
      return;
    }
    setFieldErrors({});

    if (!user?.company_id) {
      setGlobalError(t('spareParts.form.error.generic'));
      return;
    }

    const payload: SparePartCreatePayload = {
      component_def_id: componentDefId,
      company_id: user.company_id,
      part_type: values.part_type as PartType,
      material_spec: values.material_spec.trim() || undefined,
      hardness_spec: values.hardness_spec.trim() || undefined,
      hardness_hrc: parsePositiveFloat(values.hardness_hrc),
      coating: values.coating.trim() || undefined,
      weight_kg: parsePositiveFloat(values.weight_kg),
      units_per_die: parseInt(values.units_per_die, 10),
      max_strokes: parsePositiveInt(values.max_strokes),
      max_strokes_before_sharpening: parsePositiveInt(values.max_strokes_before_sharpening),
      max_sharpenings: parsePositiveInt(values.max_sharpenings),
      location_id: values.location_id || null,
      fabrication_cost_eur: parsePositiveFloat(values.fabrication_cost_eur),
      purchase_cost_eur: parsePositiveFloat(values.purchase_cost_eur),
      replacement_value_eur: parsePositiveFloat(values.replacement_value_eur),
    };

    setIsSubmitting(true);
    try {
      const response = await api.post('/api/v1/spare-parts', payload);
      const created: SparePartCreated = response.data;
      setSuccessMessage(t('spareParts.form.success.created'));
      setValues(INITIAL_VALUES);
      onSuccess?.(created);
    } catch (err: unknown) {
      const axiosError = err as { response?: { data?: { detail?: string | { msg: string }[] } }; message?: string };
      const detail = axiosError?.response?.data?.detail;
      if (Array.isArray(detail)) {
        // FastAPI validation errors: array de {msg, loc, type}
        setGlobalError(detail.map((d) => d.msg).join(' | '));
      } else if (typeof detail === 'string') {
        setGlobalError(detail);
      } else if (axiosError?.message?.includes('Network')) {
        setGlobalError(t('spareParts.form.error.networkError'));
      } else {
        setGlobalError(t('spareParts.form.error.generic'));
      }
      console.error('[SparePartForm] POST /api/v1/spare-parts error:', err);
    } finally {
      setIsSubmitting(false);
    }
  };

  const disabled = isSubmitting || externalIsLoading;

  // ─── Helpers de render ───────────────────────────────────────────────────────
  const labelCls = 'block text-sm font-semibold text-gray-700 mb-1';
  const inputCls = (field: keyof FormValues) =>
    `w-full px-3 py-2 border rounded text-sm focus:outline-none focus:ring-2 focus:ring-blue-500 disabled:bg-gray-100 disabled:cursor-not-allowed transition-colors ${
      fieldErrors[field] ? 'border-red-400 bg-red-50' : 'border-gray-300'
    }`;
  const errorMsgCls = 'text-xs text-red-600 mt-1';
  const helpMsgCls = 'text-xs text-gray-500 mt-1';

  const sectionTitle = (key: string) => (
    <div className="col-span-full mt-4 mb-1 pb-1 border-b border-gray-200">
      <span className="text-xs font-bold uppercase tracking-wide text-blue-700">
        {t(`spareParts.form.${key}`)}
      </span>
    </div>
  );

  // ─── Render ──────────────────────────────────────────────────────────────────
  return (
    <form
      onSubmit={handleSubmit}
      noValidate
      className="bg-white rounded-lg p-6 shadow-sm border border-gray-200"
      aria-label={t('spareParts.form.title.create')}
    >
      {/* Cabecera */}
      <div className="mb-5">
        <h2 className="text-lg font-bold text-gray-900">
          {t('spareParts.form.title.create')}
        </h2>
        <p className="text-xs text-gray-500 mt-1">
          {t('spareParts.form.company')}: <strong>{user?.company_id}</strong>
          {user?.department_code && (
            <> &mdash; {t('spareParts.form.department')}: <strong>{user.department_code}</strong></>
          )}
          {' '}&mdash; component_def_id: <code className="font-mono bg-gray-100 px-1 rounded">{componentDefId}</code>
        </p>
      </div>

      {/* Mensajes globales */}
      {globalError && (
        <div
          role="alert"
          className="mb-4 p-3 bg-red-50 border border-red-300 rounded text-sm text-red-700"
        >
          {globalError}
        </div>
      )}
      {successMessage && (
        <div
          role="status"
          className="mb-4 p-3 bg-green-50 border border-green-300 rounded text-sm text-green-700"
        >
          {successMessage}
        </div>
      )}

      <div className="grid grid-cols-1 sm:grid-cols-2 gap-x-4 gap-y-3">

        {/* ── Sección: Tipo y Origen ── */}
        {sectionTitle('sectionType')}

        {/* part_type — REQUIRED */}
        <div className="col-span-full">
          <label htmlFor="spf-part_type" className={labelCls}>
            {t('spareParts.form.fields.partType')} <span className="text-red-500" aria-hidden>*</span>
          </label>
          <select
            id="spf-part_type"
            name="part_type"
            value={values.part_type}
            onChange={handleChange}
            disabled={disabled}
            required
            aria-required="true"
            aria-describedby={fieldErrors.part_type ? 'spf-part_type-err' : undefined}
            className={inputCls('part_type')}
          >
            <option value="fabricado">{t('spareParts.form.partType.fabricado')}</option>
            <option value="comprado">{t('spareParts.form.partType.comprado')}</option>
          </select>
          {fieldErrors.part_type && (
            <p id="spf-part_type-err" className={errorMsgCls}>{fieldErrors.part_type}</p>
          )}
          <p className={helpMsgCls}>{t('spareParts.form.help.partType')}</p>
        </div>

        {/* ── Sección: Material y Especificaciones ── */}
        {sectionTitle('sectionMaterial')}

        {/* material_spec */}
        <div>
          <label htmlFor="spf-material_spec" className={labelCls}>
            {t('spareParts.form.fields.materialSpec')}
          </label>
          <input
            id="spf-material_spec"
            type="text"
            name="material_spec"
            value={values.material_spec}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.materialSpec')}
            maxLength={200}
            className={inputCls('material_spec')}
          />
        </div>

        {/* coating */}
        <div>
          <label htmlFor="spf-coating" className={labelCls}>
            {t('spareParts.form.fields.coating')}
          </label>
          <input
            id="spf-coating"
            type="text"
            name="coating"
            value={values.coating}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.coating')}
            maxLength={100}
            className={inputCls('coating')}
          />
        </div>

        {/* hardness_spec */}
        <div>
          <label htmlFor="spf-hardness_spec" className={labelCls}>
            {t('spareParts.form.fields.hardnessSpec')}
          </label>
          <input
            id="spf-hardness_spec"
            type="text"
            name="hardness_spec"
            value={values.hardness_spec}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.hardnessSpec')}
            maxLength={100}
            className={inputCls('hardness_spec')}
          />
        </div>

        {/* hardness_hrc */}
        <div>
          <label htmlFor="spf-hardness_hrc" className={labelCls}>
            {t('spareParts.form.fields.hardnessHrc')}
          </label>
          <input
            id="spf-hardness_hrc"
            type="number"
            name="hardness_hrc"
            value={values.hardness_hrc}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.hardnessHrc')}
            min={0}
            max={100}
            step={0.5}
            aria-describedby={fieldErrors.hardness_hrc ? 'spf-hardness_hrc-err' : undefined}
            className={inputCls('hardness_hrc')}
          />
          {fieldErrors.hardness_hrc && (
            <p id="spf-hardness_hrc-err" className={errorMsgCls}>{fieldErrors.hardness_hrc}</p>
          )}
        </div>

        {/* weight_kg */}
        <div>
          <label htmlFor="spf-weight_kg" className={labelCls}>
            {t('spareParts.form.fields.weightKg')}
          </label>
          <input
            id="spf-weight_kg"
            type="number"
            name="weight_kg"
            value={values.weight_kg}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.weightKg')}
            min={0}
            step={0.001}
            aria-describedby={fieldErrors.weight_kg ? 'spf-weight_kg-err' : undefined}
            className={inputCls('weight_kg')}
          />
          {fieldErrors.weight_kg && (
            <p id="spf-weight_kg-err" className={errorMsgCls}>{fieldErrors.weight_kg}</p>
          )}
        </div>

        {/* units_per_die — REQUIRED */}
        <div>
          <label htmlFor="spf-units_per_die" className={labelCls}>
            {t('spareParts.form.fields.unitsPerDie')} <span className="text-red-500" aria-hidden>*</span>
          </label>
          <input
            id="spf-units_per_die"
            type="number"
            name="units_per_die"
            value={values.units_per_die}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.unitsPerDie')}
            min={1}
            step={1}
            required
            aria-required="true"
            aria-describedby={fieldErrors.units_per_die ? 'spf-units_per_die-err' : 'spf-units_per_die-help'}
            className={inputCls('units_per_die')}
          />
          {fieldErrors.units_per_die ? (
            <p id="spf-units_per_die-err" className={errorMsgCls}>{fieldErrors.units_per_die}</p>
          ) : (
            <p id="spf-units_per_die-help" className={helpMsgCls}>{t('spareParts.form.help.unitsPerDie')}</p>
          )}
        </div>

        {/* ── Sección: Ciclos y Vida Util ── */}
        {sectionTitle('sectionStrokes')}

        {/* max_strokes */}
        <div>
          <label htmlFor="spf-max_strokes" className={labelCls}>
            {t('spareParts.form.fields.maxStrokes')}
          </label>
          <input
            id="spf-max_strokes"
            type="number"
            name="max_strokes"
            value={values.max_strokes}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.maxStrokes')}
            min={1}
            step={1}
            aria-describedby={
              fieldErrors.max_strokes ? 'spf-max_strokes-err' : 'spf-max_strokes-help'
            }
            className={inputCls('max_strokes')}
          />
          {fieldErrors.max_strokes ? (
            <p id="spf-max_strokes-err" className={errorMsgCls}>{fieldErrors.max_strokes}</p>
          ) : (
            <p id="spf-max_strokes-help" className={helpMsgCls}>{t('spareParts.form.help.maxStrokes')}</p>
          )}
        </div>

        {/* max_strokes_before_sharpening */}
        <div>
          <label htmlFor="spf-max_strokes_before_sharpening" className={labelCls}>
            {t('spareParts.form.fields.maxStrokesBeforeSharpening')}
          </label>
          <input
            id="spf-max_strokes_before_sharpening"
            type="number"
            name="max_strokes_before_sharpening"
            value={values.max_strokes_before_sharpening}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.maxStrokesBeforeSharpening')}
            min={1}
            step={1}
            aria-describedby={
              fieldErrors.max_strokes_before_sharpening
                ? 'spf-max_strokes_before_sharpening-err'
                : 'spf-max_strokes_before_sharpening-help'
            }
            className={inputCls('max_strokes_before_sharpening')}
          />
          {fieldErrors.max_strokes_before_sharpening ? (
            <p id="spf-max_strokes_before_sharpening-err" className={errorMsgCls}>
              {fieldErrors.max_strokes_before_sharpening}
            </p>
          ) : (
            <p id="spf-max_strokes_before_sharpening-help" className={helpMsgCls}>
              {t('spareParts.form.help.maxStrokesBeforeSharpening')}
            </p>
          )}
        </div>

        {/* max_sharpenings */}
        <div>
          <label htmlFor="spf-max_sharpenings" className={labelCls}>
            {t('spareParts.form.fields.maxSharpenings')}
          </label>
          <input
            id="spf-max_sharpenings"
            type="number"
            name="max_sharpenings"
            value={values.max_sharpenings}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.maxSharpenings')}
            min={1}
            step={1}
            aria-describedby={
              fieldErrors.max_sharpenings
                ? 'spf-max_sharpenings-err'
                : 'spf-max_sharpenings-help'
            }
            className={inputCls('max_sharpenings')}
          />
          {fieldErrors.max_sharpenings ? (
            <p id="spf-max_sharpenings-err" className={errorMsgCls}>{fieldErrors.max_sharpenings}</p>
          ) : (
            <p id="spf-max_sharpenings-help" className={helpMsgCls}>
              {t('spareParts.form.help.maxSharpenings')}
            </p>
          )}
        </div>

        {/* ── Sección: Almacén ── */}
        {sectionTitle('sectionWarehouse')}

        {/* location_id */}
        <div className="col-span-full">
          <label htmlFor="spf-location_id" className={labelCls}>
            {t('spareParts.form.fields.locationId')}
          </label>
          <select
            id="spf-location_id"
            name="location_id"
            value={values.location_id}
            onChange={handleChange}
            disabled={disabled || locationsLoading}
            aria-describedby="spf-location_id-help"
            className={inputCls('location_id')}
          >
            <option value="">
              {locationsLoading
                ? '...'
                : t('spareParts.form.noLocations')}
            </option>
            {locations.map((loc) => (
              <option key={loc.id} value={loc.id}>
                {loc.location_code}
                {loc.zone ? ` — ${loc.zone}` : ''}
                {loc.description ? ` (${loc.description})` : ''}
              </option>
            ))}
          </select>
          <p id="spf-location_id-help" className={helpMsgCls}>
            {t('spareParts.form.help.locationId')}
          </p>
        </div>

        {/* ── Sección: Costes ── */}
        {sectionTitle('sectionCosts')}

        {/* fabrication_cost_eur */}
        <div>
          <label htmlFor="spf-fabrication_cost_eur" className={labelCls}>
            {t('spareParts.form.fields.fabricationCostEur')}
          </label>
          <input
            id="spf-fabrication_cost_eur"
            type="number"
            name="fabrication_cost_eur"
            value={values.fabrication_cost_eur}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.fabricationCostEur')}
            min={0}
            step={0.01}
            aria-describedby={
              fieldErrors.fabrication_cost_eur
                ? 'spf-fabrication_cost_eur-err'
                : 'spf-fabrication_cost_eur-help'
            }
            className={inputCls('fabrication_cost_eur')}
          />
          {fieldErrors.fabrication_cost_eur ? (
            <p id="spf-fabrication_cost_eur-err" className={errorMsgCls}>
              {fieldErrors.fabrication_cost_eur}
            </p>
          ) : (
            <p id="spf-fabrication_cost_eur-help" className={helpMsgCls}>
              {t('spareParts.form.help.fabricationCostEur')}
            </p>
          )}
        </div>

        {/* purchase_cost_eur */}
        <div>
          <label htmlFor="spf-purchase_cost_eur" className={labelCls}>
            {t('spareParts.form.fields.purchaseCostEur')}
          </label>
          <input
            id="spf-purchase_cost_eur"
            type="number"
            name="purchase_cost_eur"
            value={values.purchase_cost_eur}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.purchaseCostEur')}
            min={0}
            step={0.01}
            aria-describedby={
              fieldErrors.purchase_cost_eur
                ? 'spf-purchase_cost_eur-err'
                : 'spf-purchase_cost_eur-help'
            }
            className={inputCls('purchase_cost_eur')}
          />
          {fieldErrors.purchase_cost_eur ? (
            <p id="spf-purchase_cost_eur-err" className={errorMsgCls}>
              {fieldErrors.purchase_cost_eur}
            </p>
          ) : (
            <p id="spf-purchase_cost_eur-help" className={helpMsgCls}>
              {t('spareParts.form.help.purchaseCostEur')}
            </p>
          )}
        </div>

        {/* replacement_value_eur */}
        <div>
          <label htmlFor="spf-replacement_value_eur" className={labelCls}>
            {t('spareParts.form.fields.replacementValueEur')}
          </label>
          <input
            id="spf-replacement_value_eur"
            type="number"
            name="replacement_value_eur"
            value={values.replacement_value_eur}
            onChange={handleChange}
            disabled={disabled}
            placeholder={t('spareParts.form.placeholder.replacementValueEur')}
            min={0}
            step={0.01}
            aria-describedby={
              fieldErrors.replacement_value_eur
                ? 'spf-replacement_value_eur-err'
                : 'spf-replacement_value_eur-help'
            }
            className={inputCls('replacement_value_eur')}
          />
          {fieldErrors.replacement_value_eur ? (
            <p id="spf-replacement_value_eur-err" className={errorMsgCls}>
              {fieldErrors.replacement_value_eur}
            </p>
          ) : (
            <p id="spf-replacement_value_eur-help" className={helpMsgCls}>
              {t('spareParts.form.help.replacementValueEur')}
            </p>
          )}
        </div>
      </div>

      {/* ── Acciones ── */}
      <div className="mt-6 flex gap-3 justify-end">
        {onCancel && (
          <button
            type="button"
            onClick={onCancel}
            disabled={disabled}
            className="px-4 py-2 text-sm font-semibold text-gray-700 bg-gray-100 border border-gray-300 rounded hover:bg-gray-200 disabled:opacity-50 transition-colors"
          >
            {t('common.cancel')}
          </button>
        )}
        <button
          type="submit"
          disabled={disabled}
          className="px-5 py-2 text-sm font-semibold text-white bg-blue-600 rounded hover:bg-blue-700 disabled:opacity-50 flex items-center gap-2 transition-colors"
        >
          {isSubmitting
            ? t('common.saving')
            : t('common.save')}
        </button>
      </div>
    </form>
  );
};

export default SparePartForm;
