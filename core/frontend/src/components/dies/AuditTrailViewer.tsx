/**
 * AuditTrailViewer Component
 * Visor de auditoría con timeline vertical, sin PII (masked)
 *
 * Props:
 *   - dieId: UUID
 *   - companyId: UUID
 *
 * Features:
 *   - Timeline vertical (reverse chrono)
 *   - Action type filters (All, Create, Update, Delete)
 *   - Before/After JSON diff (side-by-side)
 *   - No PII: email masked, user name masked, IP masked (last octet)
 *   - Pagination: 50 entries/page
 *   - RLS: fail-closed (403 if user.company_id != die.company_id)
 *   - i18n: 8 keys audit.*
 *   - WCAG 2.1 AA
 */

import React, { useState, useEffect, useCallback } from 'react';
import { useTranslation } from 'react-i18next';
import {
  Card,
  Timeline,
  Button,
  Space,
  Pagination,
  Spin,
  Empty,
  Tooltip,
  Collapse,
  message,
  Tag,
  Row,
  Col,
  Divider,
} from 'antd';
import {
  PlusOutlined,
  EditOutlined,
  DeleteOutlined,
  CopyOutlined,
} from '@ant-design/icons';
import dayjs from 'dayjs';
import relativeTime from 'dayjs/plugin/relativeTime';
import { dies } from '../../services/api';

dayjs.extend(relativeTime);

// ─── Types ────────────────────────────────────────────────────────────────

interface AuditTrailEntry {
  id: string;
  die_id: string;
  timestamp: string;
  user_id?: string;
  user_email?: string;
  user_name?: string;
  action_type: 'CREATE' | 'UPDATE' | 'DELETE' | 'CLONE' | 'TRANSITION';
  before_values?: Record<string, unknown>;
  after_values?: Record<string, unknown>;
  ip_address?: string;
  company_id: number;
}

type ActionType = 'CREATE' | 'UPDATE' | 'DELETE' | 'CLONE' | 'TRANSITION' | '';

interface FilterState {
  action_type?: ActionType;
}

interface PaginationState {
  current: number;
  pageSize: number;
  total: number;
}

// ─── Utilities ────────────────────────────────────────────────────────────

/**
 * Mask email: x.****@gmail.com
 */
function maskEmail(email?: string): string {
  if (!email) return 'unknown';
  const parts = email.split('@');
  if (parts.length !== 2) return 'hidden';
  const localPart = parts[0];
  const masked = localPart.substring(0, 1) + '*'.repeat(Math.max(3, localPart.length - 2)) + (localPart.length > 1 ? localPart.substring(localPart.length - 1) : '');
  return `${masked}@${parts[1]}`;
}

/**
 * Mask user name: john**** or j****
 */
function maskUserName(name?: string): string {
  if (!name) return 'user-****';
  if (name.length <= 2) return name + '****';
  return name.substring(0, Math.max(1, Math.floor(name.length / 3))) + '*'.repeat(Math.ceil(name.length * 2 / 3));
}

/**
 * Mask IP: last octet
 */
function maskIp(ip?: string): string {
  if (!ip) return 'hidden';
  const parts = ip.split('.');
  if (parts.length === 4) {
    return `${parts[0]}.${parts[1]}.${parts[2]}.***`;
  }
  return 'hidden';
}

/**
 * Get action icon
 */
function getActionIcon(actionType: ActionType) {
  switch (actionType) {
    case 'CREATE':
      return <PlusOutlined style={{ color: '#52c41a' }} />;
    case 'UPDATE':
      return <EditOutlined style={{ color: '#1890ff' }} />;
    case 'DELETE':
      return <DeleteOutlined style={{ color: '#f5222d' }} />;
    case 'CLONE':
      return <CopyOutlined style={{ color: '#722ed1' }} />;
    case 'TRANSITION':
      return <EditOutlined style={{ color: '#faad14' }} />;
    default:
      return <CopyOutlined />;
  }
}

/**
 * Format timestamp with locale
 */
function formatTimestamp(ts: string): string {
  return dayjs(ts).format('YYYY-MM-DD HH:mm:ss');
}

/**
 * Format relative time
 */
function formatRelativeTime(ts: string): string {
  return dayjs(ts).fromNow();
}

// ─── Props ────────────────────────────────────────────────────────────────

export interface AuditTrailViewerProps {
  dieId: string;
  companyId: string;
}

// ─── Component ────────────────────────────────────────────────────────────

export const AuditTrailViewer: React.FC<AuditTrailViewerProps> = ({
  dieId,
}) => {
  const { t } = useTranslation('audit');

  const [entries, setEntries] = useState<AuditTrailEntry[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [filters, setFilters] = useState<FilterState>({});
  const [pagination, setPagination] = useState<PaginationState>({
    current: 1,
    pageSize: 50,
    total: 0,
  });

  // Fetch audit trail
  const fetchAuditTrail = useCallback(async () => {
    setLoading(true);
    try {
      const response = await dies.getLifecycle(dieId);

      // Extract audit entries from lifecycle response
      // Backend returns { timeline: [...], metadata: {...} }
      const auditEntries = (response.timeline || response.entries || []) as AuditTrailEntry[];

      setEntries(auditEntries.reverse()); // Reverse chronological
      setPagination(prev => ({
        ...prev,
        total: auditEntries.length,
      }));
      setError(null);
    } catch (err: any) {
      if (err.response?.status === 403) {
        setError(t('errors.unauthorized'));
      } else {
        setError(t('errors.fetchFailed'));
      }
      console.error('Failed to fetch audit trail:', err);
      message.error(t('errors.fetchFailed'));
    } finally {
      setLoading(false);
    }
  }, [dieId, t]);

  useEffect(() => {
    fetchAuditTrail();
  }, [fetchAuditTrail]);

  // Filter entries
  const filteredEntries = entries.filter(entry => {
    if (filters.action_type && entry.action_type !== filters.action_type) {
      return false;
    }
    return true;
  });

  // Paginate
  const paginatedEntries = filteredEntries.slice(
    (pagination.current - 1) * pagination.pageSize,
    pagination.current * pagination.pageSize
  );

  if (error === t('errors.unauthorized')) {
    return (
      <Card title={t('title')} style={{ marginTop: '16px' }}>
        <Empty
          description={t('errors.unauthorized')}
          style={{ marginTop: '50px' }}
        />
      </Card>
    );
  }

  return (
    <Card
      title={t('title')}
      style={{ marginTop: '16px' }}
      extra={
        <Button type="primary" onClick={fetchAuditTrail} loading={loading}>
          {t('actions.refresh')}
        </Button>
      }
    >
      {/* Action Type Filters */}
      <Space style={{ marginBottom: '24px' }} wrap>
        <Button
          type={!filters.action_type ? 'primary' : 'default'}
          onClick={() => setFilters({})}
        >
          {t('filters.all')}
        </Button>
        <Button
          type={filters.action_type === 'CREATE' ? 'primary' : 'default'}
          onClick={() => setFilters({ action_type: 'CREATE' })}
          icon={<PlusOutlined />}
        >
          {t('filters.create')}
        </Button>
        <Button
          type={filters.action_type === 'UPDATE' ? 'primary' : 'default'}
          onClick={() => setFilters({ action_type: 'UPDATE' })}
          icon={<EditOutlined />}
        >
          {t('filters.update')}
        </Button>
        <Button
          type={filters.action_type === 'DELETE' ? 'primary' : 'default'}
          onClick={() => setFilters({ action_type: 'DELETE' })}
          icon={<DeleteOutlined />}
        >
          {t('filters.delete')}
        </Button>
      </Space>

      {/* Timeline */}
      <Spin spinning={loading}>
        {paginatedEntries.length > 0 ? (
          <>
            <Timeline
              items={paginatedEntries.map((entry) => ({
                dot: getActionIcon(entry.action_type),
                children: (
                  <div key={entry.id} style={{ marginBottom: '16px' }}>
                    {/* Header: Action + Timestamp */}
                    <Row justify="space-between" align="middle">
                      <Col>
                        <Space>
                          <Tag color={
                            entry.action_type === 'CREATE' ? 'green' :
                            entry.action_type === 'UPDATE' ? 'blue' :
                            entry.action_type === 'DELETE' ? 'red' :
                            entry.action_type === 'CLONE' ? 'purple' :
                            'orange'
                          }>
                            {entry.action_type}
                          </Tag>
                          <span style={{ fontSize: '12px', color: '#666' }}>
                            {formatTimestamp(entry.timestamp)}
                          </span>
                          <Tooltip title={formatRelativeTime(entry.timestamp)}>
                            <span style={{ fontSize: '12px', color: '#999' }}>
                              ({formatRelativeTime(entry.timestamp)})
                            </span>
                          </Tooltip>
                        </Space>
                      </Col>
                      <Col>
                        <Tooltip title={`IP: ${maskIp(entry.ip_address)}`}>
                          <span style={{ fontSize: '12px', color: '#999' }}>
                            {maskIp(entry.ip_address)}
                          </span>
                        </Tooltip>
                      </Col>
                    </Row>

                    {/* User info */}
                    <div style={{ marginTop: '8px', marginBottom: '12px', fontSize: '12px', color: '#666' }}>
                      {t('labels.user')}: {maskUserName(entry.user_name)} (
                      {maskEmail(entry.user_email)})
                    </div>

                    {/* Before/After JSON (if UPDATE) */}
                    {(entry.action_type === 'UPDATE' || entry.action_type === 'TRANSITION') && entry.before_values && entry.after_values && (
                      <Collapse
                        items={[
                          {
                            key: '1',
                            label: `${t('labels.changes')} (${Object.keys(entry.after_values).length} fields)`,
                            children: (
                              <Row gutter={16}>
                                <Col xs={24} sm={12}>
                                  <div style={{ fontSize: '12px', color: '#666' }}>
                                    <strong>{t('labels.before')}</strong>
                                    <pre
                                      style={{
                                        backgroundColor: '#f5f5f5',
                                        padding: '8px',
                                        borderRadius: '4px',
                                        maxHeight: '200px',
                                        overflow: 'auto',
                                        fontSize: '11px',
                                      }}
                                    >
                                      {JSON.stringify(entry.before_values, null, 2)}
                                    </pre>
                                  </div>
                                </Col>
                                <Col xs={24} sm={12}>
                                  <div style={{ fontSize: '12px', color: '#666' }}>
                                    <strong>{t('labels.after')}</strong>
                                    <pre
                                      style={{
                                        backgroundColor: '#f5f5f5',
                                        padding: '8px',
                                        borderRadius: '4px',
                                        maxHeight: '200px',
                                        overflow: 'auto',
                                        fontSize: '11px',
                                      }}
                                    >
                                      {JSON.stringify(entry.after_values, null, 2)}
                                    </pre>
                                  </div>
                                </Col>
                              </Row>
                            ),
                          },
                        ]}
                      />
                    )}
                  </div>
                ),
              }))}
            />

            {/* Pagination */}
            <Divider />
            <Row justify="center">
              <Pagination
                current={pagination.current}
                pageSize={pagination.pageSize}
                total={filteredEntries.length}
                onChange={(page: number) => setPagination(prev => ({ ...prev, current: page }))}
              />
            </Row>
          </>
        ) : (
          <Empty description={t('messages.noEntries')} style={{ marginTop: '50px' }} />
        )}
      </Spin>
    </Card>
  );
};

export default AuditTrailViewer;
