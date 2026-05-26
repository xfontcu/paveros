# Onboarding operario — kiosko PaverBD

> Documento corto para inducción de operarios al sistema kiosko. **2 caras A4**
> para imprimir y dejar en cada tablet.

## 1. Encender tablet
- Botón lateral derecho 2s.
- Pantalla bloqueo → desliza para arriba.

## 2. Acceder a PaverBD

**Opción A — Tarjeta RFID + huella**:
1. Acerca tu tarjeta al lector NFC del tablet.
2. Coloca huella en lector.
3. Listo: ya estás conectado.

**Opción B — Usuario + PIN** (sin tarjeta):
1. Tap "Acceder con PIN".
2. Escribe tu código de operario (ej: `OP015`).
3. Escribe tu PIN de 4 dígitos.
4. Listo.

## 3. Checkin máquina

1. En la pantalla principal, busca tu máquina por código (ej: `M-042`)
   o escanea el código QR pegado a la prensa.
2. Toca "Checkin".
3. Verifica los **3 indicadores Triple Check**:
   - 🟢 **Mantenimiento OK** — la máquina está calibrada y al día
   - 🟢 **Material disponible** — bobina y consumibles OK
   - 🟢 **Recambios stock** — útiles críticos disponibles
4. Si los 3 están en verde, toca **AUTORIZAR**.
5. Si alguno está en rojo, **avisa a tu supervisor** y NO inicies producción.

## 4. Durante el turno

- El tablet enviará **heartbeats** automáticamente. **NO lo apagues.**
- Si necesitas pausa breve (WC, café): la sesión sigue activa.
- Si hay un problema (paro):
  - Toca botón rojo "**PARADA**".
  - Selecciona tipo: mecánica / eléctrica / calidad / material / personal.
  - El supervisor recibe alerta inmediata.

## 5. Checkout

1. Al finalizar tu turno, toca "Checkout".
2. Reporta producción real (golpes hechos).
3. Reporta cualquier incidencia o aviso.
4. Listo: tu turno ha terminado.

## 6. Problemas frecuentes

| Síntoma | Solución |
|---|---|
| Tablet no responde | Mantén pulsado el botón de encendido 10s y vuelve a encender |
| "Sin conexión" | Avisa al supervisor; tus datos se guardan offline y se sincronizan al recuperar red |
| Lector huella no me reconoce | Reintenta limpiando dedo y sensor. Si falla 3 veces, usa PIN |
| Máquina no aparece en lista | Solicita al supervisor que la dé de alta en master.machines |

## 7. ¿Quién me ayuda?

- **Tu supervisor de planta** — primer punto de contacto
- **IT helpdesk** (ext. <pendiente>) — averías técnicas tablet/red
- **Coordinador GMAO** — incidencias máquina (no del kiosko)

## 8. Reglas básicas
- ❌ No compartas tu PIN ni tarjeta con nadie.
- ❌ No dejes el tablet desbloqueado en la zona de máquina.
- ❌ No fuerces el tablet ni intentes desinstalar la app.
- ✅ Si ves algo extraño, **avisa** — eres parte del equipo de seguridad.
