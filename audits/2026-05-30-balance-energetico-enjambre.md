# ⚡ Balance Energético Enjambre Hub-Cajas vs Monolito
## Análisis ISO 14067 + 50001 — 2026-05-30

**Concilio Bloque C 2026-05-29 Experto 43 Energía** (#88) reportó: ADR-025 no incluye análisis huella carbono propia infraestructura TI. Sin esto:
- ISO 14001 boundary incompleto del SGA
- ISO 14067 Scope 2 falta para clientes OEM auditando PCF
- ISO 50001 (Energy Management) sin baseline para SEU (Significant Energy Use)

Este análisis lo cuantifica.

---

## 1. Baseline Monolito (estado actual)

| Componente | Consumo (W) | h/día | kWh/día | kWh/año | Notas |
|------------|-------------|-------|---------|---------|-------|
| Servidor SQL + IA monolito | 500-600 W (load típica) | 24 | 12-14 | 4.380-5.110 | GPU paverbd-unified:72b activa media jornada |
| Switch/firewall | 50 W | 24 | 1.2 | 438 | Single switch industrial |
| Backup NAS | 60 W | 24 | 1.4 | 511 | |
| UPS overhead | ~10% | — | — | ~540 | |
| **TOTAL MONOLITO** | | | | **~5.500-6.600 kWh/año** | |

**Factor emisión grid España REE 2025**: 0.18 kg CO2eq/kWh
**Emisiones monolito**: **~990-1.188 kg CO2eq/año** (Scope 2)

---

## 2. Proyección Enjambre H5 (15 cajas completo)

| Componente | Cantidad | W/unidad | h/día | kWh/día total | kWh/año total |
|------------|----------|----------|-------|---------------|---------------|
| Hub primary (32GB RAM, GPU A100 40GB) | 1 | 600-800 W | 24 | 16.8 | 6.132 |
| Hub secondary (idem) | 1 | 600-800 W | 24 | 16.8 | 6.132 |
| Caja departamental (Intel NUC industrial + GPU 16GB) | 15 | 150-250 W | 24 | 72 | 26.280 |
| Switch industrial (cada caja) | 15 | 20 W | 24 | 7.2 | 2.628 |
| Switch core LAN cifrada | 2 | 100 W | 24 | 4.8 | 1.752 |
| Firewall edge | 2 | 80 W | 24 | 3.8 | 1.387 |
| GSM gateway out-of-band (ADR-026) | 2 | 10 W | 24 | 0.5 | 175 |
| UPS overhead (10%) | — | — | — | 12.2 | 4.449 |
| Cooling adicional Hub | 2 | 200 W | 12 | 4.8 | 1.752 |
| **TOTAL ENJAMBRE H5** | | | | **~139 kWh/día** | **~50.687 kWh/año** |

**Aplicando PUE 1.5** (data center industrial típico): **~76.030 kWh/año**

**Emisiones enjambre H5**: **~13.685 kg CO2eq/año** (Scope 2)

---

## 3. Delta y mitigación

| Métrica | Monolito | Enjambre H5 | Δ |
|---------|----------|-------------|----|
| kWh/año | ~6.000 | ~76.000 | **+12.7×** (no +3-5× como estimación inicial) |
| CO2eq kg/año | ~1.080 | ~13.685 | **+12.7×** |
| Coste eléctrico anual (0.18€/kWh) | ~1.080€ | ~13.685€ | **+12.605€/año** |

**Δ real es MAYOR que la estimación inicial Concilio (+3-5×)**. Razón: el enjambre tiene Hub HA dual + 15 cajas + cooling + UPS, no solo "más servidores".

### Mitigaciones cache LRU O6 + tier IA O2

ADR-025 D-ARCH-02 (cache LRU O6 + tier O2):
- **85-90% queries resueltas localmente en cajas** (experts:7b + cache hit 100K entries 72b)
- **10-15% escala al Hub 72b**

Impacto energético:
- Hub 72b activo solo 10-15% del tiempo (consumo medio Hub baja a ~400W)
- Ahorro Hub: 200W × 24h × 365d × 2 unidades = ~3.500 kWh/año
- Pero las cajas SIEMPRE encendidas → no ahorro en cajas

**Total con cache LRU**: ~72.500 kWh/año (vs 76.000 sin cache). Ahorro 5%.

### Mitigaciones adicionales factibles

| Acción | Ahorro kWh/año | Aplicable |
|--------|----------------|-----------|
| Apagar cajas departamentales fuera horario (22h-06h) si planta cerrada | -10.000 | Verificar BCP: caja inactiva no replica → solo aplicable empresas turno único |
| GPU sleep tier en cajas si no inferencia >10min | -3.000 | Configurable Ollama |
| Cooling ECO mode (set point 24°C vs 21°C) | -800 | Sin riesgo: hardware industrial soporta 35°C |
| UPS bypass mode si grid estable | -1.500 | Solo Hub primario, secundario mantiene full UPS |
| Free cooling (Catalunya 6 meses temp <18°C exterior) | -600 | Inversión adicional 5-10K€ |

**Con todas las mitigaciones**: ~57.000 kWh/año (-25% vs proyección base) → **+9.5× sobre monolito**.

---

## 4. ROI energético vs TISAX L4

Coste eléctrico adicional: **~10.500€/año** (con mitigaciones).

ROI compensación:
- **TISAX L4 contrato OEM tier-1 automoción**: 1 contrato perdido por no-certificación = típicamente >200K€/año
- **Continuidad operativa BCP** (ADR-027): cada hora producción parada = ~5K€ pérdida directa
- **GDPR Art. 32**: sanción evitada por incumplimiento = hasta 4% facturación
- **Reputación Páver/Relem/Fontime**: 3 empresas con marca → valor incalculable

**Conclusión**: el sobrecoste energético 10K€/año está MUY justificado por el lado ingresos/riesgo evitado.

---

## 5. Plan reporting ESG (ISO 14067 + 14001 + 50001)

### Anual
- Reportar 76K kWh + 13.7t CO2eq en memoria sostenibilidad como Scope 2
- Identificar BD V591 `sustainability.ti_infrastructure_power` como source authoritative
- Auditor ISO 14001 ve boundary completo del SGA

### Mensual
- Vista `sustainability.v_ti_carbon_footprint_monthly` (V591) consultada por EsgDashboard.tsx
- KPI `inferencias_por_kwh` para demostrar ganancia cache LRU
- Comparativa real vs proyección este análisis

### Por producto OEM (PCF cliente)
- ISO 14067 §7.2.4: incluir prorrata Scope 2 infraestructura TI / piezas producidas año
- Estimación: 13.685 kg CO2 / 10M piezas anuales = **0.00137 kg CO2/pieza** de overhead IT
- Reportable en PCF Export PDF (#102 ya implementado)

---

## 6. Decisión final balance

**Aceptable** el incremento +12.7× kWh enjambre vs monolito, mitigado a +9.5× con configuración eficiente. Justificación:
- TISAX L4 = requisito comercial NO NEGOCIABLE para Pàver/Relem/Fontime con OEM
- BCP continuidad = pérdida evitada >> coste adicional
- Soberanía dato GDPR Art. 32 = sin alternativa cloud aceptable
- Director firmó ADR-025 directiva permanente

**Plan acción siguiente sprint**:
1. Aplicar configuración eficiente: GPU sleep tier + cooling ECO + UPS bypass secondary
2. Smart PDU/IPMI medición real en Hub (monolito actual) para baseline
3. Pre-H3 POC: instrumentar 1 Hub + 1 caja con sondas energy reading
4. Validar en POC que ahorro cache LRU es 5% real (no solo teórico)

---

## Firma

**Director Xavier Fontcuberta** firma análisis 2026-05-30.

**Concilio**: Experto 43 Energía · 13 Medioambiente · 11 IT Director · Experto 8 Comercial (justificación TISAX).

**ADRs relacionados**: ADR-025 enjambre · V591 sustainability.ti_infrastructure_*.

---

**Cierra Concilio Bloque C** (4/4 gaps cerrados):
- #85 Hub Sync Service ✅ (ADR-030)
- #86 TDE/Backup cert distribution ✅ (ADR-031)
- #87 ADR-026 DevOps Edge ✅
- #88 Balance energético ✅ (este análisis)
