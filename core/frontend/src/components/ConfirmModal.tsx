import { useTranslation } from 'react-i18next'
import { AlertCircle, Trash2 } from 'lucide-react'

interface ConfirmModalProps {
  isOpen: boolean
  title: string
  message: string
  isDangerous?: boolean
  confirmText?: string
  cancelText?: string
  onConfirm: () => void
  onCancel: () => void
  isLoading?: boolean
}

export default function ConfirmModal({
  isOpen,
  title,
  message,
  isDangerous = false,
  confirmText,
  cancelText,
  onConfirm,
  onCancel,
  isLoading = false,
}: ConfirmModalProps) {
  const { t } = useTranslation()

  if (!isOpen) return null

  const btnConfirmText = confirmText || t('common.delete')
  const btnCancelText = cancelText || t('common.cancel')

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50 p-4">
      <div className="bg-white rounded-lg shadow-xl max-w-md w-full">
        {/* Header */}
        <div className={`p-6 border-b ${isDangerous ? 'bg-red-50' : 'bg-gray-50'}`}>
          <div className="flex items-start gap-3">
            {isDangerous ? (
              <AlertCircle className="text-red-600 mt-0.5 flex-shrink-0" size={24} />
            ) : (
              <AlertCircle className="text-yellow-600 mt-0.5 flex-shrink-0" size={24} />
            )}
            <div>
              <h2 className={`font-semibold ${isDangerous ? 'text-red-900' : 'text-gray-900'}`}>
                {title}
              </h2>
            </div>
          </div>
        </div>

        {/* Message */}
        <div className="p-6">
          <p className="text-gray-700 text-sm leading-relaxed">{message}</p>

          {isDangerous && (
            <div className="mt-4 p-3 bg-red-50 border border-red-200 rounded text-sm text-red-700">
              ⚠️ {t('common.thisActionCannotBeUndone')}
            </div>
          )}
        </div>

        {/* Actions */}
        <div className="p-6 bg-gray-50 border-t flex gap-3 justify-end rounded-b-lg">
          <button
            onClick={onCancel}
            disabled={isLoading}
            className="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors disabled:opacity-50"
          >
            {btnCancelText}
          </button>
          <button
            onClick={onConfirm}
            disabled={isLoading}
            className={`px-4 py-2 text-sm font-medium text-white rounded-lg transition-colors disabled:opacity-50 flex items-center gap-2 ${
              isDangerous
                ? 'bg-red-600 hover:bg-red-700'
                : 'bg-blue-600 hover:bg-blue-700'
            }`}
          >
            {isLoading ? (
              <>
                <span className="inline-block animate-spin">⚙️</span>
                {t('common.processing')}
              </>
            ) : (
              <>
                {isDangerous && <Trash2 size={16} />}
                {btnConfirmText}
              </>
            )}
          </button>
        </div>
      </div>
    </div>
  )
}
