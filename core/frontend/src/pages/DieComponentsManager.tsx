import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import { ArrowLeft, Plus, Edit, Trash2, ChevronDown, ChevronRight, Search } from 'lucide-react'
import { Button, Badge, Card } from '../components/ui'
import ComponentEditModal from '../components/ComponentEditModal'
import DeleteComponentDialog from '../components/DeleteComponentDialog'
import { useDie, useDieComponents, useUpdateComponent, useDeleteComponent } from '../hooks/useApi'
import { PageHeader } from '../components/ui/PageHeader'

type Row = Record<string, unknown>

export default function DieComponentsManager() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()

  // State
  const [searchQuery, setSearchQuery] = useState('')
  const [filterCategory, setFilterCategory] = useState('')
  const [expandedComponents, setExpandedComponents] = useState<Set<string>>(new Set())
  const [editingComponent, setEditingComponent] = useState<Row | null>(null)
  const [deleteTargetComponent, setDeleteTargetComponent] = useState<Row | null>(null)

  // Queries
  const { data: die } = useDie(id || '')
  const { data: comps } = useDieComponents(id || '')
  const updateComponentMutation = useUpdateComponent()
  const deleteComponentMutation = useDeleteComponent()

  // Extract items
  const compItems = useMemo(() => {
    if (!comps) return []
    return Array.isArray(comps) ? comps : (comps as any).items || []
  }, [comps])

  // Filter and search
  const filteredItems = useMemo(() => {
    return compItems.filter((comp: any) => {
      const matchesSearch =
        String(comp.position_code).toLowerCase().includes(searchQuery.toLowerCase()) ||
        String(comp.component_category).toLowerCase().includes(searchQuery.toLowerCase()) ||
        String(comp.material_name || '').toLowerCase().includes(searchQuery.toLowerCase())

      const matchesCategory = !filterCategory || comp.component_category === filterCategory

      return matchesSearch && matchesCategory
    })
  }, [compItems, searchQuery, filterCategory])

  // Get unique categories
  const categories = useMemo(() => {
    const cats = new Set<string>(compItems.map((c: any) => String(c.component_category)))
    return Array.from(cats).sort()
  }, [compItems])

  // Toggle expand
  const toggleExpand = (posCode: string) => {
    const next = new Set(expandedComponents)
    if (next.has(posCode)) {
      next.delete(posCode)
    } else {
      next.add(posCode)
    }
    setExpandedComponents(next)
  }

  if (!id || !die) return (
    <div className="p-6">
      <Button onClick={() => navigate(-1)} variant="secondary" icon={<ArrowLeft size={16} />}>
        {t('common.back')}
      </Button>
    </div>
  )

  const d = die as Row

  return (
    <div className="space-y-6 pb-12">
      {/* Header */}
      <div className="flex items-center gap-4">
        <Button
          onClick={() => navigate(-1)}
          variant="secondary"
          icon={<ArrowLeft size={16} />}
          size="sm"
        >
          {t('common.back')}
        </Button>
        <PageHeader
          title={`${t('dieDetail.tabComponents')} - ${String(d.die_number || '')}`}
          subtitle={`Gestión completa de componentes del troquel`}
        />
      </div>

      {/* Toolbar */}
      <Card className="p-4 space-y-4">
        <div className="flex items-center gap-3">
          <div className="flex-1 relative">
            <Search size={16} className="absolute left-3 top-2.5 text-gray-400" />
            <input
              type="text"
              placeholder={t('common.search')}
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="w-full pl-10 pr-4 py-2 border rounded-lg dark:bg-gray-800 dark:border-gray-700"
            />
          </div>
          <select
            value={filterCategory}
            onChange={(e) => setFilterCategory(e.target.value)}
            className="px-4 py-2 border rounded-lg dark:bg-gray-800 dark:border-gray-700"
          >
            <option value="">{t('common.allCategories')}</option>
            {categories.map((cat) => (
              <option key={cat} value={cat}>
                {String(cat)}
              </option>
            ))}
          </select>
          <Button
            icon={<Plus size={16} />}
            onClick={() => navigate(`/components/new?die_id=${id}`)}
          >
            {t('common.add')}
          </Button>
        </div>
        <p className="text-sm text-gray-600 dark:text-gray-400">
          {filteredItems.length} de {compItems.length} componentes
        </p>
      </Card>

      {/* Components Table */}
      {filteredItems.length === 0 ? (
        <Card className="p-12 text-center">
          <p className="text-gray-500 dark:text-gray-400 mb-4">{t('dieDetail.noComponentsRegistered')}</p>
          <Button icon={<Plus size={16} />} onClick={() => navigate(`/components/new?die_id=${id}`)}>
            {t('common.createFirst')}
          </Button>
        </Card>
      ) : (
        <div className="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-100 dark:border-gray-700 overflow-hidden">
          {filteredItems.map((comp: any) => {
            const posCode = String(comp.position_code)
            const isExpanded = expandedComponents.has(posCode)
            const instances = (comp.instances as any[]) || []

            return (
              <div key={posCode} className="border-b border-gray-100 dark:border-gray-700 last:border-0">
                {/* Component Row */}
                <div className="grid grid-cols-12 gap-2 px-4 py-3 items-center hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-colors">
                  <button
                    onClick={() => toggleExpand(posCode)}
                    className="col-span-1 flex items-center justify-center"
                    title="Expandir"
                  >
                    {instances.length > 0 ? (
                      isExpanded ? (
                        <ChevronDown size={16} className="text-paver-blue" />
                      ) : (
                        <ChevronRight size={16} className="text-gray-500" />
                      )
                    ) : (
                      <span className="w-4" />
                    )}
                  </button>

                  <div className="col-span-2 font-mono font-bold text-gray-800 dark:text-white">
                    {posCode}
                  </div>

                  <div className="col-span-2">
                    <Badge value={String(comp.component_category)} />
                  </div>

                  <div className="col-span-2 text-sm text-gray-600 dark:text-gray-300 truncate">
                    {String(comp.material_name || '-')}
                  </div>

                  <div className="col-span-1 text-sm text-gray-600 dark:text-gray-300">
                    {comp.nominal_length_mm ? `${comp.nominal_length_mm} mm` : '-'}
                  </div>

                  <div className="col-span-1">
                    <span
                      className={`text-sm font-semibold ${
                        Number(comp.instances_count) === 0 ? 'text-red-500' : 'text-green-600'
                      }`}
                    >
                      {String(comp.instances_count || 0)}
                    </span>
                  </div>

                  <div className="col-span-1 text-sm text-gray-600 dark:text-gray-300">
                    €{comp.unit_cost_eur ? Number(comp.unit_cost_eur).toFixed(2) : '0.00'}
                  </div>

                  <div className="col-span-2 flex items-center justify-end gap-1">
                    <button
                      onClick={() => setEditingComponent(comp)}
                      className="p-1.5 text-gray-500 hover:text-blue-600 hover:bg-blue-50 dark:hover:bg-blue-900/20 rounded transition-colors"
                      title={t('common.edit')}
                    >
                      <Edit size={16} />
                    </button>
                    <button
                      onClick={() => setDeleteTargetComponent(comp)}
                      className="p-1.5 text-gray-500 hover:text-red-600 hover:bg-red-50 dark:hover:bg-red-900/20 rounded transition-colors"
                      title={t('common.delete')}
                    >
                      <Trash2 size={16} />
                    </button>
                  </div>
                </div>

                {/* Expanded Details */}
                {isExpanded && instances.length > 0 && (
                  <div className="px-4 py-4 bg-gray-50 dark:bg-gray-700/30 border-t border-gray-100 dark:border-gray-700">
                    <h4 className="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-3">
                      Instancias ({instances.length})
                    </h4>
                    <div className="space-y-2 max-h-64 overflow-y-auto">
                      {instances.map((inst: any) => (
                        <div
                          key={inst.id}
                          className="flex items-center justify-between p-2 bg-white dark:bg-gray-800 rounded border border-gray-200 dark:border-gray-700 text-xs"
                        >
                          <div className="flex-1">
                            <p className="font-mono font-semibold text-gray-800 dark:text-white">
                              {String(inst.barcode_id || '-')}
                            </p>
                            <p className="text-gray-600 dark:text-gray-400">
                              {String(inst.manufacturing_batch || '-')} • {inst.total_strokes} strokes •{' '}
                              {inst.regrind_count} grinds
                            </p>
                          </div>
                          <Badge
                            value={String(inst.status || 'unknown')}
                            type="status"
                          />
                        </div>
                      ))}
                    </div>
                  </div>
                )}
              </div>
            )
          })}
        </div>
      )}

      {/* Edit Modal */}
      {editingComponent && (
        <ComponentEditModal
          component={editingComponent as any}
          onClose={() => setEditingComponent(null)}
          onSave={async (data) => {
            try {
              await updateComponentMutation.mutateAsync({
                id: editingComponent.id as string,
                data: data as Record<string, unknown>,
              })
              // Only close modal after mutation succeeds
              setEditingComponent(null)
            } catch (error) {
              // Rethrow to allow ComponentEditModal to display error
              console.error('Error updating component:', error)
              throw error
            }
          }}
        />
      )}

      {/* Delete Dialog */}
      <DeleteComponentDialog
        isOpen={!!deleteTargetComponent}
        onClose={() => setDeleteTargetComponent(null)}
        component={deleteTargetComponent as any}
        onConfirm={async () => {
          if (deleteTargetComponent?.id) {
            // Mutation will throw if it fails; dialog handles error display & closure
            await deleteComponentMutation.mutateAsync(deleteTargetComponent.id as string)
          }
        }}
        isLoading={deleteComponentMutation.isPending}
      />
    </div>
  )
}
