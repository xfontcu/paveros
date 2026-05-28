# M-2395 duplicados (archive 2026-05-28)

## Contexto

4 archivos `M-2395.wkf` de 317 MB cada uno = **1.27 GB total**.

Subidos 2026-05-25 entre 13:12-14:43 por 4 intentos de import VISI (jobs status=error/cancelled). Memoria 2026-05-27 session_2026_05_27_v516_director_staff_drift documenta:

> "3 jobs M-2395 V515 stuck extracting → colisión COM worker 14 paralelo, cancelados. Job 'confirmed' era V480 2026-05-26."

## Por qué archive y no DELETE

**Constitución §5.2 Solo Aditivo**: prohibido borrar. Estos uploads son evidencia histórica de los jobs error/cancelled. Si en el futuro se requiere debug del COM worker, el binario está disponible.

## Estado tras archive

- `storage/visi/uploads/` antes: 6 archivos (4 M-2395 + 2 M-1234) = 1.5 GB
- `storage/visi/uploads/` después: 2 archivos M-1234 + lock = 624 MB
- **Liberados en uploads/: 1.27 GB**
- `archive/2026-05-28_visi_duplicates/`: 4 archivos = 1.27 GB

## Mapping archivo → job_id (BD)

| Archivo (timestamp) | UUID prefix | Job (created_at status) |
|---|---|---|
| 13:12 f8e3fc1e | f8e3fc1e | 13:15:40 error |
| 13:19 2e32618c | 2e32618c | 13:21:10 error |
| 14:13 8dd840f1 | 8dd840f1 | 13:27:10 error |
| 14:43 f04f86e4 | f04f86e4 | 14:44:35 error |

## Cómo restaurar

Si Director requiere uno de los archivos para debug:

```powershell
Copy-Item F:\PaverOS\archive\2026-05-28_visi_duplicates\<file> F:\PaverOS\storage\visi\uploads\
```

Origen: forense mitocondrial 2026-05-28 detectó disk F: 86% (Bug 5 backend inventario Sonnet).
