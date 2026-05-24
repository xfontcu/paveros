/**
 * Migration 145: Tutoriales Recambios y Mantenimiento Troqueles
 * PaverBD - 2026-03-29
 *
 * Actualiza tutorial existente gestionar_recambios (más completo, incluye Mig 144).
 * Añade 4 tutoriales nuevos:
 *   - mantenimiento_troquel: Hoja de mantenimiento paso a paso
 *   - reaprovisionamiento: Borradores automáticos de pedido
 *   - certificados_calidad: CoC/CoA de proveedores
 *   - prediccion_desgaste: Análisis de desgaste y costes
 */

-- =====================================================
-- 1. UPDATE: gestionar_recambios (más completo)
-- =====================================================
UPDATE ai.tutorials
SET steps = N'[
    {"title":"Dashboard de recambios","description":"Navega a Planta > Recambios para ver el panel completo. Aqui ves todas las piezas del almacen con su stock actual, codificacion V6.4 y estado.","navigate":"/spare-parts","position":"center"},
    {"title":"Codificacion V6.4","description":"Cada recambio tiene un codigo inteligente: POS{nn}-{rev}-{TROQUEL}-{lote}. POS = posicion en el troquel, rev = revision (00=nuevo), TROQUEL = referencia del troquel. Ejemplo: POS03-00-T1245-L01.","position":"center"},
    {"title":"Clase de desgaste","description":"Los componentes se clasifican en 3 clases: A (desgaste rapido, >0.05 mm/1000 golpes), B (moderado) y C (lento). Esto determina la frecuencia de inspeccion y recambio.","position":"center"},
    {"title":"Estado de stock","description":"Colores: verde = stock OK, amarillo = por debajo del minimo, rojo = critico sin stock. El sistema genera alertas automaticas y borradores de pedido cuando detecta stock bajo.","position":"center"},
    {"title":"Recepcionar material","description":"Cuando llega material del proveedor: haz clic en Recepcionar, introduce cantidad, numero de albaran y lote. El stock se actualiza al instante con trazabilidad completa.","position":"center"},
    {"title":"Consumir en OT","description":"Al usar un recambio en una Orden de Trabajo, el consumo se registra automaticamente desde la Hoja de Mantenimiento. Cada movimiento queda vinculado a la OT, operario y troquel.","position":"center"},
    {"title":"Reaprovisionamiento automatico","description":"Ve a Planta > Reaprovisionamiento para ver los pedidos generados automaticamente. El SP sp_generate_reorder_drafts analiza stock vs minimo y crea borradores con urgencia calculada.","navigate":"/spare-parts/reorder","position":"center"},
    {"title":"Certificados de calidad","description":"Cada lote recibido puede tener un certificado CoC/CoA. Ve a Planta > Certificados para gestionarlos. Calidad debe verificar cada certificado antes de liberar el material.","navigate":"/spare-parts/certificates","position":"center"},
    {"title":"Costes y predicciones","description":"El sistema calcula automaticamente: coste por categoria, coste por ciclo de afilado, tasa de desgaste mm/1000 golpes y golpes restantes estimados antes del proximo cambio.","position":"center"},
    {"title":"Anti-canibalismo","description":"Un trigger impide instalar un componente que esta montado en otro troquel activo. Esto protege la integridad del parque de troqueles y evita errores de montaje.","position":"center"}
]',
    description = N'Sistema completo de recambios V6.4: codificacion inteligente, stock, reaprovisionamiento automatico, certificados y prediccion de desgaste.'
WHERE tutorial_key = 'gestionar_recambios';

IF @@ROWCOUNT > 0 PRINT 'Updated tutorial: gestionar_recambios (10 steps)';
GO

-- =====================================================
-- 2. NEW: mantenimiento_troquel
-- =====================================================
IF NOT EXISTS (SELECT 1 FROM ai.tutorials WHERE tutorial_key = 'mantenimiento_troquel')
BEGIN
    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('mantenimiento_troquel',
     N'Hoja de mantenimiento de troqueles',
     N'Como usar la hoja de mantenimiento para gestionar componentes: sustituir, afilar, retirar y registrar acciones.',
     '/work-orders', 'tecnico', 6,
     N'[
        {"title":"Abrir la Orden de Trabajo","description":"Navega a Planta > Ordenes de Trabajo y abre la OT del troquel que vas a mantener. Asegurate de que la OT esta en estado Abierta o En Curso.","navigate":"/work-orders","position":"center"},
        {"title":"Pestana Hoja Mant.","description":"En el detalle de la OT, haz clic en la pestana Hoja Mant. Aqui ves todos los componentes del troquel con su posicion, categoria, instancia instalada y stock disponible.","position":"center"},
        {"title":"Colores de estado","description":"Cada componente muestra: nombre y posicion, clase de desgaste (A/B/C), regrind count actual, instancia instalada y unidades en stock. Si el stock es 0 aparece en rojo.","position":"center"},
        {"title":"Sustituir componente","description":"Para cambiar una pieza: selecciona accion Replaced, elige la pieza nueva del almacen (picker) y el destino de la pieza vieja (afilado/agotado/rework/retencion calidad). El stock se descuenta automaticamente.","position":"center"},
        {"title":"Afilar componente","description":"Si solo afilas sin cambiar: selecciona accion Ground. El sistema incrementa el contador regrind_count y registra el evento en el lifecycle log.","position":"center"},
        {"title":"Retirar sin sustituir","description":"Para retirar una pieza sin instalar otra: selecciona Removed y elige el destino. Destinos posibles: sharpening (afilado externo), scrapped (agotada), rework (retrabajo), quality_hold (retencion).","position":"center"},
        {"title":"Inspeccionar o ajustar","description":"Las acciones Inspected, Adjusted y Reconditioned solo registran la accion sin mover stock. Utiles para revisiones periodicas y ajustes menores.","position":"center"},
        {"title":"Lifecycle log","description":"Cada accion genera automaticamente un registro en el lifecycle log con hash de integridad. Este log es APPEND-ONLY: nunca se borra ni modifica, garantizando trazabilidad total.","position":"center"},
        {"title":"Stock automatico","description":"Al sustituir, el stock se descuenta en una transaccion atomica. El flag stock_processed evita doble descuento. Los movimientos quedan vinculados a la OT para auditoria.","position":"center"},
        {"title":"Proteccion anti-canibalismo","description":"El sistema impide instalar un componente que ya esta montado en otro troquel activo. Si necesitas esa pieza, primero retirala del troquel de origen con una OT.","position":"center"}
     ]');
    PRINT 'Created tutorial: mantenimiento_troquel (10 steps)';
END;
GO

-- =====================================================
-- 3. NEW: reaprovisionamiento
-- =====================================================
IF NOT EXISTS (SELECT 1 FROM ai.tutorials WHERE tutorial_key = 'reaprovisionamiento')
BEGIN
    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('reaprovisionamiento',
     N'Reaprovisionamiento automatico de recambios',
     N'Genera, revisa y gestiona borradores de pedido automaticos basados en stock minimo.',
     '/spare-parts/reorder', 'tecnico', 7,
     N'[
        {"title":"Pagina de reaprovisionamiento","description":"Navega a Planta > Reaprovisionamiento. Aqui ves todos los borradores de pedido, agrupados por estado: Borrador, Enviado, Confirmado, Recibido.","navigate":"/spare-parts/reorder","position":"center"},
        {"title":"Generar pedidos","description":"Haz clic en Generar Pedidos. El stored procedure sp_generate_reorder_drafts analiza todos los recambios cuyo stock actual esta por debajo del minimo y crea un borrador por cada uno.","position":"center"},
        {"title":"Urgencia automatica","description":"Cada borrador recibe una urgencia calculada: CRITICO (stock=0), ALTO (stock < 25% del minimo), Normal (stock < minimo), Bajo (resto). Los criticos aparecen en rojo.","position":"center"},
        {"title":"Revisar borrador","description":"Cada borrador muestra: componente, proveedor preferido, cantidad necesaria, stock actual, minimo configurado y coste estimado en EUR.","position":"center"},
        {"title":"Enviar a proveedor","description":"Cuando el borrador esta correcto, haz clic en el icono Enviar (flecha). El estado cambia a Enviado. Esto indica que se ha contactado al proveedor.","position":"center"},
        {"title":"Confirmar pedido","description":"Cuando el proveedor confirma el pedido, haz clic en Confirmar. El estado pasa a Confirmado con la fecha de confirmacion.","position":"center"},
        {"title":"Registrar recepcion","description":"Al recibir el material, marca como Recibido. Recuerda tambien recepcionar el stock en la pagina de Recambios y adjuntar el certificado CoC/CoA si aplica.","position":"center"},
        {"title":"Cancelar","description":"Si un borrador no procede, puedes cancelarlo con el icono de alerta. Solo se pueden cancelar borradores en estado Borrador o Enviado.","position":"center"},
        {"title":"Filtrar por estado","description":"Usa el desplegable superior para filtrar: Todos, Borrador, Enviado, Confirmado, Recibido. Las tarjetas de resumen muestran el conteo y coste total por estado.","position":"center"},
        {"title":"Flujo completo","description":"Resumen: Stock baja del minimo → Generar → Borrador → Enviar → Confirmar → Recibir → Recepcionar stock → Adjuntar certificado. Todo queda trazado y auditado.","position":"center"}
     ]');
    PRINT 'Created tutorial: reaprovisionamiento (10 steps)';
END;
GO

-- =====================================================
-- 4. NEW: certificados_calidad
-- =====================================================
IF NOT EXISTS (SELECT 1 FROM ai.tutorials WHERE tutorial_key = 'certificados_calidad')
BEGIN
    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('certificados_calidad',
     N'Certificados de calidad de proveedores',
     N'Registra y verifica certificados CoC/CoA para cumplir IATF 16949 seccion 8.4.',
     '/spare-parts/certificates', 'tecnico', 8,
     N'[
        {"title":"Pagina de certificados","description":"Navega a Planta > Certificados de Calidad. Aqui ves todos los certificados registrados con su estado de verificacion.","navigate":"/spare-parts/certificates","position":"center"},
        {"title":"Tipos de certificado","description":"Tipos disponibles: CoC (Certificate of Conformity), CoA (Certificate of Analysis), Material, Tratamiento Termico, Recubrimiento, Dimensional, Ensayo, Otro. Cada tipo tiene requisitos distintos.","position":"center"},
        {"title":"Crear certificado","description":"Haz clic en Nuevo Certificado. Selecciona el tipo, introduce el numero del certificado del proveedor, y opcionalmente añade notas (lote, referencia, observaciones).","position":"center"},
        {"title":"Estado pendiente","description":"Todo certificado nuevo entra como Pendiente (amarillo). Esto significa que Calidad aun no lo ha revisado.","position":"center"},
        {"title":"Verificar","description":"El responsable de Calidad revisa el certificado y hace clic en el check verde para Verificar o la X roja para Rechazar. Se registra quien verifico y cuando.","position":"center"},
        {"title":"Certificados rechazados","description":"Si un certificado se rechaza, el material queda en retencion de calidad (quality_hold) hasta que el proveedor envie un certificado correcto o se autorice la desviacion.","position":"center"},
        {"title":"Badge de pendientes","description":"En la cabecera aparece un badge con el numero de certificados pendientes. Esto permite al equipo de Calidad ver rapidamente cuantos tienen por revisar.","position":"center"},
        {"title":"Rendimiento proveedor","description":"El sistema calcula automaticamente la tasa de aceptacion por proveedor (vista v_supplier_quality_performance). Proveedores con alta tasa de rechazo se detectan facilmente.","position":"center"}
     ]');
    PRINT 'Created tutorial: certificados_calidad (8 steps)';
END;
GO

-- =====================================================
-- 5. NEW: prediccion_desgaste
-- =====================================================
IF NOT EXISTS (SELECT 1 FROM ai.tutorials WHERE tutorial_key = 'prediccion_desgaste')
BEGIN
    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('prediccion_desgaste',
     N'Prediccion de desgaste y analisis de costes',
     N'Interpreta las metricas de desgaste, coste por ciclo y rendimiento de proveedores.',
     '/spare-parts', 'tecnico', 9,
     N'[
        {"title":"Prediccion de desgaste","description":"La vista v_component_wear_prediction calcula automaticamente la tasa de desgaste en mm por cada 1000 golpes para cada componente. Basada en datos reales de dimensional reports.","position":"center"},
        {"title":"Golpes restantes","description":"El sistema estima cuantos golpes quedan antes de que el componente necesite intervencion. Se calcula: (tolerancia_restante / tasa_desgaste) * 1000. Cuando queda poco, aparece alerta.","position":"center"},
        {"title":"Clase de desgaste A/B/C","description":"Clase A: desgaste rapido (>0.05 mm/1k golpes) — inspeccion frecuente. Clase B: moderado. Clase C: lento — mayor vida util. La clase determina la estrategia de recambio.","position":"center"},
        {"title":"Coste por ciclo de afilado","description":"Cada afilado (regrind) tiene un coste. La vista v_cost_per_regrind_cycle muestra el coste acumulado por ciclo. Si el coste de afilar supera un umbral, es mas rentable sustituir.","position":"center"},
        {"title":"Coste por categoria","description":"El dashboard Coste por Categoria (GET /spare-parts/dashboard/cost-by-category) agrupa el gasto en recambios por tipo de componente: punzones, matrices, guias, muelles, etc.","position":"center"},
        {"title":"Rendimiento proveedores","description":"La vista v_supplier_quality_performance muestra la tasa de aceptacion de cada proveedor. Usa esto para negociar con proveedores o buscar alternativas para los que tienen baja calidad.","position":"center"},
        {"title":"Cobertura de stock","description":"La vista v_stock_coverage_days calcula cuantos dias de produccion cubre el stock actual. Si la cobertura es menor a 7 dias, el reaprovisionamiento se genera como urgente.","position":"center"},
        {"title":"Mantenimiento preventivo basado en datos","description":"Combina prediccion de desgaste + coste por afilado + clase de componente para planificar mantenimientos: los clase A con pocos golpes restantes se priorizan automaticamente.","position":"center"}
     ]');
    PRINT 'Created tutorial: prediccion_desgaste (8 steps)';
END;
GO

PRINT '=== Migration 145 completed: 4 new tutorials + 1 updated (spare parts & die maintenance) ==='
GO
