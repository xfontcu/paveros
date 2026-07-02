/**
 * Spare Parts Service
 * Servicios API para módulo de recambios (V009-V011)
 * Integración con: fabricantes, códigos, certificados, inventario, movimientos
 * Arquitectura piramidal: Grupo→Empresa→Departamento (RLS)
 */

import api from './auth';
import { AxiosError } from 'axios';

// ============================================================================
// TIPOS PRINCIPALES
// ============================================================================

export interface SparePart {
  id: string;
  code: string;
  name: string;
  manufacturer_id: string;
  manufacturer_name: string;
  category_id: string;
  category_name: string;
  unit_cost_eur: number;
  lead_time_days: number;
  reorder_threshold: number;
  max_stock: number;
  current_stock: number;
  last_movement_date: string;
  supplier_id: string;
  is_active: boolean;
  company_id: string;
  created_at: string;
  modified_at?: string;
}

export interface Manufacturer {
  id: string;
  code: string;
  name: string;
  supplier_id?: string;
  supplier_name?: string;
  country_code: string;
  is_homologated: boolean;
  lead_time_days: number;
  is_active: boolean;
  company_id: string;
  created_at: string;
}

export interface SmartCode {
  id: string;
  code: string;
  position: number;
  meaning: string;
  instance_id: string;
  component_def_id: string;
  created_at: string;
}

export interface StockMovement {
  id: string;
  spare_id: string;
  spare_code: string;
  spare_name: string;
  movement_type: 'intake' | 'consumption' | 'adjustment' | 'return' | 'scrap';
  quantity: number;
  from_location_id?: string;
  to_location_id?: string;
  moved_at: string;
  performed_by: string;
  reason?: string;
  cost_eur?: number;
  work_order_id?: string;
  company_id: string;
}

export interface QualityCertificate {
  id: string;
  spare_id: string;
  certification_type: 'iso_9001' | 'iso_14001' | 'iatf_16949' | 'nadcap' | 'other';
  cert_number: string;
  issued_date: string;
  expiry_date: string;
  issuer: string;
  status: 'active' | 'expired' | 'revoked';
  company_id: string;
  created_at: string;
}

export interface SpareStockLevel {
  spare_id: string;
  spare_code: string;
  spare_name: string;
  current_stock: number;
  reorder_threshold: number;
  max_stock: number;
  safety_stock: number;
  alert_level: 'green' | 'yellow' | 'red';
  coverage_days: number;
  last_movement: string;
  supplier_lead_time: number;
  status: 'adequate' | 'low' | 'critical';
}

export interface AuditLogEntry {
  audit_id: string;
  table_name: string;
  operation: 'INSERT' | 'UPDATE' | 'DELETE';
  record_id: string;
  changed_by: string;
  changed_at: string;
  old_values?: Record<string, any>;
  new_values?: Record<string, any>;
}

// ============================================================================
// SPARE PARTS - CRUD
// ============================================================================

export const sparePartService = {
  // Listar recambios (con filtros y paginación)
  async list(filters: {
    company_id?: string;
    category_id?: string;
    manufacturer_id?: string;
    search?: string;
    skip?: number;
    limit?: number;
  } = {}): Promise<{ items: SparePart[]; total: number }> {
    try {
      const response = await api.get('/api/v1/spare-parts', {
        params: {
          company_id: filters.company_id,
          category_id: filters.category_id,
          manufacturer_id: filters.manufacturer_id,
          search: filters.search,
          skip: filters.skip || 0,
          limit: filters.limit || 20,
        },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching spare parts:', error);
      throw error;
    }
  },

  // Obtener detalle de un recambio
  async getById(sparePartId: string): Promise<SparePart & { stock_history: StockMovement[] }> {
    try {
      const response = await api.get(`/api/v1/spare-parts/${sparePartId}`);
      return response.data;
    } catch (error) {
      console.error(`Error fetching spare part ${sparePartId}:`, error);
      throw error;
    }
  },

  // Crear nuevo recambio
  async create(data: Partial<SparePart>): Promise<SparePart> {
    try {
      const response = await api.post('/api/v1/spare-parts', data);
      return response.data;
    } catch (error) {
      console.error('Error creating spare part:', error);
      throw error;
    }
  },

  // Actualizar recambio
  async update(sparePartId: string, data: Partial<SparePart>): Promise<SparePart> {
    try {
      const response = await api.patch(`/api/v1/spare-parts/${sparePartId}`, data);
      return response.data;
    } catch (error) {
      console.error(`Error updating spare part ${sparePartId}:`, error);
      throw error;
    }
  },

  // Cambiar estado activo/inactivo
  async setActive(sparePartId: string, isActive: boolean): Promise<SparePart> {
    try {
      const response = await api.patch(`/api/v1/spare-parts/${sparePartId}/status`, {
        is_active: isActive,
      });
      return response.data;
    } catch (error) {
      console.error(`Error updating spare part status:`, error);
      throw error;
    }
  },
};

// ============================================================================
// MANUFACTURERS - CRUD
// ============================================================================

export const manufacturerService = {
  // Listar fabricantes
  async list(filters: {
    company_id?: string;
    search?: string;
    skip?: number;
    limit?: number;
  } = {}): Promise<{ items: Manufacturer[]; total: number }> {
    try {
      const response = await api.get('/api/v1/manufacturers', {
        params: {
          company_id: filters.company_id,
          search: filters.search,
          skip: filters.skip || 0,
          limit: filters.limit || 50,
        },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching manufacturers:', error);
      throw error;
    }
  },

  // Obtener fabricante por ID
  async getById(manufacturerId: string): Promise<Manufacturer> {
    try {
      const response = await api.get(`/api/v1/manufacturers/${manufacturerId}`);
      return response.data;
    } catch (error) {
      console.error(`Error fetching manufacturer ${manufacturerId}:`, error);
      throw error;
    }
  },

  // Crear fabricante
  async create(data: Partial<Manufacturer>): Promise<Manufacturer> {
    try {
      const response = await api.post('/api/v1/manufacturers', data);
      return response.data;
    } catch (error) {
      console.error('Error creating manufacturer:', error);
      throw error;
    }
  },

  // Actualizar fabricante
  async update(manufacturerId: string, data: Partial<Manufacturer>): Promise<Manufacturer> {
    try {
      const response = await api.patch(`/api/v1/manufacturers/${manufacturerId}`, data);
      return response.data;
    } catch (error) {
      console.error(`Error updating manufacturer:`, error);
      throw error;
    }
  },
};

// ============================================================================
// SMART CODES - Gestión de códigos inteligentes
// ============================================================================

export const smartCodeService = {
  // Listar códigos para una pieza
  async listForInstance(instanceId: string): Promise<SmartCode[]> {
    try {
      const response = await api.get(`/api/v1/smart-codes/instance/${instanceId}`);
      return response.data;
    } catch (error) {
      console.error(`Error fetching smart codes for instance ${instanceId}:`, error);
      throw error;
    }
  },

  // Crear código inteligente
  async create(data: Partial<SmartCode>): Promise<SmartCode> {
    try {
      const response = await api.post('/api/v1/smart-codes', data);
      return response.data;
    } catch (error) {
      console.error('Error creating smart code:', error);
      throw error;
    }
  },

  // Validar/verificar código
  async verify(code: string): Promise<{ valid: boolean; meaning: string; instance_id: string }> {
    try {
      const response = await api.get('/api/v1/smart-codes/verify', {
        params: { code },
      });
      return response.data;
    } catch (error) {
      console.error('Error verifying smart code:', error);
      throw error;
    }
  },
};

// ============================================================================
// STOCK LEVELS & MOVEMENTS
// ============================================================================

export const stockService = {
  // Obtener niveles de stock actual (cascada RLS)
  async getCurrentLevels(companyId?: string): Promise<SpareStockLevel[]> {
    try {
      const response = await api.get('/api/v1/stock/levels', {
        params: { company_id: companyId },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching stock levels:', error);
      throw error;
    }
  },

  // Historial de movimientos
  async getMovementHistory(filters: {
    spare_id?: string;
    company_id?: string;
    from_date?: string;
    to_date?: string;
    skip?: number;
    limit?: number;
  } = {}): Promise<{ items: StockMovement[]; total: number }> {
    try {
      const response = await api.get('/api/v1/stock/movements', {
        params: {
          spare_id: filters.spare_id,
          company_id: filters.company_id,
          from_date: filters.from_date,
          to_date: filters.to_date,
          skip: filters.skip || 0,
          limit: filters.limit || 50,
        },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching stock movements:', error);
      throw error;
    }
  },

  // Registrar movimiento de stock
  async recordMovement(data: {
    spare_id: string;
    movement_type: string;
    quantity: number;
    from_location_id?: string;
    to_location_id?: string;
    reason?: string;
    work_order_id?: string;
  }): Promise<StockMovement> {
    try {
      const response = await api.post('/api/v1/stock/movements', data);
      return response.data;
    } catch (error) {
      console.error('Error recording stock movement:', error);
      throw error;
    }
  },

  // Alertas de stock bajo/crítico
  async getAlerts(companyId?: string): Promise<SpareStockLevel[]> {
    try {
      const response = await api.get('/api/v1/stock/alerts', {
        params: { company_id: companyId },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching stock alerts:', error);
      throw error;
    }
  },
};

// ============================================================================
// QUALITY CERTIFICATES
// ============================================================================

export const certificateService = {
  // Listar certificados
  async list(filters: {
    spare_id?: string;
    company_id?: string;
    status?: string;
  } = {}): Promise<QualityCertificate[]> {
    try {
      const response = await api.get('/api/v1/certificates', {
        params: {
          spare_id: filters.spare_id,
          company_id: filters.company_id,
          status: filters.status,
        },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching certificates:', error);
      throw error;
    }
  },

  // Crear certificado
  async create(data: Partial<QualityCertificate>): Promise<QualityCertificate> {
    try {
      const response = await api.post('/api/v1/certificates', data);
      return response.data;
    } catch (error) {
      console.error('Error creating certificate:', error);
      throw error;
    }
  },

  // Obtener certificados por recambio
  async getBySparePart(sparePartId: string): Promise<QualityCertificate[]> {
    try {
      const response = await api.get(`/api/v1/spare-parts/${sparePartId}/certificates`);
      return response.data;
    } catch (error) {
      console.error(`Error fetching certificates for spare part:`, error);
      throw error;
    }
  },

  // Verificar vigencia
  async checkExpiry(certificateId: string): Promise<{ valid: boolean; days_until_expiry?: number; status: string }> {
    try {
      const response = await api.get(`/api/v1/certificates/${certificateId}/expiry`);
      return response.data;
    } catch (error) {
      console.error('Error checking certificate expiry:', error);
      throw error;
    }
  },
};

// ============================================================================
// AUDIT & COMPLIANCE
// ============================================================================

export const auditService = {
  // Obtener historial de auditoría
  async getAuditLog(filters: {
    table_name?: string;
    record_id?: string;
    from_date?: string;
    to_date?: string;
    skip?: number;
    limit?: number;
  } = {}): Promise<{ items: AuditLogEntry[]; total: number }> {
    try {
      const response = await api.get('/api/v1/audit/log', {
        params: {
          table_name: filters.table_name,
          record_id: filters.record_id,
          from_date: filters.from_date,
          to_date: filters.to_date,
          skip: filters.skip || 0,
          limit: filters.limit || 100,
        },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching audit log:', error);
      throw error;
    }
  },

  // Validar integridad referencial
  async validateReferentialIntegrity(): Promise<{
    valid: boolean;
    orphan_count: number;
    issues: string[];
  }> {
    try {
      const response = await api.get('/api/v1/audit/validate-integrity');
      return response.data;
    } catch (error) {
      console.error('Error validating referential integrity:', error);
      throw error;
    }
  },

  // Backup estado de recambios
  async backupState(): Promise<{ backup_id: string; created_at: string; record_count: number }> {
    try {
      const response = await api.post('/api/v1/audit/backup-state', {});
      return response.data;
    } catch (error) {
      console.error('Error backing up spare parts state:', error);
      throw error;
    }
  },
};

// ============================================================================
// REPORTS & ANALYTICS
// ============================================================================

export const sparePartsReportService = {
  // KPI: Tasa de disponibilidad
  async getAvailabilityKpi(companyId?: string): Promise<{
    available_percentage: number;
    total_spares: number;
    adequate_stock: number;
    low_stock: number;
    critical_stock: number;
  }> {
    try {
      const response = await api.get('/api/v1/reports/availability-kpi', {
        params: { company_id: companyId },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching availability KPI:', error);
      throw error;
    }
  },

  // Costo total invertido en recambios
  async getTotalCost(filters: {
    company_id?: string;
    from_date?: string;
    to_date?: string;
  } = {}): Promise<{
    total_cost_eur: number;
    by_category: Record<string, number>;
  }> {
    try {
      const response = await api.get('/api/v1/reports/total-cost', {
        params: {
          company_id: filters.company_id,
          from_date: filters.from_date,
          to_date: filters.to_date,
        },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching total cost report:', error);
      throw error;
    }
  },

  // Rotación de inventario
  async getInventoryTurnover(companyId?: string): Promise<{
    turnover_rate: number;
    average_days_in_stock: number;
  }> {
    try {
      const response = await api.get('/api/v1/reports/inventory-turnover', {
        params: { company_id: companyId },
      });
      return response.data;
    } catch (error) {
      console.error('Error fetching inventory turnover:', error);
      throw error;
    }
  },
};

export default {
  spareParts: sparePartService,
  manufacturers: manufacturerService,
  smartCodes: smartCodeService,
  stock: stockService,
  certificates: certificateService,
  audit: auditService,
  reports: sparePartsReportService,
};
