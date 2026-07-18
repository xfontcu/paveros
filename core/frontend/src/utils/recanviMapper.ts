/**
 * Mapper de Recanvi: RecanviComponentData → Payload POST /recambios/register
 *
 * VERIFICACIÓN A5 MAPEO CORRECTO: 12 campos VISI
 * Frontend fields → Backend Pydantic schema (1:1 mapping)
 */

import { RecanviComponentData, RecanviBatchRegistration } from '../types/recanvi';

/**
 * Estructura exacta que el backend espera en RegisterComponentsRequest.components[]
 */
export interface RegisterComponentPayload {
  articulo: string;           // ← ART-001 (SKU/código artículo)
  posicion: string;           // ← "1" (posición en troquel)
  descripcion: string;        // ← descripción técnica
  revision: string;           // ← "A", "B", etc (default="A" en backend)
  cantidad: number;           // ← cantidad en troquel (>0)
  material: string;           // ← "Acero", "Aluminio", etc
  tratamiento: string;        // ← "Nitrurado", "Anodizado", etc
  acabado: string;            // ← "Pulido", "Mate", "Cromado", etc
  proveedor: string;          // ← Proveedor del componente
  medidas_brutas: string;     // ← "100x50x20"
  medidas_netas: string;      // ← "95x45x15"
  util_numero: string;        // ← Número de utilaje "U001"
}

/**
 * Estructura del payload para POST /api/v1/recambios/register
 */
export interface RegisterComponentsPayload {
  troquel_id: string;         // UUID (convertido a string)
  components: RegisterComponentPayload[];
  user_empresa_id: number;    // Empresa del usuario (RLS validation)
  origen: 'manual' | 'visi_file';
  archivo_nombre?: string | null;
}

/**
 * MAPPER: Transforma RecanviComponentData → RegisterComponentPayload
 *
 * Verificación exhaustiva (PASO 1 de A5):
 * ✓ articulo (campo 1/12)
 * ✓ posicion (campo 2/12)
 * ✓ descripcion (campo 3/12) - NOTA: no usar tildes que falten en backend
 * ✓ revision (campo 4/12) - fallback "A" si no existe
 * ✓ cantidad (campo 5/12)
 * ✓ material (campo 6/12)
 * ✓ tratamiento (campo 7/12)
 * ✓ acabado (campo 8/12)
 * ✓ proveedor (campo 9/12)
 * ✓ medidas_brutas (campo 10/12)
 * ✓ medidas_netas (campo 11/12)
 * ✓ util_numero (campo 12/12)
 */
export function mapComponentToRegisterPayload(
  component: RecanviComponentData
): RegisterComponentPayload {
  // Validación: asegurar que no hay undefined
  if (!component.articulo) {
    throw new Error('Component articulo is required');
  }
  if (!component.posicion) {
    throw new Error('Component posicion is required');
  }
  if (!component.descripcion) {
    throw new Error('Component descripcion is required');
  }
  if (component.cantidad === undefined || component.cantidad <= 0) {
    throw new Error('Component cantidad must be > 0');
  }
  if (!component.material) {
    throw new Error('Component material is required');
  }
  if (!component.tratamiento) {
    throw new Error('Component tratamiento is required');
  }
  if (!component.acabado) {
    throw new Error('Component acabado is required');
  }
  if (!component.proveedor) {
    throw new Error('Component proveedor is required');
  }
  if (!component.medidas_brutas) {
    throw new Error('Component medidas_brutas is required');
  }
  if (!component.medidas_netas) {
    throw new Error('Component medidas_netas is required');
  }
  if (!component.util_numero) {
    throw new Error('Component util_numero is required');
  }

  return {
    articulo: component.articulo,
    posicion: component.posicion,
    descripcion: component.descripcion,
    revision: component.revision || 'A',
    cantidad: component.cantidad,
    material: component.material,
    tratamiento: component.tratamiento,
    acabado: component.acabado,
    proveedor: component.proveedor,
    medidas_brutas: component.medidas_brutas,
    medidas_netas: component.medidas_netas,
    util_numero: component.util_numero,
  };
}

/**
 * BATCH MAPPER: Transforma array de RecanviComponentData → RecanviBatchRegistration
 *
 * Este es el payload exacto que se envía a POST /api/v1/recambios/register
 */
export function mapBatchToRegisterPayload(
  troquelId: string,
  components: RecanviComponentData[],
  userEmpresaId: number,
  origen: 'manual' | 'visi_file' = 'manual',
  archivoNombre?: string | null,
  usuarioId: string = 'system' // Default to system if not provided
): RecanviBatchRegistration {
  if (!troquelId) {
    throw new Error('troquel_id is required');
  }
  if (!components || components.length === 0) {
    throw new Error('At least one component is required');
  }
  if (userEmpresaId <= 0) {
    throw new Error('user_empresa_id must be > 0');
  }

  return {
    troquel_id: troquelId,
    components: components, // Use RecanviComponentData directly
    user_empresa_id: userEmpresaId,
    origen,
    archivo_nombre: archivoNombre || undefined,
    usuario_id: usuarioId,
  };
}

/**
 * Verificación de integridad: valida que el payload tenga todos los campos
 *
 * Retorna:
 * - { valid: true } si el payload es correcto
 * - { valid: false, errors: [...] } si hay problemas
 */
export function validateRegisterPayload(
  payload: any
): { valid: boolean; errors: string[] } {
  const errors: string[] = [];

  if (!payload.troquel_id) errors.push('troquel_id missing');
  if (!payload.components || !Array.isArray(payload.components)) {
    errors.push('components must be an array');
    return { valid: false, errors };
  }
  if (payload.components.length === 0) errors.push('components array is empty');
  if (payload.user_empresa_id === undefined || payload.user_empresa_id <= 0) {
    errors.push('user_empresa_id must be > 0');
  }
  if (!payload.usuario_id) {
    errors.push('usuario_id missing');
  }
  if (!payload.origen || !['manual', 'visi_file'].includes(payload.origen)) {
    errors.push('origen must be "manual" or "visi_file"');
  }

  // Validar cada componente
  payload.components.forEach((comp: any, idx: number) => {
    const requiredFields = [
      'articulo',
      'posicion',
      'descripcion',
      'cantidad',
      'material',
      'tratamiento',
      'acabado',
      'proveedor',
      'medidas_brutas',
      'medidas_netas',
      'util_numero',
    ];

    requiredFields.forEach((field) => {
      if (!comp[field]) {
        errors.push(`Component[${idx}].${field} missing or empty`);
      }
    });

    if (comp.cantidad && comp.cantidad <= 0) {
      errors.push(`Component[${idx}].cantidad must be > 0 (got ${comp.cantidad})`);
    }

    // revision es opcional, pero si existe debe ser string
    if (comp.revision && typeof comp.revision !== 'string') {
      errors.push(`Component[${idx}].revision must be string (got ${typeof comp.revision})`);
    }
  });

  return {
    valid: errors.length === 0,
    errors,
  };
}

/**
 * TABLA DE MAPEO EXPLÍCITO (para documentación)
 *
 * Frontend (RecanviComponentData)  →  Backend (RegisterComponentsRequest.components[])
 * ────────────────────────────────────────────────────────────────
 * articulo                         →  articulo (str)
 * posicion                         →  posicion (str)
 * descripcion                      →  descripcion (str)
 * revision (default "A")           →  revision (str, default="A")
 * cantidad                         →  cantidad (int, >0)
 * material                         →  material (str)
 * tratamiento                      →  tratamiento (str)
 * acabado                          →  acabado (str)
 * proveedor                        →  proveedor (str)
 * medidas_brutas                   →  medidas_brutas (str)
 * medidas_netas                    →  medidas_netas (str)
 * util_numero                      →  util_numero (str)
 * ────────────────────────────────────────────────────────────────
 *
 * Batch level:
 * troquel_id                       →  troquel_id (UUID as string)
 * user_empresa_id                  →  user_empresa_id (int, required for RLS)
 * origen                           →  origen (str: "manual" | "visi_file")
 * archivo_nombre                   →  archivo_nombre (str | null, optional)
 */
