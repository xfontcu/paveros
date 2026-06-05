/**
 * STTAudioDetail - PaverOS V710
 *
 * Descriptions antd con el detalle del audio + acciones (back, delete con confirm).
 * Si processing_status PENDING/PROCESSING: polling cada 5s hasta DONE/FAILED.
 */
import { useEffect, useState, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Card, Descriptions, Tag, Button, Space, Spin, Alert, Modal, Typography,
  message, Empty,
} from 'antd'
import {
  ArrowLeftOutlined, DeleteOutlined, ReloadOutlined,
} from '@ant-design/icons'
import {
  getAudio, deleteAudio,
  type STTAudioDetail as STTAudioDetailType,
  type STTProcessingStatus,
} from '../../api/stt'

const { Text, Paragraph } = Typography

const STATUS_COLORS: Record<STTProcessingStatus, string> = {
  PENDING: 'default',
  PROCESSING: 'processing',
  DONE: 'success',
  FAILED: 'error',
  RETRY: 'warning',
  DELETED: 'default',
}

interface STTAudioDetailProps {
  audioId: number
  onBack?: () => void
  onDeleted?: () => void
}

export default function STTAudioDetail({ audioId, onBack, onDeleted }: STTAudioDetailProps) {
  const { t } = useTranslation()
  const [data, setData] = useState<STTAudioDetailType | null>(null)
  const [loading, setLoading] = useState(false)
  const [notFound, setNotFound] = useState(false)
  const [deleting, setDeleting] = useState(false)

  const fetchData = useCallback(async () => {
    setLoading(true)
    setNotFound(false)
    try {
      const detail = await getAudio(audioId)
      setData(detail)
    } catch (e) {
      const err = e as { response?: { status?: number } }
      if (err.response?.status === 404) {
        setNotFound(true)
      } else {
        message.error(t('stt.errors.upload_failed'))
      }
    } finally {
      setLoading(false)
    }
  }, [audioId, t])

  useEffect(() => {
    void fetchData()
  }, [fetchData])

  // Polling 5s mientras esta PENDING o PROCESSING.
  useEffect(() => {
    if (!data) return
    const inProgress = data.processing_status === 'PENDING' || data.processing_status === 'PROCESSING'
    if (!inProgress) return

    const interval = setInterval(() => {
      void fetchData()
    }, 5000)
    return () => clearInterval(interval)
  }, [data, fetchData])

  function confirmDelete() {
    Modal.confirm({
      title: t('stt.detail.delete'),
      content: t('stt.detail.confirm_delete'),
      okText: t('stt.detail.delete'),
      okType: 'danger',
      cancelText: t('stt.detail.back'),
      onOk: async () => {
        setDeleting(true)
        try {
          await deleteAudio(audioId)
          message.success(t('stt.detail.delete') + ' OK')
          onDeleted?.()
        } catch (e) {
          const err = e as { message?: string }
          message.error(err.message || 'Delete failed')
        } finally {
          setDeleting(false)
        }
      },
    })
  }

  if (notFound) {
    return (
      <Card>
        <Empty description={t('stt.errors.not_found')}>
          {onBack && (
            <Button icon={<ArrowLeftOutlined />} onClick={onBack}>
              {t('stt.detail.back')}
            </Button>
          )}
        </Empty>
      </Card>
    )
  }

  if (loading && !data) {
    return (
      <Card>
        <Space direction="vertical" align="center" style={{ width: '100%', padding: 40 }}>
          <Spin size="large" />
          <Text type="secondary">{t('stt.list.loading')}</Text>
        </Space>
      </Card>
    )
  }

  if (!data) {
    return <Card><Empty /></Card>
  }

  const inProgress =
    data.processing_status === 'PENDING' || data.processing_status === 'PROCESSING'

  const confidenceStr = (() => {
    if (data.confidence == null) return '-'
    const n = typeof data.confidence === 'string' ? parseFloat(data.confidence) : data.confidence
    return Number.isFinite(n) ? `${(n * 100).toFixed(2)}%` : '-'
  })()

  return (
    <Card
      title={
        <Space>
          {onBack && (
            <Button
              icon={<ArrowLeftOutlined />}
              type="link"
              onClick={onBack}
              data-testid="stt-detail-back"
            >
              {t('stt.detail.back')}
            </Button>
          )}
          <span>{t('stt.detail.title')}</span>
          <Text code>{data.smart_code}</Text>
        </Space>
      }
      extra={
        <Space>
          <Button
            icon={<ReloadOutlined />}
            onClick={() => void fetchData()}
            loading={loading}
            data-testid="stt-detail-refresh"
          />
          <Button
            icon={<DeleteOutlined />}
            danger
            onClick={confirmDelete}
            loading={deleting}
            data-testid="stt-detail-delete"
          >
            {t('stt.detail.delete')}
          </Button>
        </Space>
      }
    >
      <Space direction="vertical" size="middle" style={{ width: '100%' }}>
        {inProgress && (
          <Alert
            type="info"
            showIcon
            icon={<Spin size="small" />}
            message={t(`stt.status.${data.processing_status}`)}
            description={t('stt.upload.queued')}
            data-testid="stt-detail-spinner"
          />
        )}

        {data.processing_status === 'FAILED' && data.error_message && (
          <Alert
            type="error"
            showIcon
            message={t('stt.status.FAILED')}
            description={data.error_message}
          />
        )}

        <Descriptions
          bordered
          column={{ xs: 1, sm: 2, md: 2 }}
          size="middle"
          data-testid="stt-detail-descriptions"
        >
          <Descriptions.Item label={t('stt.detail.smart_code')}>
            <Text code>{data.smart_code}</Text>
          </Descriptions.Item>
          <Descriptions.Item label="Status">
            <Tag color={STATUS_COLORS[data.processing_status]}>
              {t(`stt.status.${data.processing_status}`)}
            </Tag>
          </Descriptions.Item>
          <Descriptions.Item label={t('stt.detail.recorded_at')}>
            {data.recorded_at ? new Date(data.recorded_at).toLocaleString() : '-'}
          </Descriptions.Item>
          <Descriptions.Item label={t('stt.detail.language')}>
            {data.language || '-'}
          </Descriptions.Item>
          <Descriptions.Item label={t('stt.detail.duration')}>
            {data.duration_ms != null ? `${data.duration_ms} ms` : '-'}
          </Descriptions.Item>
          <Descriptions.Item label={t('stt.detail.confidence')}>
            {confidenceStr}
          </Descriptions.Item>
          <Descriptions.Item label="Format">
            {data.audio_format || '-'}
          </Descriptions.Item>
          <Descriptions.Item label="Sample rate">
            {data.sample_rate != null ? `${data.sample_rate} Hz` : '-'}
          </Descriptions.Item>
          <Descriptions.Item label={t('stt.detail.transcript')} span={2}>
            {data.transcript ? (
              <Paragraph
                copyable
                style={{ marginBottom: 0, whiteSpace: 'pre-wrap' }}
                data-testid="stt-detail-transcript"
              >
                {data.transcript}
              </Paragraph>
            ) : (
              <Text type="secondary">—</Text>
            )}
          </Descriptions.Item>
        </Descriptions>
      </Space>
    </Card>
  )
}
