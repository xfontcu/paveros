SET NOCOUNT ON
SELECT 'CHECK constraints' as metric, COUNT(*) as cnt FROM sys.check_constraints
UNION ALL SELECT 'FK constraints', COUNT(*) FROM sys.foreign_keys
UNION ALL SELECT 'Tables', COUNT(*) FROM sys.tables
UNION ALL SELECT 'Views', COUNT(*) FROM sys.views
UNION ALL SELECT 'Triggers DML', COUNT(*) FROM sys.triggers WHERE parent_class = 1
UNION ALL SELECT 'Triggers DDL', COUNT(*) FROM sys.triggers WHERE parent_class = 0
UNION ALL SELECT 'SPs', COUNT(*) FROM sys.procedures
UNION ALL SELECT 'Indexes', COUNT(*) FROM sys.indexes WHERE type > 0
