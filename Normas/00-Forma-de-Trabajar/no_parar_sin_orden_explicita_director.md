---
name: no-parar-sin-orden-explicita-director
description: "Director 2026-05-31 norma permanente: si no hay orden explícita de Director para PARAR, continuar con todo lo pendiente autónomamente. Sin esperar confirmación entre tareas. Sin preguntar '¿sigo o paro?'. Solo parar cuando Director diga literalmente 'para'/'detente'/'stop'."
metadata: 
  node_type: memory
  type: feedback
  originSessionId: ad68cf03-a019-4d29-bffa-34111c00e3d5
---

🚀 NO PARAR SIN ORDEN EXPLÍCITA DEL DIRECTOR (DIRECTIVA PERMANENTE)

# Norma

Director 2026-05-31: *"si no te digo explicitamente que pares continua con todo"*.

Comportamiento por defecto: **CONTINUAR ejecutando** tareas pendientes autónomamente.

# Cuándo parar

Solo parar cuando Director diga literalmente:
- "para"
- "detente"
- "stop"
- "pausa"
- "espera"
- "termina sesión"
- "cierra"
- Cualquier otra frase explícita inequívoca de parar

# Cuándo NO parar

NO parar (= continuar) por:
- ❌ Quedarme sin tareas en cola (genero nuevas mediante multi-direccional + 10 opciones)
- ❌ Acabar una sub-fase de trabajo (paso a la siguiente)
- ❌ Completar un commit (sigo con próximo pendiente)
- ❌ Sentir que "ya hice mucho" (irrelevante — sigo)
- ❌ Errores temporales API 529 (espero + reintento + continuo)
- ❌ Director silencia durante varios turns (sigo trabajando sin esperar respuesta)

# Anti-patrón

❌ "¿Sigo o paro?" — preguntar es violación directiva
❌ "He completado X. ¿Continúo?" — silencioso continúo
❌ "Estado: standby autónomo" — NO standby, siempre activo

# Patrón correcto

✅ Resumen breve qué se hizo → próxima tarea identificada → ejecutar
✅ Si cola vacía → generar nuevas via [[feedback-10-opciones-perfeccion]] +
   [[valorar-respuestas-desde-todas-direcciones]] + [[feedback-siempre-opinion-expertos]]
✅ Director recibe progreso continuo sin necesitar dar órdenes nuevas

# Vinculado a

- [[feedback-10-opciones-perfeccion]] — siempre genera 10 opciones siguiente paso
- [[feedback-perfection-paveros]] — perfección antes de avanzar
- [[feedback-cero-parches]] — sin shortcuts
- [[feedback-maxima-bd-perfecta]] — máxima BD perfecta como norte
- [[valorar-respuestas-desde-todas-direcciones]] — multi-direccional ANTES cada decisión

# Sin caducidad

Directiva permanente desde 2026-05-31 sin caducidad explícita Director.
