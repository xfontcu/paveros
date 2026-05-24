SET NOCOUNT ON;
WITH cols AS (
  SELECT c.name AS col_name,
         SUM(CASE WHEN c.is_nullable = 1 THEN 1 ELSE 0 END) AS n_null,
         SUM(CASE WHEN c.is_nullable = 0 THEN 1 ELSE 0 END) AS n_notnull,
         COUNT(*) AS total
  FROM sys.columns c
  JOIN sys.tables t ON t.object_id = c.object_id
  WHERE t.is_ms_shipped = 0
    AND c.name IN ('created_at','updated_at','deleted_at','company_id','staff_id',
                   'created_by','updated_by','tenant_id','is_active','is_deleted',
                   'concurrency_token','rowversion','version','row_version',
                   'box_id','dome_id','department_id','machine_id','die_id',
                   'work_order_id','product_id','user_id','employee_id',
                   'name','code','description','notes','status','type','revision')
  GROUP BY c.name
)
SELECT col_name, n_null, n_notnull, total
FROM cols
WHERE n_null > 0 AND n_notnull > 0
ORDER BY total DESC;
