import { ExternalLink, Plus } from 'lucide-react'

/**
 * GoToMaster — Opens the master list page for an entity in a new tab.
 * Usage: <GoToMaster path="/customers" title="Clientes" />
 */
export function GoToMaster({ path, title }: { path: string; title: string }) {
  return (
    <button
      type="button"
      title={`Ir a ${title}`}
      onClick={() => window.open(path, '_blank')}
      className="p-1 text-gray-500 dark:text-gray-400 hover:text-blue-400 transition-colors"
    >
      <ExternalLink size={14} />
    </button>
  )
}

/**
 * AddNewButton — Opens a creation form for an entity in a new tab.
 * Place next to any <select> dropdown that references a master entity.
 * Usage: <AddNewButton path="/customers/new" title="Cliente" />
 */
export function AddNewButton({ path, title }: { path: string; title: string }) {
  return (
    <button
      type="button"
      title={`Crear nuevo: ${title}`}
      onClick={() => window.open(path, '_blank')}
      className="p-1 text-green-400 hover:text-green-300 transition-colors"
    >
      <Plus size={14} />
    </button>
  )
}

/**
 * DropdownActions — Combined GoToMaster + AddNew buttons for dropdown labels.
 * Usage: <DropdownActions masterPath="/customers" createPath="/customers/new" title="Cliente" />
 */
export default function DropdownActions({
  masterPath,
  createPath,
  title,
}: {
  masterPath: string
  createPath: string
  title: string
}) {
  return (
    <>
      <GoToMaster path={masterPath} title={title} />
      <AddNewButton path={createPath} title={title} />
    </>
  )
}
