import React, { useState } from 'react';
import {
  Tabs, Card, Table, Form, Input, InputNumber, Button, Space, Modal, message,
  Select, Tag, Badge, Statistic, Row, Col, Spin, Tooltip, Collapse,
  Tooltip as ChartTooltip
} from 'antd';
import {
  PlusOutlined, ReloadOutlined,
  ArrowUpOutlined, ArrowDownOutlined, LineChartOutlined
} from '@ant-design/icons';
import {
  LineChart, Line, XAxis, YAxis, CartesianGrid,
  Legend, ResponsiveContainer
} from 'recharts';
import { useQuery, useMutation } from '@tanstack/react-query';
import axiosLib from 'axios';
const axios = axiosLib.create({ baseURL: '/api', withCredentials: true });
import dayjs from 'dayjs';

const API_BASE = '';

interface ScoringRule {
  scoring_rule_id: string;
  rule_name: string;
  description?: string;
  weight_quality: number;
  weight_on_time: number;
  weight_price: number;
  weight_compliance: number;
  is_active: boolean;
}

interface SupplierRanking {
  supplier_id: string;
  supplier_name: string;
  supplier_code: string;
  weighted_score: number;
  performance_tier: 'GOLD' | 'SILVER' | 'BRONZE' | 'AT_RISK';
  quality_score: number;
  on_time_delivery_pct: number;
  cost_index: number;
  compliance_rating: number;
  audit_findings_open: number;
  last_calculated_at: string;
}


const performanceTierColors: Record<string, string> = {
  GOLD: '#faad14',
  SILVER: '#d9d9d9',
  BRONZE: '#d46a0a',
  AT_RISK: '#ff4d4f'
};

const performanceTierLabels: Record<string, string> = {
  GOLD: 'GOLD',
  SILVER: 'SILVER',
  BRONZE: 'BRONZE',
  AT_RISK: 'AT RIESGO'
};

export const SupplierQualificationDashboard: React.FC = () => {
  const [activeTab, setActiveTab] = useState('rules');
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [selectedSupplier, setSelectedSupplier] = useState<string | null>(null);
  const [performanceFilter, setPerformanceFilter] = useState<string | undefined>(undefined);
  const [form] = Form.useForm();

  // Fetch scoring rules
  const { data: rulesData, isLoading: rulesLoading, refetch: refetchRules } = useQuery({
    queryKey: ['scoringRules'],
    queryFn: async () => {
      const res = await axios.get(`${API_BASE}/gap4/scoring-rules`);
      return res.data as { rules: ScoringRule[] };
    },
    enabled: activeTab === 'rules'
  });

  // Fetch supplier ranking
  const { data: rankingData, isLoading: rankingLoading, refetch: refetchRanking } = useQuery({
    queryKey: ['supplierRanking', performanceFilter],
    queryFn: async () => {
      const params = performanceFilter ? `?performance_tier=${performanceFilter}` : '';
      const res = await axios.get(`${API_BASE}/gap4/suppliers/ranking${params}`);
      return res.data;
    },
    enabled: activeTab === 'ratings'
  });

  // Fetch supplier trends
  const { data: trendData, isLoading: trendLoading } = useQuery({
    queryKey: ['supplierTrends', selectedSupplier],
    queryFn: async () => {
      if (!selectedSupplier) return null;
      const res = await axios.get(`${API_BASE}/gap4/suppliers/${selectedSupplier}/trends`);
      return res.data;
    },
    enabled: activeTab === 'trends' && !!selectedSupplier
  });

  // Create scoring rule mutation
  const createRuleMutation = useMutation({
    mutationFn: async (values: any) => {
      const res = await axios.post(`${API_BASE}/gap4/scoring-rules`, values);
      return res.data;
    },
    onSuccess: () => {
      message.success('Regla de scoring creada exitosamente');
      setIsModalOpen(false);
      form.resetFields();
      refetchRules();
    },
    onError: (error: any) => {
      message.error(error.response?.data?.detail || 'Error al crear regla');
    }
  });

  // Calculate scores mutation
  const calculateScoresMutation = useMutation({
    mutationFn: async (supplierId: string) => {
      const res = await axios.post(`${API_BASE}/gap4/calculate-scores`, {
        supplier_id: supplierId,
        trigger_reason: 'manual_update'
      });
      return res.data;
    },
    onSuccess: () => {
      message.success('Scores recalculados');
      refetchRanking();
    },
    onError: (error: any) => {
      message.error(error.response?.data?.detail || 'Error al recalcular');
    }
  });

  const handleCreateRule = async (values: any) => {
    createRuleMutation.mutate(values);
  };

  const getTierColor = (tier: string) => performanceTierColors[tier] || '#1890ff';
  const getTierLabel = (tier: string) => performanceTierLabels[tier] || tier;

  // ========================
  // TAB 1: Scoring Rules
  // ========================
  const ScoringRulesTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        <Button
          type="primary"
          icon={<PlusOutlined />}
          onClick={() => setIsModalOpen(true)}
        >
          Nueva Regla de Scoring
        </Button>

        <Spin spinning={rulesLoading}>
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(400px, 1fr))', gap: '16px' }}>
            {rulesData?.rules?.map((rule) => (
              <Card key={rule.scoring_rule_id} title={rule.rule_name} size="small">
                <Space direction="vertical" style={{ width: '100%' }} size="small">
                  {rule.description && <p style={{ color: '#666' }}>{rule.description}</p>}
                  <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '8px' }}>
                    <Statistic title="Calidad %" value={rule.weight_quality} suffix="%" />
                    <Statistic title="On-time %" value={rule.weight_on_time} suffix="%" />
                    <Statistic title="Precio %" value={rule.weight_price} suffix="%" />
                    <Statistic title="Compliance %" value={rule.weight_compliance} suffix="%" />
                  </div>
                  <Badge status={rule.is_active ? 'success' : 'default'} text={rule.is_active ? 'Activa' : 'Inactiva'} />
                </Space>
              </Card>
            ))}
          </div>
        </Spin>
      </Space>

      {/* Modal para crear regla */}
      <Modal
        title="Nueva Regla de Scoring"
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
          onFinish={handleCreateRule}
          initialValues={{
            weight_quality: 40,
            weight_on_time: 30,
            weight_price: 20,
            weight_compliance: 10,
            quality_threshold_min: 70,
            quality_threshold_max: 100,
            on_time_threshold_min: 85,
            on_time_threshold_max: 100,
            compliance_threshold_min: 90
          }}
        >
          <Form.Item
            name="rule_name"
            label="Nombre de la Regla"
            rules={[{ required: true }]}
          >
            <Input placeholder="ej: Q2-2026 Standard" />
          </Form.Item>

          <Form.Item
            name="description"
            label="Descripción"
          >
            <Input.TextArea rows={2} placeholder="Descripción de la regla" />
          </Form.Item>

          <Form.Item label="Pesos (deben sumar 100%)">
            <Row gutter={12}>
              <Col xs={12} sm={6}>
                <Form.Item name="weight_quality" noStyle>
                  <InputNumber min={0} max={100} suffix="%" style={{ width: '100%' }} />
                </Form.Item>
              </Col>
              <Col xs={12} sm={6}>
                <Form.Item name="weight_on_time" noStyle>
                  <InputNumber min={0} max={100} suffix="%" style={{ width: '100%' }} />
                </Form.Item>
              </Col>
              <Col xs={12} sm={6}>
                <Form.Item name="weight_price" noStyle>
                  <InputNumber min={0} max={100} suffix="%" style={{ width: '100%' }} />
                </Form.Item>
              </Col>
              <Col xs={12} sm={6}>
                <Form.Item name="weight_compliance" noStyle>
                  <InputNumber min={0} max={100} suffix="%" style={{ width: '100%' }} />
                </Form.Item>
              </Col>
            </Row>
          </Form.Item>

          <Form.Item>
            <Button type="primary" htmlType="submit" block loading={createRuleMutation.isPending}>
              Crear Regla
            </Button>
          </Form.Item>
        </Form>
      </Modal>
    </div>
  );

  // ========================
  // TAB 2: Ratings
  // ========================
  const RatingsTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        <Space>
          <Select
            placeholder="Filtrar por Performance Tier"
            style={{ width: 200 }}
            allowClear
            onChange={setPerformanceFilter}
            options={[
              { label: '🥇 GOLD', value: 'GOLD' },
              { label: '🥈 SILVER', value: 'SILVER' },
              { label: '🥉 BRONZE', value: 'BRONZE' },
              { label: '⚠️ AT_RISK', value: 'AT_RISK' }
            ]}
          />
          <Button
            icon={<ReloadOutlined />}
            onClick={() => refetchRanking()}
            loading={rankingLoading}
          >
            Actualizar
          </Button>
        </Space>

        <Spin spinning={rankingLoading}>
          <Table<SupplierRanking>
            dataSource={rankingData?.suppliers || []}
            rowKey="supplier_id"
            size="small"
            pagination={{ pageSize: 20 }}
            columns={[
              {
                title: 'Proveedor',
                dataIndex: 'supplier_name',
                key: 'supplier_name',
                width: 180
              },
              {
                title: 'Score',
                dataIndex: 'weighted_score',
                key: 'weighted_score',
                width: 80,
                render: (score) => <strong>{score.toFixed(1)}</strong>
              },
              {
                title: 'Tier',
                dataIndex: 'performance_tier',
                key: 'performance_tier',
                width: 100,
                render: (tier) => (
                  <Tag color={getTierColor(tier)}>
                    {getTierLabel(tier)}
                  </Tag>
                )
              },
              {
                title: 'Calidad',
                dataIndex: 'quality_score',
                key: 'quality_score',
                width: 80,
                render: (score) => <span>{score.toFixed(1)}</span>
              },
              {
                title: 'On-time',
                dataIndex: 'on_time_delivery_pct',
                key: 'on_time_delivery_pct',
                width: 80,
                render: (pct) => <span>{pct.toFixed(1)}%</span>
              },
              {
                title: 'Precio Idx',
                dataIndex: 'cost_index',
                key: 'cost_index',
                width: 80,
                render: (idx) => <span>{idx.toFixed(1)}</span>
              },
              {
                title: 'Compliance',
                dataIndex: 'compliance_rating',
                key: 'compliance_rating',
                width: 90,
                render: (rating) => <span>{rating.toFixed(1)}</span>
              },
              {
                title: 'Acciones',
                key: 'actions',
                width: 100,
                render: (_, record) => (
                  <Space size="small">
                    <Tooltip title="Recalcular scores">
                      <Button
                        type="text"
                        size="small"
                        onClick={() => calculateScoresMutation.mutate(record.supplier_id)}
                        loading={calculateScoresMutation.isPending}
                      >
                        ↻
                      </Button>
                    </Tooltip>
                    <Tooltip title="Ver tendencias">
                      <Button
                        type="text"
                        size="small"
                        icon={<LineChartOutlined />}
                        onClick={() => {
                          setSelectedSupplier(record.supplier_id);
                          setActiveTab('trends');
                        }}
                      />
                    </Tooltip>
                  </Space>
                )
              }
            ]}
          />
        </Spin>
      </Space>
    </div>
  );

  // ========================
  // TAB 3: Trends
  // ========================
  const TrendsTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        <Select
          placeholder="Seleccionar Proveedor"
          style={{ width: 300 }}
          value={selectedSupplier}
          onChange={setSelectedSupplier}
          options={(rankingData?.suppliers || []).map((s: any) => ({
            label: s.supplier_name,
            value: s.supplier_id
          }))}
        />

        {selectedSupplier && trendData && (
          <Spin spinning={trendLoading}>
            <Card>
              <Row gutter={24} style={{ marginBottom: '24px' }}>
                <Col xs={12} sm={6}>
                  <Statistic
                    title="Score Actual"
                    value={trendData.current_score}
                    precision={1}
                    suffix="/100"
                  />
                </Col>
                <Col xs={12} sm={6}>
                  <Statistic
                    title="Tier"
                    value={getTierLabel(trendData.current_tier)}
                  />
                </Col>
                <Col xs={12} sm={6}>
                  <Statistic
                    title="Tendencia"
                    value={trendData.trend_direction}
                    prefix={
                      trendData.trend_direction === 'UP' ? <ArrowUpOutlined style={{ color: '#52c41a' }} /> :
                      trendData.trend_direction === 'DOWN' ? <ArrowDownOutlined style={{ color: '#ff4d4f' }} /> :
                      '→'
                    }
                  />
                </Col>
              </Row>

              {trendData.history && trendData.history.length > 0 && (
                <ResponsiveContainer width="100%" height={300}>
                  <LineChart data={trendData.history}>
                    <CartesianGrid strokeDasharray="3 3" />
                    <XAxis
                      dataKey="triggered_at"
                      tick={{ fontSize: 12 }}
                    />
                    <YAxis domain={[0, 100]} />
                    <ChartTooltip />
                    <Legend />
                    <Line
                      type="monotone"
                      dataKey="weighted_score_after"
                      stroke="#1890ff"
                      name="Score"
                      connectNulls
                    />
                  </LineChart>
                </ResponsiveContainer>
              )}

              <Collapse
                items={[
                  {
                    key: '1',
                    label: 'Histórico de Cambios',
                    children: (
                      <Table
                        dataSource={trendData.history || []}
                        rowKey="history_id"
                        size="small"
                        pagination={false}
                        columns={[
                          {
                            title: 'Fecha',
                            dataIndex: 'triggered_at',
                            key: 'triggered_at',
                            width: 180,
                            render: (date) => dayjs(date).format('YYYY-MM-DD HH:mm')
                          },
                          {
                            title: 'Score Anterior',
                            dataIndex: 'weighted_score_before',
                            key: 'weighted_score_before',
                            width: 100,
                            render: (score) => score ? score.toFixed(1) : '-'
                          },
                          {
                            title: 'Score Nuevo',
                            dataIndex: 'weighted_score_after',
                            key: 'weighted_score_after',
                            width: 100,
                            render: (score) => <strong>{score.toFixed(1)}</strong>
                          },
                          {
                            title: 'Razón',
                            dataIndex: 'change_reason',
                            key: 'change_reason',
                            width: 150
                          }
                        ]}
                      />
                    )
                  }
                ]}
              />
            </Card>
          </Spin>
        )}
      </Space>
    </div>
  );

  return (
    <div style={{ padding: '24px' }}>
      <Card title="🏭 Calificación de Proveedores & Scoring Dinámico">
        <Tabs
          activeKey={activeTab}
          onChange={setActiveTab}
          items={[
            {
              key: 'rules',
              label: 'Reglas de Scoring',
              children: <ScoringRulesTab />
            },
            {
              key: 'ratings',
              label: 'Ratings & Ranking',
              children: <RatingsTab />
            },
            {
              key: 'trends',
              label: 'Tendencias',
              children: <TrendsTab />
            }
          ]}
        />
      </Card>
    </div>
  );
};

export default SupplierQualificationDashboard;
