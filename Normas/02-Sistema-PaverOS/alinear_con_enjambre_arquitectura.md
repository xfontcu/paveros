---
name: alinear-con-enjambre-arquitectura
description: "Norma operativa permanente — cada propuesta arquitectónica futura de PaverOS debe alinearse con o construir hacia la arquitectura objetivo clones Hub-Cajas air-gapped. Director 2026-05-29 directiva vinculante \"ahora y siempre\"."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: ad68cf03-a019-4d29-bffa-34111c00e3d5
---

# Cada propuesta debe alinearse con la arquitectura enjambre objetivo

**Why:** Director Xavier Fontcuberta firmó 2026-05-29 la arquitectura objetivo de PaverOS (clones espejo Hub-Cajas air-gapped, cúpula cuántica, nexus, IAs locales distribuidas — ver [[paveros-arquitectura-enjambre-objetivo]]). Cita literal: *"ahora y siempre vamos a trabajar para conseguir esta arquitectura"*. Es directiva permanente sin fecha de caducidad.

**How to apply:** Antes de cerrar cualquier propuesta arquitectónica, de plan de hito, de ADR nuevo, de elección de stack o de decisión técnica significativa sobre PaverOS:

1. **Verificar coherencia** con la arquitectura objetivo: ¿la propuesta es compatible con clones Hub-Cajas air-gapped? ¿no introduce dependencias de Internet en la operativa? ¿no rompe el patrón master-slave del Hub? ¿no requiere federation P2P entre cajas?
2. **Si la propuesta CONSTRUYE HACIA** la arquitectura objetivo (es un paso intermedio coherente), procede.
3. **Si la propuesta es ORTOGONAL** (ni acerca ni aleja), procede pero documenta cómo encajaría más adelante.
4. **Si la propuesta es INCOMPATIBLE** o aleja de la arquitectura objetivo, **STOP** y advierte al Director explícitamente antes de continuar. No proceder por inercia.

Patrones que disparan revisión obligatoria:
- Cualquier mención de "cloud", "SaaS externa", "API pública de terceros" en la operativa IA → revisar contra air-gap del Hub.
- Cualquier mención de "federated learning P2P", "peer mesh", "blockchain", "DHT" entre cajas → revisar contra D1 (clones, no federación).
- Cualquier mención de migración del motor BD a NoSQL / Postgres / etc. → revisar contra D3 (PaverOS BD vive en el Hub, SQL Server intacto).
- Cualquier mención de "todas las IAs en una sola máquina sin replicar" como solución permanente → recordar que es válido para H2 monolítico inicial pero NO es el destino.

Confianza vs duda: si en una decisión técnica menor (configuración, tooling, librería) no está claro si afecta a la arquitectura, asumir que SÍ afecta y verificar. Es más barato verificar 1 vez que descubrir incompatibilidad arquitectónica tras meses de trabajo.

Las 41 Cajas constitucionales + 16 mecanismos Cúpula de la Constitución son el **blueprint que la arquitectura objetivo encarna físicamente**. Coherencia entre Constitución y arquitectura física no es coincidencia: es diseño.
