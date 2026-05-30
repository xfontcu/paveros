/**
 * RrhhChrTab - CHR Individual (Coste Hora Real por Operario)
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { DollarSign, Pencil, Check, X } from 'lucide-react'
import { clsx } from 'clsx'
import { useGctCet, useUpdateFormacion } from '../../hooks/useApi'

export default function RrhhChrTab() {
  const { t } = useTranslation()
  const { data: cet = [], isLoading } = useGctCet()
  const updateFormacion = useUpdateFormacion()
  const [editId, setEditId] = useState<string | null>(null)
  const [editValue, setEditValue] = useState('')

  const isRbac = (v: unknown) => typeof v === 'string' && (v as string).includes('RBAC')

  function startEdit(row: { gct_personal_id: string; coste_formacion_anual: unknown }) {
    setEditId(row.gct_personal_id)
    setEditValue(isRbac(row.coste_formacion_anual) ? '' : String(row.coste_formacion_anual ?? 0))
  }

  function cancelEdit() {
    setEditId(null)
    setEditValue('')
  }

  function saveEdit(gctId: string) {
    const coste = parseFloat(editValue)
    if (isNaN(coste) || coste < 0) return
    updateFormacion.mutate({ gctId, coste }, {
      onSuccess: () => { setEditId(null); setEditValue('') },
    })
  }

  type CetRow = {
    gct_personal_id: string; nombre_completo: string; employee_code: string;
    es_directo: boolean; salario_bruto_anual: string; seguridad_social_empresa: string;
    coste_formacion_anual: string; cet_anual: string; chr_individual: string;
  }

  return (
    <Card title={t('rrhhTabs.chrTitle')}>
      <p className="text-xs text-gray-500 dark:text-gray-400 mb-4">
        {t('rrhhTabs.chrDescription')}
      </p>
      {isLoading ? (
        <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
      ) : (cet as CetRow[]).length === 0 ? (
        <div className="text-center py-12 text-gray-300">
          <DollarSign size={40} className="mx-auto mb-3 opacity-50" />
          <p className="text-sm">{t('rrhhTabs.noGctData')}</p>
        </div>
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-100 bg-gray-50/50">
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('rrhhTabs.collaborator')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('common.type')}</th>
                <th className="text-right px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.grossSalary')}</th>
                <th className="text-right px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.ssCompany')}</th>
                <th className="text-right px-3 py-3 font-semibold text-gray-600 text-paver-blue">{t('rrhhTabs.trainingYear')}</th>
                <th className="text-right px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.cetAnnual')}</th>
                <th className="text-right px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.chrEurH')}</th>
                <th className="text-center px-3 py-3"></th>
              </tr>
            </thead>
            <tbody>
              {(cet as CetRow[]).map((row) => {
                const rbac = isRbac(row.chr_individual)
                const isEditing = editId === row.gct_personal_id
                return (
                  <tr key={row.gct_personal_id} className="border-b border-gray-50 hover:bg-gray-50/50">
                    <td className="px-4 py-3">
                      <p className="font-medium text-gray-800">{row.nombre_completo}</p>
                      <p className="text-xs text-gray-500 dark:text-gray-400">{row.employee_code}</p>
                    </td>
                    <td className="px-3 py-3 text-center">
                      <span className={clsx('px-2 py-0.5 rounded text-xs font-medium',
                        row.es_directo ? 'bg-blue-50 text-blue-700' : 'bg-purple-50 text-purple-700'
                      )}>
                        {row.es_directo ? t('rrhhTabs.direct') : t('rrhhTabs.indirect')}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-right font-mono text-gray-700">
                      {rbac ? <span className="text-gray-300 text-xs">***</span> : `${parseFloat(row.salario_bruto_anual).toLocaleString('es-ES', { minimumFractionDigits: 0 })} EUR`}
                    </td>
                    <td className="px-3 py-3 text-right font-mono text-gray-600 dark:text-gray-300">
                      {rbac ? <span className="text-gray-300 text-xs">***</span> : `${parseFloat(row.seguridad_social_empresa).toLocaleString('es-ES', { minimumFractionDigits: 0 })} EUR`}
                    </td>
                    <td className="px-3 py-3 text-right">
                      {rbac ? (
                        <span className="text-gray-300 text-xs">***</span>
                      ) : isEditing ? (
                        <div className="flex items-center justify-end gap-1">
                          <input
                            type="number"
                            min="0"
                            step="100"
                            value={editValue}
                            onChange={e => setEditValue(e.target.value)}
                            className="w-24 px-2 py-1 border border-paver-blue rounded text-right text-sm focus:outline-none"
                            autoFocus
                          />
                          <button onClick={() => saveEdit(row.gct_personal_id)} className="p-1 text-green-600 hover:bg-green-50 rounded" disabled={updateFormacion.isPending} aria-label={t('common.confirm')}>
                            <Check size={14} />
                          </button>
                          <button onClick={cancelEdit} className="p-1 text-red-400 hover:bg-red-50 rounded" aria-label={t('common.cancel')}>
                            <X size={14} />
                          </button>
                        </div>
                      ) : (
                        <span className={clsx('font-mono', parseFloat(row.coste_formacion_anual) > 0 ? 'text-paver-blue font-semibold' : 'text-gray-500 dark:text-gray-400')}>
                          {parseFloat(row.coste_formacion_anual) > 0
                            ? `${parseFloat(row.coste_formacion_anual).toLocaleString('es-ES', { minimumFractionDigits: 0 })} EUR`
                            : '\u2014'}
                        </span>
                      )}
                    </td>
                    <td className="px-3 py-3 text-right font-mono text-gray-700">
                      {rbac ? <span className="text-gray-300 text-xs">***</span> : `${parseFloat(row.cet_anual).toLocaleString('es-ES', { minimumFractionDigits: 0 })} EUR`}
                    </td>
                    <td className="px-3 py-3 text-right">
                      {rbac ? (
                        <span className="text-gray-300 text-xs">***</span>
                      ) : (
                        <span className="font-bold text-paver-gold font-mono">
                          {parseFloat(row.chr_individual).toFixed(2)} EUR/h
                        </span>
                      )}
                    </td>
                    <td className="px-3 py-3 text-center">
                      {!rbac && !isEditing && (
                        <button onClick={() => startEdit(row)} className="p-1.5 hover:bg-gray-100 rounded-lg text-gray-500 dark:text-gray-400 hover:text-paver-blue">
                          <Pencil size={14} />
                        </button>
                      )}
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      )}
    </Card>
  )
}
