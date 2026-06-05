# 14-Sostenibilidad — Recambios / Ingenieria / Paver

## Marco normativo sostenibilidad aplicado a Recambios

| Regulation / Norma | Aplicacion en Recambios                              | Implementacion BD   |
|--------------------|------------------------------------------------------|---------------------|
| PCF ISO 14067      | Huella carbono de recambios (embodied carbon)        | V629                |
| REACH              | Sustancias peligrosas en materiales y coatings       | V622                |
| 3TG (Dodd-Frank)   | Minerales conflictivos en aceros de herramienta      | V623                |
| CBAM               | Ajuste frontera carbono (importacion aceros EU)      | V624-V625           |
| ISO 14001:2015     | Aspectos ambientales gestion almacen recambios       | Activo              |

## PCF — Product Carbon Footprint recambios (V629)

Cada recambio tiene un valor `embodied_carbon_kgco2e` calculado o estimado:
- Componentes PAV-N: dato del proveedor (EPD) o base de datos ecoinvent
- Componentes PAV-F: calculado desde proceso mecanizado (kWh/kg) + material
- Recubrimientos PVD: ~0.3-0.8 kgCO2e por coating segun tipo

```sql
SELECT sp.paver_code, sp.description_es,
    pcf.embodied_carbon_kgco2e, pcf.carbon_source,
    pcf.last_updated_at
FROM recambios.spare_parts sp
LEFT JOIN sustainability.product_carbon_footprint pcf ON pcf.spare_part_id = sp.id
WHERE sp.is_active = 1
ORDER BY pcf.embodied_carbon_kgco2e DESC;
```

## REACH — Sustancias preocupacion (V622)

Los coatings PVD (TiN, TiCN, TiAlN, AlCrN, DLC) contienen precursores metalicos.
BD mantiene declaracion REACH por referencia:

```sql
SELECT sp.paver_code, rc.cas_number, rc.substance_name,
    rc.concentration_pct, rc.svhc_listed
FROM recambios.spare_parts sp
JOIN sustainability.reach_declarations rc ON rc.component_id = sp.id
WHERE rc.svhc_listed = 1;
```

## 3TG — Minerales conflictivos (V623)

Los aceros de herramienta 1.2379/1.2344 pueden contener trazas de Wolframio (W).
BD registra declaracion proveedor:

```sql
SELECT sup.name, sg.steel_grade,
    tg.tungsten_ppm, tg.tin_ppm, tg.tantalum_ppm, tg.gold_ppm,
    tg.conflict_free_certified
FROM suppliers.approved_suppliers sup
JOIN sustainability.three_tg_declarations tg ON tg.supplier_id = sup.id
JOIN master.steel_grades sg ON sg.id = tg.steel_grade_id;
```

## CBAM — Ajuste frontera carbono (V624-V625)

Para importaciones de acero desde fuera EU (proveedor no-EU):
- Declaracion CBAM anual obligatoria desde 2026
- BD registra `sustainability.cbam_declarations` con intensidad CO2 del proveedor
- Impacto economico estimado: 0.5-2 EUR/kg segun intensidad proveedor

## Objetivo sostenibilidad Recambios 2026

- Reducir huella carbono recambios en 10% vs 2025 (sustituyendo proveedores alta intensidad)
- 100% recambios criticos con declaracion REACH activa
- 0 minerales conflictivos sin certificar en stock

## Referencias

- V622 REACH, V623 3TG, V624-V625 CBAM, V629 PCF
- `sustainability.*` schema BD
- session_2026_05_31_sprint_concilio_audit_automotive.md
