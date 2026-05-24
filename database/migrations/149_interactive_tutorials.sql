/*
 * Migration 149 — Interactive Tutorials
 *
 * Updates all tutorial steps to be truly interactive:
 * - highlight: CSS selector targeting real UI elements (data-tour attributes)
 * - action: "click" (user must click element) or "observe" (just look)
 * - position: tooltip placement relative to element
 * - navigate: route to navigate before showing step
 * - delay: ms to wait after navigation for render
 */

-- Tutorial 1: Primer acceso
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Bienvenido a PaverBD",
    "description": "Este es tu portal de gestion integral. Vamos a dar un recorrido por las secciones principales del sistema.",
    "position": "center"
  },
  {
    "title": "Selector de empresa",
    "description": "Aqui seleccionas con que empresa trabajas: Paver, Relem o Fontime. Los datos se filtran automaticamente.",
    "highlight": "[data-tour=''company-selector'']",
    "action": "click",
    "position": "bottom"
  },
  {
    "title": "Menu lateral",
    "description": "El sidebar contiene todos los modulos organizados en secciones: Mi Trabajo, Planta, Ingenieria, Calidad, Negocio y Sistema.",
    "highlight": "[data-tour=''sidebar'']",
    "action": "observe",
    "position": "right"
  },
  {
    "title": "Tu zona de trabajo",
    "description": "Haz clic en Kiosco 3 Botones — esta es la forma mas rapida de fichar, reportar problemas o consultar tareas.",
    "highlight": "[data-tour=''nav-kiosk-3b'']",
    "action": "click",
    "navigate": "/",
    "position": "right"
  },
  {
    "title": "Kiosco 3 Botones",
    "description": "Desde aqui puedes: (1) Fichar entrada/salida, (2) Reportar un problema, (3) Ver tus tareas. Es lo que usaras cada dia.",
    "navigate": "/kiosk-3b",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Ordenes de trabajo",
    "description": "Vuelve al sidebar y haz clic en Ordenes de Trabajo para ver las OTs asignadas.",
    "highlight": "[data-tour=''nav-work-orders'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Lista de OTs",
    "description": "Aqui ves todas las ordenes de trabajo. Puedes filtrar por estado, maquina o troquel. Las OTs en rojo son urgentes.",
    "navigate": "/work-orders",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Buzon de sugerencias",
    "description": "Haz clic para acceder al buzon. Tu opinion cuenta — cada sugerencia es revisada por el equipo directivo.",
    "highlight": "[data-tour=''nav-suggestions'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Tutoriales",
    "description": "Siempre puedes volver aqui desde el menu. Hay tutoriales especificos para cada funcion del sistema.",
    "highlight": "[data-tour=''nav-tutorials'']",
    "action": "observe",
    "position": "right"
  },
  {
    "title": "Listo!",
    "description": "Ya conoces las bases de PaverBD. Explora los demas tutoriales para aprender funciones avanzadas. Recuerda: el icono de IA en la esquina siempre puede ayudarte.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'primer_acceso';
GO

-- Tutorial 2: Crear OT
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Crear una Orden de Trabajo",
    "description": "Vamos a crear una OT paso a paso. Primero, navega a la seccion de Ordenes de Trabajo.",
    "highlight": "[data-tour=''nav-work-orders'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Boton Nueva OT",
    "description": "Haz clic en el boton ''Nueva OT'' para abrir el formulario de creacion.",
    "navigate": "/work-orders",
    "highlight": "[data-tour=''btn-new-wo'']",
    "action": "click",
    "delay": 600,
    "position": "bottom"
  },
  {
    "title": "Tipo de OT",
    "description": "Selecciona el tipo: Correctivo (averia), Preventivo (programado) o Mejora (optimizacion).",
    "highlight": "[data-tour=''wo-type-select'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Maquina o Troquel",
    "description": "Selecciona la maquina o troquel afectado. El sistema cargara automaticamente su historial.",
    "highlight": "[data-tour=''wo-machine-select'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Descripcion del trabajo",
    "description": "Describe claramente el problema o trabajo a realizar. Cuanto mas detalle, mejor podra actuar el tecnico.",
    "highlight": "[data-tour=''wo-description'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Prioridad",
    "description": "Urgente = parada de maquina. Alta = afecta produccion. Normal = puede esperar al proximo turno. Baja = cuando haya hueco.",
    "highlight": "[data-tour=''wo-priority'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Tecnico asignado",
    "description": "Asigna un tecnico. El sistema sugiere tecnicos disponibles segun su cualificacion ILUO para esa maquina.",
    "highlight": "[data-tour=''wo-assignee'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Guardar OT",
    "description": "Revisa los datos y haz clic en Guardar. La OT aparecera en el Kanban del tecnico asignado.",
    "highlight": "[data-tour=''wo-submit'']",
    "action": "observe",
    "position": "top"
  },
  {
    "title": "Flujo de la OT",
    "description": "La OT seguira el flujo: Abierta -> En Progreso -> Esperando Recambios -> Completada. Cada cambio queda registrado con timestamp.",
    "position": "center"
  },
  {
    "title": "Tutorial completado!",
    "description": "Ya sabes crear OTs. Cuando estes en una OT real, la Hoja de Mantenimiento te guiara en las sustituciones de componentes.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'crear_ot';
GO

-- Tutorial 3: Consultar troquel
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Consultar estado de un troquel",
    "description": "Vamos a aprender como consultar el estado de desgaste y mantenimiento de un troquel.",
    "highlight": "[data-tour=''nav-dies'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Lista de troqueles",
    "description": "Aqui ves todos los troqueles. El icono de color indica su estado: Verde = OK, Amarillo = Mantenimiento proximo, Rojo = Critico.",
    "navigate": "/dies",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Buscar troquel",
    "description": "Usa el buscador para encontrar un troquel por nombre, referencia o maquina asociada.",
    "highlight": "[data-tour=''search-input'']",
    "action": "click",
    "position": "bottom"
  },
  {
    "title": "Detalle del troquel",
    "description": "Haz clic en cualquier troquel para ver su ficha completa: componentes, historial de golpes, proximos mantenimientos.",
    "highlight": "[data-tour=''die-row-first'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Pestanas de informacion",
    "description": "La ficha tiene pestanas: Componentes (piezas instaladas), Historial (OTs pasadas), Golpes (contador de produccion), Costes (gasto acumulado).",
    "position": "center"
  },
  {
    "title": "Componentes del troquel",
    "description": "Cada componente muestra: posicion, numero de afilados restantes, ciclo de vida y si necesita sustitucion.",
    "position": "center"
  },
  {
    "title": "Proximo mantenimiento",
    "description": "El sistema calcula automaticamente cuando toca el proximo mantenimiento basandose en los golpes acumulados.",
    "position": "center"
  },
  {
    "title": "Tutorial completado!",
    "description": "Ahora puedes consultar cualquier troquel. Si ves uno en rojo, avisa al jefe de turno o crea una OT directamente.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'consultar_troquel';
GO

-- Tutorial 4: Usar kiosco
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Registrar produccion en el kiosco",
    "description": "El kiosco es tu herramienta principal para registrar la produccion en tiempo real.",
    "highlight": "[data-tour=''nav-kiosk-production'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Seleccionar maquina",
    "description": "Primero selecciona tu maquina. Si tu puesto tiene tablet fija, la maquina ya estara preseleccionada.",
    "navigate": "/kiosk-production",
    "delay": 600,
    "highlight": "[data-tour=''kiosk-machine-select'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "OF activa",
    "description": "El kiosco muestra la Orden de Fabricacion (OF) activa para tu maquina con el troquel montado y la pieza a producir.",
    "highlight": "[data-tour=''kiosk-active-of'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Fases de produccion",
    "description": "Cada OF tiene fases (preparacion, produccion, control calidad...). Haz clic en una fase para iniciarla o finalizarla.",
    "highlight": "[data-tour=''kiosk-phases'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Registrar piezas",
    "description": "Cuando completes una fase, registra las piezas buenas y rechazadas. Estos datos alimentan el OEE automaticamente.",
    "highlight": "[data-tour=''kiosk-piece-count'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Reportar incidencia",
    "description": "Si hay un problema (averia, falta material, calidad...), usa el boton de incidencia. Se genera una alerta inmediata.",
    "highlight": "[data-tour=''kiosk-incident'']",
    "action": "observe",
    "position": "top"
  },
  {
    "title": "Indicador de fatiga",
    "description": "Si llevas muchas horas seguidas, veras un aviso de fatiga cognitiva. Es por tu seguridad — haz una pausa.",
    "position": "center"
  },
  {
    "title": "Modo offline",
    "description": "Si se cae la conexion, el kiosco sigue funcionando. Los datos se guardan localmente y se sincronizan cuando vuelva Internet.",
    "position": "center"
  },
  {
    "title": "Tutorial completado!",
    "description": "Ya sabes usar el kiosco. Recuerda: registrar la produccion en tiempo real nos permite calcular el OEE y detectar problemas antes.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'usar_kiosco';
GO

-- Tutorial 5: Gestionar recambios
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Gestionar recambios V6.4",
    "description": "El modulo de recambios con Smart-Coding V6.4 te permite gestionar el stock de componentes de troqueles.",
    "highlight": "[data-tour=''nav-spare-parts'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Dashboard de recambios",
    "description": "Vista general: stock total, alertas de stock bajo, componentes criticos, coste del inventario.",
    "navigate": "/spare-parts",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Codigo Smart V6.4",
    "description": "Cada recambio tiene un codigo unico: POSICION-REVISION-TROQUEL-LOTE. Este codigo se genera automaticamente.",
    "highlight": "[data-tour=''spare-code-column'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Stock en tiempo real",
    "description": "El stock se actualiza automaticamente cuando se registra una sustitucion en una OT. Columna verde = OK, roja = bajo minimo.",
    "highlight": "[data-tour=''spare-stock-column'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Filtros inteligentes",
    "description": "Filtra por troquel, categoria de componente, estado de stock o proveedor. Los filtros se combinan.",
    "highlight": "[data-tour=''spare-filters'']",
    "action": "observe",
    "position": "bottom"
  },
  {
    "title": "Detalle de componente",
    "description": "Haz clic en un componente para ver: ficha tecnica, historial de movimientos, proveedor, precio, tiempo de entrega.",
    "position": "center"
  },
  {
    "title": "Movimientos de stock",
    "description": "Cada entrada y salida queda registrada con trazabilidad completa: quien, cuando, OT asociada, motivo.",
    "position": "center"
  },
  {
    "title": "Reaprovisionamiento automatico",
    "description": "Cuando el stock baja del minimo, el sistema genera un borrador de pedido. Ve a Borradores de Pedido para revisarlos.",
    "highlight": "[data-tour=''nav-spare-parts-reorder'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Certificados de calidad",
    "description": "Los recambios criticos requieren certificado del proveedor. Controlalo desde la seccion Certificados.",
    "highlight": "[data-tour=''nav-spare-parts-certificates'']",
    "action": "observe",
    "position": "right"
  },
  {
    "title": "Tutorial completado!",
    "description": "Dominas el modulo de recambios V6.4. El Smart-Coding garantiza trazabilidad total desde el proveedor hasta la prensa.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'gestionar_recambios';
GO

-- Tutorial 6: Mantenimiento troquel
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Hoja de mantenimiento de troqueles",
    "description": "Cuando abres una OT de mantenimiento de troquel, la Hoja de Mantenimiento te guia en cada sustitucion.",
    "highlight": "[data-tour=''nav-work-orders'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Seleccionar OT de troquel",
    "description": "Busca una OT de tipo mantenimiento. Las OTs de troquel muestran un icono de llave junto al nombre del troquel.",
    "navigate": "/work-orders",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Tab Hoja de Mantenimiento",
    "description": "Dentro de la OT, haz clic en la pestana ''Hoja Mant.'' para ver los componentes del troquel.",
    "position": "center"
  },
  {
    "title": "Componentes del troquel",
    "description": "Lista de todas las piezas: posicion, categoria, instancia instalada, numero de afilados y stock disponible.",
    "position": "center"
  },
  {
    "title": "Acciones por componente",
    "description": "Para cada pieza puedes: Sustituir (nueva), Retirar (a afilado/desguace), Afilar (incrementa contador), Inspeccionar o Ajustar.",
    "position": "center"
  },
  {
    "title": "Sustituir componente",
    "description": "Al seleccionar ''Sustituir'', el sistema muestra las piezas disponibles en almacen. Selecciona una y el stock se descuenta automaticamente.",
    "position": "center"
  },
  {
    "title": "Destino de pieza retirada",
    "description": "Indica que hacer con la pieza vieja: Afilado (se vuelve a usar), Desguace (fin de vida), Rework, o Quality Hold.",
    "position": "center"
  },
  {
    "title": "Trazabilidad completa",
    "description": "Cada accion genera: movimiento de stock, log de ciclo de vida, actualizacion del contador de afilados. Todo queda registrado.",
    "position": "center"
  },
  {
    "title": "Coste vivo",
    "description": "La OT muestra el coste acumulado en tiempo real: piezas consumidas + mano de obra. Este dato alimenta el analisis de coste por golpe.",
    "position": "center"
  },
  {
    "title": "Tutorial completado!",
    "description": "La Hoja de Mantenimiento es la herramienta clave del tecnico. Cada accion que registres mejora la prediccion de desgaste del troquel.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'mantenimiento_troquel';
GO

-- Tutorial 7: Reaprovisionamiento
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Reaprovisionamiento automatico",
    "description": "El sistema detecta cuando el stock baja del minimo y genera borradores de pedido. Vamos a ver como funciona.",
    "highlight": "[data-tour=''nav-spare-parts-reorder'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Borradores pendientes",
    "description": "Aqui ves los borradores generados automaticamente. Cada uno tiene: componente, cantidad sugerida, proveedor preferido y precio estimado.",
    "navigate": "/spare-parts/reorder",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Revisar cantidad",
    "description": "La cantidad sugerida se basa en: consumo medio mensual, tiempo de entrega del proveedor y stock de seguridad. Puedes ajustarla.",
    "position": "center"
  },
  {
    "title": "Seleccionar proveedor",
    "description": "El sistema sugiere el proveedor con mejor scorecard (calidad + precio + plazo). Puedes cambiarlo si hay razon.",
    "position": "center"
  },
  {
    "title": "Aprobar pedido",
    "description": "Al aprobar, el borrador se convierte en pedido real. Si el importe supera el limite, pasa al flujo de aprobaciones.",
    "position": "center"
  },
  {
    "title": "Seguimiento",
    "description": "Los pedidos aprobados aparecen en la seccion de Proveedores con estado: Enviado, En transito, Recibido, Inspeccionado.",
    "position": "center"
  },
  {
    "title": "Recepcion e inspeccion",
    "description": "Al recibir el pedido, el stock se actualiza y se lanza una inspeccion de calidad entrante (IATF 8.6.4).",
    "position": "center"
  },
  {
    "title": "Certificados requeridos",
    "description": "Para componentes criticos, el sistema exige certificado del proveedor antes de dar entrada al stock.",
    "position": "center"
  },
  {
    "title": "Anti-canibalizacion",
    "description": "El sistema detecta si intentas usar piezas de un troquel para otro sin pasar por almacen. Esto protege la trazabilidad.",
    "position": "center"
  },
  {
    "title": "Tutorial completado!",
    "description": "El reaprovisionamiento automatico asegura que nunca falten recambios criticos. Revisa los borradores cada dia.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'reaprovisionamiento';
GO

-- Tutorial 8: Certificados calidad
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Certificados de calidad",
    "description": "Los certificados de proveedor son obligatorios para componentes criticos. Vamos a ver como gestionarlos.",
    "highlight": "[data-tour=''nav-spare-parts-certificates'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Lista de certificados",
    "description": "Tabla con todos los certificados: proveedor, componente, tipo de certificado, fecha de validez y estado.",
    "navigate": "/spare-parts/certificates",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Estados del certificado",
    "description": "Verde = Vigente, Amarillo = Proximo a caducar (30 dias), Rojo = Caducado, Gris = Pendiente de recepcion.",
    "position": "center"
  },
  {
    "title": "Subir certificado",
    "description": "Cuando recibes un certificado del proveedor (PDF), subelo aqui. Se vincula automaticamente al componente.",
    "position": "center"
  },
  {
    "title": "Validacion",
    "description": "Calidad revisa y aprueba cada certificado. Sin aprobacion, el componente no puede entrar en stock productivo.",
    "position": "center"
  },
  {
    "title": "Alertas automaticas",
    "description": "30 dias antes de caducar, el sistema envia alerta al responsable de compras para solicitar renovacion al proveedor.",
    "position": "center"
  },
  {
    "title": "Trazabilidad VDA 6.3",
    "description": "Los certificados son evidencia automatica para auditorias VDA 6.3 (elemento P4 — Proveedores). Se compilan solos.",
    "position": "center"
  },
  {
    "title": "Tutorial completado!",
    "description": "Los certificados garantizan que cada recambio critico cumple las especificaciones. Esto es obligatorio para IATF 16949.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'certificados_calidad';
GO

-- Tutorial 9: Prediccion desgaste
UPDATE ai.tutorials SET steps = N'[
  {
    "title": "Prediccion de desgaste",
    "description": "El sistema analiza el historial de cada troquel para predecir cuando necesitara mantenimiento.",
    "highlight": "[data-tour=''nav-spare-parts'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Dashboard de recambios",
    "description": "En la vista principal de recambios, las tarjetas superiores muestran los troqueles con mantenimiento proximo.",
    "navigate": "/spare-parts",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Mantenimiento predictivo",
    "description": "Navega a la seccion de Mantenimiento Predictivo para ver los modelos entrenados y sus predicciones.",
    "highlight": "[data-tour=''nav-predictive-maintenance'']",
    "action": "click",
    "position": "right"
  },
  {
    "title": "Modelos entrenados",
    "description": "Cada modelo de IA esta entrenado con el historial de un tipo de troquel. Muestra: precision, fecha de entrenamiento y estado.",
    "navigate": "/predictive-maintenance",
    "delay": 600,
    "position": "center"
  },
  {
    "title": "Predicciones activas",
    "description": "La tabla inferior muestra predicciones concretas: troquel, riesgo (alto/medio/bajo), golpes restantes estimados y fecha estimada.",
    "position": "center"
  },
  {
    "title": "Coste por golpe",
    "description": "La vista v_cost_per_stroke calcula el coste real de cada golpe incluyendo: recambios, mano de obra, afilados y paradas.",
    "position": "center"
  },
  {
    "title": "Vida util del troquel (MTBF)",
    "description": "La vista v_die_mtbf_analysis muestra el tiempo medio entre fallos de cada troquel. Es clave para planificar compras.",
    "position": "center"
  },
  {
    "title": "Acciones preventivas",
    "description": "Cuando una prediccion indica riesgo alto, crea una OT preventiva ANTES de que falle. Esto reduce paradas no planificadas.",
    "position": "center"
  },
  {
    "title": "Tutorial completado!",
    "description": "La prediccion de desgaste convierte el mantenimiento reactivo en preventivo. Cada OT que registras mejora la precision de las predicciones.",
    "position": "center"
  }
]'
WHERE tutorial_key = 'prediccion_desgaste';
GO

PRINT '=== Migration 149: 9 tutorials updated to interactive format ==='
GO
