/**
 * STTUploadForm - PaverOS V710
 *
 * Antd Upload drag&drop para subir audios WAV/MP3 hasta 5MB.
 * Validacion cliente (Content-Type + tamano) ANTES de subir.
 * Tras success: muestra smart_code + status PENDING + dispara onUploaded.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Upload, Button, Alert, Progress, Card, Typography, Space, Tag } from 'antd'
import { InboxOutlined, AudioOutlined } from '@ant-design/icons'
import type { UploadProps, UploadFile } from 'antd/es/upload/interface'
import {
  uploadAudio,
  STT_MAX_FILE_SIZE_BYTES,
  STT_VALID_CONTENT_TYPES,
  type STTUploadResponse,
} from '../../api/stt'

const { Dragger } = Upload
const { Text, Paragraph } = Typography

interface STTUploadFormProps {
  onUploaded?: (response: STTUploadResponse) => void
}

interface UploadError {
  status?: number
  message: string
}

export default function STTUploadForm({ onUploaded }: STTUploadFormProps) {
  const { t } = useTranslation()
  const [fileList, setFileList] = useState<UploadFile[]>([])
  const [uploading, setUploading] = useState(false)
  const [progress, setProgress] = useState(0)
  const [lastResult, setLastResult] = useState<STTUploadResponse | null>(null)
  const [error, setError] = useState<UploadError | null>(null)

  /**
   * Validacion cliente PRE-upload.
   * - Content-Type whitelist
   * - tamano <= 5MB
   * Returns true si pasa; false (+ set error) si falla.
   */
  function validateFile(file: File): boolean {
    setError(null)

    if (!STT_VALID_CONTENT_TYPES.includes(file.type as (typeof STT_VALID_CONTENT_TYPES)[number])) {
      setError({ message: t('stt.errors.invalid_format') })
      return false
    }
    if (file.size > STT_MAX_FILE_SIZE_BYTES) {
      setError({ message: t('stt.errors.file_too_large') })
      return false
    }
    if (file.size === 0) {
      setError({ message: t('stt.errors.invalid_format') })
      return false
    }
    return true
  }

  async function handleUpload(file: File) {
    if (!validateFile(file)) {
      return
    }
    setUploading(true)
    setProgress(10)
    setLastResult(null)
    try {
      // Progress es indicativo (no streaming real): 10 -> 60 -> 100.
      const tick = setInterval(() => {
        setProgress((p) => (p < 60 ? p + 10 : p))
      }, 200)
      const response = await uploadAudio(file)
      clearInterval(tick)
      setProgress(100)
      setLastResult(response)
      setFileList([])
      onUploaded?.(response)
    } catch (e) {
      const err = e as { response?: { status?: number; data?: { detail?: string } }; message?: string }
      setError({
        status: err.response?.status,
        message: err.response?.data?.detail || err.message || t('stt.errors.upload_failed'),
      })
      setProgress(0)
    } finally {
      setUploading(false)
    }
  }

  const uploadProps: UploadProps = {
    name: 'file',
    multiple: false,
    fileList,
    accept: '.wav,.mp3,.m4a,audio/wav,audio/mpeg,audio/mp4,audio/x-wav',
    showUploadList: false,
    beforeUpload: (file: any) => {
      // Manejamos el upload manualmente para mostrar progreso/result.
      void handleUpload(file)
      return false // No subir via antd internal handler.
    },
    onChange: (info: any) => setFileList(info.fileList),
    disabled: uploading,
  }

  return (
    <Card title={t('stt.upload.title')}>
      <Space direction="vertical" size="middle" style={{ width: '100%' }}>
        <Dragger {...uploadProps} data-testid="stt-upload-dragger">
          <p className="ant-upload-drag-icon">
            <InboxOutlined />
          </p>
          <p className="ant-upload-text">{t('stt.upload.drop_hint')}</p>
          <p className="ant-upload-hint">{t('stt.upload.supported_formats')}</p>
        </Dragger>

        {uploading && (
          <div data-testid="stt-upload-progress">
            <Progress percent={progress} status="active" />
            <Text type="secondary">{t('stt.upload.uploading')}</Text>
          </div>
        )}

        {error && (
          <Alert
            type="error"
            showIcon
            data-testid="stt-upload-error"
            message={t('stt.errors.upload_failed')}
            description={error.message}
            closable
            onClose={() => setError(null)}
          />
        )}

        {lastResult && (
          <Alert
            type="success"
            showIcon
            data-testid="stt-upload-success"
            message={
              <Space>
                <AudioOutlined />
                <Text strong>{lastResult.smart_code}</Text>
                <Tag color="processing">{t(`stt.status.${lastResult.processing_status}`)}</Tag>
              </Space>
            }
            description={
              <Paragraph style={{ margin: 0 }} type="secondary">
                {t('stt.upload.queued')}
              </Paragraph>
            }
          />
        )}

        <Button
          type="primary"
          icon={<AudioOutlined />}
          disabled={uploading}
          loading={uploading}
          data-testid="stt-upload-button"
          onClick={() => {
            // Trigger del click oculto del dragger (antd no expone API directa).
            const input = document.querySelector<HTMLInputElement>('.ant-upload input[type="file"]')
            input?.click()
          }}
        >
          {uploading ? t('stt.upload.uploading') : t('stt.upload.button')}
        </Button>
      </Space>
    </Card>
  )
}
