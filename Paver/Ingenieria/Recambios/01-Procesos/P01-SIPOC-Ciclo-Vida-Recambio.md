# P01 SIPOC — Ciclo de Vida de Recambio

## SIPOC

| Suppliers                  | Inputs                                     | Process                               | Outputs                              | Customers                    |
|----------------------------|--------------------------------------------|---------------------------------------|--------------------------------------|------------------------------|
| Mantenimiento-Troqueles    | Necesidad recambio (averia/preventivo)     | 1. Busqueda en catalogo PaverBD       | Referencia PAV-N/F/S identificada    | Tecnico mantenimiento        |
| Diseno Ingenieria          | Plano + especificacion nuevo componente    | 2. Alta si referencia nueva           | Nueva entrada normalized_components  | Almacen Recambios            |
| Proveedor homologado        | Pieza fisica + albaranm + certificado MTR  | 3. Recepcion y verificacion calidad   | Stock actualizado en BD              | Produccion                   |
| Produccion                 | Senal consumo OT                           | 4. Deduccion stock por OT             | stock_quantity decrementado          | Taller Utillajes             |
| SAGE / Contabilidad        | Pedido de compra aprobado                  | 5. Reposicion automatica si < min     | PO generada en SAGE                  | Proveedor                    |
| BD PaverBD                 | Historial consumo, demand_forecasts V569   | 6. Ajuste stock_min via IA Hadley-W   | Parametros reorden actualizados      | Responsable Recambios        |
| Calidad (PPAP)             | Aprobacion PPAP recambio critico           | 7. Habilitacion uso produccion        | is_ppap_approved = 1 en BD           | Produccion                   |

## KPIs proceso

- Fill rate: % peticiones recambio atendidas desde stock en < 24h: objetivo >= 95%
- Precision inventario fisico vs BD: objetivo >= 99%
- Rotacion stock: objetivo 4-8 vueltas/ano

## Riesgos

| Riesgo                               | Mitigacion                                         |
|--------------------------------------|----------------------------------------------------|
| Stock cero recambio critico          | BCP V590 + stock seguridad definido                |
| Recambio no homologado por Calidad   | is_ppap_approved constraint antes de consumo       |
| Proveedor unico sin alternativa      | Politica 2 proveedores homologados por referencia critica|

## Referencias

- `recambios.spare_parts`, `master.normalized_components`
- V569 demand_forecasts, V590 v_bcp_critical_components
- IATF 16949:2016 clausula 8.4 (gestion proveedores externos)
