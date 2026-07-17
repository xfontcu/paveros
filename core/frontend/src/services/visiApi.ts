import { api as axiosInstance } from './api';
import { AxiosProgressEvent } from 'axios';

/**
 * VISI Component Loader API Service
 * Handles all VISI .wkf file uploads and component extraction
 */

export interface ComponentVisiData {
  articulo: string;
  posicion: string;
  descripcion: string;
  revision: string;
  cantidad: number;
  material: string;
  tratamiento: string;
  acabado: string;
  proveedor: string;
  medidas_brutas: string;
  medidas_netas: string;
  util_numero: string;
}

export interface WkfLoadResponse {
  success: boolean;
  componentes_data: ComponentVisiData[];
  componentes_totales: number;
  componentes_con_posicion: number;
  mensaje: string;
  timestamp?: string;
  audit_id?: string;
}

export interface AuditHistoryItem {
  audit_id: string;
  timestamp: string;
  action: string;
  component?: string;
  user_id?: number;
  details?: string;
}

export const visiApi = {
  /**
   * Upload a .wkf file and extract components to database
   *
   * Endpoint: POST /api/v1/visi/load-wkf-json
   * Security: Requires authentication, RLS validated, rate limited (10/hour)
   *
   * @param file - The .wkf or .zip file to upload
   * @param dieNumber - Troquel/Die identifier (alphanumeric + - _)
   * @param empresaId - Company/Enterprise ID for RLS validation
   * @param onProgress - Optional callback for upload progress
   * @returns WkfLoadResponse with load status and audit ID
   * @throws Error if validation fails, RLS denied, rate limit exceeded, or upload fails
   */
  async loadWkfJson(
    file: File,
    dieNumber: string,
    empresaId: number,
    onProgress?: (progressEvent: AxiosProgressEvent) => void
  ): Promise<WkfLoadResponse> {
    const formData = new FormData();
    formData.append('file', file);

    try {
      const response = await axiosInstance.post<WkfLoadResponse>(
        '/api/v1/visi/load-wkf-json',
        formData,
        {
          params: {
            die_number: dieNumber.toUpperCase(),
            empresa_id: empresaId,
          },
          headers: {
            'Content-Type': 'multipart/form-data',
          },
          onUploadProgress: onProgress,
          timeout: 120000, // 2 minute timeout for large files
        }
      );

      if (!response.data.success) {
        throw new Error(response.data.message || 'Upload failed');
      }

      return response.data;
    } catch (error: any) {
      // Re-throw with enhanced error context
      if (error.response) {
        // Backend error response
        const errorData = error.response.data;
        const httpStatus = error.response.status;

        throw {
          status: httpStatus,
          message: errorData.detail || errorData.error || 'Upload failed',
          code: errorData.error,
          requestId: errorData.request_id,
          originalError: error,
          response: error.response,
        };
      } else if (error.request) {
        // Request made but no response
        throw {
          status: 0,
          message: 'No response from server. Check your connection.',
          originalError: error,
        };
      } else {
        // Error in request setup
        throw {
          status: 0,
          message: error.message || 'Unknown error',
          originalError: error,
        };
      }
    }
  },

  /**
   * Get componentes loaded from a specific .wkf file
   *
   * Endpoint: GET /api/v1/visi/componentes/{die_number}
   *
   * @param dieNumber - Troquel identifier
   * @param empresaId - Company ID for filtering
   * @returns List of components loaded from this die
   */
  async getComponentes(dieNumber: string, empresaId: number) {
    try {
      const response = await axiosInstance.get(
        `/api/v1/visi/componentes/${dieNumber}`,
        {
          params: {
            empresa_id: empresaId,
          },
        }
      );
      return response.data;
    } catch (error: any) {
      throw {
        status: error.response?.status || 0,
        message: error.response?.data?.detail || error.message,
        originalError: error,
      };
    }
  },

  /**
   * Get audit history for a specific load operation
   *
   * Endpoint: GET /api/v1/visi/audit/{audit_id}
   *
   * @param auditId - Audit ID from load response
   * @returns Audit trail entries
   */
  async getAuditHistory(auditId: string): Promise<AuditHistoryItem[]> {
    try {
      const response = await axiosInstance.get(
        `/api/v1/visi/audit/${auditId}`
      );
      return response.data.items || [];
    } catch (error: any) {
      throw {
        status: error.response?.status || 0,
        message: error.response?.data?.detail || error.message,
        originalError: error,
      };
    }
  },

  /**
   * Get load history for current user
   *
   * Endpoint: GET /api/v1/visi/history
   *
   * @param limit - Maximum number of records to return (default 50)
   * @returns Recent load history
   */
  async getLoadHistory(limit: number = 50) {
    try {
      const response = await axiosInstance.get(
        '/api/v1/visi/history',
        {
          params: { limit },
        }
      );
      return response.data;
    } catch (error: any) {
      throw {
        status: error.response?.status || 0,
        message: error.response?.data?.detail || error.message,
        originalError: error,
      };
    }
  },

  /**
   * Download audit trail as CSV
   *
   * @param auditId - Audit ID to download
   * @param filename - Optional custom filename
   */
  async downloadAuditCsv(auditId: string, filename?: string) {
    try {
      const response = await axiosInstance.get(
        `/api/v1/visi/audit/${auditId}/export`,
        {
          params: { format: 'csv' },
          responseType: 'blob',
        }
      );

      // Create blob and trigger download
      const url = window.URL.createObjectURL(new Blob([response.data]));
      const link = document.createElement('a');
      link.href = url;
      link.setAttribute('download', filename || `audit-${auditId}.csv`);
      document.body.appendChild(link);
      link.click();
      link.parentNode?.removeChild(link);
      window.URL.revokeObjectURL(url);
    } catch (error: any) {
      throw {
        status: error.response?.status || 0,
        message: error.response?.data?.detail || error.message,
        originalError: error,
      };
    }
  },
};
