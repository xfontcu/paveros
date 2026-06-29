# Módulo SPARE_PARTS (Recambios) v1.0

## Descripción General
Módulo completo de gestión de repuestos (spare parts) para PaverOS. Incluye tablas, triggers, RLS, índices e integración IATF 16949 para trazabilidad cradle-to-grave.

---

## Tablas Principales

### 1. **spare_parts** (Maestro de recambios)
Definde la especificación, proveedor, costo y estado de cada recambio.

```sql
SELECT id, part_number, name, supplier_id, cost, lead_time_days, status
FROM maintenance.spare_parts
WHERE company_id = @user_company_id;
```

**Columnas clave:**
- `id` (UUID): PK
- `company_id` (UUID): FK box00_adn.companies → **RLS filter**
- `die_id` (UUID): FK engineering.dies (opcional, recambio asociado a troquel)
- `part_number` (NVARCHAR 100): Código único por empresa
- `cost` (DECIMAL): Precio unitario en EUR/USD
- `lead_time_days` (INT): Días de entrega proveedor
- `status` (NVARCHAR): ACTIVE | OBSOLETE | DISCONTINUED | SUSPENDED
- `is_demo_data` (BIT): 1=modo IMPLEMENTACION, 0=modo REAL

**Índices:**
- `IX_sp_company_part` (clustered): `(company_id, part_number)`
- `IX_sp_part_number`: búsqueda rápida por código

**RLS:** 
```sql
CREATE SECURITY POLICY sp_rls_spare_parts
    ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
    ON maintenance.spare_parts;
```

---

### 2. **spare_inventory** (Stock por almacén)
Cantidad disponible de cada recambio en cada almacén, con reservas.

```sql
-- Ver inventario disponible (RLS automático)
SELECT si.id, si.part_id, sp.part_number, sp.name,
       si.warehouse_id, si.quantity, si.reserved, si.available
FROM maintenance.spare_inventory si
JOIN maintenance.spare_parts sp ON si.part_id = sp.id
WHERE si.company_id = @user_company_id
  AND si.available > 0;
```

**Columnas clave:**
- `id` (UUID): PK
- `part_id` (UUID): FK spare_parts
- `warehouse_id` (UUID): FK logistics.warehouses
- `quantity` (INT): Stock total
- `reserved` (INT): Cantidad reservada (work orders, production)
- `available` (INT): Computed = quantity - reserved
- `last_movement` (DATETIME2): Últiimo movimiento
- `is_demo_data` (BIT): Dual-modo

**Índices:**
- `IX_si_company_part` (clustered): `(company_id, part_id)`
- `IX_si_warehouse_available`: `(warehouse_id, available DESC)` — búsqueda rápida de almacenes con stock

**CHECK constraints:**
```sql
CHECK (quantity >= 0 AND reserved >= 0)
```

**RLS:** Heredado de sparse_parts por company_id

---

### 3. **spare_movements** (Auditoría de movimientos)
Log detallado de cada transacción (inbound, outbound, transfer, adjustment, scrap, return).

```sql
-- Ver historial de movimientos de un recambio
SELECT id, movement_type, quantity, from_warehouse, to_warehouse,
       reason, created_at, created_by
FROM maintenance.spare_movements
WHERE part_id = @part_id
  AND company_id = @user_company_id
ORDER BY created_at DESC;
```

**Columnas clave:**
- `id` (UUID): PK
- `part_id` (UUID): FK spare_parts
- `movement_type` (NVARCHAR): INBOUND | OUTBOUND | TRANSFER | ADJUSTMENT | RETURN | SCRAP
- `quantity` (INT): Cantidad movida (siempre > 0)
- `from_warehouse`, `to_warehouse` (UUID): FK logistics.warehouses
- `reason` (NVARCHAR): Motivo textual ("Replenish", "WO-M2041-001", "Damaged lot", etc.)
- `reference_id` (UUID): FK a work_order.id, production_order.id, etc.
- `reference_type` (NVARCHAR): WORK_ORDER | PRODUCTION_ORDER | QUALITY_HOLD
- `lot_id` (UUID, nullable): FK materials.material_lots (IATF trazabilidad)
- `lot_trace_id` (UUID, nullable): FK spare_part_lot_traceability
- `created_at` (DATETIME2): Timestamp automático

**Índices:**
- `IX_spm_timestamp` (clustered): `(company_id, created_at DESC)`
- `IX_spm_part_timestamp`: `(part_id, created_at DESC)` — historial por recambio

**Triggers:**
- `tr_spare_inventory_update`: INSERT → actualiza spare_inventory (quantity, available)
- `tr_spare_movement_audit`: INSERT → registra en dome_audit.spare_movements_audit

**RLS:** Por company_id

---

### 4. **spare_subcontract** (Subcontratos fabricación)
Seguimiento de órdenes a subcontratistas para fabricación/reparación de recambios.

```sql
-- Ver órdenes pendientes de entrega
SELECT id, part_id, subcontractor_id, status, delivery_date, actual_delivery_date
FROM maintenance.spare_subcontract
WHERE company_id = @user_company_id
  AND status NOT IN ('DELIVERED', 'CANCELLED')
ORDER BY delivery_date ASC;
```

**Columnas clave:**
- `id` (UUID): PK
- `part_id` (UUID): FK spare_parts
- `subcontractor_id` (UUID): FK master.subcontractors
- `status` (NVARCHAR): QUOTED | ORDERED | MANUFACTURING | QUALITY_CHECK | DELIVERED | CANCELLED
- `quantity_ordered` (INT)
- `unit_cost` (DECIMAL): Costo unitario para esta orden
- `start_date`, `delivery_date` (DATE): Hitos
- `actual_delivery_date` (DATE, nullable): Entrega real
- `drawing_version`, `material_specification`, `quality_agreement_reference` (NVARCHAR): Trazabilidad IATF
- `is_demo_data` (BIT): Dual-modo

**Índices:**
- `IX_ss_company_part` (clustered): `(company_id, part_id)`
- `IX_ss_delivery_date`: `(delivery_date)` filtered donde status NOT IN ('DELIVERED', 'CANCELLED')

**RLS:** Por company_id

---

## Triggers Instalados

### 1. **tr_spare_inventory_update**
**Tabla:** maintenance.spare_movements
**Evento:** AFTER INSERT

Auto-actualiza spare_inventory cuando se inserta movimiento:
- **INBOUND** → `quantity += qty`
- **OUTBOUND / TRANSFER / SCRAP / RETURN** → `quantity -= qty`
- **ADJUSTMENT** → `quantity += qty` (delta)

Ejemplo:
```sql
-- Insertar inbound de 50 unidades
INSERT INTO maintenance.spare_movements (
    company_id, part_id, movement_type, quantity,
    from_warehouse, to_warehouse, reason, created_by
)
VALUES (
    '20000000-0000-0000-0000-000000000001',  -- Bosch
    (SELECT id FROM maintenance.spare_parts WHERE part_number='BSH-SPRING-001'),
    'INBOUND',
    50,
    NULL,  -- from_warehouse NULL para INBOUND
    '60000000-0000-0000-0000-000000000001',  -- to_warehouse = almacén central
    'Replenish - PO-2024-001',
    'SYSTEM'
);
-- ↓ Trigger ejecuta: UPDATE spare_inventory SET quantity = quantity + 50 WHERE part_id=...
```

### 2. **tr_spare_audit**
**Tabla:** maintenance.spare_parts
**Evento:** AFTER INSERT, UPDATE, DELETE

Registra cambios en `dome_audit.spare_parts_audit`:
```sql
-- Ver auditoría de cambios a un recambio
SELECT operation, part_number, name, cost, status, audit_timestamp, audit_user
FROM dome_audit.spare_parts_audit
WHERE part_id = @part_id
ORDER BY audit_timestamp DESC;
```

### 3. **tr_spare_movement_audit**
**Tabla:** maintenance.spare_movements
**Evento:** AFTER INSERT

Duplica cada movimiento en `dome_audit.spare_movements_audit` para trazabilidad.

### 4. **tr_spare_inventory_reserved_check** (opcional)
Si se necesita evitar overselling:
```sql
-- INSERT en spare_movements OUTBOUND debe validar
-- available >= quantity solicitado
IF (SELECT available FROM spare_inventory WHERE id=@inv_id) < @qty
    RAISERROR('Insuficiente stock disponible', 16, 1);
```

---

## RLS (Row-Level Security)

Todas las tablas heredan filtro automático por `company_id` usando:
```sql
SECURITY POLICY sp_rls_spare_parts
    FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
```

**Efecto:**
- Xavier (company_id = Grupo Pàver) ve solo recambios de Pàver + sus 3 companies
- Usuario de Relem ve solo su propia compañía
- db_owner (SQL auth) bypasa RLS

**Verificación:**
```sql
-- Como usuario DB (con RLS activo)
SELECT COUNT(*) FROM maintenance.spare_parts;
-- Resultado: solo filas donde company_id = @user_company_id_guid
```

---

## Inserción de Datos de Ejemplo

El script inserta automáticamente **10 spare parts Bosch** (M-2395) con inventarios:

```sql
-- Ver datos de ejemplo insertados
SELECT part_number, name, cost, lead_time_days, status, is_demo_data
FROM maintenance.spare_parts
WHERE company_id = '20000000-0000-0000-0000-000000000001'  -- Bosch
ORDER BY part_number;
```

**Datos:**
| part_number | name | cost | lead_time | status |
|---|---|---|---|---|
| BSH-SPRING-001 | Muelle de compresión principal | 12.50 EUR | 14d | ACTIVE |
| BSH-PIN-001 | Pasador de alineación Ø8x50 | 3.75 EUR | 21d | ACTIVE |
| BSH-BUSHING-A1 | Buje de desgaste A1 | 8.20 EUR | 7d | ACTIVE |
| ... | ... | ... | ... | ... |

---

## Casos de Uso

### Caso 1: Reemplazo de componente en Work Order

```python
# backend/routes/work_orders.py

@router.post("/work-orders/{id}/components")
async def add_work_order_component(
    id: str,
    component: MaintenanceSheetComponent,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    """
    Agregar acción a componente (replaced, removed, ground, etc.)
    """
    
    if component.action_type == "replaced":
        # 1. Obtener nueva pieza del inventario
        inventory = db.query(SpareInventory).filter(
            SpareInventory.id == component.spare_part_id,
            SpareInventory.company_id == user.company_id
        ).first()
        
        if not inventory or inventory.available < 1:
            raise HTTPException(status_code=400, detail="No hay stock")
        
        # 2. Crear movimiento OUTBOUND
        movement = SpareMovement(
            company_id=user.company_id,
            part_id=inventory.part_id,
            movement_type="OUTBOUND",
            quantity=1,
            from_warehouse=inventory.warehouse_id,
            to_warehouse=None,  # Sale del almacén
            reason=f"WO-{id}-replaced",
            reference_id=id,
            reference_type="WORK_ORDER"
        )
        db.add(movement)
        
        # 3. Trigger automático → spare_inventory.available -= 1
        db.commit()
        
        # 4. Registrar en work_order_components
        wo_component = WorkOrderComponent(
            work_order_id=id,
            component_def_id=component.component_def_id,
            spare_part_id=component.spare_part_id,
            action="replaced",
            installed_at=datetime.utcnow()
        )
        db.add(wo_component)
        db.commit()
        
        return {"status": "ok", "spare_part_id": component.spare_part_id}
    
    elif component.action_type == "removed":
        # Registrar pieza retirada con destino (afilado, chatarra, etc.)
        ...
```

### Caso 2: Reabastecimiento Automático

```sql
-- Trigger/stored procedure: si stock cae bajo reorder_level, generar PO
CREATE PROCEDURE sp_auto_reorder_spare_parts
    @company_id UNIQUEIDENTIFIER
AS
BEGIN
    -- Partes por debajo del nivel de reorden
    SELECT sp.id, sp.part_number, sp.reorder_quantity,
           COALESCE(SUM(si.available), 0) as total_available
    FROM maintenance.spare_parts sp
    LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
    WHERE sp.company_id = @company_id
      AND sp.status = 'ACTIVE'
    GROUP BY sp.id, sp.part_number, sp.reorder_quantity
    HAVING COALESCE(SUM(si.available), 0) <= sp.reorder_level;
    
    -- Para cada parte, crear Purchase Order a supplier
    -- (integración con master.suppliers)
END;
```

### Caso 3: Query Disponibilidad por Almacén

```sql
-- Dashboard: Stock por almacén y recambio
SELECT 
    lw.name AS warehouse,
    sp.part_number,
    sp.name,
    si.quantity,
    si.reserved,
    si.available,
    CAST(ROUND(CAST(si.available AS FLOAT) / sp.reorder_quantity * 100, 1) AS DECIMAL(5,1)) AS pct_reorder_qty
FROM maintenance.spare_inventory si
JOIN maintenance.spare_parts sp ON si.part_id = sp.id
JOIN logistics.warehouses lw ON si.warehouse_id = lw.id
WHERE si.company_id = @user_company_id
  AND sp.status = 'ACTIVE'
ORDER BY lw.name, sp.part_number;
```

### Caso 4: Trazabilidad IATF (Recall)

```sql
-- Rastrear lote material de un recambio defectuoso
SELECT 
    splt.id AS lot_trace_id,
    splt.production_lot,
    splt.material_lot_id,
    ml.batch_number,
    ml.supplier_id,
    COUNT(DISTINCT spm.id) AS num_movements
FROM maintenance.spare_part_lot_traceability splt
LEFT JOIN materials.material_lots ml ON splt.material_lot_id = ml.id
LEFT JOIN maintenance.spare_movements spm ON splt.lot_trace_id = spm.lot_trace_id
WHERE splt.spare_part_id = @part_id
  AND splt.company_id = @company_id
GROUP BY splt.id, splt.production_lot, splt.material_lot_id, ml.batch_number, ml.supplier_id;
```

---

## Backend Integration (FastAPI)

### Esquemas Pydantic

```python
# core/backend/schemas/spare_parts.py

from pydantic import BaseModel, Field
from typing import Optional
from datetime import datetime
from uuid import UUID
from enum import Enum

class SparePartStatus(str, Enum):
    ACTIVE = "ACTIVE"
    OBSOLETE = "OBSOLETE"
    DISCONTINUED = "DISCONTINUED"
    SUSPENDED = "SUSPENDED"

class MovementType(str, Enum):
    INBOUND = "INBOUND"
    OUTBOUND = "OUTBOUND"
    TRANSFER = "TRANSFER"
    ADJUSTMENT = "ADJUSTMENT"
    RETURN = "RETURN"
    SCRAP = "SCRAP"

class SparePartCreate(BaseModel):
    part_number: str = Field(..., min_length=1, max_length=100)
    name: str = Field(..., min_length=1, max_length=255)
    description: Optional[str] = None
    supplier_id: Optional[UUID] = None
    cost: float = Field(default=0, ge=0)
    lead_time_days: int = Field(default=14, ge=1)
    status: SparePartStatus = SparePartStatus.ACTIVE
    reorder_level: int = Field(default=5, ge=1)
    reorder_quantity: int = Field(default=20, ge=1)
    die_id: Optional[UUID] = None

class SparePartResponse(SparePartCreate):
    id: UUID
    company_id: UUID
    is_demo_data: bool
    created_at: datetime
    created_by: str

class SpareMovementCreate(BaseModel):
    part_id: UUID
    movement_type: MovementType
    quantity: int = Field(..., gt=0)
    from_warehouse: Optional[UUID] = None
    to_warehouse: Optional[UUID] = None
    reason: str = Field(..., min_length=1, max_length=255)
    reference_id: Optional[UUID] = None
    reference_type: Optional[str] = None
    lot_id: Optional[UUID] = None

class SpareMovementResponse(SpareMovementCreate):
    id: UUID
    company_id: UUID
    created_at: datetime
    created_by: str

class SpareInventoryResponse(BaseModel):
    id: UUID
    part_id: UUID
    warehouse_id: UUID
    quantity: int
    reserved: int
    available: int  # computed
    last_movement: Optional[datetime]
    last_movement_type: Optional[str]
```

### Routes Básicas

```python
# core/backend/routes/spare_parts.py

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session
from typing import List
from uuid import UUID

router = APIRouter(prefix="/spare-parts", tags=["spare-parts"])

@router.get("", response_model=List[SparePartResponse])
async def list_spare_parts(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=500),
    part_number: Optional[str] = Query(None),
    status: Optional[SparePartStatus] = Query(None)
):
    """Lista de recambios (RLS: solo company del usuario)"""
    query = db.query(SparePart).filter(SparePart.company_id == user.company_id)
    
    if part_number:
        query = query.filter(SparePart.part_number.ilike(f"%{part_number}%"))
    if status:
        query = query.filter(SparePart.status == status)
    
    return query.offset(skip).limit(limit).all()

@router.get("/{part_id}", response_model=SparePartResponse)
async def get_spare_part(
    part_id: UUID,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    """Detalle de recambio"""
    part = db.query(SparePart).filter(
        SparePart.id == part_id,
        SparePart.company_id == user.company_id  # RLS
    ).first()
    if not part:
        raise HTTPException(status_code=404, detail="Recambio no encontrado")
    return part

@router.post("", response_model=SparePartResponse)
async def create_spare_part(
    part: SparePartCreate,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    """Crear nuevo recambio"""
    db_part = SparePart(
        **part.dict(),
        company_id=user.company_id,
        created_by=user.email
    )
    db.add(db_part)
    db.commit()
    db.refresh(db_part)
    return db_part

@router.get("/{part_id}/inventory", response_model=List[SpareInventoryResponse])
async def get_part_inventory(
    part_id: UUID,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    """Stock del recambio por warehouse"""
    inventories = db.query(SpareInventory).filter(
        SpareInventory.part_id == part_id,
        SpareInventory.company_id == user.company_id
    ).all()
    return inventories

@router.post("/{part_id}/movements", response_model=SpareMovementResponse)
async def create_movement(
    part_id: UUID,
    movement: SpareMovementCreate,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user)
):
    """Registrar movimiento de recambio"""
    # Validar que la parte existe y pertenece al usuario
    part = db.query(SparePart).filter(
        SparePart.id == part_id,
        SparePart.company_id == user.company_id
    ).first()
    if not part:
        raise HTTPException(status_code=404, detail="Recambio no encontrado")
    
    # Validar stock para OUTBOUND
    if movement.movement_type in ["OUTBOUND", "TRANSFER", "SCRAP"]:
        inventory = db.query(SpareInventory).filter(
            SpareInventory.part_id == part_id,
            SpareInventory.warehouse_id == movement.from_warehouse
        ).first()
        if not inventory or inventory.available < movement.quantity:
            raise HTTPException(status_code=400, detail="Stock insuficiente")
    
    # Crear movimiento (trigger automático actualiza inventory)
    db_movement = SpareMovement(
        **movement.dict(),
        company_id=user.company_id,
        created_by=user.email
    )
    db.add(db_movement)
    db.commit()
    db.refresh(db_movement)
    
    return db_movement

@router.get("/{part_id}/movements", response_model=List[SpareMovementResponse])
async def get_part_movements(
    part_id: UUID,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=1000)
):
    """Historial de movimientos (auditoría)"""
    movements = db.query(SpareMovement).filter(
        SpareMovement.part_id == part_id,
        SpareMovement.company_id == user.company_id
    ).order_by(SpareMovement.created_at.desc()).offset(skip).limit(limit).all()
    return movements
```

---

## Frontend Integration (React)

### Componentes Sugeridos

```typescript
// core/frontend/src/pages/SpareParts/SparePartsList.tsx

import React, { useState } from 'react';
import { useQuery } from 'react-query';
import { api } from '@/services/api';
import { Table, Button, Input, Select, Tag, Popconfirm } from 'antd';
import { PlusOutlined, DeleteOutlined, EditOutlined } from '@ant-design/icons';

export function SparePartsList() {
  const [filters, setFilters] = useState({
    part_number: '',
    status: null,
  });

  const { data: spareParts, isLoading } = useQuery(
    ['spareParts', filters],
    () => api.get('/spare-parts', { params: filters })
  );

  const columns = [
    {
      title: 'Código',
      dataIndex: 'part_number',
      key: 'part_number',
      width: 150,
      sorter: (a, b) => a.part_number.localeCompare(b.part_number),
    },
    {
      title: 'Descripción',
      dataIndex: 'name',
      key: 'name',
      width: 300,
    },
    {
      title: 'Costo',
      dataIndex: 'cost',
      key: 'cost',
      render: (cost) => `€ ${cost.toFixed(2)}`,
      width: 100,
    },
    {
      title: 'Lead Time',
      dataIndex: 'lead_time_days',
      key: 'lead_time',
      render: (days) => `${days}d`,
      width: 80,
    },
    {
      title: 'Estado',
      dataIndex: 'status',
      key: 'status',
      render: (status) => (
        <Tag color={status === 'ACTIVE' ? 'green' : 'red'}>
          {status}
        </Tag>
      ),
      width: 100,
    },
    {
      title: 'Acciones',
      key: 'actions',
      render: (_, record) => (
        <>
          <Button
            type="link"
            icon={<EditOutlined />}
            onClick={() => console.log('Edit', record.id)}
          />
          <Popconfirm
            title="¿Eliminar?"
            onConfirm={() => console.log('Delete', record.id)}
          >
            <Button type="link" danger icon={<DeleteOutlined />} />
          </Popconfirm>
        </>
      ),
    },
  ];

  return (
    <div className="spare-parts-list">
      <div style={{ marginBottom: 16 }}>
        <Button type="primary" icon={<PlusOutlined />}>
          Nuevo Recambio
        </Button>
        <Input
          placeholder="Buscar por código..."
          style={{ width: 300, marginLeft: 16 }}
          onChange={(e) => setFilters({ ...filters, part_number: e.target.value })}
        />
        <Select
          placeholder="Estado"
          style={{ width: 150, marginLeft: 8 }}
          onChange={(status) => setFilters({ ...filters, status })}
          options={[
            { label: 'Activos', value: 'ACTIVE' },
            { label: 'Obsoletos', value: 'OBSOLETE' },
          ]}
        />
      </div>

      <Table
        columns={columns}
        dataSource={spareParts}
        loading={isLoading}
        rowKey="id"
        pagination={{ pageSize: 50 }}
      />
    </div>
  );
}

// core/frontend/src/pages/SpareParts/SparePartDetail.tsx

import React from 'react';
import { useParams } from 'react-router-dom';
import { useQuery } from 'react-query';
import { api } from '@/services/api';
import { Card, Tabs, Statistic, Row, Col, Table, Button } from 'antd';
import { PlusOutlined } from '@ant-design/icons';

export function SparePartDetail() {
  const { partId } = useParams();

  const { data: part } = useQuery(
    ['sparePart', partId],
    () => api.get(`/spare-parts/${partId}`)
  );

  const { data: inventory } = useQuery(
    ['sparePartInventory', partId],
    () => api.get(`/spare-parts/${partId}/inventory`)
  );

  const { data: movements } = useQuery(
    ['sparePartMovements', partId],
    () => api.get(`/spare-parts/${partId}/movements?limit=50`)
  );

  if (!part) return <div>Cargando...</div>;

  const totalStock = inventory?.reduce((sum, inv) => sum + inv.quantity, 0) || 0;
  const totalAvailable = inventory?.reduce((sum, inv) => sum + inv.available, 0) || 0;

  return (
    <div>
      <Card title={`${part.part_number} - ${part.name}`}>
        <Row gutter={16}>
          <Col span={6}>
            <Statistic title="Costo Unitario" value={`€ ${part.cost.toFixed(2)}`} />
          </Col>
          <Col span={6}>
            <Statistic title="Lead Time" value={`${part.lead_time_days} días`} />
          </Col>
          <Col span={6}>
            <Statistic title="Stock Total" value={totalStock} />
          </Col>
          <Col span={6}>
            <Statistic title="Disponible" value={totalAvailable} />
          </Col>
        </Row>
      </Card>

      <Tabs
        items={[
          {
            key: 'inventory',
            label: 'Inventario por Almacén',
            children: (
              <Table
                columns={[
                  { title: 'Almacén', dataIndex: ['warehouse_id'], key: 'warehouse' },
                  { title: 'Cantidad', dataIndex: 'quantity', key: 'quantity' },
                  { title: 'Reservado', dataIndex: 'reserved', key: 'reserved' },
                  { title: 'Disponible', dataIndex: 'available', key: 'available' },
                  { title: 'Última Movimiento', dataIndex: 'last_movement', key: 'last_movement' },
                ]}
                dataSource={inventory}
              />
            ),
          },
          {
            key: 'movements',
            label: 'Movimientos (Auditoría)',
            children: (
              <>
                <Button type="primary" icon={<PlusOutlined />} style={{ marginBottom: 16 }}>
                  Nuevo Movimiento
                </Button>
                <Table
                  columns={[
                    { title: 'Tipo', dataIndex: 'movement_type', key: 'type' },
                    { title: 'Cantidad', dataIndex: 'quantity', key: 'quantity' },
                    { title: 'Desde Almacén', dataIndex: 'from_warehouse', key: 'from' },
                    { title: 'Hacia Almacén', dataIndex: 'to_warehouse', key: 'to' },
                    { title: 'Motivo', dataIndex: 'reason', key: 'reason' },
                    { title: 'Fecha', dataIndex: 'created_at', key: 'date' },
                    { title: 'Usuario', dataIndex: 'created_by', key: 'user' },
                  ]}
                  dataSource={movements}
                />
              </>
            ),
          },
        ]}
      />
    </div>
  );
}
```

---

## Validaciones y Constraints

| Constraint | Tabla | Descripción |
|---|---|---|
| `UQ_sp_partnumber_company` | spare_parts | part_number único por empresa |
| `UQ_si_part_warehouse` | spare_inventory | Un registro por part+warehouse |
| `CK (status IN ...)` | spare_parts | Estados permitidos |
| `CK (quantity >= 0)` | spare_inventory | No hay negativos |
| `CK (movement_type IN ...)` | spare_movements | Tipos de movimiento válidos |
| `CK (start_date <= delivery_date)` | spare_subcontract | Fechas consistentes |

---

## Próximos Pasos

1. **Backend Routes**: Crear endpoints (GET/POST/PUT/DELETE) en `core/backend/routes/spare_parts.py`
2. **Frontend Pages**: Implementar UI en `core/frontend/src/pages/SpareParts/`
3. **Reportes**: Dashboard de disponibilidad, lead-time analysis, supplier performance
4. **Integración Work Orders**: Linking automático para reemplazo de componentes
5. **APIs Externas**: Sincronización con catálogos de suppliers (SAP, EDI)
6. **Auditoría IATF**: Panel de compliance para trazabilidad material (lotes, recalls)

---

## Ejecución

```sql
-- En SSMS, ejecutar:
USE PaverBD;
GO

:r "F:\PaverOS\GrupoPaver\core\database\modules\spare_parts.sql"
GO
```

**Resultado esperado:**
- 5 tablas creadas ✓
- 4 triggers instalados ✓
- RLS configurado (si dome_iam existe) ✓
- 10 spare parts demo Bosch insertados ✓
- Índices creados ✓

---

## Contacto & Soporte

**Responsable:** Xavier Fontcuberta (Director PaverOS)  
**Email:** xfontcuberta@paver.es  
**Slack:** #paveros-backend

