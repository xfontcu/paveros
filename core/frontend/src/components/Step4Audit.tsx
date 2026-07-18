import React, { useEffect, useState } from 'react';
import {
  Card,
  Alert,
  Table,
  Spin,
  Space,
  Divider,
  Tag,
  Button,
  Checkbox,
  Row,
  Col,
  Statistic,
  Modal,
} from 'antd';
import {
  ExclamationCircleOutlined,
  UserOutlined,
  ClockCircleOutlined,
  FileTextOutlined,
} from '@ant-design/icons';
import { useRecanviApi } from '../hooks/useRecanviApi';

interface AuditEntry {
  audit_id: number;
  company_id: string;
  table_name: string;
  operation: string;
  record_id: string;
  user_id: string;
  ip_address: string;
  old_values: string;
  new_values: string;
  timestamp: string;
}

interface ComponentData {
  articulo: string;
  posicion: string;
  descripcion: string;
  cantidad: number;
  [key: string]: any;
}

interface Step4AuditProps {
  auditId: number | string;
  components: ComponentData[];
  usuario?: string;
}

/**
 * Step 4: Auditoría y Revisión
 * Muestra:
 * - Resumen de cambios (nuevos/modificados/deletados)
 * - Diff vs componentes existentes
 * - Usuario, timestamp, transaction ID
 * - Checkbox de confirmación obligatoria
 * - Botones: Atrás, Confirmar Revisión
 */
export const Step4Audit: React.FC<Step4AuditProps> = ({
  auditId,
  components,
  usuario,
}) => {
  const [auditEntry, setAuditEntry] = useState<AuditEntry | null>(null);
  const [parsedNewValues, setParsedNewValues] = useState<any>(null);
  const [parsedOldValues, setParsedOldValues] = useState<any>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [reviewConfirmed, setReviewConfirmed] = useState(false);
  const [showDetailsModal, setShowDetailsModal] = useState(false);

  const { getAuditTrail } = useRecanviApi();

  // Cargar entrada de auditoría
  useEffect(() => {
    const loadAuditEntry = async () => {
      try {
        setLoading(true);
        setError(null);
        // Convertir auditId a string si es número (compatibility con backend)
        const auditIdStr = typeof auditId === 'number' ? auditId.toString() : auditId;
        const entry = await getAuditTrail(auditIdStr);
        if (!entry) {
          setError('No se encontró la entrada de auditoría');
          return;
        }
        setAuditEntry(entry as unknown as AuditEntry);

        // Parsear JSON
        try {
          // Cast entry to object with new_values/old_values fields
          const entryData = entry as unknown as { new_values?: string; old_values?: string };
          setParsedNewValues(JSON.parse(entryData.new_values || '{}'));
          setParsedOldValues(JSON.parse(entryData.old_values || '{}'));
        } catch (err) {
          console.error('Error parsing audit JSON:', err);
          const entryData = entry as unknown as { new_values?: any; old_values?: any };
          setParsedNewValues(entryData.new_values);
          setParsedOldValues(entryData.old_values);
        }
      } catch (err: any) {
        const errMsg = err.response?.data?.detail || err.message || 'Error al cargar auditoría';
        setError(errMsg);
      } finally {
        setLoading(false);
      }
    };

    if (auditId) {
      loadAuditEntry();
    }
  }, [auditId, getAuditTrail]);

  // Calcular estadísticas de cambios
  const getChangeStats = () => {
    const newComps = components.length;
    const modified = 0; // TODO: calcular desde diff si hay oldValues
    const deleted = 0; // TODO: calcular desde diff si hay delete operations

    return { new: newComps, modified, deleted };
  };

  const stats = getChangeStats();

  // Tabla de componentes
  const componentsColumns = [
    {
      title: 'Artículo',
      dataIndex: 'articulo',
      key: 'articulo',
      width: 120,
      render: (text: string) => <strong>{text}</strong>,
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
      width: 180,
    },
    {
      title: 'Cantidad',
      dataIndex: 'cantidad',
      key: 'cantidad',
      width: 80,
      align: 'center' as const,
    },
    {
      title: 'Material',
      dataIndex: 'material',
      key: 'material',
      width: 100,
    },
    {
      title: 'Tratamiento',
      dataIndex: 'tratamiento',
      key: 'tratamiento',
      width: 100,
    },
  ];

  return (
    <Card style={{ marginBottom: '16px' }}>
      <Alert
        message="Paso 4: Auditoría y Revisión"
        description="Revisa los cambios que se aplicarán. Confirma que los datos son correctos antes de guardar."
        type="info"
        showIcon
        style={{ marginBottom: '24px' }}
      />

      {/* Loading state */}
      {loading && (
        <div style={{ textAlign: 'center', padding: '32px' }}>
          <Spin size="large" tip="Cargando auditoría..." />
        </div>
      )}

      {/* Error state */}
      {error && !loading && (
        <Alert
          message="Error al cargar auditoría"
          description={error}
          type="error"
          showIcon
          closable
          style={{ marginBottom: '16px' }}
        />
      )}

      {/* Audit data loaded */}
      {auditEntry && !loading && (
        <>
          {/* Header: Resumen de cambios */}
          <div style={{ backgroundColor: '#f0f2f5', padding: '16px', borderRadius: '4px', marginBottom: '24px' }}>
            <Row gutter={16}>
              <Col xs={8}>
                <Statistic
                  title="Componentes Nuevos"
                  value={stats.new}
                  prefix={<FileTextOutlined />}
                  valueStyle={{ color: '#52c41a' }}
                />
              </Col>
              <Col xs={8}>
                <Statistic
                  title="Modificados"
                  value={stats.modified}
                  prefix={<FileTextOutlined />}
                  valueStyle={{ color: '#faad14' }}
                />
              </Col>
              <Col xs={8}>
                <Statistic
                  title="Deletados"
                  value={stats.deleted}
                  prefix={<FileTextOutlined />}
                  valueStyle={{ color: '#f5222d' }}
                />
              </Col>
            </Row>
          </div>

          {/* Audit metadata */}
          <Card
            size="small"
            title={
              <span>
                <ExclamationCircleOutlined style={{ marginRight: '8px' }} />
                Detalles de la Transacción
              </span>
            }
            style={{ marginBottom: '24px' }}
          >
            <Space direction="vertical" style={{ width: '100%' }}>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px' }}>
                <div>
                  <strong>ID Auditoría:</strong>
                  <br />
                  <code style={{ fontSize: '12px', backgroundColor: '#f5f5f5', padding: '4px' }}>
                    {auditEntry.audit_id}
                  </code>
                </div>
                <div>
                  <strong>Operación:</strong>
                  <br />
                  <Tag color={auditEntry.operation === 'INSERT' ? 'green' : 'blue'}>
                    {auditEntry.operation}
                  </Tag>
                </div>
                <div>
                  <strong>
                    <UserOutlined style={{ marginRight: '4px' }} />
                    Usuario
                  </strong>
                  <br />
                  {usuario || auditEntry.user_id}
                </div>
                <div>
                  <strong>
                    <ClockCircleOutlined style={{ marginRight: '4px' }} />
                    Timestamp
                  </strong>
                  <br />
                  {new Date(auditEntry.timestamp).toLocaleString('es-ES')}
                </div>
              </div>
              <Divider style={{ margin: '8px 0' }} />
              <div>
                <strong>Dirección IP:</strong>
                <br />
                <code style={{ fontSize: '12px', backgroundColor: '#f5f5f5', padding: '4px' }}>
                  {auditEntry.ip_address}
                </code>
              </div>
            </Space>
          </Card>

          {/* Tabla de componentes */}
          <Card
            size="small"
            title={`Componentes a Registrar (${components.length})`}
            style={{ marginBottom: '24px' }}
          >
            {components.length > 0 ? (
              <Table
                columns={componentsColumns}
                dataSource={components.map((comp, idx) => ({
                  key: idx,
                  ...comp,
                }))}
                pagination={false}
                size="small"
                style={{ marginBottom: '16px' }}
              />
            ) : (
              <Alert message="Sin componentes para registrar" type="warning" showIcon />
            )}

            {/* JSON Raw View Button */}
            {parsedNewValues && (
              <Button
                type="dashed"
                size="small"
                onClick={() => setShowDetailsModal(true)}
                style={{ marginTop: '12px' }}
              >
                Ver Detalles JSON
              </Button>
            )}
          </Card>

          {/* JSON Details Modal */}
          <Modal
            title="Detalles de la Transacción (JSON)"
            open={showDetailsModal}
            onCancel={() => setShowDetailsModal(false)}
            width={900}
            footer={[
              <Button key="close" onClick={() => setShowDetailsModal(false)}>
                Cerrar
              </Button>,
            ]}
          >
            <div style={{ backgroundColor: '#f5f5f5', padding: '12px', borderRadius: '4px', fontFamily: 'monospace', fontSize: '11px', maxHeight: '400px', overflowY: 'auto' }}>
              <p style={{ margin: '0 0 12px 0', fontWeight: 'bold' }}>new_values:</p>
              <pre style={{ margin: '0 0 12px 0' }}>
                {JSON.stringify(parsedNewValues, null, 2)}
              </pre>

              {parsedOldValues && Object.keys(parsedOldValues).length > 0 && (
                <>
                  <Divider style={{ margin: '12px 0' }} />
                  <p style={{ margin: '0 0 12px 0', fontWeight: 'bold' }}>old_values:</p>
                  <pre style={{ margin: '0' }}>
                    {JSON.stringify(parsedOldValues, null, 2)}
                  </pre>
                </>
              )}
            </div>
          </Modal>

          {/* Divider */}
          <Divider />

          {/* Confirmation checkbox */}
          <Card
            size="small"
            style={{ backgroundColor: '#fffbe6', borderColor: '#ffe58f', marginBottom: '24px' }}
          >
            <Checkbox
              checked={reviewConfirmed}
              onChange={(e: React.ChangeEvent<HTMLInputElement>) => setReviewConfirmed(e.target.checked)}
              style={{ fontSize: '16px' }}
            >
              <strong>Confirmo que he revisado los cambios y son correctos</strong>
            </Checkbox>
            <p style={{ margin: '12px 0 0 24px', fontSize: '12px', color: '#666' }}>
              Marca esta casilla para proceder al siguiente paso. No se guardará nada hasta que confirmes en el Paso 5.
            </p>
          </Card>

          {/* Info Alert */}
          <Alert
            message="Próximo paso: Guardar"
            description="Una vez confirmes aquí, podrás revisar la información final y guardar los componentes en la base de datos."
            type="success"
            showIcon
            style={{ marginBottom: '24px' }}
          />
        </>
      )}
    </Card>
  );
};

export default Step4Audit;
