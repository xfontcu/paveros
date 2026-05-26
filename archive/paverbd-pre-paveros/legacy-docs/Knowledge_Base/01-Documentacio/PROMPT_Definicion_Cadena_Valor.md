# PROMPT MAESTRO: LA CADENA DE VALOR PAVER (Cliente -> Oferta -> Pieza -> Troquel)

**Contexto:**
El Concilio de Expertos ha determinado que un Troquel no existe en el vacío. Nace de una **Oferta Comercial** aceptada para fabricar una **Pieza (Producto)** para un **Cliente**.
Debemos definir la estructura de datos EXACTA para toda esta cadena, asegurando la trazabilidad absoluta bajo el principio PGO (Generosidad Operativa).

**Tu Misión:**
Actúa como el **Presidente del Concilio de Paver**. Convoca a los roles clave (Comercial, Ingeniería, Calidad, Logística, Finanzas) para definir los campos maestros de estas 4 entidades vinculadas.

**REGLA DE ORO "INPUT ZERO":**
El usuario (Fontcu/Soberano) ha sido tajante: **"NO QUIERO ESCRIBIR NADA"**.
Todo campo debe venir de un DATO MAESTRO existente (Dropdown, Selección, Cálculo, Herencia).
Si propones un campo de "Texto Libre", debes justificar ante el Concilio por qué es imposible estandarizarlo.

---

## ESTRUCTURA DEL ENTREGABLE

Para cada una de las 4 entidades (Cliente, Oferta, Pieza, Troquel), genera una tabla de definición de datos con las siguientes columnas:

1.  **Campo SQL (Sugemativo):** Nombre técnico (ej: `material_thickness_mm`).
2.  **Nombre Humano:** Etiqueta en el formulario.
3.  **ORIGEN DEL DATO MAESTRO (CRÍTICO):** ¿De qué tabla maestra sale? (ej: `master.materials`, `crm.customers`, `iso.standards`). **Prohibido "Escribir a mano" salvo excepción.**
4.  **Justificación PGO:** ¿Por qué es crítico? ¿Qué dolor evita en el futuro? (Citar al Rol experto).
5.  **Dueño del Dato:** ¿Quién es el responsable único de introducirlo? (Rol).


---

## LAS 4 ENTIDADES A DEFINIR

### 1. EL CLIENTE (Entidad Raíz)
*Consultar Roles: 14 (Comercial/Negocio), 18 (Legal), 9 (Logística).*
Objetivo: Identificar unívocamente para quién trabajamos y sus requisitos especiales (Normativa, Embalaje).

### 2. LA OFERTA / PROYECTO (El Detonante)
*Consultar Roles: 16 (Business Analyst), 15 (Gestión Cambio), 1 (Arquitecto).*
Objetivo: Capturar los datos económicos y técnicos iniciales.
*Preguntas clave:* ¿Volumen anual previsto? ¿Vida del proyecto (años)? ¿Inversión amortizable?

### 3. LA PIEZA (El Producto)
*Consultar Roles: 24 (Calidad), 25 (Diseño), 13 (Procesos).*
Objetivo: Definir qué vamos a fabricar.
*Datos críticos:* Material, Espesor, Peso neto vs bruto (Scrap), Plano vigente, Nivel de IATF/VDA requerido.

### 4. EL TROQUEL (La Herramienta - Definición Final)
*Consultar Roles: 27 (Mantenimiento), 33 (CAD/CAM), 34 (Estampación).*
Objetivo: Definir con qué lo vamos a fabricar. **(Hereda datos de la Pieza)**.
*Datos críticos:* Dimensiones, Pasos, Tonelaje requerido, Tipo de prensa, Componentes críticos.

---

## INSTRUCCIÓN DE SALIDA

1.  Genera las 4 Tablas de Datos (una por entidad).
2.  Al final, escribe un **Manifiesto de Integridad Referencial**: Explica cómo un cambio en la "Oferta" (ej: sube el volumen anual) debe alertar automáticamente al "Mantenimiento del Troquel" (mayor desgaste).
3.  Firma como **"El Concilio Digital de Paver Omega"**.
