"""
Esquemas Pydantic comunes reutilizados en toda la aplicación.
Incluye mixins de auditoría, respuestas paginadas y enumeraciones de empresa.
"""

from datetime import datetime
from enum import IntEnum
from typing import Generic, List, Optional, TypeVar

from pydantic import BaseModel, Field

T = TypeVar("T")


# --- Enumeración de Empresas del Grupo ---

class CompanyEnum(IntEnum):
    """Empresas del grupo corporativo."""
    GRUPO = 10
    PAVER = 20
    RELEM = 30
    FONTIME = 40


# --- Mixin de Auditoría ---

class AuditMixin(BaseModel):
    """Campos de auditoría presentes en la mayoría de entidades."""
    created_at: Optional[datetime] = None
    created_by: Optional[str] = None
    modified_at: Optional[datetime] = None
    modified_by: Optional[str] = None


# --- Respuesta Paginada Genérica ---

class PaginatedResponse(BaseModel, Generic[T]):
    """Respuesta paginada genérica para listados."""
    items: List[T] = Field(default_factory=list, description="Lista de elementos")
    total: int = Field(description="Total de elementos disponibles")
    page: int = Field(ge=1, description="Página actual")
    page_size: int = Field(ge=1, le=100, description="Elementos por página")

    @property
    def total_pages(self) -> int:
        """Calcula el número total de páginas."""
        if self.page_size <= 0:
            return 0
        return (self.total + self.page_size - 1) // self.page_size


# --- Respuesta API Estándar ---

class ApiResponse(BaseModel):
    """Respuesta estándar de la API."""
    success: bool = Field(description="Indica si la operación fue exitosa")
    message: str = Field(description="Mensaje descriptivo del resultado")
    data: Optional[dict] = Field(default=None, description="Datos adicionales de la respuesta")


# --- Parámetros de Paginación ---

class PaginationParams(BaseModel):
    """Parámetros estándar de paginación."""
    page: int = Field(default=1, ge=1, description="Número de página")
    page_size: int = Field(default=20, ge=1, le=100, description="Elementos por página")

    @property
    def offset(self) -> int:
        """Calcula el offset para la consulta SQL."""
        return (self.page - 1) * self.page_size
