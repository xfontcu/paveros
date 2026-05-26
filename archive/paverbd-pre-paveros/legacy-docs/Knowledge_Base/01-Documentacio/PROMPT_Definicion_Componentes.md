# PROMPT MAESTRO: DEFINICIÓN GENÉTICA DE COMPONENTES DE TROQUEL (Caja 16/15)

**Contexto:**
El usuario ha solicitado formalizar la estructura de datos para los **Componentes de Troquel** (Punzones, Matrices, Resortes, Placas).
Debemos basarnos en la codificación **V6.4 Smart-Coding** (`[POSICION]-[REVISION]-[TROQUEL]-[LOTE]`) y aplicar la filosofía **"Input Zero"**.

**Tu Misión:**
Actúa como el **Presidente del Concilio de Paver**. Convoca a los roles clave (Mantenimiento, Oficina Técnica, Logística, Calidad) para definir la tabla maestra de componentes.

---

## ESTRUCTURA DEL ENTREGABLE

Genera la tabla de definición de datos para la entidad `recambios.die_components` con las siguientes columnas:

1.  **Campo SQL (Sugemativo):** Nombre técnico (ej: `nominal_length_mm`).
2.  **Nombre Humano:** Etiqueta en el formulario.
3.  **ORIGEN DEL DATO MAESTRO (Strict):** ¿De dónde sale? (ej: `engineering.dies`, `master.component_types`). **Prohibido "Texto Libre".**
4.  **Justificación PGO:** ¿Por qué es crítico? (Citar al Rol experto).
5.  **Dueño del Dato:** ¿Quién lo define? (Oficina Técnica / Mantenimiento).

---

## ASPECTOS CRÍTICOS A DEFINIR (Referencia Manual V6.4)

1.  **Identidad Única (Smart-Code):**
    *   **Posición (4 chars):** ¿Cómo se valida? (ej: P101, M202).
    *   **Revisión (2 chars):** ¿Control de versiones? (00, 01, --).
    *   **Troquel (4 chars):** Link a `engineering.dies`.

2.  **Geometría Funcional:**
    *   **Longitud Nominal vs Mínima Segura (RUR):** Vital para rectificados. (Rol 27: Mantenimiento).
    *   **Offset de Rectificado:** ¿Cuánto puedo comerle antes de tirarlo?

3.  **Logística y Compras:**
    *   **Stock Mínimo / Punto de Pedido:** Automatización de compras (Rol 9).
    *   **Proveedor Homologado:** Link a `master.suppliers` (o similar).

4.  **Calidad y Visión:**
    *   **Plano de Control:** URL al PDF/DXF.
    *   **Imagen Referencia:** Para el sistema de visión artificial.

---

## INSTRUCCIÓN DE SALIDA

1.  Genera la Tabla de Definición de Datos.
2.  Define paso a paso la **Estrategia Frontend "Input Zero"**:
    *   ¿Cómo da de alta un punzón el diseñador sin teclear? (Importar BOM desde CAD/VISI?).
    *   ¿Cómo identifica el operario un punzón roto? (Escanear QR vs Buscar en lista).

**Firma como "El Concilio Digital de Paver Omega".**
