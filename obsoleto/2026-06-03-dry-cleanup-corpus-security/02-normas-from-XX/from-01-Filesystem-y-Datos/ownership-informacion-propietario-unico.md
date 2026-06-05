# Norma - cada departamento es dueno de su informacion, el resto la consulta

**Director, 2026-06-01. PERMANENTE.**

## Regla

> "Cada departamento es propietario de su informacion. El resto de departamentos la consultan." (Director)

Cada dept es dueno exclusivo de la informacion que **genera, mantiene y aprueba**. El resto de departamentos - de la misma empresa o de otra - que la necesiten, **la consultan** via referencia / consulta BD. NUNCA copian, NUNCA duplican.

## Por que

Coherencia con DRY constitucional. Coherencia con 3NF aplicado a la organizacion. Coherencia con PGO: el siguiente sabe a quien preguntar y donde mirar; nunca tiene la duda de cual de dos copias es la buena.

Sin esta norma:
- Dos versiones diferentes de la misma cosa (replicas que divergen).
- Disputas sobre quien actualiza.
- Auditoria IATF 16949 imposible (clausula 7.5.3 control documentos).
- Conocimiento se diluye.

## Como aplicar

1. **Antes de colgar informacion**: identificar el dept que **genera y aprueba** ese dato (no quien lo usa).
2. **Colgar en la carpeta del propietario** (filesystem) o en el schema BD correspondiente.
3. **Si otros consumen**: en su README declarar "consulta a [dept propietario] via [link / consulta BD]". NUNCA copiar contenido.
4. **Anadir entrada a `F:\PaverOS\GrupPaver\_propietarios.md`** (mapa global).
5. **Si dos depts pelean por la propiedad**: escalar a Director, escoger uno, los demas consultan.

## Modelo de consulta

| Caso | Como se resuelve |
|---|---|
| Dept A genera dato. Dept B lo necesita. | Dept A es dueno. Dept B consulta via BD o link al README. Dept B no copia. |
| Inter-empresa: Paver disena, Relem fabrica. | Plano vive en Paver/Ingenieria. Relem consulta `engineering.die_component_attachments WHERE component_id=?`. Relem no copia. |
| IAs locales: master vive en Paver/Ingenieria/IAs-Locales. Cajas Relem/Fontime corren replicas. | Replica runtime (no documental). Sync mesh ADR-036. La fuente del modelo sigue siendo Paver. |
| Datos maestros transversales (suppliers, customers, staff). | Tabla con `company_id`: cada empresa es dueno de SUS filas. Otras empresas no ven las filas de la otra (RLS ADR-005). |

## Ejemplos aplicados (GrupPaver v4)

- **Paver/Ingenieria**: dueno de los disenos, planos VISI, catalogo recambios troquel, IAs locales (master). Relem y Fontime las consultan, no las copian.
- **Paver/Calidad**: dueno de NCRs Paver. Si NCR afecta diseno, escala a Ingenieria pero el NCR sigue siendo de Paver/Calidad.
- **Relem/Produccion**: dueno de OEE Relem, lotes Relem, OTs Relem. Solo Relem.
- **Fontime/Calidad**: dueno de NCRs Fontime, auditorias ISO 9001 Fontime. Solo Fontime.

## Excepciones

- **Datos maestros transversales** (companies, departments, staff, materials, suppliers): viven en BD con segregacion por `company_id`. El schema es el contenedor; el dept dueno se identifica por la fila (no por el schema).
- **Cajas fisicas enjambre**: replican estructura por ADR-025 (arquitectura mesh distribuida) - no es duplicacion documental, es nodo autonomo.

## Referencias

- [[feedback-dry-constitucional-no-duplicar]]
- `F:\PaverOS\GrupPaver\_propietarios.md` - mapa actualizado.
- `F:\PaverOS\GrupPaver\README.md` - norma resumen.
- IATF 16949 clausula 7.5.3 (control documentos) y 7.1.6 (conocimiento).
- ADR-005 (RLS por company_id).
- ADR-036 (mesh aprendizaje bidireccional Hub-Cajas).

## Verificacion

Pre-commit hook futuro `check-ownership-coverage`:
- Para cada carpeta en `GrupPaver/`, comprobar que existe `_propietarios.md` con entrada.
- Para cada link de referencia, comprobar que apunta al propietario declarado.
- Fallar commit si propiedad ambigua o si dos files SHA256 idéntico (DRY contenido).
