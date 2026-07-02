/**
 * Hook: useSparePartsData
 * Gestiona datos de recambios con cascada piramidal (Grupo→Empresa→Depto)
 * Integra RLS automáticamente desde AuthContext
 */

import { useState, useEffect, useCallback, useContext } from 'react';
import { AuthContext } from '../contexts/AuthContext';
import sparePartsApi, {
  SparePart,
  Manufacturer,
  StockMovement,
  SpareStockLevel,
  QualityCertificate,
} from '../services/api/spare-parts';

interface UseSparePartsDataOptions {
  autoLoad?: boolean;
  companyId?: string;
  categoryId?: string;
  manufacturerId?: string;
  skip?: number;
  limit?: number;
}

interface UseSparePartsDataReturn {
  // State
  spareParts: SparePart[];
  manufacturers: Manufacturer[];
  stockLevels: SpareStockLevel[];
  certificates: QualityCertificate[];
  isLoading: boolean;
  error: string | null;

  // Methods
  loadSpareParts: (filters?: any) => Promise<void>;
  loadManufacturers: (filters?: any) => Promise<void>;
  loadStockLevels: () => Promise<void>;
  loadCertificates: (sparePartId?: string) => Promise<void>;
  createSparePart: (data: Partial<SparePart>) => Promise<SparePart>;
  updateSparePart: (id: string, data: Partial<SparePart>) => Promise<SparePart>;
  recordStockMovement: (data: any) => Promise<StockMovement>;
  getSparePartDetail: (id: string) => Promise<SparePart & { stock_history: StockMovement[] }>;

  // Derived
  alertStocks: SpareStockLevel[];
  criticalStocks: SpareStockLevel[];
}

export function useSparePartsData(options: UseSparePartsDataOptions = {}): UseSparePartsDataReturn {
  const authContext = useContext(AuthContext);
  const { autoLoad = true, companyId: optionCompanyId, categoryId, manufacturerId, skip = 0, limit = 20 } = options;

  // Usar company_id del AuthContext si está disponible, sino usar el de opciones
  const companyId = optionCompanyId || authContext?.user?.company_id?.toString();

  const [spareParts, setSpareParts] = useState<SparePart[]>([]);
  const [manufacturers, setManufacturers] = useState<Manufacturer[]>([]);
  const [stockLevels, setStockLevels] = useState<SpareStockLevel[]>([]);
  const [certificates, setCertificates] = useState<QualityCertificate[]>([]);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Cargar recambios
  const loadSpareParts = useCallback(
    async (filters?: any) => {
      if (!companyId) return;
      setIsLoading(true);
      setError(null);
      try {
        const response = await sparePartsApi.spareParts.list({
          company_id: companyId,
          category_id: categoryId,
          manufacturer_id: manufacturerId,
          skip: filters?.skip || skip,
          limit: filters?.limit || limit,
          search: filters?.search,
        });
        setSpareParts(response.items);
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Error loading spare parts');
        console.error('useSparePartsData - loadSpareParts error:', err);
      } finally {
        setIsLoading(false);
      }
    },
    [companyId, categoryId, manufacturerId, skip, limit]
  );

  // Cargar fabricantes
  const loadManufacturers = useCallback(
    async (filters?: any) => {
      if (!companyId) return;
      setIsLoading(true);
      setError(null);
      try {
        const response = await sparePartsApi.manufacturers.list({
          company_id: companyId,
          search: filters?.search,
          skip: filters?.skip || 0,
          limit: filters?.limit || 50,
        });
        setManufacturers(response.items);
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Error loading manufacturers');
        console.error('useSparePartsData - loadManufacturers error:', err);
      } finally {
        setIsLoading(false);
      }
    },
    [companyId]
  );

  // Cargar niveles de stock
  const loadStockLevels = useCallback(async () => {
    if (!companyId) return;
    setIsLoading(true);
    setError(null);
    try {
      const levels = await sparePartsApi.stock.getCurrentLevels(companyId);
      setStockLevels(levels);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Error loading stock levels');
      console.error('useSparePartsData - loadStockLevels error:', err);
    } finally {
      setIsLoading(false);
    }
  }, [companyId]);

  // Cargar certificados
  const loadCertificates = useCallback(
    async (sparePartId?: string) => {
      if (!companyId && !sparePartId) return;
      setIsLoading(true);
      setError(null);
      try {
        const certs = await sparePartsApi.certificates.list({
          spare_id: sparePartId,
          company_id: companyId,
        });
        setCertificates(certs);
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Error loading certificates');
        console.error('useSparePartsData - loadCertificates error:', err);
      } finally {
        setIsLoading(false);
      }
    },
    [companyId]
  );

  // Crear recambio
  const createSparePart = useCallback(
    async (data: Partial<SparePart>): Promise<SparePart> => {
      setError(null);
      try {
        const newSparePart = await sparePartsApi.spareParts.create({
          ...data,
          company_id: companyId,
        });
        setSpareParts((prev) => [...prev, newSparePart]);
        return newSparePart;
      } catch (err) {
        const errMsg = err instanceof Error ? err.message : 'Error creating spare part';
        setError(errMsg);
        throw err;
      }
    },
    [companyId]
  );

  // Actualizar recambio
  const updateSparePart = useCallback(
    async (id: string, data: Partial<SparePart>): Promise<SparePart> => {
      setError(null);
      try {
        const updated = await sparePartsApi.spareParts.update(id, data);
        setSpareParts((prev) => prev.map((s) => (s.id === id ? updated : s)));
        return updated;
      } catch (err) {
        const errMsg = err instanceof Error ? err.message : 'Error updating spare part';
        setError(errMsg);
        throw err;
      }
    },
    []
  );

  // Registrar movimiento de stock
  const recordStockMovement = useCallback(
    async (data: any): Promise<StockMovement> => {
      setError(null);
      try {
        const movement = await sparePartsApi.stock.recordMovement(data);
        // Recargar niveles de stock tras movimiento
        await loadStockLevels();
        return movement;
      } catch (err) {
        const errMsg = err instanceof Error ? err.message : 'Error recording stock movement';
        setError(errMsg);
        throw err;
      }
    },
    [loadStockLevels]
  );

  // Obtener detalle de recambio
  const getSparePartDetail = useCallback(
    async (id: string): Promise<SparePart & { stock_history: StockMovement[] }> => {
      setError(null);
      try {
        return await sparePartsApi.spareParts.getById(id);
      } catch (err) {
        const errMsg = err instanceof Error ? err.message : 'Error loading spare part detail';
        setError(errMsg);
        throw err;
      }
    },
    []
  );

  // Derive: stocks con alerta
  const alertStocks = stockLevels.filter((s) => s.alert_level === 'yellow');
  const criticalStocks = stockLevels.filter((s) => s.alert_level === 'red');

  // Auto-load al montar o cambiar dependencias
  useEffect(() => {
    if (autoLoad && companyId) {
      loadSpareParts();
      loadStockLevels();
    }
  }, [autoLoad, companyId, loadSpareParts, loadStockLevels]);

  return {
    // State
    spareParts,
    manufacturers,
    stockLevels,
    certificates,
    isLoading,
    error,

    // Methods
    loadSpareParts,
    loadManufacturers,
    loadStockLevels,
    loadCertificates,
    createSparePart,
    updateSparePart,
    recordStockMovement,
    getSparePartDetail,

    // Derived
    alertStocks,
    criticalStocks,
  };
}

export default useSparePartsData;
