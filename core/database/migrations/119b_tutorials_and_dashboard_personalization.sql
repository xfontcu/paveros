/**
 * Migration 119: Interactive Tutorials + Dashboard Personalization
 * PaverBD - 2026-03-27
 *
 * 1. ai.tutorials — Tutorial definitions with JSON steps
 * 2. ai.tutorial_progress — Per-user progress tracking
 * 3. Seeds: 5 key tutorials
 */

-- =====================================================
-- 1. TUTORIALS TABLE
-- =====================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='ai' AND TABLE_NAME='tutorials')
BEGIN
    CREATE TABLE ai.tutorials (
        id              INT IDENTITY(1,1) PRIMARY KEY,
        tutorial_key    VARCHAR(50)     NOT NULL UNIQUE,
        title           NVARCHAR(200)   NOT NULL,
        description     NVARCHAR(500)   NULL,
        target_page     VARCHAR(100)    NULL,
        target_role     VARCHAR(30)     NULL,
        steps           NVARCHAR(MAX)   NOT NULL,  -- JSON array of steps
        sort_order      INT             DEFAULT 0,
        is_active       BIT             DEFAULT 1,
        created_at      DATETIME2       DEFAULT SYSUTCDATETIME()
    );

    CREATE INDEX IX_tutorial_active ON ai.tutorials(is_active, sort_order);
    PRINT 'Created ai.tutorials';
END;
GO

-- =====================================================
-- 2. TUTORIAL PROGRESS TABLE
-- =====================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='ai' AND TABLE_NAME='tutorial_progress')
BEGIN
    CREATE TABLE ai.tutorial_progress (
        id              INT IDENTITY(1,1) PRIMARY KEY,
        staff_id        UNIQUEIDENTIFIER NOT NULL,
        tutorial_id     INT              NOT NULL REFERENCES ai.tutorials(id),
        current_step    INT              DEFAULT 0,
        is_completed    BIT              DEFAULT 0,
        completed_at    DATETIME2        NULL,
        started_at      DATETIME2        DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_tutorial_progress_staff UNIQUE (staff_id, tutorial_id)
    );

    CREATE INDEX IX_tutorial_progress_staff ON ai.tutorial_progress(staff_id, is_completed);
    PRINT 'Created ai.tutorial_progress';
END;
GO

-- =====================================================
-- 3. SEED TUTORIALS
-- =====================================================
IF NOT EXISTS (SELECT 1 FROM ai.tutorials WHERE tutorial_key = 'primer_acceso')
BEGIN
    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('primer_acceso', N'Tu primer dia en PaverBD',
     N'Aprende a navegar por el sistema, conoce las secciones principales y prueba la IA.',
     '/', NULL, 1,
     N'[
        {"title":"Bienvenido a PaverBD","description":"Este es el portal principal. Desde aqui puedes acceder a todos los modulos del sistema.","highlight":".portal-sections","position":"center"},
        {"title":"Secciones principales","description":"Haz clic en cualquier icono de seccion para desplegar los modulos disponibles. Hay 8 areas: Planta, Ingenieria, I+D+i, Auditorias, Calidad, Negocio, IA y Sistema.","highlight":".grid","position":"bottom"},
        {"title":"Notificaciones","description":"La campana en la parte superior te muestra alertas de mantenimiento, stock bajo y tareas pendientes.","highlight":"[title*=notificacion]","position":"bottom-left"},
        {"title":"Panel de IA","description":"A la derecha tienes siempre disponible el asistente de IA. Puedes preguntar cualquier cosa sobre el sistema.","highlight":".ai-panel","position":"left"},
        {"title":"Analizador IA","description":"Sube archivos (planos, hojas de calculo, documentos) y la IA los analiza automaticamente.","highlight":".ia-analyzer","position":"top"},
        {"title":"Listo!","description":"Ya conoces lo basico. Explora las secciones y no dudes en usar la IA si tienes dudas.","position":"center"}
     ]');

    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('crear_ot', N'Como crear una Orden de Trabajo',
     N'Paso a paso para crear una OT de mantenimiento preventivo o correctivo.',
     '/work-orders', 'tecnico', 2,
     N'[
        {"title":"Listado de OTs","description":"Navega a Planta > Ordenes de Trabajo para ver todas las OTs existentes.","navigate":"/work-orders","position":"center"},
        {"title":"Nueva OT","description":"Haz clic en el boton Nueva OT en la esquina superior derecha.","highlight":"[href*=work-orders/new]","position":"bottom"},
        {"title":"Tipo de OT","description":"Selecciona el tipo: Preventivo, Correctivo o Mejora. El formulario se adapta segun el tipo.","highlight":"select[name=type]","position":"right"},
        {"title":"Troquel y prioridad","description":"Asigna el troquel afectado y la prioridad (1=Urgente, 5=Baja).","position":"center"},
        {"title":"Descripcion","description":"Describe el problema o la tarea a realizar. Se claro y conciso.","position":"center"},
        {"title":"Guardar","description":"Revisa los datos y haz clic en Guardar. La OT aparecera en el Kanban automaticamente.","position":"center"}
     ]');

    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('consultar_troquel', N'Consultar estado de un troquel',
     N'Accede al detalle de un troquel: componentes, golpes, historial de intervenciones.',
     '/dies', 'operario', 3,
     N'[
        {"title":"Catalogo de troqueles","description":"Ve a Ingenieria > Troqueles para ver el listado completo.","navigate":"/dies","position":"center"},
        {"title":"Buscar troquel","description":"Usa el campo de busqueda para filtrar por numero, cliente o estado.","highlight":"input[placeholder*=Buscar]","position":"bottom"},
        {"title":"Detalle del troquel","description":"Haz clic en cualquier fila para ver el detalle completo.","position":"center"},
        {"title":"Pestanas de informacion","description":"En el detalle veras: General, Componentes, Golpes, Intervenciones, Costes y mas.","position":"top"},
        {"title":"Componentes y stock","description":"La pestana Componentes muestra cada pieza del troquel con su stock actual y alertas.","position":"center"},
        {"title":"Historial de golpes","description":"Consulta el historico de golpes para ver la evolucion y predicciones de desgaste.","position":"center"}
     ]');

    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('usar_kiosco', N'Registrar produccion en el kiosco',
     N'Aprende a usar el terminal de produccion para registrar golpes y paradas.',
     '/kiosk-production', 'operario', 4,
     N'[
        {"title":"Terminal de produccion","description":"Accede al Kiosco de Produccion desde Mi Trabajo > Control Produccion.","navigate":"/kiosk-production","position":"center"},
        {"title":"Seleccionar OF","description":"Elige la Orden de Fabricacion activa en la que estas trabajando.","position":"center"},
        {"title":"Registrar golpes","description":"Introduce el numero de golpes realizados en el turno actual.","position":"center"},
        {"title":"Registrar paradas","description":"Si hay una parada (averia, cambio, material), registrala con su motivo.","position":"center"},
        {"title":"Calidad","description":"Si detectas defectos, registralos aqui. El sistema calcula OEE automaticamente.","position":"center"},
        {"title":"Finalizar turno","description":"Al terminar, revisa los datos y confirma. Los datos se sincronizan automaticamente.","position":"center"}
     ]');

    INSERT INTO ai.tutorials (tutorial_key, title, description, target_page, target_role, sort_order, steps) VALUES
    ('gestionar_recambios', N'Gestionar recambios V6.4',
     N'Sistema de recambios con codificacion inteligente POS{nn}-00-{TROQUEL}.',
     '/spare-parts', 'tecnico', 5,
     N'[
        {"title":"Dashboard de recambios","description":"Navega a Planta > Recambios para ver el panel de gestion.","navigate":"/spare-parts","position":"center"},
        {"title":"Buscar recambio","description":"Filtra por codigo V6.4, troquel o posicion. La codificacion es POS{nn}-00-{TROQUEL}.","highlight":"input","position":"bottom"},
        {"title":"Estado de stock","description":"Los colores indican: verde=OK, amarillo=bajo minimo, rojo=critico sin stock.","position":"center"},
        {"title":"Recepcionar","description":"Cuando llega material, haz clic en Recepcionar e introduce la cantidad recibida.","position":"center"},
        {"title":"Consumir","description":"Al usar un recambio, registra el consumo asociado a la OT correspondiente.","position":"center"},
        {"title":"Alertas automaticas","description":"El sistema genera alertas automaticas cuando el stock baja del minimo configurado.","position":"center"}
     ]');

    PRINT 'Seeded 5 tutorials';
END;
GO

PRINT '=== Migration 119 completed: Interactive Tutorials + Dashboard Personalization ==='
GO
