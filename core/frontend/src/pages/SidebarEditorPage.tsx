/**
 * SidebarEditorPage — Editor del menú lateral (solo L6 Dios)
 * ═══════════════════════════════════════════════════════════
 *
 * Permite a L6 ver, reorganizar y editar todos los items del sidebar:
 *   - Árbol jerárquico desplegable
 *   - Doble clic en label → edita en el idioma activo (via EditableLabel)
 *   - Botones ↑ ↓ → mover orden dentro del padre
 *   - Botón ✎ → editar propiedades (icono, ruta, min_level)
 *   - Botón + → crear hijo
 *   - Botón 🗑 → soft delete
 *   - Botón Guardar → persiste orden via PUT /sidebar/reorder
 *
 * TODO futuro: drag-drop real con @dnd-kit/core (cuando se instale)
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { ChevronRight, ChevronDown, ArrowUp, ArrowDown, Plus, Trash2, Pencil, Save, RefreshCw } from 'lucide-react'
import { useSidebarTree, type SidebarItemTree, type SidebarItemFlat } from '../hooks/useSidebarTree'
import { useAuth } from '../contexts/AuthContext'
import { useEditMode } from '../contexts/EditModeContext'
import EditableLabel from '../components/EditableLabel'
import { getErrorMessage } from '../services/api'

export default function SidebarEditorPage() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const { editMode, setEditMode } = useEditMode()
  const { tree, loading, error, refresh, reorder, updateItem, createItem, deleteItem } = useSidebarTree(true)
  const [expanded, setExpanded] = useState<Set<string>>(new Set())
  const [localTree, setLocalTree] = useState<SidebarItemTree[]>([])
  const [dirty, setDirty] = useState(false)
  const [saving, setSaving] = useState(false)
  const [editingMeta, setEditingMeta] = useState<SidebarItemFlat | null>(null)

  const isDios = (user?.security_level ?? 0) >= 6

  // Auto-expand primer nivel al cargar
  useEffect(() => {
    setLocalTree(tree)
    if (expanded.size === 0 && tree.length > 0) {
      setExpanded(new Set(tree.map((t) => t.id)))
    }
  }, [tree]) // eslint-disable-line react-hooks/exhaustive-deps

  // Activar modo edición al entrar si eres L6
  useEffect(() => {
    if (isDios && !editMode) setEditMode(true)
  }, [isDios]) // eslint-disable-line react-hooks/exhaustive-deps

  const toggleExpand = (id: string) => {
    setExpanded((prev) => {
      const next = new Set(prev)
      if (next.has(id)) next.delete(id)
      else next.add(id)
      return next
    })
  }

  const moveItem = (parentList: SidebarItemTree[], index: number, direction: -1 | 1) => {
    const newIndex = index + direction
    if (newIndex < 0 || newIndex >= parentList.length) return
    const moved = parentList[index]
    parentList[index] = parentList[newIndex]
    parentList[newIndex] = moved
    // Reasignar order_index dentro del padre
    parentList.forEach((it, i) => {
      it.order_index = (i + 1) * 10
    })
    setLocalTree([...localTree])
    setDirty(true)
  }

  const flatten = (nodes: SidebarItemTree[]): { id: string; parent_id: string | null; order_index: number }[] => {
    const out: { id: string; parent_id: string | null; order_index: number }[] = []
    const walk = (list: SidebarItemTree[]) => {
      list.forEach((n) => {
        out.push({ id: n.id, parent_id: n.parent_id, order_index: n.order_index })
        walk(n.children)
      })
    }
    walk(nodes)
    return out
  }

  const handleSave = async () => {
    setSaving(true)
    try {
      await reorder(flatten(localTree))
      setDirty(false)
      alert('✅ Orden guardado')
    } catch (err) {
      alert(`❌ Error: ${getErrorMessage(err)}`)
    } finally {
      setSaving(false)
    }
  }

  const handleAddChild = async (parentId: string | null) => {
    const label = window.prompt('Nombre del nuevo item (castellano):')
    if (!label?.trim()) return
    const key = `custom.${Date.now()}`
    try {
      await createItem({
        parent_id: parentId,
        label_i18n_key: key,
        default_label_es: label.trim(),
        icon: null,
        route: null,
        order_index: 999,
        min_security_level: 1,
      } as Partial<SidebarItemFlat> & { label_i18n_key: string; default_label_es: string })
    } catch (err) {
      alert(`Error: ${getErrorMessage(err)}`)
    }
  }

  const handleDelete = async (item: SidebarItemTree) => {
    if (!window.confirm(`¿Eliminar "${item.default_label_es}"? (soft delete)`)) return
    try {
      await deleteItem(item.id)
    } catch (err) {
      alert(`Error: ${getErrorMessage(err)}`)
    }
  }

  if (!isDios) {
    return (
      <div className="p-8 text-center">
        <h1 className="text-2xl font-bold text-red-600">{t('sidebarEditor.accessDenied')}</h1>
        <p className="mt-2 text-gray-600">{t('sidebarEditor.requiresL6')}</p>
      </div>
    )
  }

  return (
    <div className="p-6 max-w-6xl mx-auto">
      <div className="flex items-center justify-between mb-6">
        <div>
          <h1 className="text-2xl font-bold">{t('sidebarEditor.title')}</h1>
          <p className="text-sm text-gray-600 mt-1">
            {t('sidebarEditor.subtitle')}
          </p>
        </div>
        <div className="flex gap-2">
          <button
            onClick={() => void refresh()}
            className="px-3 py-2 rounded bg-gray-200 hover:bg-gray-300 flex items-center gap-1"
          >
            <RefreshCw size={16} /> {t('sidebarEditor.refresh')}
          </button>
          <button
            onClick={() => void handleSave()}
            disabled={!dirty || saving}
            className={`px-4 py-2 rounded flex items-center gap-1 font-medium ${
              dirty ? 'bg-blue-600 hover:bg-blue-700 text-white' : 'bg-gray-200 text-gray-600 dark:text-gray-300 cursor-not-allowed'
            }`}
          >
            <Save size={16} /> {saving ? t('sidebarEditor.saving') : t('sidebarEditor.saveOrder')}
          </button>
        </div>
      </div>

      {loading && <div className="text-center py-10 text-gray-600 dark:text-gray-300">{t('sidebarEditor.loadingTree')}</div>}
      {error && <div className="bg-red-50 border border-red-300 text-red-700 p-3 rounded">{error}</div>}

      <div className="bg-white border rounded-lg shadow-sm">
        {localTree.map((node, i) => (
          <TreeNode
            key={node.id}
            node={node}
            index={i}
            siblings={localTree}
            expanded={expanded}
            onToggle={toggleExpand}
            onMove={(idx, dir) => moveItem(localTree, idx, dir)}
            onAddChild={handleAddChild}
            onDelete={handleDelete}
            onEditMeta={setEditingMeta}
          />
        ))}
        <div className="p-3 border-t">
          <button
            onClick={() => void handleAddChild(null)}
            className="text-sm text-blue-600 hover:underline flex items-center gap-1"
          >
            <Plus size={14} /> {t('sidebarEditor.addRootSection')}
          </button>
        </div>
      </div>

      {editingMeta && (
        <MetaEditor
          item={editingMeta}
          onClose={() => setEditingMeta(null)}
          onSave={async (patch) => {
            await updateItem(editingMeta.id, patch)
            setEditingMeta(null)
          }}
        />
      )}
    </div>
  )
}

// ─── Nodo recursivo ───────────────────────────────────────────────────────

interface TreeNodeProps {
  node: SidebarItemTree
  index: number
  siblings: SidebarItemTree[]
  expanded: Set<string>
  onToggle: (id: string) => void
  onMove: (index: number, dir: -1 | 1) => void
  onAddChild: (parentId: string | null) => void
  onDelete: (item: SidebarItemTree) => void
  onEditMeta: (item: SidebarItemFlat) => void
}

function TreeNode({ node, index, siblings, expanded, onToggle, onMove, onAddChild, onDelete, onEditMeta }: TreeNodeProps) {
  const { t } = useTranslation()
  const isExpanded = expanded.has(node.id)
  const hasChildren = node.children.length > 0
  const entityType = `sidebar.item`

  return (
    <div>
      <div
        className={`flex items-center gap-2 px-3 py-2 border-b hover:bg-gray-50 ${
          !node.is_active ? 'opacity-50 line-through' : ''
        }`}
        style={{ paddingLeft: `${12 + node.depth * 24}px` }}
      >
        {hasChildren ? (
          <button onClick={() => onToggle(node.id)} className="text-gray-600 dark:text-gray-300">
            {isExpanded ? <ChevronDown size={16} /> : <ChevronRight size={16} />}
          </button>
        ) : (
          <div className="w-4" />
        )}

        <div className="flex-1 min-w-0">
          <EditableLabel
            entityType={entityType}
            fieldKey={node.label_i18n_key}
            fallback={node.default_label_es}
            className="font-medium"
          />
          {node.route && <span className="ml-2 text-xs text-gray-500 dark:text-gray-400">{node.route}</span>}
          <span className="ml-2 text-xs bg-gray-100 text-gray-600 px-1.5 py-0.5 rounded">L{node.min_security_level}</span>
        </div>

        <div className="flex items-center gap-1">
          <button
            onClick={() => onMove(index, -1)}
            disabled={index === 0}
            className="p-1 text-gray-600 dark:text-gray-300 hover:text-blue-600 disabled:opacity-30"
            title={t('sidebarEditor.moveUp')}
          >
            <ArrowUp size={14} />
          </button>
          <button
            onClick={() => onMove(index, 1)}
            disabled={index === siblings.length - 1}
            className="p-1 text-gray-600 dark:text-gray-300 hover:text-blue-600 disabled:opacity-30"
            title={t('sidebarEditor.moveDown')}
          >
            <ArrowDown size={14} />
          </button>
          <button
            onClick={() => onEditMeta(node)}
            className="p-1 text-gray-600 dark:text-gray-300 hover:text-green-600"
            title={t('sidebarEditor.editProperties')}
          >
            <Pencil size={14} />
          </button>
          <button
            onClick={() => onAddChild(node.id)}
            className="p-1 text-gray-600 dark:text-gray-300 hover:text-blue-600"
            title={t('sidebarEditor.addChild')}
          >
            <Plus size={14} />
          </button>
          <button
            onClick={() => onDelete(node)}
            className="p-1 text-gray-600 dark:text-gray-300 hover:text-red-600"
            title={t('sidebarEditor.deleteLabel')}
          >
            <Trash2 size={14} />
          </button>
        </div>
      </div>

      {isExpanded &&
        node.children.map((child, i) => (
          <TreeNode
            key={child.id}
            node={child}
            index={i}
            siblings={node.children}
            expanded={expanded}
            onToggle={onToggle}
            onMove={(idx, dir) => {
              const newIndex = idx + dir
              if (newIndex < 0 || newIndex >= node.children.length) return
              const m = node.children[idx]
              node.children[idx] = node.children[newIndex]
              node.children[newIndex] = m
              node.children.forEach((it, j) => (it.order_index = (j + 1) * 10))
            }}
            onAddChild={onAddChild}
            onDelete={onDelete}
            onEditMeta={onEditMeta}
          />
        ))}
    </div>
  )
}

// ─── Modal editor de propiedades ──────────────────────────────────────────

function MetaEditor({
  item,
  onClose,
  onSave,
}: {
  item: SidebarItemFlat
  onClose: () => void
  onSave: (patch: Partial<SidebarItemFlat>) => Promise<void>
}) {
  const { t } = useTranslation()
  const [icon, setIcon] = useState(item.icon ?? '')
  const [route, setRoute] = useState(item.route ?? '')
  const [minLevel, setMinLevel] = useState(item.min_security_level)
  const [active, setActive] = useState(item.is_active)
  const [saving, setSaving] = useState(false)

  const handleSave = async () => {
    setSaving(true)
    try {
      await onSave({
        icon: icon || null,
        route: route || null,
        min_security_level: minLevel,
        is_active: active,
      })
    } catch (err) {
      alert(`Error: ${getErrorMessage(err)}`)
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 bg-black/40 flex items-center justify-center z-50" onClick={onClose}>
      <div
        className="bg-white rounded-lg shadow-xl p-6 w-full max-w-md"
        onClick={(e) => e.stopPropagation()}
      >
        <h2 className="text-lg font-bold mb-4">{t('sidebarEditor.itemProperties')}</h2>
        <div className="space-y-3">
          <div>
            <label className="block text-sm font-medium mb-1">{t('sidebarEditor.labelI18nKey')}</label>
            <input
              type="text"
              value={item.label_i18n_key}
              disabled
              className="w-full px-2 py-1 border rounded bg-gray-100 text-gray-600 dark:text-gray-300 font-mono text-xs"
            />
          </div>
          <div>
            <label className="block text-sm font-medium mb-1">{t('sidebarEditor.defaultEsFallback')}</label>
            <input
              type="text"
              value={item.default_label_es}
              disabled
              className="w-full px-2 py-1 border rounded bg-gray-100 text-gray-600 dark:text-gray-300"
            />
            <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('sidebarEditor.editLabelHint')}</p>
          </div>
          <div>
            <label className="block text-sm font-medium mb-1">{t('sidebarEditor.iconLucide')}</label>
            <input
              type="text"
              value={icon}
              onChange={(e) => setIcon(e.target.value)}
              placeholder="Home, Settings, Wrench…"
              className="w-full px-2 py-1 border rounded"
            />
          </div>
          <div>
            <label className="block text-sm font-medium mb-1">{t('sidebarEditor.routeOptional')}</label>
            <input
              type="text"
              value={route}
              onChange={(e) => setRoute(e.target.value)}
              placeholder="/products"
              className="w-full px-2 py-1 border rounded"
            />
          </div>
          <div>
            <label className="block text-sm font-medium mb-1">{t('sidebarEditor.minLevel')}</label>
            <input
              type="number"
              min={1}
              max={6}
              value={minLevel}
              onChange={(e) => setMinLevel(parseInt(e.target.value, 10))}
              className="w-full px-2 py-1 border rounded"
            />
          </div>
          <label className="flex items-center gap-2">
            <input type="checkbox" checked={active} onChange={(e) => setActive(e.target.checked)} />
            <span className="text-sm">{t('sidebarEditor.active')}</span>
          </label>
        </div>
        <div className="flex justify-end gap-2 mt-6">
          <button onClick={onClose} className="px-3 py-1.5 rounded border">
            {t('sidebarEditor.cancel')}
          </button>
          <button
            onClick={() => void handleSave()}
            disabled={saving}
            className="px-3 py-1.5 rounded bg-blue-600 text-white hover:bg-blue-700"
          >
            {saving ? t('sidebarEditor.saving') : t('sidebarEditor.save')}
          </button>
        </div>
      </div>
    </div>
  )
}
