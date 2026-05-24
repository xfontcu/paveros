/*
 * Migration 152 — Tutoriales afinados: Mantenimiento de Troqueles + Gestion de Recambios
 *
 * - Tutorial 5 (gestionar_recambios): 12 pasos interactivos con highlights reales
 * - Tutorial 6 (mantenimiento_troquel): 14 pasos interactivos con highlights reales
 *   Enfasis: componentes montados con lote, estado actual, anotar acciones por pieza
 */

-- Tutorial 5: Gestionar recambios V6.4 (AFINADO)
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Gestionar recambios V6.4",
    "description": "El modulo de recambios con Smart-Coding V6.4 controla cada pieza de recambio desde que llega del proveedor hasta que se monta en un troquel. Vamos a recorrerlo paso a paso.",
    "highlight": "[data-tour=''nav-spare-parts'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Dashboard de recambios",
    "description": "Vista general del inventario: stock total valorado, alertas de stock bajo (rojo), componentes criticos sin stock, y el desglose por categoría de componente (punzón, matriz, muelle, guía...).",
    "navigate": "/spare-parts",
    "delay": 800,
    "position": "center"
  },
  {
    "title": "Codigo Smart V6.4 — Trazabilidad total",
    "description": "Cada recambio tiene un codigo unico generado automáticamente: POSICIÓN-REVISIÓN-TROQUEL-LOTE. Ejemplo: 1100-A-M2206-L001. Este código garantiza que NUNCA se mezclen piezas de distintos troqueles.",
    "highlight": "[data-tour=''spare-code-column'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Semáforo de stock",
    "description": "Cada fila tiene un indicador de color:\n• Verde: stock por encima del mínimo\n• Amarillo: stock bajo (entre mínimo y punto de reposición)\n• Rojo: stock agotado o bajo mínimo — activa pedido automático",
    "highlight": "[data-tour=''spare-stock-column'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Filtrar por troquel",
    "description": "Selecciona un troquel concreto para ver SOLO sus componentes. Útil cuando preparas un mantenimiento preventivo y quieres verificar que hay stock para todas las posiciones.",
    "highlight": "[data-tour=''spare-filters'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Detalle del componente",
    "description": "Haz clic en cualquier fila para abrir su ficha: especificaciones técnicas (material, recubrimiento, longitud nominal), historial completo de movimientos (entradas, salidas, OTs asociadas), proveedor preferido y precio unitario.",
    "position": "center"
  },
  {
    "title": "Recepcion de material",
    "description": "Cuando llega un pedido del proveedor:\n1. Se da entrada al stock (movimiento tipo ''receipt'')\n2. Se asigna lote automáticamente\n3. Se genera código de barras para cada instancia\n4. Se lanza inspección de calidad entrante si es componente crítico",
    "position": "center"
  },
  {
    "title": "Consumo en OT — Atomico y trazado",
    "description": "Cuando un técnico sustituye una pieza en la Hoja de Mantenimiento de una OT:\n• El stock se descuenta automáticamente (movimiento ''issue'')\n• La pieza nueva queda vinculada al troquel y posición\n• La pieza vieja cambia de estado (afilado/desguace/rework)\n• Todo en una única transacción atómica — no hay stock fantasma",
    "position": "center"
  },
  {
    "title": "Reaprovisionamiento automatico",
    "description": "Cuando el stock baja del mínimo, el sistema genera un borrador de pedido con la cantidad óptima calculada. Ve a la sección de Borradores para revisarlos.",
    "highlight": "[data-tour=''nav-spare-parts-reorder'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Certificados de calidad",
    "description": "Los componentes críticos (filos de corte, matrices, punzones de precisión) requieren certificado del proveedor (CoC, CoA o dimensionales). Sin certificado aprobado, no entran en stock productivo.",
    "highlight": "[data-tour=''nav-spare-parts-certificates'']",
    "action": "observe",
    "position": "right"
  },
  {
    "title": "Anti-canibalización",
    "description": "El sistema IMPIDE usar una pieza de un troquel en otro sin pasar por el flujo correcto (retirada → almacén → nueva instalación). Esto protege la trazabilidad y evita montajes incorrectos. Si lo intentas, la BD lo bloquea con un trigger.",
    "position": "center"
  },
  {
    "title": "Tutorial completado!",
    "description": "Dominas el módulo de recambios V6.4. Recuerda: cada pieza tiene trazabilidad completa desde el proveedor hasta el troquel. El Smart-Coding y los movimientos atómicos garantizan que el stock SIEMPRE es fiable.",
    "position": "center"
  }
]',
title = N'Gestionar recambios V6.4 — Smart-Coding y trazabilidad',
description = N'Recorrido completo del módulo de recambios: Smart-Coding V6.4, semáforo de stock, consumo atómico en OT, reaprovisionamiento automático, certificados y anti-canibalización.'
WHERE tutorial_key = 'gestionar_recambios';
GO

-- Tutorial 6: Hoja de mantenimiento de troqueles (AFINADO)
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Hoja de mantenimiento de troqueles",
    "description": "La Hoja de Mantenimiento es la herramienta principal del técnico para intervenir en un troquel. Muestra TODOS los componentes montados con su estado actual, y permite anotar exactamente qué se hace a cada pieza.",
    "highlight": "[data-tour=''nav-work-orders'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Abrir una OT de troquel",
    "description": "Busca una OT de mantenimiento que esté ''En Progreso''. Las OTs de troquel muestran el número de troquel (ej: M-2206) en la columna de equipo.",
    "navigate": "/work-orders",
    "delay": 800,
    "position": "center"
  },
  {
    "title": "Pestaña Hoja de Mantenimiento",
    "description": "Dentro de la OT, haz clic en la pestaña ''Hoja Mant.'' — aquí verás la lista completa de componentes del troquel con sus instancias montadas.",
    "highlight": "[data-tour=''tab-mantenimiento'']",
    "action": "click",
    "position": "bottom"
  },
  {
    "title": "Resumen del troquel",
    "description": "La cabecera muestra 4 contadores:\n• Posiciones: total de huecos en el troquel\n• Con pieza montada: posiciones con instancia activa\n• Sin pieza: posiciones vacías (¡requieren instalación!)\n• Acciones realizadas: lo que ya has hecho en esta OT",
    "highlight": "[data-tour=''maint-summary'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Tarjeta de componente — Identificación",
    "description": "Cada componente muestra:\n• Posición (ej: 1100) — ubicación física en el troquel\n• Categoría (Punzón, Matriz, Muelle, Guía...)\n• Estado actual: Montado (verde), En stock, Retenido...\n• Alerta de desgaste si está cerca del límite",
    "highlight": "[data-tour=''maint-component-card'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Datos de la pieza montada",
    "description": "Para cada pieza montada verás:\n• Código de barras — identificador único de la instancia física\n• Número de LOTE — trazabilidad del lote de fabricación\n• N/S (número de serie) — si aplica\n• Longitud actual (mm) vs mínima segura\n• Afilados realizados vs máximo permitido\n• Golpes acumulados\n• Fecha de montaje\n\nSi la longitud o los afilados están cerca del límite, la tarjeta se ilumina en ámbar con alerta de desgaste.",
    "position": "center"
  },
  {
    "title": "Posiciones SIN pieza",
    "description": "Las posiciones sin pieza montada aparecen en rojo con el mensaje ''Requiere instalación antes de producir''. El troquel NO debe ir a prensa si tiene posiciones vacías.",
    "position": "center"
  },
  {
    "title": "Anotar acción — Botón ''Anotar acción''",
    "description": "Para registrar lo que haces a cada pieza, pulsa el botón azul ''Anotar acción'' de esa posición. Se abre un formulario inline debajo del componente.",
    "highlight": "[data-tour=''maint-action-btn'']",
    "action": "observe",
    "position": "left"
  },
  {
    "title": "Tipos de acción",
    "description": "Selecciona qué le haces a la pieza:\n• Inspección: revisas visualmente el estado\n• Ajuste: corriges posición o tolerancia\n• Afilado: reafilas el filo (incrementa contador automáticamente)\n• Reacondicionado: reparación mayor\n• Sustitución: cambias pieza vieja por nueva del almacén\n• Retirada: sacas la pieza sin poner otra\n• Instalación: pones pieza nueva en posición vacía",
    "position": "center"
  },
  {
    "title": "Sustitución — Seleccionar nueva pieza",
    "description": "Cuando seleccionas ''Sustitución'' o ''Instalación'', aparece un desplegable con las piezas disponibles en almacén para esa posición. Cada opción muestra: código de barras, longitud actual, número de afilados y ubicación. El sistema ordena por más fresca primero (menos afilados, más longitud).",
    "position": "center"
  },
  {
    "title": "Destino de la pieza retirada",
    "description": "Al sustituir o retirar, indica qué hacer con la pieza vieja:\n• Afilado: va al taller de afilado, volverá al stock\n• Reacondicionamiento: reparación mayor\n• Retención calidad: sospecha de defecto, queda bloqueada\n• Agotado/Descarte: fin de vida útil, se da de baja",
    "position": "center"
  },
  {
    "title": "Notas del operario",
    "description": "El campo de notas es IMPORTANTE: describe lo que observas. Ejemplos:\n• ''Filo con marca de desgaste en esquina derecha''\n• ''Muelle pierde fuerza, sustituido preventivamente''\n• ''Ajustada tolerancia 0.02mm por variación en pieza''\nEstas notas alimentan el historial y la predicción de desgaste.",
    "position": "center"
  },
  {
    "title": "Historial de acciones",
    "description": "Debajo de cada componente verás las acciones ya realizadas en esta OT: quién la hizo, cuándo, qué tipo de acción, y las notas del operario. Así el siguiente turno sabe exactamente qué se ha hecho.",
    "highlight": "[data-tour=''maint-action-history'']",
    "action": "observe",
    "position": "top"
  },
  {
    "title": "Tutorial completado!",
    "description": "La Hoja de Mantenimiento es el corazón del mantenimiento de troqueles. Cada acción que registras:\n• Actualiza el stock atómicamente\n• Genera trazabilidad completa (lifecycle log)\n• Alimenta la predicción de desgaste con IA\n• Calcula el coste real por golpe\n\nCuanto más detalle anotes, mejor funciona todo el sistema.",
    "position": "center"
  }
]',
title = N'Hoja de mantenimiento de troqueles — Guía completa del técnico',
description = N'Tutorial detallado: componentes montados con lote y estado, anotar acciones por pieza (afilado, sustitución, inspección...), alertas de desgaste, trazabilidad completa.'
WHERE tutorial_key = 'mantenimiento_troquel';
GO

PRINT '=== Migration 152: Tutorials refined — maintenance sheet + spare parts ==='
GO
