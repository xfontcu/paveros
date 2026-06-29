import React, { useState } from 'react';
import {
  Tabs, Card, Timeline as AntTimeline, Input, Button, Select, Space, Spin,
  Table, Tag, Statistic, Row, Col, Modal, Form, message,
  Empty, Alert
} from 'antd';
import { SearchOutlined, ReloadOutlined } from '@ant-design/icons';
import { useQuery, useMutation } from '@tanstack/react-query';
import axiosLib from 'axios';
const axios = axiosLib.create({ baseURL: '/api', withCredentials: true });
import dayjs from 'dayjs';

const API_BASE = '';

interface TraceabilityEvent {
  event_id: number;
  event_type: string;
  event_timestamp: string;
  location?: string;
  operator_id?: string;
  status?: string;
  quantity_processed?: number;
  quantity_defect?: number;
  item_code?: string;
  batch_code?: string;
  machine_code?: string;
  notes?: string;
}

interface TraceabilityChain {
  events: TraceabilityEvent[];
  total_events: number;
  chain_status?: string;
  quality_score?: number;
  start_timestamp?: string;
  end_timestamp?: string;
  total_duration_hours?: number;
}

interface ImpactAnalysis {
  source_batch_id: string;
  source_batch_code: string;
  affected_items_count: number;
  affected_machines: string[];
  affected_operators: string[];
  defect_rate: number;
  rework_rate: number;
  scrap_rate: number;
  timeline: string;
  remediation_status: string;
}

const eventTypeColors: Record<string, string> = {
  RECEIVED: 'blue',
  PROCESSED: 'cyan',
  SHIPPED: 'green',
  SCRAPPED: 'red',
  REWORKED: 'orange',
  INSPECTED: 'purple'
};

const eventTypeLabels: Record<string, string> = {
  RECEIVED: 'Recibido',
  PROCESSED: 'Procesado',
  SHIPPED: 'Enviado',
  SCRAPPED: 'Rechazado',
  REWORKED: 'Reprocesado',
  INSPECTED: 'Inspeccionado'
};

export const TraceabilityTimeline: React.FC = () => {
  const [activeTab, setActiveTab] = useState('timeline');
  const [searchType, setSearchType] = useState<'item' | 'batch'>('batch');
  const [searchId, setSearchId] = useState<string>('');
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [form] = Form.useForm();

  // Fetch traceability chain
  const { data: chainData, isLoading: chainLoading, refetch: refetchChain } = useQuery({
    queryKey: ['traceabilityChain', searchId, searchType],
    queryFn: async () => {
      if (!searchId) return null;
      const params = searchType === 'item'
        ? `?item_instance_id=${searchId}`
        : `?batch_id=${searchId}`;
      const res = await axios.get(`${API_BASE}/gap3/chain${params}`);
      return res.data as TraceabilityChain;
    },
    enabled: !!searchId && activeTab === 'timeline'
  });

  // Fetch impact analysis
  const { data: impactData, isLoading: impactLoading } = useQuery({
    queryKey: ['impactAnalysis', searchId],
    queryFn: async () => {
      if (!searchId || searchType !== 'batch') return null;
      const res = await axios.get(`${API_BASE}/gap3/impact/${searchId}`);
      return res.data as ImpactAnalysis;
    },
    enabled: !!searchId && searchType === 'batch' && activeTab === 'impact'
  });

  // Log event mutation
  const logEventMutation = useMutation({
    mutationFn: async (values: any) => {
      const res = await axios.post(`${API_BASE}/gap3/log-event`, values);
      return res.data;
    },
    onSuccess: () => {
      message.success('Evento registrado exitosamente');
      setIsModalOpen(false);
      form.resetFields();
      refetchChain();
    },
    onError: (error: any) => {
      message.error(error.response?.data?.detail || 'Error al registrar evento');
    }
  });

  const handleSearch = () => {
    if (!searchId) {
      message.warning('Ingresa un ID para buscar');
      return;
    }
    refetchChain();
  };

  // ========================
  // TAB 1: Timeline
  // ========================
  const TimelineTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        {/* Search section */}
        <Card>
          <Space>
            <Select
              value={searchType}
              onChange={(value: any) => setSearchType(value as 'item' | 'batch')}
              options={[
                { label: 'Buscar por Lote', value: 'batch' },
                { label: 'Buscar por Componente', value: 'item' }
              ]}
              style={{ width: 150 }}
            />
            <Input
              placeholder={searchType === 'batch' ? 'ID del lote' : 'ID del componente'}
              value={searchId}
              onChange={(e: any) => setSearchId(e.target.value)}
              style={{ width: 300 }}
              onPressEnter={handleSearch}
            />
            <Button
              type="primary"
              icon={<SearchOutlined />}
              onClick={handleSearch}
              loading={chainLoading}
            >
              Buscar
            </Button>
            <Button
              icon={<ReloadOutlined />}
              onClick={() => refetchChain()}
              loading={chainLoading}
            >
              Actualizar
            </Button>
          </Space>
        </Card>

        {/* KPI Cards */}
        {chainData && (
          <Row gutter={16}>
            <Col xs={12} sm={6}>
              <Statistic
                title="Total de Eventos"
                value={chainData.total_events}
              />
            </Col>
            <Col xs={12} sm={6}>
              <Statistic
                title="Score de Calidad"
                value={chainData.quality_score || 0}
                precision={1}
                suffix="/100"
              />
            </Col>
            <Col xs={12} sm={6}>
              <Statistic
                title="Estado"
                value={chainData.chain_status || 'DESCONOCIDO'}
              />
            </Col>
            <Col xs={12} sm={6}>
              <Statistic
                title="Duración Total"
                value={chainData.total_duration_hours || 0}
                precision={1}
                suffix=" h"
              />
            </Col>
          </Row>
        )}

        {/* Timeline */}
        <Card title="Cronología de Eventos" loading={chainLoading}>
          {!chainData ? (
            <Empty description="Busca un lote o componente para ver la cadena de trazabilidad" />
          ) : chainData.events.length === 0 ? (
            <Empty description="No se encontraron eventos para este lote" />
          ) : (
            <AntTimeline
              items={chainData.events.map((event, _idx) => ({
                key: event.event_id,
                color: eventTypeColors[event.event_type] || 'gray',
                children: (
                  <div>
                    <h4>
                      {eventTypeLabels[event.event_type] || event.event_type}
                      {event.status && (
                        <Tag
                          color={event.status === 'OK' ? 'green' : event.status === 'DEFECT' ? 'red' : 'orange'}
                          style={{ marginLeft: '8px' }}
                        >
                          {event.status}
                        </Tag>
                      )}
                    </h4>
                    <p style={{ margin: '8px 0', color: '#666' }}>
                      <strong>{dayjs(event.event_timestamp).format('YYYY-MM-DD HH:mm:ss')}</strong>
                    </p>
                    <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(150px, 1fr))', gap: '8px', marginTop: '8px' }}>
                      {event.location && <span>📍 {event.location}</span>}
                      {event.quantity_processed && <span>📦 Procesados: {event.quantity_processed}</span>}
                      {event.quantity_defect && (
                        <span style={{ color: '#ff4d4f' }}>❌ Defectos: {event.quantity_defect}</span>
                      )}
                      {event.machine_code && <span>⚙️ Máquina: {event.machine_code}</span>}
                    </div>
                    {event.notes && <p style={{ marginTop: '8px', fontStyle: 'italic', color: '#999' }}>Nota: {event.notes}</p>}
                  </div>
                )
              }))}
            />
          )}
        </Card>

        {/* Events Table */}
        {chainData && chainData.events.length > 0 && (
          <Card title="Detalle de Eventos">
            <Table
              dataSource={chainData.events}
              rowKey="event_id"
              size="small"
              pagination={{ pageSize: 10 }}
              columns={[
                {
                  title: 'Tipo',
                  dataIndex: 'event_type',
                  key: 'event_type',
                  width: 100,
                  render: (type: any) => (
                    <Tag color={eventTypeColors[type] || 'gray'}>
                      {eventTypeLabels[type] || type}
                    </Tag>
                  )
                },
                {
                  title: 'Fecha/Hora',
                  dataIndex: 'event_timestamp',
                  key: 'event_timestamp',
                  width: 180,
                  render: (ts: any) => dayjs(ts).format('YYYY-MM-DD HH:mm:ss')
                },
                {
                  title: 'Ubicación',
                  dataIndex: 'location',
                  key: 'location',
                  width: 120
                },
                {
                  title: 'Procesados',
                  dataIndex: 'quantity_processed',
                  key: 'quantity_processed',
                  width: 80,
                  render: (qty: any) => qty || '-'
                },
                {
                  title: 'Defectos',
                  dataIndex: 'quantity_defect',
                  key: 'quantity_defect',
                  width: 80,
                  render: (qty: any) => (
                    <span style={{ color: qty ? '#ff4d4f' : 'inherit' }}>
                      {qty || '-'}
                    </span>
                  )
                },
                {
                  title: 'Estado',
                  dataIndex: 'status',
                  key: 'status',
                  width: 100,
                  render: (status: any) => status ? (
                    <Tag color={status === 'OK' ? 'green' : 'red'}>
                      {status}
                    </Tag>
                  ) : '-'
                }
              ]}
            />
          </Card>
        )}
      </Space>

      {/* Modal para registrar evento */}
      <Modal
        title="Registrar Nuevo Evento"
        open={isModalOpen}
        onCancel={() => {
          setIsModalOpen(false);
          form.resetFields();
        }}
        footer={null}
        width={600}
      >
        <Form
          form={form}
          layout="vertical"
          onFinish={(values: any) => logEventMutation.mutate(values)}
        >
          <Form.Item
            name="event_type"
            label="Tipo de Evento"
            rules={[{ required: true }]}
          >
            <Select
              options={[
                { label: 'Recibido', value: 'RECEIVED' },
                { label: 'Procesado', value: 'PROCESSED' },
                { label: 'Enviado', value: 'SHIPPED' },
                { label: 'Rechazado', value: 'SCRAPPED' },
                { label: 'Reprocesado', value: 'REWORKED' },
                { label: 'Inspeccionado', value: 'INSPECTED' }
              ]}
            />
          </Form.Item>

          <Form.Item name="location" label="Ubicación">
            <Input placeholder="Máquina, zona de almacén, etc" />
          </Form.Item>

          <Form.Item name="quantity_processed" label="Cantidad Procesada">
            <Input type="number" min={0} />
          </Form.Item>

          <Form.Item name="quantity_defect" label="Defectos">
            <Input type="number" min={0} />
          </Form.Item>

          <Form.Item name="status" label="Estado">
            <Select
              options={[
                { label: 'OK', value: 'OK' },
                { label: 'DEFECT', value: 'DEFECT' },
                { label: 'PENDING_INSPECTION', value: 'PENDING_INSPECTION' },
                { label: 'ON_HOLD', value: 'ON_HOLD' }
              ]}
            />
          </Form.Item>

          <Form.Item>
            <Button type="primary" htmlType="submit" block loading={logEventMutation.isPending}>
              Registrar Evento
            </Button>
          </Form.Item>
        </Form>
      </Modal>
    </div>
  );

  // ========================
  // TAB 2: Impact Analysis
  // ========================
  const ImpactAnalysisTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        <Alert
          message="Análisis de Impacto"
          description="Ingresa un ID de lote para analizar su impacto downstream en la cadena de producción"
          type="info"
          showIcon
        />

        {!searchId || searchType !== 'batch' ? (
          <Card>
            <p>Por favor, busca un lote en la pestaña Timeline para analizar su impacto.</p>
          </Card>
        ) : (
          <Spin spinning={impactLoading}>
            {!impactData ? (
              <Empty description="No se encontraron datos de impacto" />
            ) : (
              <Space direction="vertical" style={{ width: '100%' }} size="large">
                {/* KPI Cards */}
                <Row gutter={16}>
                  <Col xs={12} sm={6}>
                    <Statistic
                      title="Componentes Afectados"
                      value={impactData.affected_items_count}
                    />
                  </Col>
                  <Col xs={12} sm={6}>
                    <Statistic
                      title="Tasa de Defectos"
                      value={impactData.defect_rate}
                      precision={2}
                      suffix="%"
                    />
                  </Col>
                  <Col xs={12} sm={6}>
                    <Statistic
                      title="Tasa Reprocesamiento"
                      value={impactData.rework_rate}
                      precision={2}
                      suffix="%"
                    />
                  </Col>
                  <Col xs={12} sm={6}>
                    <Statistic
                      title="Tasa Rechazo"
                      value={impactData.scrap_rate}
                      precision={2}
                      suffix="%"
                    />
                  </Col>
                </Row>

                {/* Affected Machines */}
                <Card title="⚙️ Máquinas Afectadas">
                  {impactData.affected_machines.length === 0 ? (
                    <Empty description="Sin máquinas registradas" />
                  ) : (
                    <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
                      {impactData.affected_machines.map((machine) => (
                        <Tag key={machine} color="blue">
                          {machine}
                        </Tag>
                      ))}
                    </div>
                  )}
                </Card>

                {/* Affected Operators */}
                <Card title="👨‍🔧 Operarios Involucrados">
                  {impactData.affected_operators.length === 0 ? (
                    <Empty description="Sin operarios registrados" />
                  ) : (
                    <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
                      {impactData.affected_operators.map((op) => (
                        <Tag key={op} color="green">
                          {op}
                        </Tag>
                      ))}
                    </div>
                  )}
                </Card>

                {/* Remediation Status */}
                <Card>
                  <Row gutter={24}>
                    <Col span={12}>
                      <Statistic
                        title="Estado de Remediación"
                        value={impactData.remediation_status}
                        valueStyle={{ color: impactData.remediation_status === 'COMPLETED' ? '#52c41a' : '#faad14' }}
                      />
                    </Col>
                    <Col span={12}>
                      <Statistic
                        title="Timeline"
                        value={impactData.timeline}
                      />
                    </Col>
                  </Row>
                </Card>
              </Space>
            )}
          </Spin>
        )}
      </Space>
    </div>
  );

  return (
    <div style={{ padding: '24px' }}>
      <Card title="📍 Trazabilidad Integrada (Pieza-Lote-Máquina)">
        <Tabs
          activeKey={activeTab}
          onChange={setActiveTab}
          items={[
            {
              key: 'timeline',
              label: 'Cadena de Trazabilidad',
              children: <TimelineTab />
            },
            {
              key: 'impact',
              label: 'Análisis de Impacto',
              children: <ImpactAnalysisTab />
            }
          ]}
        />
      </Card>
    </div>
  );
};

export default TraceabilityTimeline;
