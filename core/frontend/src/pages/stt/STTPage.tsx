/**
 * STTPage - PaverOS V710
 *
 * Contenedor principal STT (Speech-to-Text). Tabs antd:
 *   Upload | Recent | Detail (cuando hay audio seleccionado)
 *
 * Comparte refreshKey entre Upload (incrementa) y Recent (escucha) para
 * que la lista refleje el nuevo audio sin esperar al polling 10s.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Tabs, Typography, Space } from 'antd'
import {
  UploadOutlined, UnorderedListOutlined, AudioOutlined, SoundOutlined,
} from '@ant-design/icons'
import STTUploadForm from './STTUploadForm'
import STTRecentList from './STTRecentList'
import STTAudioDetail from './STTAudioDetail'

const { Title, Text } = Typography

type ActiveTab = 'upload' | 'recent' | 'detail'

export default function STTPage() {
  const { t } = useTranslation()
  const [activeTab, setActiveTab] = useState<ActiveTab>('upload')
  const [selectedAudioId, setSelectedAudioId] = useState<number | null>(null)
  const [refreshKey, setRefreshKey] = useState(0)

  function handleSelectAudio(audioId: number) {
    setSelectedAudioId(audioId)
    setActiveTab('detail')
  }

  function handleBack() {
    setSelectedAudioId(null)
    setActiveTab('recent')
  }

  function handleDeleted() {
    setSelectedAudioId(null)
    setRefreshKey((k) => k + 1)
    setActiveTab('recent')
  }

  const items = [
    {
      key: 'upload',
      label: (
        <Space>
          <UploadOutlined />
          {t('stt.upload.title')}
        </Space>
      ),
      children: (
        <STTUploadForm
          onUploaded={() => {
            setRefreshKey((k) => k + 1)
            setActiveTab('recent')
          }}
        />
      ),
    },
    {
      key: 'recent',
      label: (
        <Space>
          <UnorderedListOutlined />
          {t('stt.list.title')}
        </Space>
      ),
      children: (
        <STTRecentList refreshKey={refreshKey} onSelectAudio={handleSelectAudio} />
      ),
    },
    ...(selectedAudioId != null
      ? [
          {
            key: 'detail',
            label: (
              <Space>
                <AudioOutlined />
                {t('stt.detail.title')}
              </Space>
            ),
            children: (
              <STTAudioDetail
                audioId={selectedAudioId}
                onBack={handleBack}
                onDeleted={handleDeleted}
              />
            ),
          },
        ]
      : []),
  ]

  return (
    <div className="p-4 md:p-6 max-w-6xl mx-auto" data-testid="stt-page">
      <Space direction="vertical" size="middle" style={{ width: '100%' }}>
        <div>
          <Title level={2} style={{ margin: 0 }}>
            <SoundOutlined /> {t('stt.title')}
          </Title>
          <Text type="secondary">{t('stt.subtitle')}</Text>
        </div>

        <Tabs
          activeKey={activeTab}
          onChange={(k: any) => setActiveTab(k as ActiveTab)}
          items={items}
          data-testid="stt-tabs"
        />
      </Space>
    </div>
  )
}
