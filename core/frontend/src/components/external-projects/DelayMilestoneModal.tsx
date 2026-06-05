/**
 * DelayMilestoneModal — Zero-Typing modal para retrasar un hito externo.
 *
 * Sustituye window.prompt (deuda Concilio). Cumple:
 *   - CONSTITUCION §Zero-Typing: operarios nunca escriben texto libre.
 *   - Dropdown motivos driven-by-API (master.milestone_delay_reasons V658).
 *   - EmptyDropdownNotice si la lista esta vacia.
 *   - i18n 4 idiomas.
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import Modal from '../ui/Modal'
import { Button } from '../ui'
import { EmptyDropdownNotice } from '../ui/EmptyDropdownNotice'
import { useMilestoneDelayReasons, useDelayMilestone } from '../../hooks/useApi'

interface DelayReasonItem {
  id: number
  code: string
  name: string
  category: string
}

interface Props {
  isOpen: boolean
  onClose: () => void
  projectId: string
  milestoneId: string
  /** ISO date string yyyy-MM-dd (fecha actual del hito, base para +14d) */
  currentDueDate: string
  onSuccess?: () => void
}

function addDays(dateStr: string, days: number): string {
  const base = dateStr ? new Date(dateStr) : new Date()
  if (isNaN(base.getTime())) {
    const fallback = new Date()
    fallback.setDate(fallback.getDate() + days)
    return fallback.toISOString().split('T')[0]
  }
  base.setDate(base.getDate() + days)
  return base.toISOString().split('T')[0]
}

export default function DelayMilestoneModal({
  isOpen,
  onClose,
  projectId,
  milestoneId,
  currentDueDate,
  onSuccess,
}: Props) {
  const { t } = useTranslation()

  const defaultDate = addDays(currentDueDate, 14)

  const [newDueDate, setNewDueDate] = useState<string>(defaultDate)
  const [reasonCode, setReasonCode] = useState<string>('')

  // Reset state when modal opens
  useEffect(() => {
    if (isOpen) {
      setNewDueDate(addDays(currentDueDate, 14))
      setReasonCode('')
    }
  }, [isOpen, currentDueDate])

  const { data: reasonsRaw, isLoading: loadingReasons } = useMilestoneDelayReasons()
  const reasons: DelayReasonItem[] = Array.isArray(reasonsRaw) ? (reasonsRaw as DelayReasonItem[]) : []

  const delayMut = useDelayMilestone()

  const canConfirm = newDueDate.length > 0 && reasonCode.length > 0

  function handleConfirm() {
    if (!canConfirm) return
    delayMut.mutate(
      { projectId, milestoneId, newDueDate, reason: reasonCode },
      {
        onSuccess: () => {
          onSuccess?.()
          onClose()
        },
      },
    )
  }

  const footer = (
    <div className="flex justify-end gap-3">
      <Button variant="ghost" onClick={onClose} disabled={delayMut.isPending}>
        {t('common.cancel')}
      </Button>
      <Button
        variant="danger"
        onClick={handleConfirm}
        disabled={!canConfirm}
        loading={delayMut.isPending}
      >
        {t('delayMilestoneModal.confirm')}
      </Button>
    </div>
  )

  return (
    <Modal
      isOpen={isOpen}
      onClose={onClose}
      title={t('delayMilestoneModal.title')}
      footer={footer}
      size="sm"
    >
      <div className="space-y-4">
        {/* Campo 1: nueva fecha */}
        <div>
          <label className="block text-sm font-medium text-corp-charcoal dark:text-dark-text mb-1">
            {t('delayMilestoneModal.newDueDate')}
          </label>
          <input
            type="date"
            value={newDueDate}
            onChange={(e) => setNewDueDate(e.target.value)}
            min={new Date().toISOString().split('T')[0]}
            className="w-full rounded-md border border-corp-pale dark:border-dark-border bg-white dark:bg-dark-elevated text-corp-charcoal dark:text-dark-text px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
          />
        </div>

        {/* Campo 2: motivo (Zero-Typing dropdown) */}
        <div>
          <label className="block text-sm font-medium text-corp-charcoal dark:text-dark-text mb-1">
            {t('delayMilestoneModal.reason')}
          </label>
          {loadingReasons ? (
            <div className="text-sm text-gray-400 py-2">{t('common.loading', 'Cargando...')}</div>
          ) : reasons.length === 0 ? (
            <EmptyDropdownNotice
              entity={t('delayMilestoneModal.selectReason')}
              masterPath="/admin/milestone-delay-reasons"
            />
          ) : (
            <select
              value={reasonCode}
              onChange={(e) => setReasonCode(e.target.value)}
              className="w-full rounded-md border border-corp-pale dark:border-dark-border bg-white dark:bg-dark-elevated text-corp-charcoal dark:text-dark-text px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue"
            >
              <option value="">{t('delayMilestoneModal.selectReason')}</option>
              {reasons.map((r) => (
                <option key={r.id} value={r.code}>
                  {r.name}
                </option>
              ))}
            </select>
          )}
        </div>
      </div>
    </Modal>
  )
}
