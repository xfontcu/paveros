SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'como creo una OT nueva', 'Para crear una nueva Orden de Trabajo: 1) Ve al menu lateral > Ordenes de Trabajo. 2) Click en el boton dorado + Nueva OT (arriba a la derecha). 3) Rellena: tipo (reparacion/preventivo/mejora), troquel, prioridad, descripcion. 4) Asigna un tecnico responsable. 5) Click en Crear. Tambien puedes crear OTs desde el detalle de un troquel (pestana Mantenimiento > Nueva OT).', 'ot,crear,nueva,work_order,tutorial,ui', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'como creo un programa CNC nuevo', 'Para crear un nuevo programa CNC: 1) Ve al menu lateral > Mecanizados CNC. 2) Click en + Nuevo Programa (arriba a la derecha). 3) Rellena: numero programa, selecciona troquel, tipo maquina (hilo EDM, centro mecanizado, torno, etc.). 4) Opcionalmente: version, estrategia de corte, ciclo estimado. 5) Click en Crear Programa. Se crea en estado borrador. Un responsable L3+ puede aprobarlo.', 'cnc,programa,crear,nuevo,mecanizado,tutorial,ui', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'donde veo las reuniones', 'Las reuniones estan en el menu lateral, seccion MI TRABAJO > Reuniones. Puedes: ver todas las reuniones, crear nuevas (+ Nueva Reunion), subir grabaciones audio/video, gestionar actas, acuerdos y acciones. Las grabaciones se guardan en disco dedicado.', 'reuniones,meetings,ver,donde,ui', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'como funciona el buzon de sugerencias', 'El buzon esta en menu lateral > Sugerencias. Es anonimo por defecto: 1) Click + Nueva Sugerencia. 2) Titulo, descripcion, categoria (seguridad, calidad, productividad...). 3) Opcionalmente estima ahorro en EUR. 4) Puedes adjuntar archivos. 5) Marca si anonima o con nombre. Un responsable L3+ revisara y respondera.', 'sugerencias,buzon,bustia,crear,ui', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'como entro desde otro ordenador', 'PaverBD es accesible desde cualquier PC de la red: 1) Abre Chrome. 2) Escribe http://192.168.0.42:3001. 3) Click en Entrar a PaverBD. Si no carga, comprueba que estas en la misma red WiFi/Ethernet.', 'acceso,red,otro,pc,ordenador,remoto,ui', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'donde esta el GMAO', 'El GMAO esta en menu lateral > INGENIERIA > Dashboard GMAO. Ahi ves OTs pendientes, troqueles con desgaste, intervenciones, KPIs mantenimiento. Para crear OTs: Ordenes de Trabajo > + Nueva OT. Para intervenciones: Control Intervenciones o HIM.', 'gmao,mantenimiento,dashboard,donde,ui', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'hola', 'Hola! Soy la IA de PaverBD, aqui para ayudarte. Puedes preguntarme sobre: como usar cualquier seccion, datos de troqueles/OTs/maquinas/OEE, costes de fabricacion, estado de ordenes. Que necesitas?', 'saludo,hola,ayuda,general', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'que es PaverBD', 'PaverBD es el sistema integral del Grupo Paver para gestion de matriceria de estampacion en frio. Incluye: Ingenieria (troqueles, CNC), Produccion (OFs, OEE, telemetria), Mantenimiento (OTs, quality flags), Calidad (SPC, FMEA, 8D), RRHH (ILUO), Logistica, Compras, Finanzas, I+D+i. 6 modelos IA locales integrados. Filosofia PGO: Pasion, Generosidad, Obsesion.', 'que,es,paverbd,sistema,info,general', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'como veo el OEE', 'El OEE esta en menu lateral > PLANTA > OEE. Ahi ves: OEE por maquina, evolucion temporal, disponibilidad/rendimiento/calidad, turnos. Tambien en Telemetria puedes ver datos en tiempo real de golpes, piezas buenas y scrap.', 'oee,ver,dashboard,planta,ui', 1.0);

INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score) VALUES
('ui_help', 'como veo los troqueles', 'Los troqueles estan en menu lateral > INGENIERIA > Troqueles. Ves: numero troquel, proceso, prensa asignada, golpes acumulados, estado. Click en cualquier troquel para ver detalle (componentes, BOM, OTs, historial afilado, programas CNC).', 'troqueles,dies,ver,lista,ui', 1.0);

PRINT 'OK: 10 UI few-shots insertados';
