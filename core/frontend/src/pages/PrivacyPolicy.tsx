import { useTranslation } from 'react-i18next'
import { Shield, Users, Calendar, Lock, Phone, FileText, Download } from 'lucide-react'
import { Card } from '../components/ui'

export default function PrivacyPolicy() {
  const { t } = useTranslation()

  const sections = [
    {
      id: 'data-controller',
      titleKey: 'privacy.controller.title',
      icon: Shield,
      contentKey: 'privacy.controller.content'
    },
    { id: 'data-categories', titleKey: 'privacy.categories.title', icon: FileText, itemsKey: 'privacy.categories.items' },
    { id: 'legal-basis', titleKey: 'privacy.legalBasis.title', icon: Lock, itemsKey: 'privacy.legalBasis.items' },
    { id: 'retention-periods', titleKey: 'privacy.retention.title', icon: Calendar, itemsKey: 'privacy.retention.items' },
    { id: 'recipients', titleKey: 'privacy.recipients.title', icon: Users, itemsKey: 'privacy.recipients.items' },
    { id: 'your-rights', titleKey: 'privacy.rights.title', icon: Phone, itemsKey: 'privacy.rights.items' }
  ]

  return (
    <div className="max-w-4xl mx-auto py-8 px-4">
      <div className="mb-8">
        <h1 className="text-4xl font-bold text-gray-900 mb-2">
          {t('privacy.title')}
        </h1>
        <p className="text-gray-600">
          {t('privacy.subtitle')} • {t('privacy.gdprCompliant')}
        </p>
        <p className="text-sm text-gray-600 mt-4">
          {t('privacy.lastUpdated')}: 2026-06-27
        </p>
      </div>

      <div className="space-y-6">
        {sections.map((section: any) => {
          const Icon = section.icon
          const content = section.contentKey ? t(section.contentKey) : null
          const itemsData = section.itemsKey ? t(section.itemsKey, { returnObjects: true }) : []

          return (
            <Card key={section.id} className="overflow-hidden">
              <div className="flex items-center gap-3 mb-4 p-6 bg-gradient-to-r from-blue-50 to-indigo-50 border-b">
                <Icon className="text-blue-600" size={24} aria-hidden="true" />
                <h2 className="text-2xl font-bold text-gray-900">
                  {t(section.titleKey)}
                </h2>
              </div>

              <div className="p-6">
                {content && (
                  <div className="whitespace-pre-line text-gray-700 font-mono text-sm mb-4">
                    {content}
                  </div>
                )}

                {Array.isArray(itemsData) && itemsData.length > 0 && (
                  <ul className="space-y-2">
                    {(itemsData as string[]).map((item: string, idx: number) => (
                      <li key={idx} className="flex items-start gap-2">
                        <span className="text-blue-600 mt-1">•</span>
                        <span className="text-gray-700">{item}</span>
                      </li>
                    ))}
                  </ul>
                )}
              </div>
            </Card>
          )
        })}
      </div>

      {/* Contact & Rights Request */}
      <Card className="mt-8 bg-gradient-to-r from-indigo-50 to-blue-50">
        <div className="p-6">
          <h2 className="text-xl font-bold text-gray-900 mb-4 flex items-center gap-2">
            <FileText size={20} aria-hidden="true" />
            {t('privacy.requestRights')}
          </h2>
          <p className="text-gray-700 mb-4">
            {t('privacy.requestRightsDescription')}
          </p>
          <div className="space-y-2">
            <p className="text-sm">
              <strong>{t('privacy.dpo')}:</strong>{' '}
              <a href="mailto:dpo@paver.es" className="text-blue-600 hover:underline">
                dpo@paver.es
              </a>
            </p>
            <p className="text-sm">
              <strong>{t('privacy.legal')}:</strong>{' '}
              <a href="mailto:legal@paver.es" className="text-blue-600 hover:underline">
                legal@paver.es
              </a>
            </p>
          </div>
        </div>
      </Card>

      {/* Download PDF */}
      <div className="mt-8 flex justify-center">
        <button
          type="button"
          onClick={() => alert(t('privacy.pdfComingSoon'))}
          className="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
        >
          <Download size={18} aria-hidden="true" />
          {t('privacy.downloadPDF')}
        </button>
      </div>
    </div>
  )
}
