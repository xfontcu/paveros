# Blueprint de Arquitectura Molecular: PaverOS (41 Cajas / 42 Motores)

Este documento consolida la estructura funcional completa rescatada de las capas obsoletas de PaverOS. Representa el "Mapa de la Galaxia" que debe regir la implementación de la versión Omega V24.

## 📦 Las 41 Cajas (Módulos de Datos)
Las cajas son los pilares de soberanía. Cada una gestiona un dominio de datos específico con sus propias tablas y APIs.

| ID | Nombre | Misión Crítica |
|---|---|---|
| 00 | ADN | Identidad Soberana del Grupo (Empresas, Sites, Staff, PGO-Score). |
| 01 | Cúpula | Seguridad, Cifrado, Simulación y Trust Management. |
| 02 | AI Orchestrator | Orquestación de modelos LLM y agentes especializados. |
| 03 | Lógica / Física | Constantes universales, fórmulas y validación contextual. |
| 04 | Motores (Outputs) | Almacén de KPIs históricos, Alertas y predicciones. |
| 05 | Activos | Gemelo Digital de máquinas, troqueles y periféricos. |
| 06 | Planta | Layout físico, Workcenters y topología de red. |
| 07 | Calidad (Normativa) | El "Libro de la Ley" (IATF, AMFE, Planes de Control). |
| 08 | Supply | Compras, Proveedores y materia prima crítica. |
| 09 | RRHH & PGO | Talento humano, meritocracia y salud laboral. |
| 10 | DocuPaver | Gestión documental, hashes criptográficos y archivos PDF/CAD. |
| 11 | Ledger | Auditoría de un clic y finanzas inmutables. |
| 12 | Trap | Defensa activa mediante Honeypots y tablas señuelo. |
| 13 | I+D+i | Sandbox de innovación y prototipado. |
| 14 | Ventas | CRM, Ofertas (IDP) y Pedidos en firme. |
| 15 | Ingeniería | Proyectos de troqueles, despiece molecular (BOM). |
| 16 | Taller / GMAO | Mantenimiento preventivo, correctivo y predictivo. |
| 17 | Calidad Operativa | La evidencia (Mediciones, No Conformidades). |
| 18 | Logística | Almacén (WMS), Stocks mínimos y envíos JIT. |
| 19 | ERP Link | Conector bidireccional con SAGE y externos. |
| 20 | Omega | El motor de optimización matemática de la planta. |
| 21 | Paver Voice | Ética, denuncias anónimas y buzón de mejora. |
| 22 | Vectores | Memoria semántica (RAG) para la IA local. |
| 23 | Firewall IA | Anonimización y seguridad en el flujo de tokens. |
| 24 | Prompts | Librería versionada de instrucciones para la IA. |
| 25 | Telemetría | Datos de alta frecuencia (IoT/Time-series). |
| 26 | Legal & GDPR | Cumplimiento normativo y retención de datos. |
| 27 | Infraestructura | Device Map, IPs y salud del hardware. |
| 28 | Subcontratación | Portal de proveedores externos y seguimiento EU/China. |
| 29 | MDM | Datos maestros: UOM, Monedas, Países, Códigos ISO. |
| 30 | Economía Circular | Gestión de Scrap, reciclaje y huella de CO2. |
| 31 | War Room | Simulación estratégica de escenarios de mercado. |
| 32 | Producción | Órdenes de Fabricación (OF) e imputaciones reales. |
| 33 | Costing | Precio Hora Real, Escandallos y Transfer Pricing. |
| 34 | Nexus | El Bus de Eventos y árbitro de estado del sistema. |
| 35 | Comms | Mensajería operativa integrada (Teams/Chat). |
| 36 | Tasks | Gestión transversal de tareas y proyectos. |
| 37 | Access | Control de accesos físicos y seguridad perimetral. |
| 38 | Catalog | Catálogo de referencias cruzadas clientes/proveedores. |
| 39 | Improve | Ciclo PDCA, Mejora continua y Royalties. |
| 40 | Antecámara | Orquestador técnico y cola de trabajos pesados (Batch). |

## ⚙️ Los 42 Motores (Lógica Reactiva)
Los motores son la inteligencia activa. Escuchan los eventos de las cajas y ejecutan cálculos complejos.

| ID | Nombre | Función de Inteligencia |
|---|---|---|
| M01 | Chronos | Planificación finita y secuenciación de prensa. |
| M02 | Hermes | Cálculo de Coste Real por golpe y por pieza. |
| M03 | Vulcano | Optimización de bandas de material y nesting. |
| M04 | Gaia | Cálculo de huella de carbono y eficiencia energética. |
| M05 | PGO-Score | Algoritmo de reputación y meritocracia. |
| M06 | Aegis | Seguridad activa y detección de intrusiones. |
| M07 | OEE Core | Cálculo de Eficiencia Global de Equipo. |
| M08 | SPC Sentinel | Control Estadístico de Procesos y Capabilidad. |
| M09 | Maintenance | Previsión de averías basado en telemetría. |
| M10 | Tool Life | Desgaste progresivo de punzones y matrices. |
| M11 | Intercompany | Reconciliación automática entre empresas. |
| M12 | Consolidation | Agregación de balances a nivel de Grupo. |
| M13 | Transfer Pricing | Reglas de precio de transferencia técnica. |
| M14 | Certification | Validación de habilidades de operarios. |
| M15 | Fatigue | Monitorización de seguridad y fatiga humana. |
| M16 | Decision Support | Asistente de IA para cuellos de botella. |
| M17 | CI Engine | Identificación automática de puntos de mejora. |
| M18 | Compliance | Auditoría de desviaciones IATF. |
| M19 | Orchestrator | Gestión de dependencias entre cajas. |
| M20 | Resilience | Gestión de fallos y redundancia de datos. |
| M21 | Data Integrity | Hash-linking y sellado criptográfico. |
| M22 | Performance | Optimización de consultas a la DB. |
| M23 | Backup-Int | Estrategia inteligente de copia y recuperación. |
| M24 | Anomaly | Detección de patrones extraños en IoT. |
| M25 | RCA Engine | Análisis de Causa Raíz mediante fallos históricos. |
| M26 | Learning | Entrenamiento de modelos locales (Small Language Models). |
| M27 | Mining | Extracción de conocimiento de documentación no estructurada. |
| M28 | Engagement | Gamificación del trabajo y participación. |
| M29 | Conflict | Resolución de incoherencias entre departamentos. |
| M30 | Coaching | Tutoría automática para nuevos operarios. |
| M31 | Workforce | Optimización de turnos y necesidades de personal. |
| M32 | Customer | Análisis del impacto de retrasos en el cliente final. |
| M33 | Reputation | Scoring de proveedores basado en cumplimiento real. |
| M34 | Claim | Clasificación y flujo de reclamaciones de calidad. |
| M35 | SLA Service | Monitorización de niveles de servicio internos. |
| M36 | Innovation | Seguimiento de ideas y prototipos. |
| M37 | Digital Twin | Sincronización 1:1 con la realidad física. |
| M38 | Forecast | Predicción de demanda basada en EDI volátil. |
| M39 | Strategy | Asesor de inversiones en Capex. |
| M40 | Ethics | Validación de dilemas éticos y transparencia. |
| M41 | Kronos | Justicia en la relevancia y purga del conocimiento. |
| M42 | Cerbero | Triple validación de contexto para entradas manuales. |

---
> [!IMPORTANT]
> Este Mapa Molecular es la referencia innegociable para la construcción de los esquemas y procedimientos en la versión Omega V24.
