# ARCHIVED — ADR-017: número reservado (QR contextual + CV anti-fraude — roadmap pendiente hardware)

- **Status:** `reservado` — no redactado formalmente, número comprometido en ADR-015
- **Fecha detección:** 2026-05-29
- **Detectado por:** Sonnet 4.6 (auditoría gaps ADR-012/017/019/021)
- **Concilio relevante:** no requiere — documento de registro de reserva

---

## Por qué ADR-017 no existe como documento formal

ADR-015 (`ADR-015-frontend-adaptive-architecture.md`, 2026-05-21) menciona explícitamente en su frontmatter y cuerpo que la arquitectura frontend se divide en tres ADRs paralelos:

- **ADR-015** (implementado): UI matrix declarativa (menú + validation + device profiles + AI widget contexts)
- **ADR-016** (implementado): Real-time semafórico via SSE — ver `ADR-016-realtime-semaforico-sse.md`
- **ADR-017** (roadmap): **QR contextual + CV anti-fraude** — cuando hardware lo permita

La cita literal de ADR-015 (línea 44):
> "ADR-017 (roadmap): QR contextual + CV anti-fraude (cuando hardware lo permita)"

Y también en las referencias finales del mismo ADR-015 (línea 334):
> "ADR-017 QR contextual + CV anti-fraude roadmap (pendiente esbozo)"

El tema está por tanto comprometido y reservado para ADR-017, pero **no se redactó el ADR formal** porque en mayo 2026 el hardware (cámara + Edge compute por caja) no estaba disponible. El Director priorizó el sprint de motores de cálculo (ADR-019) y la seguridad (ADR-021/022) sobre la visión artificial.

---

## Por qué no se puede reutilizar el número para otro tema

El número ADR-017 ya tiene una semántica conocida por el equipo: aparece en ADR-015 como el tercer ADR de la trilogía frontend adaptativo. Reutilizarlo para otro tema rompería la trazabilidad y confundiría a cualquier compañero que lea ADR-015 y busque ADR-017 esperando encontrar QR/CV.

La política de PaverOS es que los números ADR son permanentes e irrevocables (análogo a los números de migración Flyway). Si el tema QR/CV se abandona formalmente, este documento de archivo así lo registra.

---

## Tema que ocupará ADR-017 cuando el hardware lo permita

**Tema:** QR contextual + Visión Artificial anti-fraude en planta

**Descripción del problema a resolver:**
- La norma constitucional Zero-Typing / Input Zero exige que los operarios de planta nunca escriban texto libre: solo escanean, seleccionan o reciben datos via IoT.
- El QR contextual es el mecanismo principal para que un operario identifique una pieza, un troquel, una OM o una localización física sin teclado.
- El anti-fraude via CV (Computer Vision) verificaría que la pieza escaneada es físicamente la que la cámara ve, cruzando con el modelo 3D en VISI o con las fotos históricas.
- Ambos mecanismos requieren hardware de cámara (tablet industrial con cámara trasera ≥ 8 MP o cámara IP fija en célula) y, para CV, capacidad de inferencia local en la caja departamental (modelo `paverbd-vision:11b` según roadmap ADR-025).

**Drivers técnicos anticipados:**
- D1: Zero-Typing constitucional — el QR es el teclado de planta
- D2: IATF 16949 §8.5.2 — identificación y trazabilidad de producto: cada pieza debe ser identificable en cualquier punto del proceso
- D3: Anti-fraude: prevenir substitución de piezas (lote incorrecto escaneado como correcto)
- D4: Latencia local < 200 ms — la caja departamental debe responder al scan sin tocar Internet
- D5: Soberanía del dato — las imágenes de planta no salen del perímetro físico

**Pre-requisitos para poder redactar ADR-017 formal:**
1. Hardware cámara disponible por célula/caja (tablets industriales o cámaras IP)
2. Al menos 1 caja departamental del enjambre (ADR-025 H3 POC) con `paverbd-vision:11b` ejecutando
3. Decisión Director sobre nivel de anti-fraude (QR simple vs QR + CV vs solo CV)
4. Aprobación presupuestaria hardware cámara (estimación: 800-1.500 € por célula)

**Hito estimado:** H3 POC del enjambre (meses 6-9 desde 2026-05-29), o antes si el Director aprueba un piloto QR-only sin CV en el monolito actual.

---

## Estado de los bloques de construcción hoy (2026-05-29)

| Componente | Estado |
|---|---|
| QR scanner en frontend (html5-qrcode o similar) | No implementado |
| Tabla `nexus.sidebar_items.required_device_profile` | Implementado (ADR-015 / V405) |
| `ui.device_profiles` con perfil 'industrial' | Implementado (ADR-015) |
| Lógica backend decodificación QR → acción contextual | No implementada |
| Modelo `paverbd-vision:11b` para CV | Modelo disponible en Ollama, sin endpoint BD integrado |
| Hardware cámara por caja | No adquirido |

---

## Instrucción para el siguiente compañero

Cuando el Director dé el visto bueno al hardware, redactar `ADR-017-qr-contextual-cv-antifraude.md` eliminando o actualizando este archivo de archivo. Aplicar regla constitucional 10×opciones con al menos estas dimensiones:

1. Tecnología QR scanner (html5-qrcode, ZXing, quagga2, cámara nativa WebRTC, lector hardware USB, etc.)
2. Estrategia anti-fraude (none / QR solo / QR + hash foto / QR + CV live / CV solo)
3. Lugar de inferencia CV (Hub / Caja departamental / Device tablet / Cloud — descartar cloud por D5)
4. Formato del payload QR (UUID simple / URL firmada / JWT con claims / code128 legacy)
5. Flujo UX (escanear → confirmar → acción / escanear → acción directa / escanear → HITL para anomalías)

*Firmado por: Sonnet 4.6 — auditoría gaps ADR 2026-05-29*
