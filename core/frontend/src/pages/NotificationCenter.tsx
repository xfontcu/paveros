import React, { useState } from 'react';
import {
  Tabs, Card, Table, Badge, Tag, Button, Space, Spin, Form,
  Select, message, Empty, Alert, Row, Col, Statistic, Drawer
} from 'antd';
import {
  BellOutlined, CheckOutlined, ReloadOutlined,
  ExclamationCircleOutlined, WarningOutlined, InfoOutlined
} from '@ant-design/icons';
import { useQuery, useMutation } from '@tanstack/react-query';
import axiosLib from 'axios';
const axios = axiosLib.create({ baseURL: '/api', withCredentials: true });
import dayjs from 'dayjs';
import relativeTime from 'dayjs/plugin/relativeTime';
import 'dayjs/locale/es';

dayjs.extend(relativeTime);
dayjs.locale('es');

const API_BASE = '';

interface Notification {
  notification_id: number;
  alert_type: string;
  severity: string;
  title: string;
  message: string;
  delivery_status: string;
  created_at: string;
  read_at?: string;
  delivered_at?: string;
  action_url?: string;
  action_taken: boolean;
  age_minutes?: number;
}

interface NotificationList {
  total_count: number;
  unread_count: number;
  notifications: Notification[];
}

interface ActiveAlert {
  notification_id: number;
  alert_type: string;
  severity: string;
  title: string;
  message: string;
  created_at: string;
  age_minutes: number;
  delivery_status: string;
  should_escalate: boolean;
  recipient_name?: string;
}

const severityConfig: Record<string, { icon: React.ReactNode; color: string; bgColor: string }> = {
  CRITICAL: { icon: <ExclamationCircleOutlined />, color: '#ff4d4f', bgColor: '#fff1f0' },
  WARNING: { icon: <WarningOutlined />, color: '#faad14', bgColor: '#fffbe6' },
  INFO: { icon: <InfoOutlined />, color: '#1890ff', bgColor: '#e6f7ff' }
};

const alertTypeLabels: Record<string, string> = {
  QUALITY_ALERT: 'Alerta de Calidad',
  PRODUCTION_ALERT: 'Alerta de Producción',
  SUPPLIER_ALERT: 'Alerta de Proveedor',
  MAINTENANCE_ALERT: 'Alerta de Mantenimiento',
  SYSTEM_ALERT: 'Alerta del Sistema'
};

const statusLabels: Record<string, string> = {
  PENDING: 'Pendiente',
  DELIVERED: 'Entregado',
  READ: 'Leído',
  FAILED: 'Fallo',
  DISMISSED: 'Descartado'
};

type BadgeStatus = 'success' | 'processing' | 'error' | 'default' | 'warning'
const statusColors: Record<string, BadgeStatus> = {
  PENDING: 'processing',
  DELIVERED: 'processing',
  READ: 'success',
  FAILED: 'error',
  DISMISSED: 'default'
};

export const NotificationCenter: React.FC = () => {
  const [activeTab, setActiveTab] = useState('active');
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [selectedNotification, setSelectedNotification] = useState<Notification | null>(null);
  const [_form] = Form.useForm();

  // Fetch active alerts
  const { data: activeAlerts, isLoading: alertsLoading, refetch: refetchAlerts } = useQuery({
    queryKey: ['activeAlerts'],
    queryFn: async () => {
      const res = await axios.get(`${API_BASE}/gap2/active-alerts`);
      return res.data as ActiveAlert[];
    },
    refetchInterval: 30000 // Refresh every 30 seconds
  });

  // Fetch notification history
  const { data: notificationList, isLoading: historyLoading, refetch: refetchHistory } = useQuery({
    queryKey: ['notifications'],
    queryFn: async () => {
      const res = await axios.get(`${API_BASE}/gap2/notifications?limit=100`);
      return res.data as NotificationList;
    },
    enabled: activeTab === 'history',
    refetchInterval: 60000 // Refresh every 60 seconds
  });

  // Mark as read mutation
  const markAsReadMutation = useMutation({
    mutationFn: async (notificationId: number) => {
      const res = await axios.post(
        `${API_BASE}/gap2/notifications/${notificationId}/read`,
        {}
      );
      return res.data;
    },
    onSuccess: () => {
      message.success('Notificación marcada como leída');
      refetchAlerts();
      refetchHistory();
      if (selectedNotification) {
        setSelectedNotification(null);
        setDrawerOpen(false);
      }
    },
    onError: (error: any) => {
      message.error(error.response?.data?.detail || 'Error al marcar como leído');
    }
  });

  // ========================
  // TAB 1: Active Alerts
  // ========================
  const ActiveAlertsTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        <Alert
          message="Alertas Activas"
          description="Mostrando notificaciones pendientes de lectura. Los elementos con ⚠️ requieren escalación inmediata."
          type="warning"
          showIcon
          closable
        />

        {/* KPI Cards */}
        {activeAlerts && (
          <Row gutter={16}>
            <Col xs={12} sm={6}>
              <Card>
                <Statistic
                  title="Total Activas"
                  value={activeAlerts.length}
                  valueStyle={{ color: '#1890ff' }}
                />
              </Card>
            </Col>
            <Col xs={12} sm={6}>
              <Card>
                <Statistic
                  title="Requieren Escalación"
                  value={activeAlerts.filter(a => a.should_escalate).length}
                  valueStyle={{ color: '#ff4d4f' }}
                />
              </Card>
            </Col>
            <Col xs={12} sm={6}>
              <Card>
                <Statistic
                  title="Críticas"
                  value={activeAlerts.filter(a => a.severity === 'CRITICAL').length}
                  valueStyle={{ color: '#faad14' }}
                />
              </Card>
            </Col>
            <Col xs={12} sm={6}>
              <Card>
                <Statistic
                  title="Más Antiguas (min)"
                  value={activeAlerts.length > 0 ? Math.max(...activeAlerts.map(a => a.age_minutes)) : 0}
                  suffix=" min"
                />
              </Card>
            </Col>
          </Row>
        )}

        {/* Active Alerts Table */}
        <Card
          title={
            <Space>
              <BellOutlined />
              <span>Alertas Pendientes</span>
            </Space>
          }
          extra={
            <Button
              icon={<ReloadOutlined />}
              onClick={() => refetchAlerts()}
              loading={alertsLoading}
            >
              Actualizar
            </Button>
          }
        >
          <Spin spinning={alertsLoading}>
            {!activeAlerts || activeAlerts.length === 0 ? (
              <Empty description="Sin alertas activas" />
            ) : (
              <Table
                dataSource={activeAlerts}
                rowKey="notification_id"
                size="small"
                pagination={{ pageSize: 10 }}
                columns={[
                  {
                    title: 'Escalación',
                    dataIndex: 'should_escalate',
                    key: 'should_escalate',
                    width: 80,
                    render: (escalate) =>
                      escalate ? (
                        <Badge
                          status="error"
                          text="⚠️ ESCALADA"
                          style={{ color: '#ff4d4f', fontWeight: 'bold' }}
                        />
                      ) : null
                  },
                  {
                    title: 'Severidad',
                    dataIndex: 'severity',
                    key: 'severity',
                    width: 100,
                    render: (severity) => {
                      const config = severityConfig[severity] || { color: '#999', bgColor: '#f5f5f5' };
                      return (
                        <Tag
                          style={{
                            backgroundColor: config.bgColor,
                            color: config.color,
                            border: `1px solid ${config.color}`
                          }}
                        >
                          {severity}
                        </Tag>
                      );
                    }
                  },
                  {
                    title: 'Tipo',
                    dataIndex: 'alert_type',
                    key: 'alert_type',
                    width: 150,
                    render: (type) => <Tag>{alertTypeLabels[type] || type}</Tag>
                  },
                  {
                    title: 'Título',
                    dataIndex: 'title',
                    key: 'title',
                    render: (title) => <strong>{title}</strong>
                  },
                  {
                    title: 'Antigüedad',
                    dataIndex: 'age_minutes',
                    key: 'age_minutes',
                    width: 100,
                    render: (age) => (
                      <span style={{ color: age > 60 ? '#ff4d4f' : 'inherit' }}>
                        {age} min atrás
                      </span>
                    )
                  },
                  {
                    title: 'Acciones',
                    key: 'actions',
                    width: 150,
                    render: (_, record) => (
                      <Space>
                        <Button
                          type="primary"
                          size="small"
                          icon={<CheckOutlined />}
                          onClick={() =>
                            markAsReadMutation.mutate(record.notification_id)
                          }
                          loading={markAsReadMutation.isPending}
                        >
                          Leer
                        </Button>
                        <Button
                          size="small"
                          onClick={() => {
                            setSelectedNotification({
                              notification_id: record.notification_id,
                              alert_type: record.alert_type,
                              severity: record.severity,
                              title: record.title,
                              message: record.message,
                              delivery_status: record.delivery_status,
                              created_at: record.created_at,
                              action_taken: false
                            });
                            setDrawerOpen(true);
                          }}
                        >
                          Detalles
                        </Button>
                      </Space>
                    )
                  }
                ]}
              />
            )}
          </Spin>
        </Card>
      </Space>
    </div>
  );

  // ========================
  // TAB 2: History
  // ========================
  const HistoryTab = () => (
    <div style={{ padding: '24px' }}>
      <Space direction="vertical" style={{ width: '100%' }} size="large">
        <Card>
          <Space>
            <span>Mostrar:</span>
            <Select
              defaultValue="all"
              style={{ width: 150 }}
              options={[
                { label: 'Todas', value: 'all' },
                { label: 'Leídas', value: 'READ' },
                { label: 'Entregadas', value: 'DELIVERED' },
                { label: 'Fallidas', value: 'FAILED' }
              ]}
            />
          </Space>
        </Card>

        {/* History Table */}
        <Card
          title="Historial de Notificaciones"
          extra={
            <Button
              icon={<ReloadOutlined />}
              onClick={() => refetchHistory()}
              loading={historyLoading}
            >
              Actualizar
            </Button>
          }
        >
          <Spin spinning={historyLoading}>
            {!notificationList || notificationList.notifications.length === 0 ? (
              <Empty description="Sin notificaciones en el historial" />
            ) : (
              <Table
                dataSource={notificationList.notifications}
                rowKey="notification_id"
                size="small"
                pagination={{ pageSize: 20 }}
                columns={[
                  {
                    title: 'Fecha',
                    dataIndex: 'created_at',
                    key: 'created_at',
                    width: 180,
                    render: (date) => dayjs(date).format('YYYY-MM-DD HH:mm:ss')
                  },
                  {
                    title: 'Tipo',
                    dataIndex: 'alert_type',
                    key: 'alert_type',
                    width: 150,
                    render: (type) => <Tag>{alertTypeLabels[type] || type}</Tag>
                  },
                  {
                    title: 'Severidad',
                    dataIndex: 'severity',
                    key: 'severity',
                    width: 100,
                    render: (severity) => {
                      const config = severityConfig[severity] || { color: '#999', bgColor: '#f5f5f5' };
                      return (
                        <Tag
                          style={{
                            backgroundColor: config.bgColor,
                            color: config.color,
                            border: `1px solid ${config.color}`
                          }}
                        >
                          {severity}
                        </Tag>
                      );
                    }
                  },
                  {
                    title: 'Título',
                    dataIndex: 'title',
                    key: 'title',
                    render: (title) => <strong>{title}</strong>
                  },
                  {
                    title: 'Estado',
                    dataIndex: 'delivery_status',
                    key: 'delivery_status',
                    width: 100,
                    render: (status) => (
                      <Badge
                        status={statusColors[status]}
                        text={statusLabels[status] || status}
                      />
                    )
                  },
                  {
                    title: 'Leído',
                    dataIndex: 'read_at',
                    key: 'read_at',
                    width: 180,
                    render: (readAt) =>
                      readAt ? dayjs(readAt).format('YYYY-MM-DD HH:mm:ss') : '-'
                  },
                  {
                    title: 'Acciones',
                    key: 'actions',
                    width: 100,
                    render: (_, record) => (
                      <Button
                        size="small"
                        onClick={() => {
                          setSelectedNotification(record);
                          setDrawerOpen(true);
                        }}
                      >
                        Detalles
                      </Button>
                    )
                  }
                ]}
              />
            )}
          </Spin>
        </Card>
      </Space>
    </div>
  );

  return (
    <div style={{ padding: '24px' }}>
      <Card title={
        <Space>
          <BellOutlined style={{ fontSize: '24px' }} />
          <span>Centro de Notificaciones</span>
          {notificationList && notificationList.unread_count > 0 && (
            <Badge count={notificationList.unread_count} style={{ backgroundColor: '#ff4d4f' }} />
          )}
        </Space>
      }>
        <Tabs
          activeKey={activeTab}
          onChange={setActiveTab}
          items={[
            {
              key: 'active',
              label: `Alertas Activas${activeAlerts ? ` (${activeAlerts.length})` : ''}`,
              children: <ActiveAlertsTab />
            },
            {
              key: 'history',
              label: `Historial${notificationList ? ` (${notificationList.total_count})` : ''}`,
              children: <HistoryTab />
            }
          ]}
        />
      </Card>

      {/* Notification Detail Drawer */}
      <Drawer
        title="Detalles de Notificación"
        onClose={() => {
          setDrawerOpen(false);
          setSelectedNotification(null);
        }}
        open={drawerOpen}
        width={600}
      >
        {selectedNotification && (
          <Space direction="vertical" style={{ width: '100%' }} size="large">
            <div>
              <strong>ID:</strong> {selectedNotification.notification_id}
            </div>

            <div>
              <strong>Tipo:</strong>{' '}
              <Tag>{alertTypeLabels[selectedNotification.alert_type] || selectedNotification.alert_type}</Tag>
            </div>

            <div>
              <strong>Severidad:</strong>{' '}
              <Tag
                style={{
                  backgroundColor: severityConfig[selectedNotification.severity]?.bgColor,
                  color: severityConfig[selectedNotification.severity]?.color
                }}
              >
                {selectedNotification.severity}
              </Tag>
            </div>

            <div>
              <strong>Estado:</strong>{' '}
              <Badge
                status={statusColors[selectedNotification.delivery_status]}
                text={statusLabels[selectedNotification.delivery_status] || selectedNotification.delivery_status}
              />
            </div>

            <div>
              <strong>Título:</strong>
              <p>{selectedNotification.title}</p>
            </div>

            <div>
              <strong>Mensaje:</strong>
              <p>{selectedNotification.message}</p>
            </div>

            <div>
              <strong>Creada:</strong> {dayjs(selectedNotification.created_at).format('YYYY-MM-DD HH:mm:ss')}
            </div>

            {selectedNotification.read_at && (
              <div>
                <strong>Leída:</strong> {dayjs(selectedNotification.read_at).format('YYYY-MM-DD HH:mm:ss')}
              </div>
            )}

            {selectedNotification.action_url && (
              <div>
                <strong>Acciones:</strong>
                <Button
                  type="primary"
                  block
                  onClick={() => window.location.href = selectedNotification.action_url!}
                >
                  Ir a {selectedNotification.action_url}
                </Button>
              </div>
            )}

            {selectedNotification.delivery_status === 'PENDING' && (
              <Button
                type="primary"
                block
                icon={<CheckOutlined />}
                onClick={() => markAsReadMutation.mutate(selectedNotification.notification_id)}
                loading={markAsReadMutation.isPending}
              >
                Marcar como Leído
              </Button>
            )}
          </Space>
        )}
      </Drawer>
    </div>
  );
};

export default NotificationCenter;
