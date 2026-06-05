import { clsx } from 'clsx'
import type { ReactNode } from 'react'

interface Props {
  icon: ReactNode
  label: string
  value: number | string
  trend?: { value: number; direction: 'up' | 'down' }
  color?: 'blue' | 'green' | 'red' | 'orange' | 'gold'
  onClick?: () => void
}

const colors = {
  blue: 'bg-blue-50 text-paver-blue',
  green: 'bg-green-50 text-paver-green',
  red: 'bg-red-50 text-paver-red',
  orange: 'bg-orange-50 text-paver-orange',
  gold: 'bg-amber-50 text-paver-gold',
}

export default function StatsCard({ icon, label, value, trend, color = 'blue', onClick }: Props) {
  return (
    <div
      className={clsx(
        'bg-white rounded-xl shadow-sm border border-gray-100 p-5 hover:shadow-md transition-shadow',
        onClick && 'cursor-pointer hover:shadow-lg'
      )}
      onClick={onClick}
    >
      <div className="flex items-start justify-between">
        <div className={clsx('p-2.5 rounded-lg', colors[color])}>
          {icon}
        </div>
        {trend && (
          <span className={clsx('text-xs font-medium px-2 py-1 rounded-full',
            trend.direction === 'up' ? 'bg-green-100 text-green-700' : 'bg-red-100 text-red-700'
          )}>
            {trend.direction === 'up' ? '+' : '-'}{trend.value}%
          </span>
        )}
      </div>
      <div className="mt-3">
        <p className="text-2xl font-bold text-gray-900">{value}</p>
        <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">{label}</p>
      </div>
    </div>
  )
}
