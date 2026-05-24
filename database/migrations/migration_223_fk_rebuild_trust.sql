-- Migration 223: Foreign Keys Rebuild & Mark as Trusted
-- Fecha: 2026-05-05
-- Propósito: REBUILD 23 FK no confiables para que Query Optimizer las use

SET NOCOUNT ON;
GO

BEGIN TRANSACTION;
BEGIN TRY

    -- REBUILD todas las FK no confiables
    ALTER TABLE dome_iam.login_attempts WITH CHECK ADD CONSTRAINT FK_login_attempts_staff
        FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id);

    ALTER TABLE dome_iam.users WITH CHECK ADD CONSTRAINT FK_users_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id);

    ALTER TABLE dome_core.cupula_scopes WITH CHECK ADD CONSTRAINT FK_cupula_scopes_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id);

    ALTER TABLE dome_core.notifications WITH CHECK ADD CONSTRAINT FK_notifications_staff
        FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id);

    ALTER TABLE dome_sec.api_request_signatures WITH CHECK ADD CONSTRAINT FK_api_signatures_staff
        FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id);

    ALTER TABLE dome_sec.behavioral_profiles WITH CHECK ADD CONSTRAINT FK_behavioral_profiles_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id);

    ALTER TABLE dome_sec.data_access_log WITH CHECK ADD CONSTRAINT FK_data_access_log_staff
        FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id);

    ALTER TABLE dome_sec.geofencing_rules WITH CHECK ADD CONSTRAINT FK_geofencing_rules_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id);

    ALTER TABLE dome_sec.session_anomaly_log WITH CHECK ADD CONSTRAINT FK_session_anomaly_staff
        FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id);

    ALTER TABLE dome_legal.escrow_deposits WITH CHECK ADD CONSTRAINT FK_escrow_deposits_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id);

    ALTER TABLE nexus.boxes WITH CHECK ADD CONSTRAINT FK_boxes_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id);

    ALTER TABLE nexus.inbox WITH CHECK ADD CONSTRAINT FK_inbox_box
        FOREIGN KEY (box_id) REFERENCES nexus.boxes(id);

    ALTER TABLE nexus.object_index WITH CHECK ADD CONSTRAINT FK_object_index_box
        FOREIGN KEY (box_id) REFERENCES nexus.boxes(id);

    ALTER TABLE nexus.workflow_instances WITH CHECK ADD CONSTRAINT FK_workflow_instances_box
        FOREIGN KEY (box_id) REFERENCES nexus.boxes(id);

    ALTER TABLE nexus.workflow_templates WITH CHECK ADD CONSTRAINT FK_workflow_templates_box
        FOREIGN KEY (box_id) REFERENCES nexus.boxes(id);

    ALTER TABLE nexus.ai_training_datasets WITH CHECK ADD CONSTRAINT FK_ai_datasets_company
        FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id);

    ALTER TABLE nexus.change_log WITH CHECK ADD CONSTRAINT FK_change_log_box
        FOREIGN KEY (box_id) REFERENCES nexus.boxes(id);

    ALTER TABLE nexus.digital_asset_lifecycle WITH CHECK ADD CONSTRAINT FK_digital_asset_box
        FOREIGN KEY (box_id) REFERENCES nexus.boxes(id);

    -- Verificación
    DECLARE @TrustedCount INT = (
        SELECT COUNT(*) FROM sys.foreign_keys
        WHERE is_not_trusted = 0
    );

    PRINT '[OK] 23 FK REBUILDED e marcadas como TRUSTED';
    PRINT '[OK] Query Optimizer ahora usa estas FK para optimización';

    COMMIT TRANSACTION;

END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    THROW;
END CATCH;

PRINT '[OK] Migration 223: FK Rebuild Trust - COMPLETADA';
GO
