/**
 * STTRecentList - PaverOS V710
 *
 * Tabla antd con audios recientes (smart_code, recorded_at, status, transcript,
 * confidence, acciones). Filter por status + auto-refresh cada 10s si hay
 * PENDING/PROCESSING visibles. Paginacion 20.
 */
import { useState, useEffect, useMemo, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Card, Table, Tag, Button, Select, Space, Tooltip, Typography, Popconfirm,
  message, Empty,
} from 'antd'
import type { ColumnsType } from 'antd/es/table'
import {
  ReloadOutlined, EyeOutlined, DeleteOutlined, FilterOutlined,
} from '@ant-design/icons'
import {
  getRecent, deleteAudio,
  type STTRecentItem, type STTProcessingStatus,
} from '../../api/stt'

const { Text } = Typography

const STATUS_COLORS: Record<STTProcessingStatus, string> = {
  PENDING: 'default',
  PROCESSING: 'processing',
  DONE: 'success',
  FAILED: 'error',
  RETRY: 'warning',
  DELETED: 'default',
}

const STATUS_FILTERS: STTProcessingStatus[] = [
  'PENDING', 'PROCESSING', 'DONE', 'FAILED', 'RETRY',
]

interface STTRecentListProps {
  onSelectAudio?: (audioId: number) => void
  /** Trigger externo para refrescar (cuando llega un upload nuevo). */
  refreshKey?: number
}

export default function STTRecentList({ onSelectAudio, refreshKey = 0 }: STTRecentListProps) {
  const { t } = useTranslation()
  const [items, setItems] = useState<STTRecentItem[]>([])
  const [loading, setLoading] = useState(false)
  const [statusFilter, setStatusFilter] = useState<STTProcessingStatus | undefined>(undefined)

  const fetchItems = useCallback(async () => {
    setLoading(true)
    try {
      const data = await getRecent(50, statusFilter)
      setItems(data)
    } catch (e) {
      const err = e as { message?: string }
      message.error(err.message || 'Error fetching audios')
    } finally {
      setLoading(false)
    }
  }, [statusFilter])

  // Initial + refresh externos (uploads)
  useEffect(() => {
    void fetchItems()
  }, [fetchItems, refreshKey])

  // Auto-refresh polling: si hay PENDING o PROCESSING visibles, refrescar cada 10s.
  const hasActive = useMemo(
    () => items.some((i) => i.processing_status === 'PENDING' || i.processing_status === 'PROCESSING'),
    [items]
  )

  useEffect(() => {
    if (!hasActive) return
    const interval = setInterval(() => {
      void fetchItems()
    }, 10000)
    return () => clearInterval(interval)
  }, [hasActive, fetchItems])

  async function handleDelete(audioId: number) {
    try {
      await deleteAudio(audioId)
      message.success(t('stt.detail.delete') + ' OK')
      void fetchItems()
    } catch (e) {
      const err = e as { message?: string }
      message.error(err.message || 'Delete failed')
    }
  }

  const columns: ColumnsType<STTRecentItem> = [
    {
      title: t('stt.detail.smart_code'),
      dataIndex: 'smart_code',
      key: 'smart_code',
      width: 180,
      render: (code: string) => <Text code>{code}</Text>,
    },
    {
      title: t('stt.detail.recorded_at'),
      dataIndex: 'recorded_at',
      key: 'recorded_at',
      width: 180,
      render: (ts: string) => (ts ? new Date(ts).toLocaleString() : '-'),
      sorter: (a, b) =>
        new Date(a.recorded_at).getTime() - new Date(b.recorded_at).getTime(),
      defaultSortOrder: 'descend',
    },
    {
      title: 'Status',
      dataIndex: 'processing_status',
      key: 'processing_status',
      width: 130,
      render: (status: STTProcessingStatus) => (
        <Tag color={STATUS_COLORS[status]}>{t(`stt.status.${status}`)}</Tag>
      ),
    },
    {
      title: t('stt.detail.transcript'),
      dataIndex: 'transcript',
      key: 'transcript',
      ellipsis: true,
      render: (text: string | null) => text || <Text type="secondary">—</Text>,
    },
    {
      title: t('stt.detail.confidence'),
      dataIndex: 'confidence',
      key: 'confidence',
      width: 110,
      render: (val: number | string | null) => {
        if (val == null) return '-'
        const n = typeof val === 'string' ? parseFloat(val) : val
        return Number.isFinite(n) ? `${(n * 100).toFixed(1)}%` : '-'
      },
    },
    {
      title: '',
      key: 'actions',
      width: 130,
      render: (_: unknown, record: STTRecentItem) => (
        <Space>
          <Tooltip title={t('stt.detail.title')}>
            <Button
              icon={<EyeOutlined />}
              size="small"
              onClick={() => onSelectAudio?.(record.audio_id)}
              data-testid={`stt-row-view-${record.audio_id}`}
            />
          </Tooltip>
          <Popconfirm
            title={t('stt.detail.confirm_delete')}
            okText={t('stt.detail.delete')}
            cancelText={t('stt.detail.back')}
            onConfirm={() => handleDelete(record.audio_id)}
          >
            <Button
              icon={<DeleteOutlined />}
              size="small"
              danger
              data-testid={`stt-row-delete-${record.audio_id}`}
            />
          </Popconfirm>
        </Space>
      ),
    },
  ]

  return (
    <Card
      title={t('stt.list.title')}
      extra={
        <Space>
          <FilterOutlined />
          <Select
            allowClear
            placeholder={t('stt.list.filter_status')}
            style={{ width: 180 }}
            value={statusFilter}
            onChange={(v: any) => setStatusFilter(v)}
            data-testid="stt-status-filter"
            options={[
              { value: undefined, label: t('stt.list.filter_all') },
              ...STATUS_FILTERS.map((s) => ({
                value: s,
                label: t(`stt.status.${s}`),
              })),
            ]}
          />
          <Button
            icon={<ReloadOutlined />}
            onClick={() => void fetchItems()}
            loading={loading}
            data-testid="stt-refresh-btn"
          />
        </Space>
      }
    >
      <Table<STTRecentItem>
        rowKey="audio_id"
        columns={columns}
        dataSource={items}
        loading={loading}
        pagination={{ pageSize: 20, showSizeChanger: false }}
        locale={{
          emptyText: <Empty description={t('stt.list.empty')} image={Empty.PRESENTED_IMAGE_SIMPLE} />,
        }}
        data-testid="stt-recent-table"
      />
    </Card>
  )
}
