"""
Schemas para creación integrada de componentes con autocodificación MDCT v6.4
y gestión de lotes de fabricación.

Soporta dos flujos:
1. GRINDING_CAPABLE: Componentes que se afilan (herramientas de corte)
2. DIRECT_REPLACEMENT: Componentes que se reemplazan directamente (otros)
"""
from pydantic import BaseModel, Field
from typing import Optional
from uuid import UUID
from enum import Enum


class ComponentFlowType(str, Enum):
    """Tipos de flujo del componente"""
    GRINDING_CAPABLE = "grinding_capable"  # Se puede afilar (punzones, matrices)
    DIRECT_REPLACEMENT = "direct_replacement"  # Reemplazo directo (muelles, guías)


class ComponentTypeLayer(str, Enum):
    """Capas MDCT v6.4"""
    INFERIOR = "INFERIOR"
    INTERMEDIA = "INTERMEDIA"
    SUPERIOR = "SUPERIOR"


class ComponentCreationRequest(BaseModel):
    """Solicitud de creación de componente con autocodificación MDCT"""

    # Identificadores
    die_id: UUID = Field(..., description="UUID del troquel")

    # MDCT v6.4 - autocodificación
    mdct_layer: ComponentTypeLayer = Field(..., description="Capa MDCT (INFERIOR/INTERMEDIA/SUPERIOR)")
    mdct_sub_category: str = Field(..., min_length=2, max_length=40, description="Subcategoría MDCT")

    # Propiedades del componente
    material_name: str = Field(..., min_length=1, max_length=100, description="Material (ej: Acero AISI D2)")
    unit_cost_eur: float = Field(..., gt=0, description="Costo unitario en EUR")
    min_stock_level: int = Field(default=5, ge=1, description="Stock mínimo recomendado")

    # Especificaciones técnicas
    nominal_length_mm: Optional[float] = Field(None, description="Longitud nominal en mm")
    minimum_safe_length_mm: Optional[float] = Field(None, description="Longitud mínima segura para afilar (mm)")
    max_regrind_cycles: Optional[int] = Field(None, ge=1, description="Ciclos máximos de afilado")

    # Flujo del componente
    flow_type: ComponentFlowType = Field(..., description="GRINDING_CAPABLE o DIRECT_REPLACEMENT")

    # Manufactura - Lote de fabricación
    manufacturing_batch: Optional[str] = Field(None, max_length=50, description="Lote de manufactura")
    manufacturing_wo_id: Optional[UUID] = Field(None, description="ID de orden de fabricación que genera el lote")

    # Instancias iniciales (ej. creación de 5 copias del componente M-2110-01)
    initial_instance_count: int = Field(default=1, ge=1, le=100, description="Número de instancias a crear inicialmente")

    # Auditoría
    supplier_ref: Optional[str] = Field(None, max_length=50, description="Referencia del proveedor")
    notes: Optional[str] = Field(None, max_length=500, description="Notas adicionales")


class ComponentCreationResponse(BaseModel):
    """Respuesta de creación exitosa"""

    # IDs creados
    die_component_id: str = Field(..., description="UUID del componente en troquel")
    position_code: str = Field(..., description="Código de posición MDCT asignado")
    revision_code: str = Field(default="00", description="Revisión inicial")
    smart_code: str = Field(..., description="Código inteligente completo")

    # Instancias creadas
    instances_created: int = Field(..., description="Número de instancias creadas")
    barcode_ids: list = Field(default_factory=list, description="Códigos de barras de instancias")

    # Lote
    manufacturing_batch: Optional[str] = Field(None, description="Lote asignado")

    # Status
    status: str = Field(default="created", description="Estado: created, ready_for_use, etc")
    message: str = Field(..., description="Mensaje descriptivo")

    class Config:
        from_attributes = True


class ComponentUpdateRequest(BaseModel):
    """Actualización de componente existente"""

    material_name: Optional[str] = Field(None, min_length=1, max_length=100)
    unit_cost_eur: Optional[float] = Field(None, gt=0)
    min_stock_level: Optional[int] = Field(None, ge=1)
    nominal_length_mm: Optional[float] = None
    minimum_safe_length_mm: Optional[float] = None
    max_regrind_cycles: Optional[int] = Field(None, ge=1)
    supplier_ref: Optional[str] = Field(None, max_length=50)
    notes: Optional[str] = Field(None, max_length=500)

    class Config:
        # Solo campos que están presentes en el JSON
        exclude_unset = True
