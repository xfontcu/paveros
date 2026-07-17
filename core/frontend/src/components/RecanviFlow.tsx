import React, { useState, useCallback, useMemo, useEffect } from 'react';
import {
  Steps,
  Button,
  Card,
  Alert,
  Modal,
  Spin,
  Space,
  Select,
  Table,
  Collapse,
  Tag,
} from 'antd';
import { ArrowLeftOutlined, CheckCircleOutlined, CheckOutlined, CloseOutlined, WarningOutlined } from '@ant-design/icons';
import { RecanviStartDecision } from './RecanviStartDecision';
import { VisiComponentExtractor } from './VisiComponentExtractor';
import { Step2ComponentForm } from './Step2ComponentForm';
import { useRecanviApi } from '../hooks/useRecanviApi';
import { useValidateComponentBatch } from '../hooks/useValidateComponentBatch';
import { useAuth } from '../contexts/AuthContext';

// ─────────────────────────────────────────────────────────────────────────────
// TYPES & INTERFACES
// ─────────────────────────────────────────────────────────────────────────────

interface ExtractedComponent {
  articulo: string;
  posicion: string;
  descripcion: string;
  revision: string;
  cantidad: number;
  material: string;
  tratamiento: string;
  acabado: string;
  proveedor: string;
  medidas_brutas: string;
  medidas_netas: string;
  util_numero: string;
}

interface ComponentData extends ExtractedComponent {
  id?: string;
  troquel_id: string;
  origen: 'manual' | 'visi_file';
  archivo_nombre?: string;
  timestamp?: string;
}

interface RecanviFlowProps {
  onComplete?: (data: ComponentData[]) => void;
  onCancel?: () => void;
  defaultTroquelId?: string;
}

// ─────────────────────────────────────────────────────────────────────────────
// STEP COMPONENTS (Placeholder - To be filled per step)
// ─────────────────────────────────────────────────────────────────────────────

interface Step1TroquelProps {
  value: string;
  onChange: (value: string) => void;
  mode: 'manual' | 'visi';
}

interface Step2ComponentProps {
  troquelId: string;
  components: ExtractedComponent[];
  onComponentsChange: (components: ComponentData[]) => void;
  mode: 'manual' | 'visi';
}

interface Step3DataProps {
  troquelId: string;
  components: ComponentData[];
  mode: 'manual' | 'visi';
  fileName?: string;
  onValidationChange?: (isValid: boolean) => void; // P0-A3: Callback para cambios de validación
}

/**
 * Step 1: Seleccionar/confirmar troquel
 * P0-8 FIX: Call getTroqueles() to fetch real troqueles with RLS filtering from backend
 */
const Step1Troquel: React.FC<Step1TroquelProps> = ({ value, onChange, mode }) => {
  const { getTroqueles, troqueles, loading: loadingTroqueles, error: errorTroqueles } = useRecanviApi();

  React.useEffect(() => {
    // P0-8 FIX: Fetch real troqueles from backend (RLS filtered by empresa)
    const loadTroqueles = async () => {
      try {
        await getTroqueles();
      } catch (err: any) {
        console.error('Error loading troqueles:', err);
      }
    };

    loadTroqueles();
  }, [getTroqueles]);

  return (
    <Card style={{ marginBottom: '16px' }}>
      <Alert
        message="Paso 1: Troquel"
        description={
          mode === 'manual'
            ? 'Selecciona el troquel para el que deseas registrar componentes.'
            : 'Selecciona o confirma el troquel detectado del archivo VISI. El archivo se cargará en el siguiente paso.'
        }
        type="info"
        showIcon
        style={{ marginBottom: '16px' }}
      />
      {errorTroqueles && (
        <Alert
          message="Error cargando troqueles"
          description={errorTroqueles}
          type="error"
          showIcon
          closable
          style={{ marginBottom: '16px' }}
        />
      )}
      <Space direction="vertical" style={{ width: '100%' }}>
        <label style={{ fontWeight: 'bold' }}>Selecciona un troquel</label>
        <Select
          value={value || undefined}
          onChange={onChange}
          placeholder={loadingTroqueles ? 'Cargando troqueles...' : '-- Selecciona --'}
          loading={loadingTroqueles}
          disabled={loadingTroqueles || (troqueles.length === 0 && !loadingTroqueles)}
          style={{ width: '100%' }}
          options={troqueles.map((t: any) => ({
            label: `${t.name || t.nombre} (${t.die_number || t.id})`,
            value: t.id,
          }))}
        />
        {!loadingTroqueles && troqueles.length === 0 && !errorTroqueles && (
          <Alert
            message="Sin troqueles disponibles"
            description="No hay troqueles disponibles en tu empresa. Contacta al administrador."
            type="warning"
            showIcon
          />
        )}
        {mode === 'visi' && (
          <Alert
            message="💡 Próximo paso"
            description="Haz clic en 'Siguiente' para cargar tu archivo .wkf / .visi"
            type="success"
            showIcon
            style={{ marginTop: '12px' }}
          />
        )}
      </Space>
    </Card>
  );
};

/**
 * Step 2: Mapa de componentes/Extracción
 * Usa Step2ComponentForm para formulario manual o VisiComponentExtractor para VISI
 */
const Step2Component: React.FC<Step2ComponentProps> = ({
  troquelId,
  components,
  onComponentsChange,
  mode,
}) => (
  <Step2ComponentForm
    troquelId={troquelId}
    components={components}
    onComponentsChange={onComponentsChange}
    mode={mode}
  />
);

/**
 * Step 3: Datos batch/Auditoría + VALIDACIÓN BATCH
 * P0-A3: Valida cada componente antes de permitir guardar
 */
const Step3Data: React.FC<Step3DataProps> = ({
  troquelId,
  components,
  onSubmit,
  mode,
  fileName,
  onValidationChange,
}) => {
  const { validateBatch, validating, validationResults } = useValidateComponentBatch();
  const [validationBatch, setValidationBatch] = useState<any>(null);
  const [validationError, setValidationError] = useState<string | null>(null);

  // Validar componentes automáticamente cuando se carga el paso
  useEffect(() => {
    const runValidation = async () => {
      try {
        setValidationError(null);
        const result = await validateBatch(components);
        setValidationBatch(result);

        // P0-A3: Notificar cambio de validación al padre
        if (onValidationChange) {
          onValidationChange(!result.hasCriticalErrors);
        }
      } catch (err: any) {
        setValidationError('Error durante validación: ' + (err.message || 'error desconocido'));
        if (onValidationChange) {
          onValidationChange(false);
        }
      }
    };

    if (components.length > 0) {
      runValidation();
    } else {
      // Sin componentes, marcar como válido
      if (onValidationChange) {
        onValidationChange(true);
      }
    }
  }, [components, validateBatch, onValidationChange]);

  // Tabla de componentes con estado de validación
  const validationColumns = [
    {
      title: 'Estado',
      dataIndex: 'validationStatus',
      key: 'validationStatus',
      width: 100,
      render: (status: string, record: any) => {
        if (validating) {
          return <Spin size="small" />;
        }

        switch (status) {
          case 'valid':
            return <Tag icon={<CheckOutlined />} color="success">Válido</Tag>;
          case 'warning':
            return <Tag icon={<WarningOutlined />} color="warning">Advertencia</Tag>;
          case 'error':
            return <Tag icon={<CloseOutlined />} color="error">Error</Tag>;
          default:
            return <Tag>Pendiente</Tag>;
        }
      },
    },
    {
      title: 'Artículo',
      dataIndex: 'articulo',
      key: 'articulo',
      width: 120,
    },
    {
      title: 'Posición',
      dataIndex: 'posicion',
      key: 'posicion',
      width: 80,
    },
    {
      title: 'Descripción',
      dataIndex: 'descripcion',
      key: 'descripcion',
      width: 150,
    },
    {
      title: 'Cantidad',
      dataIndex: 'cantidad',
      key: 'cantidad',
      width: 70,
      align: 'center' as const,
    },
    {
      title: 'Detalles',
      key: 'details',
      width: 100,
      render: (_: any, record: any) => {
        const validationResult = validationResults[record.articulo];
        if (!validationResult || validationResult.status === 'valid') {
          return '—';
        }

        const hasErrors = validationResult.errors && validationResult.errors.length > 0;
        const hasWarnings = validationResult.warnings && validationResult.warnings.length > 0;

        return (
          <Space>
            {hasErrors && <Tag color="red">{validationResult.errors.length} errores</Tag>}
            {hasWarnings && <Tag color="orange">{validationResult.warnings.length} advertencias</Tag>}
          </Space>
        );
      },
    },
  ];

  // Preparar datos para tabla (agregar estado de validación)
  const tableData = components.map((comp) => ({
    key: comp.articulo || comp.posicion,
    articulo: comp.articulo,
    posicion: comp.posicion,
    descripcion: comp.descripcion,
    cantidad: comp.cantidad,
    validationStatus: validationResults[comp.articulo]?.status || 'pending',
  }));

  // Determinar si hay errores critical
  const hasErrors = validationBatch && validationBatch.hasCriticalErrors;
  const hasWarnings = validationBatch && validationBatch.hasWarnings;

  return (
    <Card style={{ marginBottom: '16px' }}>
      <Alert
        message="Paso 3: Confirmación"
        description="Se valida cada componente automáticamente. Revisa los errores antes de guardar."
        type="info"
        showIcon
        style={{ marginBottom: '16px' }}
      />

      {/* Resumen de datos */}
      <div style={{ padding: '12px', backgroundColor: '#f0f2f5', borderRadius: '4px', marginBottom: '16px' }}>
        <p><strong>Troquel:</strong> {troquelId}</p>
        <p><strong>Componentes:</strong> {components.length}</p>
        <p><strong>Origen:</strong> {mode === 'manual' ? 'Manual' : `VISI (${fileName})`}</p>
      </div>

      {/* Error de validación general */}
      {validationError && (
        <Alert
          message="Error de validación"
          description={validationError}
          type="error"
          showIcon
          closable
          style={{ marginBottom: '16px' }}
        />
      )}

      {/* Estado de validación */}
      {validationBatch && (
        <Alert
          message={
            validationBatch.allValid
              ? '✓ Todos los componentes son válidos'
              : '✗ Algunos componentes tienen errores'
          }
          description={
            <>
              <p style={{ margin: '4px 0' }}>
                Total: <strong>{validationBatch.summary.total}</strong> |
                Válidos: <strong style={{ color: 'green' }}>{validationBatch.summary.valid}</strong> |
                Errores: <strong style={{ color: 'red' }}>{validationBatch.summary.error}</strong>
                {validationBatch.summary.warning > 0 && (
                  <>
                    {' '}| Advertencias: <strong style={{ color: 'orange' }}>{validationBatch.summary.warning}</strong>
                  </>
                )}
              </p>
            </>
          }
          type={validationBatch.allValid ? 'success' : (validationBatch.hasCriticalErrors ? 'error' : 'warning')}
          showIcon
          style={{ marginBottom: '16px' }}
        />
      )}

      {/* Spinner durante validación */}
      {validating && (
        <div style={{ textAlign: 'center', padding: '16px', marginBottom: '16px' }}>
          <Spin size="large" tip="Validando componentes..." />
        </div>
      )}

      {/* Tabla de componentes con estado */}
      {!validating && tableData.length > 0 && (
        <Table
          columns={validationColumns}
          dataSource={tableData}
          pagination={false}
          size="small"
          style={{ marginBottom: '16px' }}
        />
      )}

      {/* Detalle de errores */}
      {!validating && validationBatch && hasErrors && (
        <Collapse
          defaultActiveKey={['errors']}
          items={[
            {
              key: 'errors',
              label: <span style={{ color: 'red' }}>Errores detectados ({validationBatch.summary.error})</span>,
              children: (
                <div>
                  {Object.entries(validationResults)
                    .filter(([_, result]: any) => result.status === 'error')
                    .map(([componentId, result]: any) => (
                      <div key={componentId} style={{ marginBottom: '12px', paddingBottom: '12px', borderBottom: '1px solid #f0f0f0' }}>
                        <p style={{ fontWeight: 'bold', color: 'red' }}>
                          Componente: {componentId}
                        </p>
                        {result.errors.map((err: any, idx: number) => (
                          <div key={idx} style={{ marginLeft: '16px', color: 'darkred' }}>
                            ✗ {err.message}
                          </div>
                        ))}
                      </div>
                    ))}
                </div>
              ),
            },
          ]}
          style={{ marginBottom: '16px' }}
        />
      )}

      {/* Detalle de advertencias */}
      {!validating && validationBatch && hasWarnings && !hasErrors && (
        <Collapse
          items={[
            {
              key: 'warnings',
              label: <span style={{ color: 'orange' }}>Advertencias ({validationBatch.summary.warning})</span>,
              children: (
                <div>
                  {Object.entries(validationResults)
                    .filter(([_, result]: any) => result.status === 'warning')
                    .map(([componentId, result]: any) => (
                      <div key={componentId} style={{ marginBottom: '12px', paddingBottom: '12px', borderBottom: '1px solid #f0f0f0' }}>
                        <p style={{ fontWeight: 'bold', color: 'orange' }}>
                          Componente: {componentId}
                        </p>
                        {result.warnings.map((warn: any, idx: number) => (
                          <div key={idx} style={{ marginLeft: '16px', color: 'darkorange' }}>
                            ⚠ {warn.message}
                          </div>
                        ))}
                      </div>
                    ))}
                </div>
              ),
            },
          ]}
          style={{ marginBottom: '16px' }}
        />
      )}
    </Card>
  );
};

// Alias for consistency
const Step3DataWithValidation = Step3Data;

// ─────────────────────────────────────────────────────────────────────────────
// MAIN COMPONENT
// ─────────────────────────────────────────────────────────────────────────────

/**
 * RecanviFlow — Orquestador principal de 4 pasos
 * - Paso 0: Decisión (MANUAL vs VISI)
 * - Paso 1: Seleccionar troquel
 * - Paso 2: Componentes (formulario o extracción)
 * - Paso 3: Confirmación y envío
 */
export const RecanviFlow: React.FC<RecanviFlowProps> = ({
  onComplete,
  onCancel,
  defaultTroquelId,
}) => {
  const { user } = useAuth();
  const { registerComponents } = useRecanviApi();

  // State
  const [currentStep, setCurrentStep] = useState(0);
  const [mode, setMode] = useState<'manual' | 'visi' | null>(null);
  const [troquelId, setTroquelId] = useState(defaultTroquelId || '');
  const [components, setComponents] = useState<ComponentData[]>([]);
  const [extractedComponents, setExtractedComponents] = useState<ExtractedComponent[]>([]);
  const [visiFileName, setVisiFileName] = useState<string>('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [cancelConfirmOpen, setCancelConfirmOpen] = useState(false);
  const [step3ValidationValid, setStep3ValidationValid] = useState(true); // P0-A3: Track validation state

  // Step labels
  const steps = ['Decisión', 'Troquel', 'Componentes', 'Confirmación'];

  // ─────────────────────────────────────────────────────────────────────────────
  // HANDLERS
  // ─────────────────────────────────────────────────────────────────────────────

  const handleDecision = useCallback((selectedMode: 'manual' | 'visi') => {
    setMode(selectedMode);
    setCurrentStep(1);
    setError(null);
  }, []);

  const handlePrevious = useCallback(() => {
    if (currentStep === 1 && mode) {
      // Volver a Paso 0 (decisión)
      setMode(null);
      setCurrentStep(0);
      setTroquelId('');
      setComponents([]);
      setExtractedComponents([]);
      setVisiFileName('');
    } else if (currentStep > 0) {
      setCurrentStep(currentStep - 1);
    }
  }, [currentStep, mode]);

  const handleNext = useCallback(() => {
    if (currentStep < steps.length - 1) {
      setCurrentStep(currentStep + 1);
    }
  }, [currentStep, steps.length]);

  const handleCancel = useCallback(() => {
    setCancelConfirmOpen(true);
  }, []);

  const handleConfirmCancel = useCallback(() => {
    setCancelConfirmOpen(false);
    if (onCancel) {
      onCancel();
    }
    // Reset state
    setCurrentStep(0);
    setMode(null);
    setTroquelId('');
    setComponents([]);
    setExtractedComponents([]);
    setVisiFileName('');
  }, [onCancel]);

  const handleSubmit = useCallback(async () => {
    if (!troquelId || components.length === 0) {
      setError('Por favor, asegúrate de que hay un troquel y al menos un componente.');
      return;
    }

    setLoading(true);
    setError(null);

    try {
      // Preparar datos para backend
      // P0-7 FIX: Include user_empresa_id in payload for RLS validation
      const payload = {
        troquel_id: troquelId,
        components: components.map((c) => ({
          articulo: c.articulo,
          posicion: c.posicion,
          descripcion: c.descripcion,
          revision: c.revision,
          cantidad: c.cantidad,
          material: c.material,
          tratamiento: c.tratamiento,
          acabado: c.acabado,
          proveedor: c.proveedor,
          medidas_brutas: c.medidas_brutas,
          medidas_netas: c.medidas_netas,
          util_numero: c.util_numero,
        })),
        usuario_id: user?.id || '',
        user_empresa_id: (user as any)?.empresa_id || 0,  // P0-7: RLS validation field
        origen: mode === 'visi' ? 'visi_file' : (mode as 'manual' | 'visi_file'),
        archivo_nombre: visiFileName || null,
      };

      // Register components via API
      const result = await registerComponents(payload);

      // Log success
      console.log('Componentes registrados exitosamente:', result);

      if (onComplete) {
        onComplete(components);
      }

      // Reset y feedback visual
      setCurrentStep(0);
      setMode(null);
      setTroquelId('');
      setComponents([]);
      setExtractedComponents([]);
      setVisiFileName('');
    } catch (err: any) {
      const errorMsg = err.response?.data?.detail || err.message || 'Error al registrar componentes';
      setError(errorMsg);
    } finally {
      setLoading(false);
    }
  }, [troquelId, components, mode, visiFileName, user, registerComponents, onComplete]);

  // ─────────────────────────────────────────────────────────────────────────────
  // RENDER STEP CONTENT
  // ─────────────────────────────────────────────────────────────────────────────

  const renderStepContent = useMemo(() => {
    if (currentStep === 0) {
      return <RecanviStartDecision onDecision={handleDecision} isLoading={loading} />;
    }

    if (!mode) {
      return <Alert message="Error" description="modo no seleccionado" type="error" showIcon />;
    }

    switch (currentStep) {
      case 1:
        return (
          <Step1Troquel value={troquelId} onChange={setTroquelId} mode={mode} />
        );
      case 2:
        if (mode === 'visi') {
          return (
            <Space direction="vertical" style={{ width: '100%' }}>
              <VisiComponentExtractor
                onComponentsExtracted={(comps, fileName) => {
                  const withMetadata = comps.map((c) => ({
                    ...c,
                    troquel_id: troquelId,
                    origen: 'visi_file' as const,
                    archivo_nombre: fileName,
                    timestamp: new Date().toISOString(),
                  }));
                  setExtractedComponents(comps);
                  setComponents(withMetadata);
                  setVisiFileName(fileName);
                }}
              />
              <Alert
                message={components.length > 0 ? 'Componentes cargados' : 'Espera de archivo'}
                description={components.length > 0
                  ? `${components.length} componentes cargados. Continúa al siguiente paso.`
                  : 'Carga un archivo .visi para extraer componentes.'}
                type="info"
                showIcon
              />
            </Space>
          );
        }
        return (
          <Step2Component
            troquelId={troquelId}
            components={extractedComponents}
            onComponentsChange={setComponents}
            mode={mode}
          />
        );
      case 3:
        return (
          <Step3DataWithValidation
            troquelId={troquelId}
            components={components}
            onSubmit={handleSubmit}
            mode={mode}
            fileName={visiFileName}
            onValidationChange={setStep3ValidationValid}
          />
        );
      default:
        return null;
    }
  }, [currentStep, mode, troquelId, extractedComponents, components, visiFileName, loading, handleDecision, handleSubmit]);

  // ─────────────────────────────────────────────────────────────────────────────
  // RENDER
  // ─────────────────────────────────────────────────────────────────────────────

  return (
    <div style={{ minHeight: '100vh', backgroundColor: '#f0f2f5', padding: '24px' }}>
      <div style={{ maxWidth: '1000px', margin: '0 auto' }}>
        {/* Steps - Solo mostrar si hemos pasado la decisión */}
        {mode && (
          <Card style={{ marginBottom: '32px' }}>
            <Steps
              current={currentStep}
              status={error ? 'error' : 'process'}
              items={steps.map((label) => ({ title: label }))}
            />
          </Card>
        )}

        {/* Error Alert */}
        {error && (
          <Alert
            message="Error"
            description={error}
            type="error"
            showIcon
            closable
            onClose={() => setError(null)}
            style={{ marginBottom: '24px' }}
          />
        )}

        {/* Step Content */}
        <div style={{ marginBottom: '24px' }}>
          {renderStepContent}
        </div>

        {/* Navigation Buttons */}
        {mode && (
          <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: '32px', gap: '16px' }}>
            <div>
              {currentStep > 0 && (
                <Button
                  icon={<ArrowLeftOutlined />}
                  onClick={handlePrevious}
                  disabled={loading}
                >
                  Anterior
                </Button>
              )}
            </div>

            <Space>
              <Button
                danger
                onClick={handleCancel}
                disabled={loading}
              >
                Cancelar
              </Button>

              {currentStep < steps.length - 1 ? (
                <Button
                  type="primary"
                  onClick={handleNext}
                  disabled={!troquelId || loading}
                >
                  Siguiente
                </Button>
              ) : (
                <Button
                  type="primary"
                  loading={loading}
                  icon={<CheckCircleOutlined />}
                  onClick={handleSubmit}
                  disabled={!troquelId || components.length === 0 || loading || !step3ValidationValid}
                  title={!step3ValidationValid ? 'Corrige los errores de validación antes de guardar' : ''}
                >
                  {loading ? 'Guardando...' : 'Guardar Componentes'}
                </Button>
              )}
            </Space>
          </div>
        )}

        {/* Cancel Confirmation Modal */}
        <Modal
          title="Cancelar Registro"
          open={cancelConfirmOpen}
          onCancel={() => setCancelConfirmOpen(false)}
          footer={[
            <Button key="back" onClick={() => setCancelConfirmOpen(false)}>
              No, continuar
            </Button>,
            <Button
              key="submit"
              type="primary"
              danger
              onClick={handleConfirmCancel}
            >
              Sí, cancelar
            </Button>,
          ]}
        >
          <p>¿Estás seguro de que deseas cancelar? Se perderán todos los datos no guardados.</p>
        </Modal>
      </div>
    </div>
  );
};

export default RecanviFlow;
