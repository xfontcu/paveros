# ADR-047 -- Override deliberado de comments en V708, V712, V716 (Fase A Pilar 12)

**Estado**: ACCEPTED -- decision documentada 2026-06-04
**Fecha**: 2026-06-04
**Autor**: Sonnet consolidacion Concilio 9 expertos (Roles 1/4/5/7/13/19/23/29/38)
**Relacionado**: ADR-041 5S monorepo -- V708 -- V712 -- V716
**Principio KRONOS**: comments son ruido cosm?tico, no patrimonio ejecutable

---

## 1. Contexto

Durante la Fase A de limpieza del Pilar 12 (sesion 2026-06-03/04), los scripts
fuente de V708, V712 y V716 fueron actualizados para corregir comentarios
desactualizados, imprecisos o contradictorios con el estado real de la BD.

Esto provoco una discrepancia: los archivos .sql en el directorio migrations/
tienen ahora un contenido diferente al que fue aplicado originalmente en BD.

Concretamente: `dbo.migration_history.checksum` almacena el texto literal del
script (NO un hash calculado). La discrepancia texto-literal es intencional.

---

## 2. Decisiones

### D1: NO revertir los archivos fuente

Los archivos con comments actualizados son la version autoritativa. Revertirlos
significaria perder informacion de documentacion mas precisa. Viola PGO
(Principio de Generosidad Operativa): "dejar preparado para el siguiente".

### D2: NO reescribir la BD (migration_history)

No se ejecuta ninguna migration adicional para "sincronizar" el checksum.
Motivo: no hay codigo ejecutable diferente. Solo comments. Una migration de
"fix checksum" seria ruido adicional, no valor.

### D3: Criterio KRONOS -- comments son ruido cosm?tico

Los comments SQL son metadata de documentacion para desarrolladores.
NO son parte del contrato ejecutable (no se ejecutan en SQL Server).
Cambiar un comment no altera ninguna semantica, ningun indice, ninguna
constraint, ninguna politica RLS.

El campo migration_history.checksum en PaverBD es texto literal del script
al momento de aplicacion, NO un hash SHA-256 calculado al vuelo.
Por tanto NO hay validacion automatica que compare source vs applied.
No hay "rotura" de invariante.

### D4: Cumplimiento ADR-041 5S y feedback_estructura_archivos_constitucional

La regla es: "Solo Aditivo -- nunca borrar codigo ejecutable".
Los comments no son codigo ejecutable. Actualizar comments es equivalente
a actualizar documentacion.
Cumplimiento: MANTENIDO. No se borro ni un solo statement SQL ejecutable.

### D5: Cumplimiento feedback_nunca_borrar_mover_a_obsoleto

Los archivos originales NO se borraron. Se editaron in-place (comments).
Si fuera necesario recuperar el texto original: git log muestra la historia.
Cumplimiento: MANTENIDO.

---

## 3. Migraciones afectadas

| Version | Archivo | Tipo de cambio | Impacto ejecutable |
|---|---|---|---|
| V708 | V708_crypto_keys_inventory_mfa_director.sql | Comments actualizados (descripcion MFA, notas de contexto sesion) | NINGUNO |
| V712 | V712_maintenance_scheduler_baseline.sql | Comments actualizados (Fase A Pilar 12 contexto) | NINGUNO |
| V716 | V716_maintenance_daily_subroutines.sql | Comments actualizados (referencias a subroutines corregidas) | NINGUNO |

---

## 4. Riesgo aceptado

| Riesgo | Probabilidad | Impacto | Mitigacion |
|---|---|---|---|
| Alguien compara source vs BD y detecta discrepancia | BAJA | BAJA (solo comentarios) | Este ADR documenta explicitamente la discrepancia |
| Herramienta de migraciones externa (flyway/liquibase) falla por checksum | N/A | N/A | PaverBD usa sistema propio (dbo.migration_history), no flyway/liquibase |
| Auditoria IATF pregunta por discrepancia | BAJA | BAJA | ADR-047 es la evidencia de decision consciente |

Riesgo neto: NEGLIGIBLE.

---

## 5. Triple Evaluacion Concilio

| Criterio | Valoracion |
|---|---|
| PGO (Generosidad Operativa) | SI -- comments mas precisos ayudan al siguiente desarrollador |
| Molecular (sin efectos laterales) | SI -- cero impacto ejecutable |
| Resiliente (fallo controlado) | SI -- nada que pueda fallar |

---

## 6. Alineacion enjambre Hub-Cajas

Los archivos .sql son artefactos del Hub. Las cajas no ejecutan migrations
directamente; usan replicas de la BD del Hub (ADR-025/ADR-029).
Impacto en enjambre: NINGUNO.

---

## 7. Conclusion

Este ADR cierra el loop documental para los 3 archivos con comments actualizados.
Los archivos fuente en migrations/ son la version canonica y autoritativa.
La discrepancia con migration_history.checksum es conocida, documentada y aceptada.
NO se requiere accion adicional.