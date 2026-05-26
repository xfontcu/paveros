# PROMPT MAESTRO: Desarrollo Frontend PaverOS — Excelencia Error Cero

> **Uso:** Este documento es el prompt que guía TODO el desarrollo frontend de PaverOS.  
> Cada página, componente y función debe validarse contra estas reglas antes de considerarse completo.

---

## 1. Identidad del Proyecto

| Campo | Valor |
|-------|-------|
| **Sistema** | PaverOS — Sistema Nervioso Digital del Grupo Paver |
| **Longevidad** | 50 años |
| **Filosofía** | PGO (Principio de Generosidad Operativa) |
| **Stack** | HTML5 + CSS3 + JS Vanilla + Web Components (cero frameworks) |
| **Arquitectura** | PWA Mobile-First, Responsive, Offline-capable |
| **Seguridad** | Cúpula Cuántica (Caja 01) — Toda página requiere sesión |

---

## 2. Regla de Oro: Frontend Derivado de Tablas Maestras

> **PROHIBIDO** crear campos de formulario o columnas de grid que no existan en el esquema SQL.  
> El frontend es un **espejo** de la base de datos, no una interpretación libre.

### Flujo obligatorio para cada pantalla nueva:

```
Tabla SQL (esquema) → Archivo metadata.js (traducción) → maestro-grid (columnas)
                                                       → maestro-form (campos)
                                                       → barcode-viewer (si tiene código)
```

### Reglas de traducción SQL → Frontend:

| SQL | Frontend metadata.js |
|-----|----------------------|
| NVARCHAR(N) | type: 'text' con maxlength: N |
| INT, DECIMAL | type: 'number' |
| DATE | type: 'date' |
| DATETIME2 | type: 'datetime-local' |
| BIT | type: 'checkbox' |
| CHECK (valor IN (...)) | type: 'select' con options derivados del CHECK |
| NOT NULL | required: true |
| DEFAULT valor | defaultValue: valor |
| UNIQUEIDENTIFIER FK | type: 'lookup' (selector de entidad relacionada) |
| Campo computado (AS) | type: 'readonly' (se muestra pero no se edita) |

---

## 3. Mapa Universal de Códigos de Barras

> **Todo lo que tenga un código identificativo en el sistema DEBE poder generar un código de barras.**  
> El componente barcode-viewer es obligatorio en toda pantalla que muestre una entidad codificada.

### Inventario de Entidades Codificadas

| # | Entidad | Tabla SQL | Campo código | Ejemplo | Formato Barcode |
|---|---------|-----------|--------------|---------|-----------------|
| 1 | **Troquel** | dbo.Troqueles | troquel_codigo | M-2511 | Code 128 |
| 2 | **Pieza** | dbo.Piezas | pieza_codigo_cliente | 5F0821106B | Code 128 |
| 3 | **Componente (diseño)** | box16.die_components | smart_code_base | 3120-00-2251 | Code 128 + DataMatrix |
| 4 | **Componente (instancia)** | box16.component_instances | instance_smart_code | 3120-00-2251-01 | DataMatrix (DPM acero) |
| 5 | **Orden de Trabajo** | box16.work_orders | wo_number | OT-2026-0045 | Code 128 |
| 6 | **Orden de Compra** | box16.purchase_orders | po_number | PO-2026-0012 | Code 128 |
| 7 | **Ubicación Almacén** | box16.inventory_stock | location_code | ALM-A3-E2 | Code 128 |
| 8 | **Proveedor** | dbo.Proveedores | cif | B12345678 | Code 128 |

### Web Component barcode-viewer

```html
<!-- Uso universal en cualquier formulario -->
<barcode-viewer 
    code="M-2511" 
    format="CODE128"
    label="Troquel"
    print-enabled="true">
</barcode-viewer>

<!-- Para componentes fabricados (grabado sobre acero) -->
<barcode-viewer 
    code="3120-00-2251-01" 
    format="DataMatrix"
    label="Instancia"
    print-enabled="true"
    dpm-mode="true">
</barcode-viewer>
```

**Funcionalidades obligatorias:**
1. Renderizado automático (Code 128 o DataMatrix según format)
2. Botón **"Imprimir etiqueta"** (formato VDA 4902 para automoción)
3. Botón **"Copiar código"** al portapapeles
4. Actualización en **tiempo real** al cambiar el campo código del formulario
5. **Futuro:** Lectura de escáner USB/Bluetooth vía Web Serial API

---

## 4. Arquitectura de Componentes

### Web Components Maestros

| Componente | Archivo | Función |
|-----------|---------|---------|
| maestro-grid | maestro-grid.js | Grid paginado con búsqueda |
| maestro-form | maestro-form.js | Formulario dinámico con validación |
| barcode-viewer | barcode-viewer.js | **NUEVO** — Visualización/impresión de barcodes |

### Estructura de archivos por módulo

```
frontend/
├── index.html                  ← Menú principal
├── login.html                  ← Cúpula Cuántica
├── maestro-grid.js             ← Componente Grid
├── maestro-form.js             ← Componente Form
├── barcode-viewer.js           ← Componente Barcode (NUEVO)
│
├── troqueles/                  ← Módulo Troqueles
│   ├── troqueles_metadata.js   ← Derivado de dbo.Troqueles
│   ├── troqueles.html          ← Grid + Form + Barcode
│   └── troquel_bom.html        ← BOM molecular
│
├── piezas/                     ← Módulo Piezas
│   ├── piezas_metadata.js      ← Derivado de dbo.Piezas
│   └── piezas.html             ← Grid + Form + Barcode
│
├── recambios/                  ← Módulo Caja 16
│   ├── recambios_metadata.js   ← Derivado de box16.die_components
│   ├── recambios.html          ← Catálogo componentes
│   ├── instancias.html         ← Instancias físicas + Barcode MDCT
│   ├── stock.html              ← Inventario por ubicación
│   └── ordenes_trabajo.html    ← OTs de mantenimiento
│
├── proveedores/
│   ├── proveedores_metadata.js
│   └── proveedores.html
│
└── clientes/
    ├── clientes_metadata.js
    └── clientes.html
```

### Patrón obligatorio de cada _metadata.js

```javascript
// Ejemplo: troqueles_metadata.js
export const ENTITY = {
    name: 'Troquel',
    namePlural: 'Troqueles',
    table: 'dbo.Troqueles',
    primaryKey: 'troquel_id',
    barcodeField: 'troquel_codigo',   // ← Campo para el barcode
    barcodeFormat: 'CODE128',
};

export const GRID_COLUMNS = [
    { key: 'troquel_codigo', label: 'Código', visible: true },
    // ... derivados del esquema SQL
];

export const FORM_FIELDS = [
    { key: 'troquel_codigo', label: 'Código Troquel', type: 'text',
      required: true, maxlength: 50, hasBarcode: true },
    // ... derivados del esquema SQL
];
```

---

## 5. Reglas de Diseño Visual (PGO)

### Para el operario de planta (Industria 5.0)

| Regla | Detalle |
|-------|---------|
| **Visible a 5 metros** | Info crítica (código, estado, alertas) en fuente >=16px negrita |
| **Máximo 3 clics** | Cualquier acción debe completarse en <=3 interacciones |
| **Cero ambigüedad** | Los estados usan colores semafóricos: Verde OK, Amarillo Atención, Rojo Bloqueo |
| **Offline-first** | Toda pantalla debe funcionar sin conexión (PWA + cache local) |
| **Cero manuales** | Tooltips y ayuda contextual integrada en cada campo |

### Paleta de colores PaverOS

```css
:root {
    --paver-primary:    #0056b3;   /* Azul Paver — Confianza */
    --paver-secondary:  #007bff;   /* Azul Acción */
    --paver-success:    #28a745;   /* Verde — OK / Activo */
    --paver-warning:    #ffc107;   /* Amarillo — Atención */
    --paver-danger:     #dc3545;   /* Rojo — Bloqueo / Crítico */
    --paver-neutral:    #6c757d;   /* Gris — Inactivo */
    --paver-bg:         #f4f7f6;   /* Fondo general */
    --paver-surface:    #ffffff;   /* Tarjetas y formularios */
    --paver-border:     #e0e0e0;   /* Bordes sutiles */
}
```

### Tipografía

- **Título:** Arial, 1.5em, bold, var(--paver-primary)
- **Cuerpo:** Arial, 1em, normal, #333
- **Código/Barcode:** monospace, 1.1em (para alineación visual)

---

## 6. Checklist de Excelencia (Validar antes de commit)

Antes de considerar una pantalla terminada, debe cumplir **todos** estos puntos:

- [ ] **Cúpula:** La página redirige a login.html si no hay sesión
- [ ] **Derivado:** Los campos provienen de _metadata.js, que proviene del SQL
- [ ] **Barcode:** Si la entidad tiene código, existe barcode-viewer funcional
- [ ] **Responsive:** Funciona en 360px (móvil), 768px (tablet), 1200px+ (desktop)
- [ ] **PGO:** Un operario puede completar la acción principal en <=3 clics
- [ ] **Validación:** Los campos obligatorios (NOT NULL) se validan antes de guardar
- [ ] **Estados:** Los estados usan colores semafóricos y texto legible
- [ ] **Accesibilidad:** Labels asociados a inputs, contraste suficiente
- [ ] **Offline:** Los datos de catálogo se cachean localmente

---

## 7. Normativas de Referencia para Códigos de Barras

| Normativa | Aplicación |
|-----------|-----------|
| **ISO/IEC 15417** | Code 128 — Etiquetas adhesivas |
| **ISO/IEC 16022** | DataMatrix — Marcado directo en acero |
| **ISO/IEC 15415** | Calidad de impresión 2D |
| **ISO/IEC 15416** | Calidad de impresión lineal |
| **VDA 4902** | Etiquetas de transporte automoción |
| **IATF 16949** | Trazabilidad de calidad automotriz |
