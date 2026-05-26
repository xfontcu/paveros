# Hardware, Compliance y Procesos — Checklist accionable

> Esto es lo que el código **no puede hacer por sí solo**. Requiere acción humana,
> presupuesto, y proveedores físicos. Asignar responsable + fecha a cada ítem.

## 1. Hardware industrial — adquisición + instalación

| Ítem | Cantidad | Coste aprox. | Responsable | Fecha objetivo |
|---|---:|---:|---|---|
| Tablets industriales kiosko (Zebra ET40/Honeywell ScanPal) | 1 por máquina = 60 | 600 €/u | <pendiente> | <pendiente> |
| Lectores RFID/NFC integrados | 60 | (incluido en tablet) | — | — |
| Lectores huella USB (Nitgen / SecuGen) | 60 | 100 €/u | <pendiente> | <pendiente> |
| YubiKey 5 NFC (admin + supervisores) | 15 | 60 €/u | <pendiente> | <pendiente> |
| Sensores vibración trifásicos (Banner Engineering QM30VT2) | 60 (1 por prensa) | 800 €/u | <pendiente> | <pendiente> |
| Cámaras inspección (Cognex In-Sight 2000) | 20 | 2.000 €/u | <pendiente> | <pendiente> |
| Balizas LED (Werma KombiSIGN 71 LED) | 60 | 200 €/u | <pendiente> | <pendiente> |
| Cableado red Cat6 + switches industriales | — | 5.000 € | IT externo | <pendiente> |
| Servidor edge (Dell PowerEdge T350 + UPS) | 1 | 4.000 € | IT | <pendiente> |
| MQTT broker físico (instalado en edge server) | (software) | 0 € | DevOps | <pendiente> |
| Raspberry Pi 5 gateway IoT (sensores → MQTT) | 5 | 100 €/u | <pendiente> | <pendiente> |
| **TOTAL aproximado** | — | **~210.000 €** | — | — |

## 2. Integración con sistemas externos

| Sistema | Acción | Responsable |
|---|---|---|
| OPC-UA bridge a PLCs Siemens S7-1500 | Configurar conector, mapear tags | Ingeniería automatización |
| VISI / Hexagon CAD COM automation | Validar `VISI_BRIDGE_API_KEY` en producción | Ing. CAD |
| Microsoft 365 (correo / Teams / Sharepoint) | Configurar service principal Azure AD | IT |
| Bancos (PSD2 API para pagos) | Contratar agregador (Banktrack/Aiia) | Finanzas |
| TSA externo RFC 3161 | Contratar proveedor (FNMT, Camerfirma) | Compliance |
| Proveedor SMS para 2FA | Contratar Twilio/MessageBird | IT |
| SMTP corporativo (Gmail Workspace / Exchange) | Configurar `.env` SMTP | IT |

## 3. Auditorías y compliance

| Certificación | Estado actual | Próximo paso | Coste aprox. | Fecha objetivo |
|---|---|---|---:|---|
| IATF 16949 | <pendiente verificar> | Auditoría interna 2026-Q3 | 8.000 € | Q4 2026 |
| ISO 9001:2015 | <pendiente> | Recertificación anual | 4.000 € | <pendiente> |
| ISO 27001 (SGSI) | No iniciado | Pre-auditoría + plan ISMS | 15.000 € | Q2 2027 |
| ISO 50001 (energía) | No iniciado | Baseline energético + plan | 6.000 € | Q4 2027 |
| GDPR — DPO designado | <verificar> | Designar formalmente o contratar externo | 15.000 €/año | Inmediato |
| GDPR — DPIA documentado | Pendiente | Plantilla + ejercicio dirigido | (interno) | 2026-Q3 |
| GDPR — Registro Tratamientos Art. 30 | Pendiente | Compilar desde gdpr_consent_log + retention_policies | (interno) | 2026-Q3 |
| VDA 6.3 — auditoría interna P1-P7 | <verificar> | Cualificar auditor interno | 2.000 € (formación) | 2026-Q3 |
| Penetration testing externo | No realizado | Contratar firma (S2 Grupo, S21Sec) | 12.000 € | Q3 2026 |

## 4. Personas y procesos

| Acción | Responsable | Fecha objetivo |
|---|---|---|
| Designar DPO formal (Data Protection Officer) | Dirección | Inmediato |
| Formación operarios — kiosko + biometría (1h/turno x 3 turnos) | RRHH + supervisores | Pre-go-live |
| Formación supervisores — Triple Check, Fractal Queues, Andon | <pendiente> | Pre-go-live |
| Formación admin — runbook + DR drill | IT | Pre-go-live |
| Política de seguridad de la información (firma empleados) | RRHH + DPO | Inmediato |
| Plan de continuidad de negocio (BCP) | Dirección + IT | Q3 2026 |
| Acuerdo con proveedor de soporte SQL Server | IT | Q2 2026 |
| Contrato hosting / co-location | IT | Según despliegue |

## 5. Métricas a empezar a recoger desde día 1

- DAU (Daily Active Users) operarios
- MAU (Monthly Active Users)
- # incidentes/mes (P1, P2, P3, P4)
- MTTR por severidad
- # tickets soporte/semana
- % checkin con biometría vs PIN fallback
- % paradas con causa tipificada correctamente
- # operaciones por turno (productividad)
- # invariantes business validados OK / día
- Coste energético kWh por línea (cuando ISO 50001 esté)

## 6. Riesgos pendientes (no mitigados todavía)

| Riesgo | Probabilidad | Impacto | Mitigación pendiente |
|---|---|---|---|
| Single point of failure SQL Server | Media | Alto | Configurar Always On AG con réplica secundaria |
| Sin DR off-site | Media | Crítico | Cloud backup (Azure Backup / AWS S3) |
| Sin pen-test externo | Alta | Alto | §3 contratar |
| Operarios sin formación biometría | Alta | Medio | §4 plan formación |
| Dependencia única VISI Hexagon | Baja | Alto | Documentar export/import alternativo |
| Sin DPO formal | Alta | Alto/legal | §4 designar |
| Sin contrato soporte SQL Server | Media | Alto | §4 contratar |

---

**Resumen de esfuerzo bloqueado fuera del código**:
- ~210.000 € hardware
- ~60.000 € certificaciones/auditorías Q3 2026 — Q4 2027
- ~150 horas/mes formación (multiplicar por turnos durante 3 meses ramp-up)
- 1 FTE DPO o contrato externo

Sin esto, la "BD perfecta" en código no se convierte en "sistema 100% operacional".
