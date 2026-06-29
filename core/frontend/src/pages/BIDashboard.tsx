import React, { useState } from 'react';
import {
  Tabs, Card, Table, Row, Col, Statistic, Button, Space, DatePicker,
  Tooltip, message, Alert, Tag
} from 'antd';
import {
  DownloadOutlined, ReloadOutlined
} from '@ant-design/icons';
import {
  LineChart, Line, BarChart, Bar, PieChart, Pie, Cell, XAxis, YAxis, CartesianGrid,
  Legend, ResponsiveContainer, PieLabelRenderProps
} from 'recharts';
import { useQuery, useMutation } from '@tanstack/react-query';
import { api as axios } from '../api';  // 2026-06-24: instance compartido (baseURL /api/v1 + CSRF/auth/401); antes axios CRUDO '/api' sin CSRF -> POST 403
import dayjs from 'dayjs';

const API_BASE = '';

interface QualityMetric {
  metric_date: string;
  total_ncr_count: number;
  critical_ncr_count: number;
  warning_ncr_count: number;
  critical_percentage: number;
  avg_response_minutes: number;
  actions_taken: number;
}

interface ProductionMetric {
  production_date: string;
  status: string;
  order_count: number;
  total_planned_qty: number;
  active_operators: number;
}


const tierColors: Record<string, string> = {
  GOLD: '#52c41a',
  SILVER: '#1890ff',
  BRONZE: '#faad14',
  AT_RISK: '#ff4d4f'
};

export const BIDashboard: React.FC = () => {
  const [activeTab, setActiveTab] = useState('quality');
  const [dateRange, setDateRange] = useState<[dayjs.Dayjs, dayjs.Dayjs]>([
    dayjs().subtract(30, 'days'),
    dayjs()
  ]);

  // Fetch dashboard metrics
  const { isLoading: metricsLoading, refetch: refetchMetrics } = useQuery({
    queryKey: ['dashboardMetrics'],
    queryFn: async () => {
      const res = await axios.get(`${API_BASE}/gap1/dashboard/metrics`);
      return res.data;
    },
    refetchInterval: 60000
  });

  // Fetch quality report
  const { data: qualityReport, isLoading: qualityLoading } = useQuery({
    queryKey: ['qualityReport', dateRange],
    queryFn: async () => {
      const res = await axios.post(`${API_BASE}/gap1/reports/quality`, {
        start_date: dateRange[0].format('YYYY-MM-DD'),
        end_date: dateRange[1].format('YYYY-MM-DD'),
        include_trends: true
      });
      return res.data;
    },
    enabled: activeTab === 'quality'
  });

  // Fetch production analytics
  const { data: productionReport } = useQuery({
    queryKey: ['productionReport', dateRange],
    queryFn: async () => {
      const days = dateRange[1].diff(dateRange[0], 'days');
      const res = await axios.post(`${API_BASE}/gap1/reports/production`, {
        days_back: days,
        include_forecast: false
      });
      return res.data;
    },
    enabled: activeTab === 'production'
  });

  // Fetch supplier performance
  const { data: supplierReport, isLoading: supplierLoading } = useQuery({
    queryKey: ['supplierReport'],
    queryFn: async () => {
      const res = await axios.post(`${API_BASE}/gap1/reports/supplier-performance`, {
        limit: 100
      });
      return res.data;
    },
    enabled: activeTab === 'suppliers'
  });

  // Fetch executive summary
  const { data: executiveReport } = useQuery({
    queryKey: ['executiveReport'],
    queryFn: async () => {
      const res = await axios.post(`${API_BASE}/gap1/reports/executive-summary`, {
        include_recommendations: true
      });
      return res.data;
    },
    enabled: activeTab === 'executive'
  });

  // Export mutation
  const exportMutation = useMutation({
    mutationFn: async (format: string) => {
      const res = await axios.post(`${API_BASE}/gap1/reports/export`, {
        report_type: 'QUALITY',
        format: format,
        include_charts: true
      });
      return res.data;
    },
    onSuccess: () => {
      message.success('Reporte exportado correctamente');
    },
    onError: () => {
      message.error('Error exportando reporte');
    }
  });

  // ========================
  // TAB 1: Quality Metrics
  // ========================
  const QualityTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        <Card>
          <Space>
            <span>Rango de fechas:</span>
            <DatePicker.RangePicker
              value={dateRange}
              onChange={(dates: any) => {
                if (dates && dates[0] && dates[1]) {
                  setDateRange([dates[0], dates[1]]);
                }
              }}
              format="YYYY-MM-DD"
            />
            <Button
              icon={<ReloadOutlined />}
              onClick={() => refetchMetrics()}
              loading={metricsLoading}
            >
              Actualizar
            </Button>
          </Space>
        </Card>

        {qualityReport && (
          <>
            <Row gutter={16}>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Total NCRs"
                    value={qualityReport.summary.total_metrics}
                    valueStyle={{ color: '#1890ff' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Críticas Promedio"
                    value={qualityReport.summary.avg_critical_daily}
                    precision={1}
                    valueStyle={{ color: '#ff4d4f' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Acciones Completadas"
                    value={qualityReport.summary.total_actions_completed}
                    valueStyle={{ color: '#52c41a' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Tendencia"
                    value={qualityReport.trend_analysis?.trend_direction || 'Estable'}
                    valueStyle={{ color: '#faad14' }}
                  />
                </Card>
              </Col>
            </Row>

            <Card title="NCRs por Día" loading={qualityLoading}>
              <ResponsiveContainer width="100%" height={400}>
                <LineChart
                  data={qualityReport.daily_metrics.map((m: QualityMetric) => ({
                    date: m.metric_date,
                    critical: m.critical_ncr_count,
                    warning: m.warning_ncr_count,
                    total: m.total_ncr_count
                  }))}
                >
                  <CartesianGrid strokeDasharray="3 3" />
                  <XAxis dataKey="date" />
                  <YAxis />
                  <Tooltip />
                  <Legend />
                  <Line type="monotone" dataKey="critical" stroke="#ff4d4f" />
                  <Line type="monotone" dataKey="warning" stroke="#faad14" />
                  <Line type="monotone" dataKey="total" stroke="#1890ff" strokeDasharray="5 5" />
                </LineChart>
              </ResponsiveContainer>
            </Card>

            <Card title="Detalle Diario">
              <Table
                dataSource={qualityReport.daily_metrics}
                rowKey="metric_date"
                size="small"
                pagination={{ pageSize: 10 }}
                columns={[
                  {
                    title: 'Fecha',
                    dataIndex: 'metric_date',
                    key: 'metric_date',
                    render: (date) => dayjs(date).format('YYYY-MM-DD')
                  },
                  {
                    title: 'Total NCRs',
                    dataIndex: 'total_ncr_count',
                    key: 'total_ncr_count'
                  },
                  {
                    title: 'Críticas',
                    dataIndex: 'critical_ncr_count',
                    key: 'critical_ncr_count',
                    render: (count) => <Tag color="red">{count}</Tag>
                  },
                  {
                    title: 'Avisos',
                    dataIndex: 'warning_ncr_count',
                    key: 'warning_ncr_count',
                    render: (count) => <Tag color="orange">{count}</Tag>
                  },
                  {
                    title: '% Críticas',
                    dataIndex: 'critical_percentage',
                    key: 'critical_percentage',
                    render: (pct) => `${pct}%`
                  },
                  {
                    title: 'Tiempo Resp. (min)',
                    dataIndex: 'avg_response_minutes',
                    key: 'avg_response_minutes'
                  }
                ]}
              />
            </Card>
          </>
        )}
      </Space>
    </div>
  );

  // ========================
  // TAB 2: Production
  // ========================
  const ProductionTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        {productionReport && (
          <>
            <Row gutter={16}>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Órdenes Totales"
                    value={productionReport.kpi_summary.total_orders}
                    valueStyle={{ color: '#1890ff' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Prom. Diario"
                    value={productionReport.kpi_summary.avg_orders_daily}
                    precision={1}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Cant. Planificada"
                    value={productionReport.kpi_summary.total_planned_qty}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Operarios Activos"
                    value={productionReport.kpi_summary.active_operator_count}
                  />
                </Card>
              </Col>
            </Row>

            <Card title="Órdenes por Día">
              <ResponsiveContainer width="100%" height={400}>
                <BarChart
                  data={productionReport.production_data.map((p: ProductionMetric) => ({
                    date: p.production_date,
                    orders: p.order_count,
                    qty: p.total_planned_qty
                  }))}
                >
                  <CartesianGrid strokeDasharray="3 3" />
                  <XAxis dataKey="date" />
                  <YAxis />
                  <Tooltip />
                  <Legend />
                  <Bar dataKey="orders" fill="#1890ff" />
                  <Bar dataKey="qty" fill="#52c41a" />
                </BarChart>
              </ResponsiveContainer>
            </Card>
          </>
        )}
      </Space>
    </div>
  );

  // ========================
  // TAB 3: Supplier Performance
  // ========================
  const SuppliersTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        {supplierReport && (
          <>
            <Row gutter={16}>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Total Proveedores"
                    value={supplierReport.total_suppliers}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="GOLD"
                    value={supplierReport.tier_distribution.GOLD}
                    valueStyle={{ color: '#52c41a' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="SILVER"
                    value={supplierReport.tier_distribution.SILVER}
                    valueStyle={{ color: '#1890ff' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="EN RIESGO"
                    value={supplierReport.tier_distribution.AT_RISK}
                    valueStyle={{ color: '#ff4d4f' }}
                  />
                </Card>
              </Col>
            </Row>

            <Card title="Distribución de Tiers">
              <ResponsiveContainer width="100%" height={300}>
                <PieChart>
                  <Pie
                    data={[
                      { name: 'GOLD', value: supplierReport.tier_distribution.GOLD },
                      { name: 'SILVER', value: supplierReport.tier_distribution.SILVER },
                      { name: 'BRONZE', value: supplierReport.tier_distribution.BRONZE },
                      { name: 'AT_RISK', value: supplierReport.tier_distribution.AT_RISK }
                    ]}
                    cx="50%"
                    cy="50%"
                    labelLine={true}
                    label={({ name, value }: PieLabelRenderProps) => `${name} (${value})`}
                    outerRadius={100}
                    fill="#8884d8"
                    dataKey="value"
                  >
                    {['GOLD', 'SILVER', 'BRONZE', 'AT_RISK'].map((tier) => (
                      <Cell key={tier} fill={tierColors[tier]} />
                    ))}
                  </Pie>
                  <Tooltip />
                </PieChart>
              </ResponsiveContainer>
            </Card>

            <Card title="Ranking de Proveedores" loading={supplierLoading}>
              <Table
                dataSource={supplierReport.suppliers}
                rowKey="supplier_id"
                size="small"
                pagination={{ pageSize: 15 }}
                columns={[
                  {
                    title: 'Proveedor',
                    dataIndex: 'supplier_name',
                    key: 'supplier_name'
                  },
                  {
                    title: 'Score',
                    dataIndex: 'avg_score',
                    key: 'avg_score',
                    render: (score) => `${score}/100`
                  },
                  {
                    title: 'Tier',
                    dataIndex: 'performance_tier',
                    key: 'performance_tier',
                    render: (tier) => (
                      <Tag color={tierColors[tier]}>{tier}</Tag>
                    )
                  },
                  {
                    title: 'Registros',
                    dataIndex: 'score_records',
                    key: 'score_records'
                  }
                ]}
              />
            </Card>
          </>
        )}
      </Space>
    </div>
  );

  // ========================
  // TAB 4: Executive Summary
  // ========================
  const ExecutiveTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        {executiveReport && (
          <>
            <Alert
              message="Resumen Ejecutivo"
              description={`Métricas consolidadas para ${executiveReport.summary.company_name}`}
              type="info"
              showIcon
              closable
            />

            <Row gutter={16}>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Órdenes Completadas"
                    value={executiveReport.summary.completed_orders}
                    valueStyle={{ color: '#52c41a' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Tasa Completación"
                    value={executiveReport.summary.completion_rate_pct}
                    suffix="%"
                    valueStyle={{ color: executiveReport.summary.completion_rate_pct >= 80 ? '#52c41a' : '#ff4d4f' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Asuntos Críticos"
                    value={executiveReport.summary.critical_issues}
                    valueStyle={{ color: '#ff4d4f' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Resueltos"
                    value={executiveReport.summary.resolved_issues}
                    valueStyle={{ color: '#52c41a' }}
                  />
                </Card>
              </Col>
            </Row>

            <Row gutter={16}>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="Proveedores GOLD"
                    value={executiveReport.summary.gold_suppliers}
                    valueStyle={{ color: '#52c41a' }}
                  />
                </Card>
              </Col>
              <Col xs={12} sm={6}>
                <Card>
                  <Statistic
                    title="En Riesgo"
                    value={executiveReport.summary.at_risk_suppliers}
                    valueStyle={{ color: '#ff4d4f' }}
                  />
                </Card>
              </Col>
            </Row>

            {executiveReport.alerts.length > 0 && (
              <Card title="⚠️ Alertas">
                <Space direction="vertical" style={{ width: '100%' }}>
                  {executiveReport.alerts.map((alert: any, idx: number) => (
                    <Alert
                      key={idx}
                      message={alert.message}
                      type={alert.severity === 'WARNING' ? 'warning' : 'info'}
                      showIcon
                    />
                  ))}
                </Space>
              </Card>
            )}

            {executiveReport.recommendations && (
              <Card title="💡 Recomendaciones">
                <ul>
                  {executiveReport.recommendations.map((rec: string, idx: number) => (
                    <li key={idx}>{rec}</li>
                  ))}
                </ul>
              </Card>
            )}
          </>
        )}
      </Space>
    </div>
  );

  return (
    <div style={{ padding: '24px' }}>
      <Card title="📊 BI Dashboard — Inteligencia de Negocios">
        <Space style={{ marginBottom: '24px' }}>
          <Button
            icon={<DownloadOutlined />}
            onClick={() => exportMutation.mutate('excel')}
            loading={exportMutation.isPending}
          >
            Exportar Excel
          </Button>
          <Button
            icon={<DownloadOutlined />}
            onClick={() => exportMutation.mutate('pdf')}
            loading={exportMutation.isPending}
          >
            Exportar PDF
          </Button>
          <Button
            icon={<ReloadOutlined />}
            onClick={() => refetchMetrics()}
            loading={metricsLoading}
          >
            Actualizar
          </Button>
        </Space>

        <Tabs
          activeKey={activeTab}
          onChange={setActiveTab}
          items={[
            {
              key: 'quality',
              label: 'Calidad',
              children: <QualityTab />
            },
            {
              key: 'production',
              label: 'Producción',
              children: <ProductionTab />
            },
            {
              key: 'suppliers',
              label: 'Proveedores',
              children: <SuppliersTab />
            },
            {
              key: 'executive',
              label: 'Ejecutivo',
              children: <ExecutiveTab />
            }
          ]}
        />
      </Card>
    </div>
  );
};

export default BIDashboard;
