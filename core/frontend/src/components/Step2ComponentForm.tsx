import React, { useState, useCallback, useMemo } from 'react';
import {
  Table,
  Button,
  Space,
  Form,
  Input,
  InputNumber,
  Modal,
  Alert,
  Tooltip,
  Card,
  Row,
  Col,
} from 'antd';
import { DeleteOutlined, PlusOutlined, EditOutlined } from '@ant-design/icons';

// ─────────────────────────────────────────────────────────────────────────────
// TYPES
// ─────────────────────────────────────────────────────────────────────────────

export interface ExtractedComponent {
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

export interface ComponentData extends ExtractedComponent {
  id?: string;
  troquel_id: string;
  origen: 'manual' | 'visi_file';
  archivo_nombre?: string;
  timestamp?: string;
}

interface Step2ComponentFormProps {
  troquelId: string;
  components: ExtractedComponent[];
  onComponentsChange: (components: ComponentData[]) => void;
  mode: 'manual' | 'visi';
}

interface EditingRow extends ExtractedComponent {
  rowId: string;
  errors?: Record<string, string>;
}

// ─────────────────────────────────────────────────────────────────────────────
// VALIDATION RULES
// ─────────────────────────────────────────────────────────────────────────────

const validateComponent = (component: ExtractedComponent): Record<string, string> => {
  const errors: Record<string, string> = {};

  if (!component.articulo?.trim()) {
    errors.articulo = 'Artículo es requerido';
  }

  if (!component.posicion?.trim()) {
    errors.posicion = 'Posición es requerida';
  }

  if (!component.descripcion?.trim()) {
    errors.descripcion = 'Descripción es requerida';
  }

  if (!component.material?.trim()) {
    errors.material = 'Material es requerido';
  }

  if (component.cantidad <= 0) {
    errors.cantidad = 'Cantidad debe ser mayor que 0';
  }

  if (component.cantidad !== Math.floor(component.cantidad)) {
    errors.cantidad = 'Cantidad debe ser un número entero';
  }

  return errors;
};

// ─────────────────────────────────────────────────────────────────────────────
// MAIN COMPONENT
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Step2ComponentForm — Formulario editable para componentes manuales/VISI
 * Permite agregar, editar y eliminar componentes con validación real-time.
 */
export const Step2ComponentForm: React.FC<Step2ComponentFormProps> = ({
  troquelId,
  components,
  onComponentsChange,
  mode,
}) => {
  const [form] = Form.useForm();
  const [dataSource, setDataSource] = useState<EditingRow[]>(
    components.map((c, idx) => ({
      ...c,
      rowId: `${idx}-${Date.now()}`,
    }))
  );
  const [editingRowId, setEditingRowId] = useState<string | null>(null);
  const [editingData, setEditingData] = useState<EditingRow | null>(null);
  const [deleteConfirmOpen, setDeleteConfirmOpen] = useState(false);
  const [deleteConfirmRowId, setDeleteConfirmRowId] = useState<string | null>(null);
  const [addFormOpen, setAddFormOpen] = useState(false);
  const [newComponentForm] = Form.useForm();

  // ─────────────────────────────────────────────────────────────────────────────
  // HANDLERS
  // ─────────────────────────────────────────────────────────────────────────────

  /**
   * Sincronizar cambios con RecanviFlow
   */
  const syncComponents = useCallback(
    (updatedRows: EditingRow[]) => {
      const componentData: ComponentData[] = updatedRows.map((row) => {
        const { rowId, errors, ...component } = row;
        return {
          ...component,
          troquel_id: troquelId,
          origen: mode === 'visi' ? 'visi_file' : 'manual',
          timestamp: new Date().toISOString(),
        };
      });
      onComponentsChange(componentData);
    },
    [troquelId, mode, onComponentsChange]
  );

  /**
   * Agregar fila nueva vacía
   */
  const handleAddRow = useCallback(async () => {
    try {
      const values = await newComponentForm.validateFields();
      const newRow: EditingRow = {
        articulo: values.articulo || '',
        posicion: values.posicion || '',
        descripcion: values.descripcion || '',
        revision: values.revision || '',
        cantidad: values.cantidad || 1,
        material: values.material || '',
        tratamiento: values.tratamiento || '',
        acabado: values.acabado || '',
        proveedor: values.proveedor || '',
        medidas_brutas: values.medidas_brutas || '',
        medidas_netas: values.medidas_netas || '',
        util_numero: values.util_numero || '',
        rowId: `new-${Date.now()}`,
      };

      const errors = validateComponent(newRow);
      if (Object.keys(errors).length > 0) {
        newRow.errors = errors;
      }

      const updated = [...dataSource, newRow];
      setDataSource(updated);
      syncComponents(updated);
      newComponentForm.resetFields();
      setAddFormOpen(false);
    } catch (err) {
      // Validation failed, do nothing
    }
  }, [dataSource, newComponentForm, syncComponents]);

  /**
   * Iniciar edición de fila
   */
  const handleEditRow = useCallback((rowId: string) => {
    const row = dataSource.find((r) => r.rowId === rowId);
    if (row) {
      setEditingRowId(rowId);
      setEditingData({ ...row });
    }
  }, [dataSource]);

  /**
   * Guardar cambios de fila editada
   */
  const handleSaveRow = useCallback(() => {
    if (!editingData) return;

    const errors = validateComponent(editingData);
    const updatedData = { ...editingData, errors };

    const updatedRows = dataSource.map((row) =>
      row.rowId === editingRowId ? updatedData : row
    );

    setDataSource(updatedRows);
    syncComponents(updatedRows);
    setEditingRowId(null);
    setEditingData(null);
  }, [editingData, editingRowId, dataSource, syncComponents]);

  /**
   * Cancelar edición
   */
  const handleCancelEdit = useCallback(() => {
    setEditingRowId(null);
    setEditingData(null);
  }, []);

  /**
   * Solicitar confirmación para eliminar
   */
  const handleDeleteClick = useCallback((rowId: string) => {
    setDeleteConfirmRowId(rowId);
    setDeleteConfirmOpen(true);
  }, []);

  /**
   * Eliminar fila confirmada
   */
  const handleConfirmDelete = useCallback(() => {
    if (!deleteConfirmRowId) return;

    const updated = dataSource.filter((r) => r.rowId !== deleteConfirmRowId);
    setDataSource(updated);
    syncComponents(updated);
    setDeleteConfirmOpen(false);
    setDeleteConfirmRowId(null);
  }, [deleteConfirmRowId, dataSource, syncComponents]);

  /**
   * Manejar cambio de campo en edit mode
   */
  const handleEditFieldChange = useCallback(
    (field: keyof ExtractedComponent, value: any) => {
      if (!editingData) return;
      setEditingData({
        ...editingData,
        [field]: value,
      });
    },
    [editingData]
  );

  // ─────────────────────────────────────────────────────────────────────────────
  // COLUMNS DEFINITION
  // ─────────────────────────────────────────────────────────────────────────────

  const columns = useMemo(() => [
    {
      title: 'Artículo',
      dataIndex: 'articulo',
      key: 'articulo',
      width: 100,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Artículo"
              value={editingData?.articulo || ''}
              onChange={(e) => handleEditFieldChange('articulo', e.target.value)}
              status={editingData?.errors?.articulo ? 'error' : undefined}
              size="small"
            />
          );
        }
        return (
          <Tooltip title={text}>
            <span>{text}</span>
          </Tooltip>
        );
      },
    },
    {
      title: 'Posición',
      dataIndex: 'posicion',
      key: 'posicion',
      width: 80,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Posición"
              value={editingData?.posicion || ''}
              onChange={(e) => handleEditFieldChange('posicion', e.target.value)}
              status={editingData?.errors?.posicion ? 'error' : undefined}
              size="small"
            />
          );
        }
        return text;
      },
    },
    {
      title: 'Descripción',
      dataIndex: 'descripcion',
      key: 'descripcion',
      width: 120,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Descripción"
              value={editingData?.descripcion || ''}
              onChange={(e) => handleEditFieldChange('descripcion', e.target.value)}
              status={editingData?.errors?.descripcion ? 'error' : undefined}
              size="small"
            />
          );
        }
        return (
          <Tooltip title={text}>
            <span>{text}</span>
          </Tooltip>
        );
      },
    },
    {
      title: 'Revisión',
      dataIndex: 'revision',
      key: 'revision',
      width: 80,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Revisión"
              value={editingData?.revision || ''}
              onChange={(e) => handleEditFieldChange('revision', e.target.value)}
              size="small"
            />
          );
        }
        return text || '-';
      },
    },
    {
      title: 'Cantidad',
      dataIndex: 'cantidad',
      key: 'cantidad',
      width: 80,
      render: (text: number, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <InputNumber
              aria-label="Cantidad"
              value={editingData?.cantidad}
              onChange={(value) => handleEditFieldChange('cantidad', value || 1)}
              min={1}
              precision={0}
              status={editingData?.errors?.cantidad ? 'error' : undefined}
              size="small"
              style={{ width: '100%' }}
            />
          );
        }
        return text;
      },
    },
    {
      title: 'Material',
      dataIndex: 'material',
      key: 'material',
      width: 100,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Material"
              value={editingData?.material || ''}
              onChange={(e) => handleEditFieldChange('material', e.target.value)}
              status={editingData?.errors?.material ? 'error' : undefined}
              size="small"
            />
          );
        }
        return (
          <Tooltip title={text}>
            <span>{text}</span>
          </Tooltip>
        );
      },
    },
    {
      title: 'Tratamiento',
      dataIndex: 'tratamiento',
      key: 'tratamiento',
      width: 100,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Tratamiento"
              value={editingData?.tratamiento || ''}
              onChange={(e) => handleEditFieldChange('tratamiento', e.target.value)}
              size="small"
            />
          );
        }
        return text || '-';
      },
    },
    {
      title: 'Acabado',
      dataIndex: 'acabado',
      key: 'acabado',
      width: 100,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Acabado"
              value={editingData?.acabado || ''}
              onChange={(e) => handleEditFieldChange('acabado', e.target.value)}
              size="small"
            />
          );
        }
        return text || '-';
      },
    },
    {
      title: 'Proveedor',
      dataIndex: 'proveedor',
      key: 'proveedor',
      width: 100,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Proveedor"
              value={editingData?.proveedor || ''}
              onChange={(e) => handleEditFieldChange('proveedor', e.target.value)}
              size="small"
            />
          );
        }
        return text || '-';
      },
    },
    {
      title: 'Medidas Brutas',
      dataIndex: 'medidas_brutas',
      key: 'medidas_brutas',
      width: 100,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Medidas Brutas"
              value={editingData?.medidas_brutas || ''}
              onChange={(e) => handleEditFieldChange('medidas_brutas', e.target.value)}
              size="small"
            />
          );
        }
        return (
          <Tooltip title={text}>
            <span>{text}</span>
          </Tooltip>
        );
      },
    },
    {
      title: 'Medidas Netas',
      dataIndex: 'medidas_netas',
      key: 'medidas_netas',
      width: 100,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Medidas Netas"
              value={editingData?.medidas_netas || ''}
              onChange={(e) => handleEditFieldChange('medidas_netas', e.target.value)}
              size="small"
            />
          );
        }
        return (
          <Tooltip title={text}>
            <span>{text}</span>
          </Tooltip>
        );
      },
    },
    {
      title: 'Util No',
      dataIndex: 'util_numero',
      key: 'util_numero',
      width: 80,
      render: (text: string, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Input
              aria-label="Util Número"
              value={editingData?.util_numero || ''}
              onChange={(e) => handleEditFieldChange('util_numero', e.target.value)}
              size="small"
            />
          );
        }
        return text || '-';
      },
    },
    {
      title: 'Acciones',
      key: 'actions',
      width: 120,
      fixed: 'right' as const,
      render: (_: any, record: EditingRow) => {
        if (record.rowId === editingRowId) {
          return (
            <Space size="small">
              <Tooltip title="Guardar">
                <Button
                  type="primary"
                  size="small"
                  onClick={handleSaveRow}
                  aria-label="Guardar cambios"
                >
                  Guardar
                </Button>
              </Tooltip>
              <Tooltip title="Cancelar">
                <Button
                  size="small"
                  onClick={handleCancelEdit}
                  aria-label="Cancelar edición"
                >
                  Cancelar
                </Button>
              </Tooltip>
            </Space>
          );
        }

        return (
          <Space size="small">
            <Tooltip title="Editar fila">
              <Button
                type="text"
                icon={<EditOutlined />}
                onClick={() => handleEditRow(record.rowId)}
                aria-label={`Editar componente ${record.articulo}`}
              />
            </Tooltip>
            <Tooltip title="Eliminar fila">
              <Button
                type="text"
                danger
                icon={<DeleteOutlined />}
                onClick={() => handleDeleteClick(record.rowId)}
                aria-label={`Eliminar componente ${record.articulo}`}
              />
            </Tooltip>
          </Space>
        );
      },
    },
  ], [editingRowId, editingData, handleEditRow, handleDeleteClick, handleSaveRow, handleCancelEdit, handleEditFieldChange]);

  // ─────────────────────────────────────────────────────────────────────────────
  // RENDER
  // ─────────────────────────────────────────────────────────────────────────────

  return (
    <Card style={{ marginBottom: '16px' }}>
      <Alert
        message="Paso 2: Componentes"
        description={
          mode === 'manual'
            ? 'Introduce los datos del componente en la tabla. Valida que todos los campos requeridos estén completos.'
            : 'Revisa y confirma los componentes extraídos del archivo VISI.'
        }
        type="info"
        showIcon
        style={{ marginBottom: '16px' }}
      />

      {/* Add New Component Form */}
      {!addFormOpen ? (
        <Button
          type="primary"
          icon={<PlusOutlined />}
          onClick={() => setAddFormOpen(true)}
          style={{ marginBottom: '16px' }}
          aria-label="Agregar nuevo componente"
        >
          Agregar Componente
        </Button>
      ) : (
        <Card
          style={{ marginBottom: '16px', backgroundColor: '#fafafa' }}
          size="small"
          title="Nuevo Componente"
        >
          <Form form={newComponentForm} layout="vertical">
            <Row gutter={16}>
              <Col xs={24} sm={12} md={8}>
                <Form.Item
                  label="Artículo"
                  name="articulo"
                  rules={[{ required: true, message: 'Requerido' }]}
                >
                  <Input placeholder="Ej: ART-001" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item
                  label="Posición"
                  name="posicion"
                  rules={[{ required: true, message: 'Requerido' }]}
                >
                  <Input placeholder="Ej: P-001" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item
                  label="Descripción"
                  name="descripcion"
                  rules={[{ required: true, message: 'Requerido' }]}
                >
                  <Input placeholder="Descripción del componente" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item label="Revisión" name="revision">
                  <Input placeholder="Ej: A, B, 1.0" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item
                  label="Cantidad"
                  name="cantidad"
                  rules={[
                    { required: true, message: 'Requerido' },
                    { type: 'number', min: 1, message: 'Debe ser >= 1' },
                  ]}
                >
                  <InputNumber min={1} precision={0} size="small" style={{ width: '100%' }} />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item
                  label="Material"
                  name="material"
                  rules={[{ required: true, message: 'Requerido' }]}
                >
                  <Input placeholder="Ej: Acero, Aluminio" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item label="Tratamiento" name="tratamiento">
                  <Input placeholder="Ej: Templado" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item label="Acabado" name="acabado">
                  <Input placeholder="Ej: Pulido, Anodizado" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item label="Proveedor" name="proveedor">
                  <Input placeholder="Nombre del proveedor" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item label="Medidas Brutas" name="medidas_brutas">
                  <Input placeholder="Ej: 100x50x25" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item label="Medidas Netas" name="medidas_netas">
                  <Input placeholder="Ej: 95x45x20" size="small" />
                </Form.Item>
              </Col>
              <Col xs={24} sm={12} md={8}>
                <Form.Item label="Util No" name="util_numero">
                  <Input placeholder="Número de útil" size="small" />
                </Form.Item>
              </Col>
            </Row>
            <Space>
              <Button type="primary" onClick={handleAddRow} aria-label="Guardar nuevo componente">
                Guardar
              </Button>
              <Button onClick={() => setAddFormOpen(false)} aria-label="Cancelar nuevo componente">
                Cancelar
              </Button>
            </Space>
          </Form>
        </Card>
      )}

      {/* Data Table */}
      <Table
        columns={columns}
        dataSource={dataSource}
        rowKey="rowId"
        size="small"
        pagination={false}
        scroll={{ x: 1400 }}
        locale={{ emptyText: 'No hay componentes registrados' }}
      />

      {/* Delete Confirmation Modal */}
      <Modal
        title="Confirmar Eliminación"
        open={deleteConfirmOpen}
        onCancel={() => setDeleteConfirmOpen(false)}
        onOk={handleConfirmDelete}
        okText="Eliminar"
        okType="danger"
        cancelText="Cancelar"
      >
        <p>¿Estás seguro de que deseas eliminar este componente? Esta acción no se puede deshacer.</p>
      </Modal>

      {/* Summary */}
      <div style={{ marginTop: '16px', padding: '12px', backgroundColor: '#f5f5f5', borderRadius: '4px' }}>
        <strong>Total componentes:</strong> {dataSource.length}
      </div>
    </Card>
  );
};

export default Step2ComponentForm;
