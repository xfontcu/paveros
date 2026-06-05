/**
 * System Admin - PaverBD
 * Administrative interface for L6 (Dios/Admin IT) users
 * Database management, system configuration, backup/restore
 */

import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { useAuth } from '@/contexts/AuthContext';
import Card from '@/components/ui/Card';
import { PageHeader } from '@/components/ui/PageHeader';
import {
  AlertCircle,
  Database,
  Settings,
  Shield,
  Lock,
} from 'lucide-react';

export function SystemAdmin() {
  const { user } = useAuth();
  const navigate = useNavigate();
  const [activeTab, setActiveTab] = useState('database');

  // Security check: Only L6 can access this page
  if (!user || user.security_level !== 6) {
    return (
      <div className="flex items-center justify-center min-h-screen bg-gray-50">
        <Card title="Acceso Denegado" className="w-full max-w-md border-red-200 bg-red-50">
          <div className="flex items-center gap-2 mb-3">
            <AlertCircle className="h-5 w-5 text-red-600" />
            <div className="text-red-600 font-semibold">Denegado</div>
          </div>
          <p className="text-sm text-red-800 mb-4">
            Solo usuarios con nivel L6 (Dios/Admin IT) pueden acceder a esta sección.
          </p>
          <button
            onClick={() => navigate('/dashboard')}
            className="px-4 py-2 bg-red-600 text-white rounded hover:bg-red-700"
          >
            Volver al Dashboard
          </button>
        </Card>
      </div>
    );
  }

  return (
    <div className="space-y-6 p-6 max-w-7xl mx-auto">
      {/* Header */}
      <PageHeader
        title="System Admin"
        subtitle="Panel de administración L6 — base de datos y configuración crítica"
        badges={<span className="inline-flex items-center gap-1 px-2 py-0.5 bg-red-100 text-red-700 rounded-full text-xs font-medium"><Shield className="h-3 w-3" /> L6 Solo</span>}
      />
      <div className="flex items-center gap-2 p-3 bg-amber-50 border border-amber-200 rounded">
        <AlertCircle className="h-4 w-4 text-amber-600 flex-shrink-0" />
        <p className="text-sm text-amber-700">
          <strong>Zona Crítica:</strong> Solo usuarios L6 (Dios/Admin IT) pueden acceder a estos controles.
          Cambios aquí afectan toda la aplicación.
        </p>
      </div>

      {/* Tab Navigation */}
      <div className="grid grid-cols-3 gap-2 border-b border-gray-200">
        <button
          onClick={() => setActiveTab('database')}
          className={`flex items-center justify-center gap-2 px-4 py-3 font-medium border-b-2 transition-colors ${
            activeTab === 'database'
              ? 'border-blue-600 text-blue-600'
              : 'border-transparent text-gray-600 hover:text-gray-900'
          }`}
        >
          <Database className="h-4 w-4" />
          <span className="hidden sm:inline">Base de Datos</span>
          <span className="sm:hidden">BD</span>
        </button>
        <button
          onClick={() => setActiveTab('security')}
          className={`flex items-center justify-center gap-2 px-4 py-3 font-medium border-b-2 transition-colors ${
            activeTab === 'security'
              ? 'border-blue-600 text-blue-600'
              : 'border-transparent text-gray-600 hover:text-gray-900'
          }`}
        >
          <Lock className="h-4 w-4" />
          <span className="hidden sm:inline">Seguridad</span>
          <span className="sm:hidden">Seg.</span>
        </button>
        <button
          onClick={() => setActiveTab('settings')}
          className={`flex items-center justify-center gap-2 px-4 py-3 font-medium border-b-2 transition-colors ${
            activeTab === 'settings'
              ? 'border-blue-600 text-blue-600'
              : 'border-transparent text-gray-600 hover:text-gray-900'
          }`}
        >
          <Settings className="h-4 w-4" />
          <span className="hidden sm:inline">Configuración</span>
          <span className="sm:hidden">Config</span>
        </button>
      </div>

      {/* Tab Content */}
      <div className="space-y-4">
        {activeTab === 'database' && (
          <div>
            <Card title="Base de Datos" subtitle="Gestión de base de datos y respaldos">
              <div className="text-center py-8 text-gray-600 dark:text-gray-300">
                <p>Sección en desarrollo</p>
              </div>
            </Card>
          </div>
        )}

        {activeTab === 'security' && (
          <div>
            <Card title="Configuración de Seguridad" subtitle="Gestión de permisos, roles y políticas">
              <div className="text-center py-8 text-gray-600 dark:text-gray-300">
                <p>Sección en desarrollo</p>
              </div>
            </Card>
          </div>
        )}

        {activeTab === 'settings' && (
          <div>
            <Card title="Configuración del Sistema" subtitle="Parámetros globales e integraciones">
              <div className="text-center py-8 text-gray-600 dark:text-gray-300">
                <p>Sección en desarrollo</p>
              </div>
            </Card>
          </div>
        )}
      </div>

      {/* Footer */}
      <div className="mt-8 p-4 bg-gray-50 border border-gray-200 rounded">
        <p className="text-xs text-gray-600">
          <strong>Usuario:</strong> {user?.email} (L{user?.security_level}) |
          <strong className="ml-4">Hora de acceso:</strong> {new Date().toLocaleString('es-ES')}
        </p>
        <p className="text-xs text-gray-600 mt-2">
          Todos los cambios en esta sección son registrados en el audit trail de auditoría.
        </p>
      </div>
    </div>
  );
}

export default SystemAdmin;
