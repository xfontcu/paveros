import { useState, useEffect, useCallback } from 'react';
import { ChevronLeft, ChevronRight, Plus, Edit2, Trash2, X } from 'lucide-react';
import api, { getErrorMessage } from '../../services/api';

interface RoleDto {
  roleId: string;
  roleName: string;
  tier: number;
  companyId: string;
  createdAt: string;
}

interface PaginatedResponse<T> {
  data: T[];
  totalCount: number;
  page: number;
  pageSize: number;
}

interface CreateRoleRequest {
  roleName: string;
  description?: string;
  tier: number;
}

export function RolesList() {
  const [roles, setRoles] = useState<RoleDto[]>([]);
  const [page, setPage] = useState(1);
  const [pageSize] = useState(10);
  const [totalCount, setTotalCount] = useState(0);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [showModal, setShowModal] = useState(false);
  const [editingRole, setEditingRole] = useState<RoleDto | null>(null);
  const [formData, setFormData] = useState({ roleName: '', description: '', tier: 1 });
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [deleteConfirm, setDeleteConfirm] = useState<string | null>(null);
  const companyId = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'; // Pàver

  const loadRoles = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const { data } = await api.get<PaginatedResponse<RoleDto>>('/roles', {
        params: { companyId, page, pageSize },
        headers: { 'X-Company-Id': companyId },
      });
      setRoles(data.data);
      setTotalCount(data.totalCount);
    } catch (err) {
      setError(getErrorMessage(err, 'Error desconocido'));
    } finally {
      setLoading(false);
    }
  }, [page, pageSize, companyId]);

  useEffect(() => {
    loadRoles();
  }, [loadRoles]);

  async function createRole() {
    if (!formData.roleName.trim()) {
      setError('El nombre del rol es requerido');
      return;
    }

    setIsSubmitting(true);
    setError(null);
    try {
      const body: CreateRoleRequest = {
        roleName: formData.roleName,
        description: formData.description || undefined,
        tier: formData.tier,
      };
      await api.post('/roles', body, {
        params: { companyId },
        headers: { 'X-Company-Id': companyId },
      });
      setShowModal(false);
      setFormData({ roleName: '', description: '', tier: 1 });
      setPage(1);
      await loadRoles();
    } catch (err) {
      setError(getErrorMessage(err, 'Error creando rol'));
    } finally {
      setIsSubmitting(false);
    }
  }

  async function updateRole() {
    if (!editingRole || !formData.roleName.trim()) {
      setError('El nombre del rol es requerido');
      return;
    }

    setIsSubmitting(true);
    setError(null);
    try {
      await api.put(`/roles/${editingRole.roleId}`, {
        roleName: formData.roleName,
        description: formData.description || undefined,
        tier: formData.tier,
      }, {
        params: { companyId },
        headers: { 'X-Company-Id': companyId },
      });
      setShowModal(false);
      setEditingRole(null);
      setFormData({ roleName: '', description: '', tier: 1 });
      await loadRoles();
    } catch (err) {
      setError(getErrorMessage(err, 'Error actualizando rol'));
    } finally {
      setIsSubmitting(false);
    }
  }

  async function deleteRole(roleId: string) {
    setError(null);
    try {
      await api.delete(`/roles/${roleId}`, {
        params: { companyId },
        headers: { 'X-Company-Id': companyId },
      });
      setDeleteConfirm(null);
      await loadRoles();
    } catch (err) {
      setError(getErrorMessage(err, 'Error eliminando rol'));
    }
  }

  function openNewRoleModal() {
    setEditingRole(null);
    setFormData({ roleName: '', description: '', tier: 1 });
    setShowModal(true);
  }

  function openEditModal(role: RoleDto) {
    setEditingRole(role);
    setFormData({ roleName: role.roleName, description: '', tier: role.tier });
    setShowModal(true);
  }

  const totalPages = Math.ceil(totalCount / pageSize);

  if (error) {
    return (
      <div className="p-6 bg-red-50 border border-red-200 rounded-lg">
        <div className="text-red-800 font-semibold mb-2">Error</div>
        <div className="text-red-700 text-sm">{error}</div>
        <button
          onClick={() => loadRoles()}
          className="mt-3 px-4 py-2 bg-red-600 text-white rounded hover:bg-red-700"
        >
          Reintentar
        </button>
      </div>
    );
  }

  if (loading) {
    return <div className="p-6 text-center text-gray-600 dark:text-gray-300">Cargando roles...</div>;
  }

  return (
    <div className="bg-white rounded-lg shadow p-6">
      <div className="flex justify-between items-center mb-6">
        <h2 className="text-xl font-bold">Roles ({totalCount})</h2>
        <button
          onClick={openNewRoleModal}
          className="px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700 flex items-center gap-2"
        >
          <Plus className="h-4 w-4" />
          Nuevo Rol
        </button>
      </div>

      {roles.length === 0 ? (
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">No hay roles disponibles</div>
      ) : (
        <>
          <div className="overflow-x-auto">
            <table className="w-full">
              <thead className="bg-gray-50 border-b">
                <tr>
                  <th className="px-4 py-3 text-left text-sm font-semibold">Nombre</th>
                  <th className="px-4 py-3 text-left text-sm font-semibold">Tier</th>
                  <th className="px-4 py-3 text-left text-sm font-semibold">Creado</th>
                  <th className="px-4 py-3 text-right text-sm font-semibold">Acciones</th>
                </tr>
              </thead>
              <tbody>
                {roles.map((role) => (
                  <tr key={role.roleId} className="border-b hover:bg-gray-50">
                    <td className="px-4 py-3 font-medium">{role.roleName}</td>
                    <td className="px-4 py-3 text-sm">Tier {role.tier}</td>
                    <td className="px-4 py-3 text-sm">{new Date(role.createdAt).toLocaleDateString()}</td>
                    <td className="px-4 py-3 text-right space-x-2">
                      <button
                        onClick={() => openEditModal(role)}
                        className="inline-flex items-center gap-2 px-3 py-1 text-sm border rounded hover:bg-gray-100"
                      >
                        <Edit2 className="h-4 w-4" />
                      </button>
                      <button
                        onClick={() => setDeleteConfirm(role.roleId)}
                        className="inline-flex items-center gap-2 px-3 py-1 text-sm border rounded hover:bg-red-50 text-red-600"
                      >
                        <Trash2 className="h-4 w-4" />
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="mt-4 flex justify-between items-center text-sm">
            <div>
              Página {page} de {totalPages}
            </div>
            <div className="flex gap-2">
              <button
                disabled={page === 1}
                onClick={() => setPage(page - 1)}
                className="px-3 py-1 border rounded disabled:opacity-50 hover:bg-gray-100"
              >
                <ChevronLeft className="h-4 w-4" />
              </button>
              <button
                disabled={page >= totalPages}
                onClick={() => setPage(page + 1)}
                className="px-3 py-1 border rounded disabled:opacity-50 hover:bg-gray-100"
              >
                <ChevronRight className="h-4 w-4" />
              </button>
            </div>
          </div>
        </>
      )}

      {/* Create/Edit Modal */}
      {showModal && (
        <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
          <div className="bg-white rounded-lg shadow-lg p-6 max-w-md w-full mx-4">
            <div className="flex justify-between items-center mb-4">
              <h3 className="text-lg font-bold">
                {editingRole ? 'Editar Rol' : 'Nuevo Rol'}
              </h3>
              <button
                onClick={() => {
                  setShowModal(false);
                  setEditingRole(null);
                }}
                className="text-gray-600 dark:text-gray-300 hover:text-gray-700"
              >
                <X className="h-5 w-5" />
              </button>
            </div>

            {error && (
              <div className="mb-4 p-3 bg-red-50 border border-red-200 rounded text-red-700 text-sm">
                {error}
              </div>
            )}

            <div className="space-y-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">
                  Nombre del Rol
                </label>
                <input
                  type="text"
                  value={formData.roleName}
                  onChange={(e) => setFormData({ ...formData, roleName: e.target.value })}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
                  placeholder="Ej: Gerente de Proyecto"
                />
              </div>

              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">
                  Descripción (opcional)
                </label>
                <textarea
                  value={formData.description}
                  onChange={(e) => setFormData({ ...formData, description: e.target.value })}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
                  placeholder="Descripción del rol"
                  rows={2}
                />
              </div>

              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">
                  Tier (1-5)
                </label>
                <input
                  type="number"
                  min="1"
                  max="5"
                  value={formData.tier}
                  onChange={(e) => setFormData({ ...formData, tier: parseInt(e.target.value) })}
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-blue-500"
                />
              </div>
            </div>

            <div className="mt-6 flex gap-3 justify-end">
              <button
                onClick={() => {
                  setShowModal(false);
                  setEditingRole(null);
                }}
                className="px-4 py-2 text-gray-700 border border-gray-300 rounded hover:bg-gray-50"
              >
                Cancelar
              </button>
              <button
                onClick={editingRole ? updateRole : createRole}
                disabled={isSubmitting}
                className="px-4 py-2 bg-blue-600 text-white rounded hover:bg-blue-700 disabled:bg-gray-400"
              >
                {isSubmitting ? 'Guardando...' : editingRole ? 'Actualizar' : 'Crear'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Delete Confirmation Dialog */}
      {deleteConfirm && (
        <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
          <div className="bg-white rounded-lg shadow-lg p-6 max-w-md w-full mx-4">
            <h3 className="text-lg font-bold mb-4">Confirmar eliminación</h3>
            <p className="text-gray-600 mb-6">
              ¿Estás seguro de que deseas eliminar este rol? Esta acción no se puede deshacer.
            </p>
            <div className="flex gap-3 justify-end">
              <button
                onClick={() => setDeleteConfirm(null)}
                className="px-4 py-2 text-gray-700 border border-gray-300 rounded hover:bg-gray-50"
              >
                Cancelar
              </button>
              <button
                onClick={() => deleteRole(deleteConfirm)}
                className="px-4 py-2 bg-red-600 text-white rounded hover:bg-red-700"
              >
                Eliminar
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
