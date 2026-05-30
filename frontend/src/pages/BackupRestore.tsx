/**
 * BackupRestore - PaverBD
 * Panel de copias de seguridad y restauracion. L5 only.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import api, { getErrorMessage } from '../services/api'
import {
  HardDrive, Download, Shield, Trash2, RefreshCw, UploadCloud, Zap,
  CheckCircle, XCircle, AlertTriangle, Clock, Database,
  FileArchive, FileText, Archive,
} from 'lucide-react'
import { clsx } from 'clsx'
import { PageHeader } from '../components/ui/PageHeader'

interface BackupFile {
  filename: string
  path: string
  type: 'full' | 'db-only' | 'log'
  size_mb: number
  created_at: string
}

interface BackupStatus {
  last_full_backup: { date: string; size_mb: number; file: string } | null
  last_log_backup: { date: string; size_mb: number } | null
  test_history: Record<string, unknown>[]
  disk: { free_gb: number | null; total_gb: number | null }
  file_counts: { full: number; log: number; zip: number }
}

// typeLabels moved inside component to use t()

function timeAgo(dateStr: string, t: (key: string) => string): string {
  const d = new Date(dateStr)
  const now = new Date()
  const diffMs = now.getTime() - d.getTime()
  const hours = Math.floor(diffMs / 3600000)
  if (hours < 1) return t('backupRestore.lessThanOneHour')
  if (hours < 24) return t('backupRestore.hoursAgo').replace('{hours}', String(hours))
  const days = Math.floor(hours / 24)
  if (days === 1) return t('backupRestore.oneDayAgo')
  return t('backupRestore.daysAgo').replace('{days}', String(days))
}

function formatDate(dateStr: string, locale: string = 'es-ES'): string {
  try {
    return new Date(dateStr).toLocaleString(locale, {
      day: '2-digit', month: '2-digit', year: 'numeric',
      hour: '2-digit', minute: '2-digit',
    })
  } catch { return dateStr }
}

export default function BackupRestore() {
  const { t, i18n } = useTranslation()
  const qc = useQueryClient()
  const [showLogs, setShowLogs] = useState(false)
  const [confirmDelete, setConfirmDelete] = useState<string | null>(null)
  const [confirmRestore, setConfirmRestore] = useState<string | null>(null)
  const [operationLog, setOperationLog] = useState<string | null>(null)

  // typeLabels defined inside component to use t()
  const typeLabels: Record<string, { label: string; icon: typeof FileArchive; color: string }> = {
    full:      { label: t('backupRestore.backupTypeFull'),     icon: Archive,     color: 'text-blue-400' },
    'db-only': { label: t('backupRestore.backupTypeDbOnly'),   icon: Database,    color: 'text-purple-400' },
    log:       { label: t('backupRestore.backupTypeLog'),      icon: FileText,    color: 'text-gray-400' },
  }

  const getLocaleFromI18n = (): string => {
    const lang = i18n.language || 'es'
    const localeMap: Record<string, string> = {
      es: 'es-ES',
      en: 'en-US',
      ca: 'ca-ES',
      pt: 'pt-PT',
    }
    return localeMap[lang] || 'es-ES'
  }

  const { data: status, isLoading: statusLoading } = useQuery<BackupStatus>({
    queryKey: ['backup-status'],
    queryFn: () => api.get('/backups/status').then(r => r.data),
  })

  const { data: backupsData, isLoading: backupsLoading } = useQuery<{ backups: BackupFile[]; total_size_mb: number }>({
    queryKey: ['backups-list'],
    queryFn: () => api.get('/backups').then(r => r.data),
  })

  const createBackup = useMutation({
    mutationFn: (mode: string) => api.post('/backups/create', { mode }),
    onSuccess: (res) => {
      setOperationLog(res.data.stdout || res.data.message)
      qc.invalidateQueries({ queryKey: ['backups-list'] })
      qc.invalidateQueries({ queryKey: ['backup-status'] })
    },
    onError: (err) => setOperationLog(`Error: ${getErrorMessage(err)}`),
  })

  const verifyBackup = useMutation({
    mutationFn: () => api.post('/backups/verify'),
    onSuccess: (res) => setOperationLog(res.data.output || res.data.message),
    onError: (err) => setOperationLog(`Error: ${getErrorMessage(err)}`),
  })

  const deleteBackup = useMutation({
    mutationFn: (filename: string) => api.delete(`/backups/${encodeURIComponent(filename)}`),
    onSuccess: () => {
      setConfirmDelete(null)
      qc.invalidateQueries({ queryKey: ['backups-list'] })
      qc.invalidateQueries({ queryKey: ['backup-status'] })
    },
    onError: (err) => setOperationLog(`Error: ${getErrorMessage(err)}`),
  })

  const quickBackup = useMutation({
    mutationFn: () => api.post('/backups/quick'),
    onSuccess: (res) => {
      setOperationLog(res.data.message)
      qc.invalidateQueries({ queryKey: ['backups-list'] })
      qc.invalidateQueries({ queryKey: ['backup-status'] })
    },
    onError: (err) => setOperationLog(`Error: ${getErrorMessage(err)}`),
  })

  const restoreBackup = useMutation({
    mutationFn: (filename: string) => api.post('/backups/restore', { filename, confirm: true }),
    onSuccess: (res) => {
      setOperationLog(res.data.message + '\n' + (res.data.output || ''))
      setConfirmRestore(null)
      qc.invalidateQueries({ queryKey: ['backup-status'] })
    },
    onError: (err) => {
      setOperationLog(`Error restaurando: ${getErrorMessage(err)}`)
      setConfirmRestore(null)
    },
  })

  const isLoading = statusLoading || backupsLoading
  const backups = backupsData?.backups ?? []
  const fullBackups = backups.filter(b => b.type === 'full' || b.type === 'db-only')
  const logBackups = backups.filter(b => b.type === 'log')
  const isRunning = createBackup.isPending || verifyBackup.isPending || quickBackup.isPending || restoreBackup.isPending

  return (
    <div className="min-h-screen bg-gray-950 text-gray-100 p-6">
      {/* Header */}
      <PageHeader
        title={t('backupRestore.title')}
        subtitle={t('backupRestore.subtitle')}
        actions={<button
          onClick={() => qc.invalidateQueries({ queryKey: ['backups-list'] })}
          className="flex items-center gap-2 px-3 py-1.5 bg-gray-800 hover:bg-gray-700 rounded text-sm"
        >
          <RefreshCw size={14} className={isLoading ? 'animate-spin' : ''} /> {t('backupRestore.refresh')}
        </button>}
        className="mb-6"
      />

      {/* Status Cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        {/* Last Full Backup */}
        <div className="bg-gray-900 border border-gray-800 rounded-lg p-4">
          <div className="flex items-center gap-2 text-sm text-gray-500 dark:text-gray-400 mb-2">
            <Archive size={14} /> {t('backupRestore.lastFullBackup')}
          </div>
          {status?.last_full_backup ? (
            <>
              <p className="text-lg font-bold text-green-400">
                {timeAgo(status.last_full_backup.date, t)}
              </p>
              <p className="text-xs text-gray-600 dark:text-gray-300">{formatDate(status.last_full_backup.date, getLocaleFromI18n())}</p>
              <p className="text-xs text-gray-600 dark:text-gray-300">{status.last_full_backup.size_mb} MB</p>
            </>
          ) : (
            <p className="text-lg font-bold text-red-400">{t('backupRestore.noData')}</p>
          )}
        </div>

        {/* Last Log Backup */}
        <div className="bg-gray-900 border border-gray-800 rounded-lg p-4">
          <div className="flex items-center gap-2 text-sm text-gray-500 dark:text-gray-400 mb-2">
            <FileText size={14} /> {t('backupRestore.lastLogBackup')}
          </div>
          {status?.last_log_backup ? (
            <>
              <p className="text-lg font-bold text-blue-400">
                {timeAgo(status.last_log_backup.date, t)}
              </p>
              <p className="text-xs text-gray-600 dark:text-gray-300">{formatDate(status.last_log_backup.date, getLocaleFromI18n())}</p>
            </>
          ) : (
            <p className="text-lg font-bold text-gray-600 dark:text-gray-300">{t('backupRestore.noLogs')}</p>
          )}
        </div>

        {/* File Counts */}
        <div className="bg-gray-900 border border-gray-800 rounded-lg p-4">
          <div className="flex items-center gap-2 text-sm text-gray-500 dark:text-gray-400 mb-2">
            <Database size={14} /> {t('backupRestore.backupFiles')}
          </div>
          <p className="text-lg font-bold">
            {(status?.file_counts?.full ?? 0) + (status?.file_counts?.zip ?? 0)} {t('backupRestore.full')}
            <span className="text-gray-600 dark:text-gray-300 font-normal"> + </span>
            {status?.file_counts?.log ?? 0} {t('backupRestore.logs')}
          </p>
          <p className="text-xs text-gray-600 dark:text-gray-300">
            {t('backupRestore.total')}: {backupsData?.total_size_mb ?? 0} MB
          </p>
        </div>

        {/* Disk Space */}
        <div className="bg-gray-900 border border-gray-800 rounded-lg p-4">
          <div className="flex items-center gap-2 text-sm text-gray-500 dark:text-gray-400 mb-2">
            <HardDrive size={14} /> {t('backupRestore.diskSpaceTitle')}
          </div>
          {status?.disk?.total_gb ? (
            <>
              <p className="text-lg font-bold">
                <span className={clsx(
                  (status.disk.free_gb ?? 0) < 10 ? 'text-red-400' :
                  (status.disk.free_gb ?? 0) < 50 ? 'text-amber-400' : 'text-green-400'
                )}>
                  {status.disk.free_gb} GB {t('backupRestore.free')}
                </span>
              </p>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('backupRestore.of')} {status.disk.total_gb} GB {t('backupRestore.total')}</p>
              <div className="mt-1 w-full bg-gray-700 rounded-full h-1.5">
                <div
                  className={clsx('h-1.5 rounded-full', (status.disk.free_gb ?? 0) < 10 ? 'bg-red-500' : 'bg-blue-500')}
                  style={{ width: `${100 - ((status.disk.free_gb ?? 0) / (status.disk.total_gb ?? 1)) * 100}%` }}
                />
              </div>
            </>
          ) : (
            <p className="text-gray-600 dark:text-gray-300">{t('backupRestore.notAvailable')}</p>
          )}
        </div>
      </div>

      {/* Action Buttons */}
      <div className="flex flex-wrap gap-3 mb-6">
        <button
          onClick={() => createBackup.mutate('full')}
          disabled={isRunning}
          className="flex items-center gap-2 px-4 py-2 bg-blue-600 hover:bg-blue-700 disabled:bg-gray-700 rounded-lg font-medium transition-colors"
        >
          {createBackup.isPending ? <RefreshCw size={16} className="animate-spin" /> : <Download size={16} />}
          {t('backupRestore.createFullBackup')}
        </button>
        <button
          onClick={() => createBackup.mutate('db-only')}
          disabled={isRunning}
          className="flex items-center gap-2 px-4 py-2 bg-purple-600 hover:bg-purple-700 disabled:bg-gray-700 rounded-lg font-medium transition-colors"
        >
          {createBackup.isPending ? <RefreshCw size={16} className="animate-spin" /> : <Database size={16} />}
          {t('backupRestore.createDbOnlyBackup')}
        </button>
        <button
          onClick={() => verifyBackup.mutate()}
          disabled={isRunning}
          className="flex items-center gap-2 px-4 py-2 bg-green-600 hover:bg-green-700 disabled:bg-gray-700 rounded-lg font-medium transition-colors"
        >
          {verifyBackup.isPending ? <RefreshCw size={16} className="animate-spin" /> : <Shield size={16} />}
          {t('backupRestore.verifyIntegrity')}
        </button>
        <button
          onClick={() => quickBackup.mutate()}
          disabled={isRunning}
          className="flex items-center gap-2 px-4 py-2 bg-amber-600 hover:bg-amber-700 disabled:bg-gray-700 rounded-lg font-medium transition-colors"
        >
          {quickBackup.isPending ? <RefreshCw size={16} className="animate-spin" /> : <Zap size={16} />}
          {t('backupRestore.quickSqlBackup')}
        </button>
      </div>

      {/* Operation Log */}
      {operationLog && (
        <div className="mb-6 bg-gray-900 border border-gray-700 rounded-lg p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-sm font-medium text-gray-300">{t('backupRestore.operationResult')}</span>
            <button onClick={() => setOperationLog(null)} className="text-gray-600 dark:text-gray-300 hover:text-gray-300 text-xs">{t('common.close')}</button>
          </div>
          <pre className="text-xs text-gray-500 dark:text-gray-400 whitespace-pre-wrap max-h-60 overflow-y-auto font-mono">
            {operationLog}
          </pre>
        </div>
      )}

      {/* Backup List - Full */}
      <div className="bg-gray-900 border border-gray-800 rounded-lg overflow-hidden mb-6">
        <div className="px-4 py-3 border-b border-gray-800 flex items-center gap-2">
          <Archive size={16} className="text-blue-400" />
          <h2 className="font-semibold">{t('backupRestore.fullBackupsTitle')} ({fullBackups.length})</h2>
        </div>
        {fullBackups.length === 0 ? (
          <p className="p-4 text-gray-600 dark:text-gray-300 text-sm">{t('backupRestore.noFullBackups')}</p>
        ) : (
          <div className="divide-y divide-gray-800">
            {fullBackups.map(b => {
              const cfg = typeLabels[b.type] || typeLabels.full
              const Icon = cfg.icon
              return (
                <div key={b.filename} className="px-4 py-3 flex items-center gap-4 hover:bg-gray-800/50">
                  <Icon size={18} className={cfg.color} />
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-medium truncate">{b.filename}</p>
                    <p className="text-xs text-gray-600 dark:text-gray-300">{formatDate(b.created_at, getLocaleFromI18n())} &middot; {cfg.label}</p>
                  </div>
                  <span className="text-sm text-gray-500 dark:text-gray-400 tabular-nums">{b.size_mb} MB</span>
                  <span className="text-xs text-gray-600 dark:text-gray-300">{timeAgo(b.created_at, t)}</span>
                  {confirmRestore === b.filename ? (
                    <div className="flex items-center gap-1">
                      <span className="text-xs text-red-400 mr-1">{t('backupRestore.willOverwriteDb')}</span>
                      <button
                        onClick={() => restoreBackup.mutate(b.filename)}
                        disabled={restoreBackup.isPending}
                        className="px-2 py-1 bg-red-600 hover:bg-red-700 rounded text-xs font-bold"
                      >
                        {restoreBackup.isPending ? t('backupRestore.restoring') : t('backupRestore.yesRestore')}
                      </button>
                      <button
                        onClick={() => setConfirmRestore(null)}
                        className="px-2 py-1 bg-gray-700 hover:bg-gray-600 rounded text-xs"
                      >
                        {t('common.cancel')}
                      </button>
                    </div>
                  ) : confirmDelete === b.filename ? (
                    <div className="flex items-center gap-1">
                      <button
                        onClick={() => deleteBackup.mutate(b.filename)}
                        className="px-2 py-1 bg-red-600 hover:bg-red-700 rounded text-xs"
                      >
                        {t('common.confirm')}
                      </button>
                      <button
                        onClick={() => setConfirmDelete(null)}
                        className="px-2 py-1 bg-gray-700 hover:bg-gray-600 rounded text-xs"
                      >
                        {t('common.cancel')}
                      </button>
                    </div>
                  ) : (
                    <div className="flex items-center gap-1">
                      {b.filename.endsWith('.bak') && (
                        <button
                          onClick={() => setConfirmRestore(b.filename)}
                          className="p-1.5 text-gray-600 dark:text-gray-300 hover:text-amber-400 hover:bg-gray-700 rounded"
                          title={t('backupRestore.restoreFromBackup')}
                        >
                          <UploadCloud size={14} />
                        </button>
                      )}
                      <button
                        onClick={() => setConfirmDelete(b.filename)}
                        className="p-1.5 text-gray-600 dark:text-gray-300 hover:text-red-400 hover:bg-gray-700 rounded"
                        title={t('common.delete')}
                      >
                        <Trash2 size={14} />
                      </button>
                    </div>
                  )}
                </div>
              )
            })}
          </div>
        )}
      </div>

      {/* Transaction Logs (collapsible) */}
      <div className="bg-gray-900 border border-gray-800 rounded-lg overflow-hidden mb-6">
        <button
          onClick={() => setShowLogs(!showLogs)}
          className="w-full px-4 py-3 border-b border-gray-800 flex items-center justify-between hover:bg-gray-800/50"
        >
          <div className="flex items-center gap-2">
            <FileText size={16} className="text-gray-500 dark:text-gray-400" />
            <h2 className="font-semibold">{t('backupRestore.transactionLogsTitle')} ({logBackups.length})</h2>
          </div>
          <span className="text-xs text-gray-600 dark:text-gray-300">{showLogs ? t('common.hide') : t('common.show')}</span>
        </button>
        {showLogs && (
          logBackups.length === 0 ? (
            <p className="p-4 text-gray-600 dark:text-gray-300 text-sm">{t('backupRestore.noTransactionLogs')}</p>
          ) : (
            <div className="divide-y divide-gray-800 max-h-60 overflow-y-auto">
              {logBackups.map(b => (
                <div key={b.filename} className="px-4 py-2 flex items-center gap-4 text-sm">
                  <FileText size={14} className="text-gray-600 dark:text-gray-300" />
                  <span className="flex-1 truncate text-gray-300">{b.filename}</span>
                  <span className="text-gray-600 dark:text-gray-300 tabular-nums">{b.size_mb} MB</span>
                  <span className="text-xs text-gray-600">{formatDate(b.created_at, getLocaleFromI18n())}</span>
                </div>
              ))}
            </div>
          )
        )}
      </div>

      {/* Test History (ISO 22301) */}
      {(status?.test_history?.length ?? 0) > 0 && (
        <div className="bg-gray-900 border border-gray-800 rounded-lg overflow-hidden">
          <div className="px-4 py-3 border-b border-gray-800 flex items-center gap-2">
            <Shield size={16} className="text-green-400" />
            <h2 className="font-semibold">{t('backupRestore.testHistoryTitle')}</h2>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead className="bg-gray-800/50 text-gray-500 dark:text-gray-400">
                <tr>
                  <th className="px-4 py-2 text-left">{t('backupRestore.date')}</th>
                  <th className="px-4 py-2 text-left">{t('backupRestore.type')}</th>
                  <th className="px-4 py-2 text-center">{t('backupRestore.result')}</th>
                  <th className="px-4 py-2 text-right">{t('backupRestore.size')}</th>
                  <th className="px-4 py-2 text-right">{t('backupRestore.duration')}</th>
                  <th className="px-4 py-2 text-center">{t('backupRestore.integrity')}</th>
                  <th className="px-4 py-2 text-center">{t('backupRestore.dataOk')}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-800">
                {status!.test_history.map((testRecord, i) => (
                  <tr key={i} className="hover:bg-gray-800/30">
                    <td className="px-4 py-2">{formatDate(String(testRecord.test_date ?? ''), getLocaleFromI18n())}</td>
                    <td className="px-4 py-2 text-gray-500 dark:text-gray-400">{String(testRecord.test_type ?? '')}</td>
                    <td className="px-4 py-2 text-center">
                      {testRecord.result === 'success' ? (
                        <CheckCircle size={14} className="inline text-green-400" />
                      ) : testRecord.result === 'warning' ? (
                        <AlertTriangle size={14} className="inline text-amber-400" />
                      ) : (
                        <XCircle size={14} className="inline text-red-400" />
                      )}
                    </td>
                    <td className="px-4 py-2 text-right text-gray-500 dark:text-gray-400">{testRecord.backup_size_mb ? `${testRecord.backup_size_mb} MB` : '-'}</td>
                    <td className="px-4 py-2 text-right text-gray-500 dark:text-gray-400">
                      {testRecord.restore_duration_sec ? `${testRecord.restore_duration_sec}s` : '-'}
                    </td>
                    <td className="px-4 py-2 text-center">
                      {testRecord.integrity_check ? <CheckCircle size={14} className="inline text-green-400" /> : <span className="text-gray-600">-</span>}
                    </td>
                    <td className="px-4 py-2 text-center">
                      {testRecord.data_verified ? <CheckCircle size={14} className="inline text-green-400" /> : <span className="text-gray-600">-</span>}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Info Box */}
      <div className="mt-6 bg-gray-900 border border-gray-800 rounded-lg p-4">
        <h3 className="text-sm font-medium text-gray-300 mb-2 flex items-center gap-2">
          <Clock size={14} /> {t('backupRestore.autoScheduling')}
        </h3>
        <div className="text-xs text-gray-600 dark:text-gray-300 space-y-1">
          <p><strong>{t('backupRestore.fullBackupLabel')}:</strong> {t('backupRestore.fullBackupSchedule')}</p>
          <p><strong>{t('backupRestore.transactionLogLabel')}:</strong> {t('backupRestore.transactionLogSchedule')}</p>
          <p><strong>{t('backupRestore.cleanupLabel')}:</strong> {t('backupRestore.cleanupSchedule')}</p>
          <p><strong>{t('backupRestore.directoryLabel')}:</strong> F:\PaverBD\backups\</p>
          <p><strong>{t('backupRestore.restoreDbLabel')}:</strong> <code className="bg-gray-800 px-1 rounded">cd F:\PaverOS\tools && python restore.py --latest</code></p>
        </div>
      </div>
    </div>
  )
}
