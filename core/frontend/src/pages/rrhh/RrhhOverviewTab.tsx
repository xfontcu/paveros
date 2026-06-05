/**
 * RrhhOverviewTab - Resumen / Vision Trasversal Multi-Sociedad
 * Con drawer lateral para el perfil del colaborador (Espejo Digital)
 */
import { useEffect, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import {
  Brain, AlertTriangle, CheckCircle, Eye, Shirt, User, Medal, X, Clock, DollarSign,
} from 'lucide-react'
import { clsx } from 'clsx'
import { IluoBadge, iluoRank, StaffMember } from './shared'

interface RrhhOverviewTabProps {
  staff: StaffMember[]
  selectedStaff: string | null
  setSelectedStaff: (id: string | null) => void
  selectedPerson: StaffMember | undefined
  staffIluo: Array<{
    id: string
    skill_name: string
    skill_code: string
    iluo_level: string
    certified_date: string | null
    expiry_date: string | null
  }>
  staffEpis: Array<{
    id: string
    epi_name: string
    norm_iso: string
    size: string | null
    alert_status: string
    expiry_date: string | null
  }>
}

export default function RrhhOverviewTab({
  staff, selectedStaff, setSelectedStaff, selectedPerson, staffIluo, staffEpis,
}: RrhhOverviewTabProps) {
  const { t } = useTranslation()
  const drawerRef = useRef<HTMLDivElement>(null)

  // Close drawer on Escape
  useEffect(() => {
    const handleKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && selectedStaff) setSelectedStaff(null)
    }
    window.addEventListener('keydown', handleKey)
    return () => window.removeEventListener('keydown', handleKey)
  }, [selectedStaff, setSelectedStaff])

  return (
    <>
      {/* Main table - full width */}
      <Card title={t('rrhhTabs.crossCompanyOverview')}>
        <div className="overflow-x-auto -mx-4 sm:mx-0">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-100">
                <th className="text-left py-3 px-3 text-gray-600 dark:text-gray-300 font-medium">{t('rrhhTabs.collaborator')}</th>
                <th className="text-left py-3 px-2 text-gray-600 dark:text-gray-300 font-medium hidden sm:table-cell">{t('common.company')}</th>
                <th className="text-center py-3 px-2 text-gray-600 dark:text-gray-300 font-medium">ILUO</th>
                <th className="text-center py-3 px-2 text-gray-600 dark:text-gray-300 font-medium">PGO</th>
                <th className="text-center py-3 px-2 text-gray-600 dark:text-gray-300 font-medium hidden md:table-cell">EPIs</th>
                <th className="text-center py-3 px-2 text-gray-600 dark:text-gray-300 font-medium hidden md:table-cell">IFC</th>
                <th className="text-right py-3 px-2 text-gray-600 dark:text-gray-300 font-medium hidden lg:table-cell">{t('rrhhTabs.hours')}</th>
                <th className="text-right py-3 px-2 text-gray-600 dark:text-gray-300 font-medium hidden lg:table-cell">{t('rrhhTabs.chrEurH')}</th>
                <th className="text-center py-3 px-2"></th>
              </tr>
            </thead>
            <tbody>
              {staff.length === 0 ? (
                <tr><td colSpan={9} className="text-center py-8 text-gray-300">{t('rrhhTabs.noEmployees')}</td></tr>
              ) : (
                staff.map((s) => {
                  const maxLevel = s.iluo_max || null
                  const maxRank = iluoRank(maxLevel)
                  const isFatigued = s.fatigue_status === 'high_risk'
                  const pgo = s.pgo_score ? parseFloat(s.pgo_score).toFixed(1) : '-'
                  return (
                    <tr
                      key={s.id}
                      onClick={() => setSelectedStaff(s.id)}
                      className={clsx(
                        'border-b border-gray-50 cursor-pointer transition-colors',
                        selectedStaff === s.id ? 'bg-paver-blue/5 ring-1 ring-paver-blue/20' : 'hover:bg-gray-50'
                      )}
                    >
                      <td className="py-3 px-3">
                        <div className="flex items-center gap-3">
                          <div className={clsx(
                            'w-9 h-9 rounded-full flex items-center justify-center text-xs font-bold flex-shrink-0',
                            isFatigued ? 'bg-red-100 text-red-600' : 'bg-gray-100 text-gray-600 dark:text-gray-300'
                          )}>
                            {s.first_name?.[0]}{s.last_name?.[0]}
                          </div>
                          <div className="min-w-0">
                            <p className={clsx('font-medium truncate', isFatigued && 'text-red-600')}>
                              {isFatigued && <Brain size={12} className="inline mr-1" />}
                              {s.first_name} {s.last_name}
                            </p>
                            <p className="text-xs text-gray-500 dark:text-gray-400 truncate">{s.job_title || s.employee_code}</p>
                          </div>
                        </div>
                      </td>
                      <td className="py-3 px-2 hidden sm:table-cell">
                        <span className={clsx(
                          'inline-flex items-center px-2 py-0.5 rounded text-xs font-medium',
                          s.company_id === 20 ? 'bg-blue-50 text-blue-700' :
                          s.company_id === 30 ? 'bg-purple-50 text-purple-700' :
                          s.company_id === 40 ? 'bg-teal-50 text-teal-700' :
                          'bg-gray-50 text-gray-600'
                        )}>
                          {s.company_name}
                        </span>
                      </td>
                      <td className="py-3 px-2 text-center">
                        <div className="flex items-center justify-center gap-0.5">
                          {['I', 'L', 'U', 'O'].map(l => (
                            <IluoBadge key={l} level={l} active={iluoRank(l) <= maxRank} />
                          ))}
                        </div>
                        {s.skill_count > 0 && (
                          <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-0.5">{s.skill_count} {t('rrhhTabs.skills')}</p>
                        )}
                      </td>
                      <td className="py-3 px-2 text-center">
                        <span className={clsx('font-semibold', parseFloat(pgo) >= 4.5 ? 'text-paver-gold' : 'text-gray-600')}>
                          {pgo}
                        </span>
                        {parseFloat(pgo) >= 4.5 && <Medal size={12} className="inline ml-1 text-yellow-500" />}
                      </td>
                      <td className="py-3 px-2 text-center hidden md:table-cell">
                        {s.epi_alerts > 0 ? (
                          <span className="text-orange-500 font-medium flex items-center justify-center gap-1">
                            <AlertTriangle size={14} /> {s.epi_alerts}
                          </span>
                        ) : (
                          <CheckCircle size={16} className="text-green-500 mx-auto" />
                        )}
                      </td>
                      <td className="py-3 px-2 text-center hidden md:table-cell">
                        {isFatigued ? (
                          <span className="text-red-500 font-medium text-xs">{t('rrhhTabs.riskLabel')}</span>
                        ) : s.fatigue_status === 'elevated' ? (
                          <span className="text-orange-500 font-medium text-xs">{t('rrhhTabs.elevated')}</span>
                        ) : (
                          <span className="text-green-500 text-xs">{t('rrhhTabs.normal')}</span>
                        )}
                      </td>
                      <td className="py-3 px-2 text-right hidden lg:table-cell">
                        <span className="text-gray-600 font-medium text-xs">
                          {s.total_hours ? `${Number(s.total_hours).toFixed(0)}h` : '-'}
                        </span>
                      </td>
                      <td className="py-3 px-2 text-right hidden lg:table-cell">
                        {s.chr_individual ? (
                          <span className="text-gray-600 font-medium text-xs">
                            {Number(s.chr_individual).toFixed(1)}
                          </span>
                        ) : (
                          <span className="text-gray-300 text-xs">-</span>
                        )}
                      </td>
                      <td className="py-3 px-2 text-center">
                        <button
                          onClick={(e) => { e.stopPropagation(); setSelectedStaff(s.id); }}
                          className="p-1.5 hover:bg-gray-100 rounded-lg text-gray-500 dark:text-gray-400 hover:text-paver-blue"
                          title={t('rrhhTabs.viewProfile')}
                        >
                          <Eye size={16} />
                        </button>
                      </td>
                    </tr>
                  )
                })
              )}
            </tbody>
          </table>
        </div>
      </Card>

      {/* Drawer overlay - perfil del colaborador */}
      {selectedStaff && (
        <div className="fixed inset-0 z-40 flex justify-end" onClick={() => setSelectedStaff(null)}>
          {/* Backdrop */}
          <div className="absolute inset-0 bg-black/30 transition-opacity" />

          {/* Drawer panel */}
          <div
            ref={drawerRef}
            onClick={(e) => e.stopPropagation()}
            className="relative w-full max-w-md bg-white shadow-2xl overflow-y-auto animate-slide-in-right"
          >
            {/* Drawer header */}
            <div className="sticky top-0 bg-white border-b border-gray-100 px-5 py-4 flex items-center justify-between z-10">
              <h3 className="text-lg font-semibold text-gray-800 flex items-center gap-2">
                <User size={20} className="text-paver-blue" />
                {t('rrhhTabs.digitalMirror')}
              </h3>
              <button
                onClick={() => setSelectedStaff(null)}
                className="p-2 hover:bg-gray-100 rounded-lg text-gray-500 dark:text-gray-400 hover:text-gray-600 transition-colors"
                title={t('rrhhTabs.closeEsc')}
              >
                <X size={20} />
              </button>
            </div>

            {/* Drawer content */}
            <div className="p-5 space-y-5">
              {selectedPerson ? (
                <>
                  {/* Person header */}
                  <div className="flex items-center gap-4">
                    <div className={clsx(
                      'w-16 h-16 rounded-xl flex items-center justify-center font-bold text-xl flex-shrink-0',
                      selectedPerson.fatigue_status === 'high_risk'
                        ? 'bg-red-100 text-red-600'
                        : 'bg-paver-blue/10 text-paver-blue'
                    )}>
                      {selectedPerson.first_name?.[0]}{selectedPerson.last_name?.[0]}
                    </div>
                    <div>
                      <p className="font-semibold text-gray-800 text-lg">
                        {selectedPerson.first_name} {selectedPerson.last_name}
                      </p>
                      <p className="text-sm text-gray-500 dark:text-gray-400">{selectedPerson.job_title}</p>
                      <div className="flex items-center gap-2 mt-1">
                        <span className={clsx(
                          'inline-flex items-center px-2 py-0.5 rounded text-xs font-medium',
                          selectedPerson.company_id === 20 ? 'bg-blue-50 text-blue-700' :
                          selectedPerson.company_id === 30 ? 'bg-purple-50 text-purple-700' :
                          selectedPerson.company_id === 40 ? 'bg-teal-50 text-teal-700' :
                          'bg-gray-50 text-gray-600'
                        )}>
                          {selectedPerson.company_name}
                        </span>
                        {selectedPerson.department_name && (
                          <span className="text-xs text-gray-500 dark:text-gray-400">{selectedPerson.department_name}</span>
                        )}
                      </div>
                    </div>
                  </div>

                  {/* Quick stats */}
                  <div className="grid grid-cols-3 gap-3">
                    <div className="bg-gray-50 rounded-lg p-3 text-center">
                      <div className="flex items-center justify-center gap-0.5 mb-1">
                        {['I', 'L', 'U', 'O'].map(l => (
                          <IluoBadge key={l} level={l} active={iluoRank(l) <= iluoRank(selectedPerson.iluo_max)} />
                        ))}
                      </div>
                      <p className="text-[10px] text-gray-500 dark:text-gray-400">ILUO Max</p>
                    </div>
                    <div className="bg-gray-50 rounded-lg p-3 text-center">
                      <p className={clsx('text-lg font-bold', parseFloat(selectedPerson.pgo_score || '0') >= 4.5 ? 'text-paver-gold' : 'text-gray-700')}>
                        {selectedPerson.pgo_score ? parseFloat(selectedPerson.pgo_score).toFixed(1) : '-'}
                      </p>
                      <p className="text-[10px] text-gray-500 dark:text-gray-400">PGO</p>
                    </div>
                    <div className="bg-gray-50 rounded-lg p-3 text-center">
                      <p className="text-lg font-bold text-gray-700">{selectedPerson.skill_count}</p>
                      <p className="text-[10px] text-gray-500 dark:text-gray-400">{t('rrhhTabs.skills')}</p>
                    </div>
                  </div>

                  {/* Horas y Precio Hora */}
                  <div className="grid grid-cols-2 gap-3">
                    <div className="bg-blue-50 border border-blue-100 rounded-lg p-3 flex items-center gap-3">
                      <Clock size={20} className="text-blue-500 flex-shrink-0" />
                      <div>
                        <p className="text-lg font-bold text-gray-800">
                          {selectedPerson.total_hours ? `${Number(selectedPerson.total_hours).toFixed(0)}h` : '0h'}
                        </p>
                        <p className="text-[10px] text-gray-500 dark:text-gray-400">{t('rrhhTabs.clockedHours')}</p>
                      </div>
                    </div>
                    <div className="bg-green-50 border border-green-100 rounded-lg p-3 flex items-center gap-3">
                      <DollarSign size={20} className="text-green-600 flex-shrink-0" />
                      <div>
                        <p className="text-lg font-bold text-gray-800">
                          {selectedPerson.chr_individual
                            ? `${Number(selectedPerson.chr_individual).toFixed(2)} €/h`
                            : 'N/D'}
                        </p>
                        <p className="text-[10px] text-gray-500 dark:text-gray-400">{t('rrhhTabs.hourlyRate')}</p>
                      </div>
                    </div>
                  </div>

                  {/* Alerts */}
                  {selectedPerson.fatigue_status === 'high_risk' && (
                    <div className="bg-red-50 border border-red-200 rounded-lg p-3 text-sm">
                      <p className="font-semibold text-red-800 flex items-center gap-1"><Brain size={14} /> {t('rrhhTabs.fatigueAlert')}</p>
                      <p className="text-red-600 mt-1">{t('rrhhTabs.fatigueRecommendation')}</p>
                    </div>
                  )}
                  {selectedPerson.epi_alerts > 0 && (
                    <div className="bg-orange-50 border border-orange-200 rounded-lg p-3 text-sm">
                      <p className="font-semibold text-orange-800 flex items-center gap-1"><Shirt size={14} /> {t('rrhhTabs.epiAlerts')}</p>
                      <p className="text-orange-600 mt-1">{selectedPerson.epi_alerts} {t('rrhhTabs.equipmentToRenew')}</p>
                    </div>
                  )}

                  {/* ILUO Details */}
                  <div>
                    <h4 className="text-sm font-semibold text-gray-700 mb-3 flex items-center gap-1.5">
                      {t('rrhhTabs.detailedIluoMatrix')}
                    </h4>
                    {staffIluo.length === 0 ? (
                      <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('rrhhTabs.noSkillsAssigned')}</p>
                    ) : (
                      <div className="space-y-3">
                        {staffIluo.map((skill) => {
                          const rank = iluoRank(skill.iluo_level)
                          const isExpired = skill.expiry_date && new Date(skill.expiry_date) < new Date()
                          return (
                            <div key={skill.id} className={clsx(
                              'rounded-lg p-3',
                              isExpired ? 'bg-red-50 border border-red-200' : 'bg-gray-50'
                            )}>
                              <div className="flex items-center justify-between mb-1.5">
                                <p className="text-sm font-medium text-gray-700">{skill.skill_name}</p>
                                <div className="flex items-center gap-1.5">
                                  {isExpired && (
                                    <span className="text-[10px] font-medium text-red-600 bg-red-100 px-1.5 py-0.5 rounded">{t('rrhhTabs.expired')}</span>
                                  )}
                                  <span className={clsx(
                                    'text-xs font-bold px-1.5 py-0.5 rounded',
                                    rank >= 4 ? 'bg-paver-gold/20 text-paver-gold' :
                                    rank >= 3 ? 'bg-blue-100 text-blue-700' :
                                    rank >= 2 ? 'bg-green-100 text-green-700' :
                                    'bg-gray-200 text-gray-600'
                                  )}>
                                    {skill.iluo_level}
                                  </span>
                                </div>
                              </div>
                              <div className="flex gap-1">
                                {[1, 2, 3, 4].map(i => (
                                  <div key={i} className={clsx('flex-1 h-2 rounded-full', i <= rank ? 'bg-paver-gold' : 'bg-gray-200')} />
                                ))}
                              </div>
                              <div className="flex items-center justify-between mt-1">
                                <p className="text-[10px] text-gray-500 dark:text-gray-400">
                                  {t('rrhhTabs.certified')}: {skill.certified_date || '-'}
                                </p>
                                <p className={clsx('text-[10px]', isExpired ? 'text-red-500 font-medium' : 'text-gray-500 dark:text-gray-400')}>
                                  {t('rrhhTabs.expires')}: {skill.expiry_date || '-'}
                                </p>
                              </div>
                            </div>
                          )
                        })}
                      </div>
                    )}
                  </div>

                  {/* EPIs */}
                  <div>
                    <h4 className="text-sm font-semibold text-gray-700 mb-3 flex items-center gap-1.5">
                      <Shirt size={14} /> {t('rrhhTabs.clothingEpis')}
                    </h4>
                    {staffEpis.length === 0 ? (
                      <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('rrhhTabs.noEpisAssigned')}</p>
                    ) : (
                      <div className="space-y-2">
                        {staffEpis.map((epi) => (
                          <div key={epi.id} className={clsx(
                            'p-3 rounded-lg text-sm',
                            epi.alert_status === 'expired' ? 'bg-red-50 border border-red-200' :
                            epi.alert_status === 'warning' ? 'bg-orange-50 border border-orange-200' : 'bg-green-50 border border-green-200'
                          )}>
                            <div className="flex items-center justify-between">
                              <p className="font-medium text-gray-700">{epi.epi_name}</p>
                              {epi.alert_status === 'expired' ? (
                                <span className="text-xs text-red-600 font-medium">{t('rrhhTabs.expired')}</span>
                              ) : epi.alert_status === 'warning' ? (
                                <span className="text-xs text-orange-500 font-medium">{t('rrhhTabs.aboutToExpire')}</span>
                              ) : (
                                <CheckCircle size={16} className="text-green-500" />
                              )}
                            </div>
                            <div className="flex items-center justify-between mt-1">
                              <div className="flex items-center gap-2">
                                {epi.norm_iso && (
                                  <span className="text-[10px] font-medium bg-blue-100 text-blue-700 px-1.5 py-0.5 rounded">
                                    {epi.norm_iso}
                                  </span>
                                )}
                                <span className="text-[10px] text-gray-500 dark:text-gray-400">{t('rrhhTabs.size')}: {epi.size || '-'}</span>
                              </div>
                              <p className="text-[10px] text-gray-500 dark:text-gray-400">{epi.expiry_date || '-'}</p>
                            </div>
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                </>
              ) : (
                <div className="text-center py-12 text-gray-300">
                  <User size={40} className="mx-auto mb-3 opacity-50" />
                  <p className="text-sm">{t('rrhhTabs.loadingProfile')}</p>
                </div>
              )}
            </div>
          </div>
        </div>
      )}

      {/* CSS animation for slide-in */}
      <style>{`
        @keyframes slideInRight {
          from { transform: translateX(100%); }
          to { transform: translateX(0); }
        }
        .animate-slide-in-right {
          animation: slideInRight 0.25s ease-out;
        }
      `}</style>
    </>
  )
}
