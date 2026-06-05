---
name: feedback-sql-expiry-date-yyyymmdd
description: SQL Server CREATE CERTIFICATE EXPIRY_DATE requiere formato 'YYYYMMDD' (sin separadores). El formato 'YYYY-MM-DD' o 'YYYY-MM-DD HH:MM:SS' falla con error 190 "Se ha especificado una fecha u hora no válida". Aplicar 'YYYYMMDD' siempre que se cree certificado de larga duración.
metadata:
  node_type: memory
  type: feedback
  originSessionId: c2e3285f-0d19-4554-bbb6-a54103926d26
---

**Regla**: en SQL Server `CREATE CERTIFICATE … EXPIRY_DATE = '<fecha>'`, el formato OBLIGATORIO es `'YYYYMMDD'` sin guiones. El formato ISO `'YYYY-MM-DD'` falla con error 190 "Se ha especificado una fecha u hora no válida".

**Why**: lección V529 sesión 2026-05-28:

```sql
-- ❌ FALLA error 190
CREATE CERTIFICATE PaverBD_Backup_Cert_2026
    WITH SUBJECT = '...',
         EXPIRY_DATE = '2076-05-28';   -- formato ISO con guiones

-- ✅ FUNCIONA
CREATE CERTIFICATE PaverBD_Backup_Cert_2026
    WITH SUBJECT = '...',
         EXPIRY_DATE = '20760528';     -- YYYYMMDD sin separadores
```

El parser de `CREATE CERTIFICATE` usa un formato distinto al del resto del SQL Server (que sí acepta 'YYYY-MM-DD'). Es una inconsistencia documentada en Microsoft (Books Online lo menciona pero no es prominente).

**How to apply**:

1. **Toda fecha en `EXPIRY_DATE`** del CREATE/ALTER CERTIFICATE → usar `'YYYYMMDD'`.
2. **NO usar** `CAST(... AS DATE)` ni `CONVERT(DATE, ...)` dentro de EXPIRY_DATE — solo literal.
3. **Vigencia recomendada** PaverOS: 50 años desde creación (Constitución §1.4 Compromiso). Para certificado creado 2026-05-28: `'20760528'`.
4. **Otros lugares** del SQL Server donde aplica este formato peculiar:
   - `RESTORE … WITH STOPATMARK = 'YYYYMMDD HH:MM:SS'` (acepta ambos, pero YYYYMMDD más seguro)
   - `CREATE LOGIN … WITH PASSWORD = '...', DEFAULT_DATABASE = ..., DEFAULT_LANGUAGE = ...` (no aplica fechas)

Solo CREATE CERTIFICATE tiene esta restricción específica.

**Origen exacto**: V529 falló error 190 → V529b corregido (commit `228656b` sesión 2026-05-28 maratón).

Conecta con: [[session_2026_05_28_marathon_bd_99pct]], [[CONSTITUCION-PAVEROS-OPERATIVA]] (§1.4 Compromiso 50 años).
