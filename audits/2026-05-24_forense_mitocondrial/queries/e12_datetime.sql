SET NOCOUNT ON;
-- EJE 12: datetime legacy vs datetime2
SELECT
  SUM(CASE WHEN ty.name = 'datetime' THEN 1 ELSE 0 END) AS legacy_datetime,
  SUM(CASE WHEN ty.name = 'datetime2' THEN 1 ELSE 0 END) AS datetime2_,
  SUM(CASE WHEN ty.name = 'datetimeoffset' THEN 1 ELSE 0 END) AS datetime_off_,
  SUM(CASE WHEN ty.name = 'smalldatetime' THEN 1 ELSE 0 END) AS smalldatetime_,
  SUM(CASE WHEN ty.name = 'date' THEN 1 ELSE 0 END) AS date_,
  SUM(CASE WHEN ty.name = 'time' THEN 1 ELSE 0 END) AS time_
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0;

PRINT '--- detalle datetime legacy en tablas criticas ---';
SELECT SCHEMA_NAME(t.schema_id)+'.'+t.name AS tabla, c.name AS col
FROM sys.columns c
JOIN sys.tables t ON t.object_id = c.object_id
JOIN sys.types ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0 AND ty.name = 'datetime';
