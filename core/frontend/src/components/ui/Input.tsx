import { clsx } from 'clsx'
import type { InputHTMLAttributes, SelectHTMLAttributes, TextareaHTMLAttributes } from 'react'

type BaseProps = {
  label?: string
  error?: string
  helper?: string
  className?: string
}

type InputVariantProps = BaseProps & {
  variant?: 'text' | 'number' | 'date'
  options?: never
} & InputHTMLAttributes<HTMLInputElement>

type SelectVariantProps = BaseProps & {
  variant: 'select'
  options?: { value: string; label: string }[]
} & SelectHTMLAttributes<HTMLSelectElement>

type TextareaVariantProps = BaseProps & {
  variant: 'textarea'
  options?: never
} & TextareaHTMLAttributes<HTMLTextAreaElement>

type Props = InputVariantProps | SelectVariantProps | TextareaVariantProps

export default function Input(props: Props) {
  const { label, error, helper, variant = 'text', className } = props
  const base = clsx(
    'w-full rounded-lg border px-4 py-2.5 text-sm transition-all duration-200',
    'bg-white dark:bg-dark-surface',
    'text-corp-dark dark:text-dark-text',
    'placeholder:text-corp-light dark:placeholder:text-dark-muted',
    'animate-fade-in',
  )
  const borderClass = error
    ? clsx(
        'border-danger-muted/50 dark:border-danger-dark/50',
        'focus:border-danger-muted dark:focus:border-danger-dark',
        'focus:ring-2 focus:ring-danger-muted/20 dark:focus:ring-danger-dark/20',
      )
    : clsx(
        'border-corp-light/30 dark:border-dark-border',
        'focus:border-steel-blue dark:focus:border-steel-blue-dark',
        'focus:ring-2 focus:ring-steel-blue/20 dark:focus:ring-steel-blue-dark/20',
      )

  const renderField = () => {
    if (variant === 'select') {
      const { label: _l, error: _e, helper: _h, variant: _v, className: _c, options, ...selectProps } = props as SelectVariantProps
      return (
        <select className={clsx(base, borderClass, 'cursor-pointer')} {...selectProps}>
          <option value="">Selecciónar...</option>
          {options?.map((o) => (
            <option key={o.value} value={o.value}>
              {o.label}
            </option>
          ))}
        </select>
      )
    }
    if (variant === 'textarea') {
      const { label: _l, error: _e, helper: _h, variant: _v, className: _c, options: _o, ...textareaProps } = props as TextareaVariantProps
      return <textarea className={clsx(base, borderClass, 'min-h-[100px] resize-vertical')} {...textareaProps} />
    }
    const { label: _l, error: _e, helper: _h, variant: _v, className: _c, options: _o, ...inputProps } = props as InputVariantProps
    return <input type={variant} className={clsx(base, borderClass)} {...inputProps} />
  }

  return (
    <div className={clsx('space-y-2', className)}>
      {label && (
        <label className="block text-sm font-semibold text-corp-dark dark:text-dark-text">
          {label}
          {('required' in props && props.required) && (
            <span className="text-danger-muted dark:text-danger-dark ml-1">*</span>
          )}
        </label>
      )}
      {renderField()}
      {error && <p className="text-xs text-danger-muted dark:text-danger-dark font-medium">{error}</p>}
      {helper && !error && <p className="text-xs text-corp-light dark:text-dark-muted">{helper}</p>}
    </div>
  )
}
