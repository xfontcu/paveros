"""
AI Learning Service — PaverBD
Sistema de aprendizaje continuo para el asistente IA:
  1. Almacena few-shot examples de respuestas bien valoradas (4-5 estrellas)
  2. Enriquece prompts con contexto relevante (memoria + few-shots)
  3. Actualiza memoria de usuario (preferencias, correcciones, patrones)
  4. Consolida aprendizaje periodico (promover/demover ejemplos)

Tablas usadas (schema ai):
  - ai.few_shot_examples   — ejemplos de alta calidad para in-context learning
      Columnas: id, category, user_input, ideal_response, context_tags,
                quality_score, usage_count, is_active, created_by, created_at
  - ai.user_memory         — memoria persistente por usuario
      Columnas: memory_key, memory_value, staff_id, is_active, updated_at
"""

import logging
import re
from datetime import datetime
from typing import Any, Dict, List, Optional, Tuple

from app.database import db

logger = logging.getLogger(__name__)


# ── Keywords extraction ──────────────────────────────────────────────────────

_STOP_WORDS = {
    "el", "la", "los", "las", "un", "una", "de", "del", "en", "por", "para",
    "con", "que", "es", "son", "se", "al", "lo", "le", "su", "no", "si",
    "como", "pero", "mas", "ya", "me", "te", "mi", "tu", "y", "o", "a",
    "the", "is", "in", "of", "to", "and", "or", "for", "on", "at", "by",
    "an", "be", "it", "this", "that", "was", "are", "not", "with", "from",
    "has", "have", "had", "can", "will", "do", "does", "did", "been",
}


def _extract_keywords(text: str, max_keywords: int = 10) -> List[str]:
    """Extrae keywords relevantes de un texto, descartando stop words."""
    words = re.findall(r"\b[a-zA-ZáéíóúñÁÉÍÓÚÑ]{3,}\b", text.lower())
    seen = set()
    keywords = []
    for w in words:
        if w not in _STOP_WORDS and w not in seen:
            seen.add(w)
            keywords.append(w)
            if len(keywords) >= max_keywords:
                break
    return keywords


# ── Rating Feedback ──────────────────────────────────────────────────────────

def process_rating_feedback(
    staff_id: int,
    conversation_id: int,
    message_id: int,
    rating: int,
    feedback: Optional[str] = None,
) -> bool:
    """Procesa el feedback de una valoracion.

    Si rating >= 4, guarda el par user_input/ideal_response como few-shot example.
    Extrae keywords del contenido como context_tags.

    Returns:
        True si se creo un few-shot example, False en caso contrario.
    """
    if rating < 4:
        return False

    try:
        # Obtener el mensaje de la IA y el mensaje del usuario previo
        messages = db.execute_query("""
            SELECT TOP 2 id, role, content
            FROM ai.messages
            WHERE conversation_id = ? AND id <= ?
            ORDER BY id DESC
        """, (conversation_id, message_id))

        if len(messages) < 2:
            return False

        # messages[0] = assistant (el valorado), messages[1] = user (el previo)
        ai_msg = None
        user_msg = None
        for m in messages:
            if m["role"] == "assistant":
                ai_msg = m
            elif m["role"] == "user":
                user_msg = m

        if not ai_msg or not user_msg:
            return False

        user_input = user_msg["content"]
        ai_response = ai_msg["content"]

        # Extraer keywords del input del usuario + respuesta
        keywords = _extract_keywords(user_input + " " + ai_response, max_keywords=10)
        context_tags = ",".join(keywords)

        quality_score = 0.8 if rating == 4 else 1.0

        # Determinar category de la conversacion
        conv = db.execute_query("""
            SELECT context_type FROM ai.conversations
            WHERE id = ?
        """, (conversation_id,))
        category = (conv[0]["context_type"] if conv and conv[0].get("context_type") else "general")

        # Insertar nuevo few-shot example
        # category = context_type de la conversacion, ideal_response = respuesta IA
        db.execute_non_query("""
            INSERT INTO ai.few_shot_examples
                (category, user_input, ideal_response,
                 context_tags, quality_score, created_by)
            VALUES (?, ?, ?, ?, ?, ?)
        """, (
            category,
            user_input[:2000], ai_response[:4000],
            context_tags, quality_score, str(staff_id),
        ))

        logger.info(
            "Few-shot example creado: staff=%s, msg=%d, rating=%d, tags=%s",
            staff_id, message_id, rating, context_tags,
        )
        return True

    except Exception as e:
        logger.error("process_rating_feedback error: %s", e)
        return False


# ── Enriquecimiento con Learning ─────────────────────────────────────────────

def enrich_with_learning(
    staff_id: int,
    user_input: str,
    context_type: Optional[str] = None,
    max_examples: int = 3,
) -> str:
    """Genera un bloque de texto con few-shot examples relevantes y memoria del usuario.

    Se anade al system prompt ANTES de enviar al modelo.

    Args:
        staff_id: ID del usuario.
        user_input: Mensaje actual del usuario.
        context_type: Tipo de contexto de la conversacion.
        max_examples: Numero maximo de few-shot examples a incluir.

    Returns:
        Texto enriquecido para anadir al system prompt (puede ser vacio).
    """
    parts = []

    # 1. Buscar few-shot examples relevantes por keyword matching
    try:
        keywords = _extract_keywords(user_input, max_keywords=8)
        if keywords:
            # Construir condicion de busqueda: buscar tags que coincidan
            like_clauses = []
            params: list = []
            for kw in keywords[:5]:  # Limitar a 5 para evitar queries enormes
                like_clauses.append("context_tags LIKE ?")
                params.append(f"%{kw}%")

            where_tags = " OR ".join(like_clauses)
            # Filtrar por contexto si existe, o general
            context_filter = ""
            if context_type:
                context_filter = "AND (category = ? OR category = 'general')"
                params.append(context_type)

            params.append(max_examples)

            examples = db.execute_query(f"""
                SELECT TOP (?) user_input, ideal_response, quality_score, context_tags
                FROM ai.few_shot_examples
                WHERE ({where_tags}) {context_filter}
                  AND is_active = 1
                  AND quality_score >= 0.7
                ORDER BY quality_score DESC, usage_count DESC
            """, tuple(params))

            if examples:
                parts.append("\n--- Ejemplos de referencia (respuestas bien valoradas) ---")
                for i, ex in enumerate(examples, 1):
                    parts.append(f"\nEjemplo {i}:")
                    parts.append(f"Usuario: {ex['user_input'][:500]}")
                    parts.append(f"Respuesta: {ex['ideal_response'][:800]}")

                # Incrementar usage_count de los ejemplos usados
                for ex in examples:
                    try:
                        db.execute_non_query("""
                            UPDATE ai.few_shot_examples
                            SET usage_count = usage_count + 1
                            WHERE user_input = ? AND ideal_response = ?
                              AND is_active = 1
                        """, (ex["user_input"], ex["ideal_response"]))
                    except Exception as e:
                        logger.debug("AI learning non-critical: %s", e)

    except Exception as e:
        logger.warning("enrich_with_learning few-shot error: %s", e)

    # 2. Cargar preferencias relevantes de user_memory
    try:
        memory = db.execute_query("""
            SELECT memory_key, memory_value
            FROM ai.user_memory
            WHERE staff_id = ? AND is_active = 1
              AND memory_key IN (
                  'preferred_language', 'common_queries', 'corrections',
                  'query_patterns', 'frequent_tables'
              )
            ORDER BY updated_at DESC
        """, (staff_id,))

        if memory:
            parts.append("\n--- Preferencias del usuario ---")
            for m in memory:
                parts.append(f"- {m['memory_key']}: {m['memory_value'][:300]}")

    except Exception as e:
        logger.warning("enrich_with_learning memory error: %s", e)

    return "\n".join(parts)


# ── User Memory Updates ──────────────────────────────────────────────────────

def update_user_memory(
    staff_id: int,
    key: str,
    value: str,
) -> None:
    """Upsert en ai.user_memory para un usuario.

    Si la key ya existe, actualiza el valor y la fecha.
    """
    try:
        existing = db.execute_scalar("""
            SELECT COUNT(*) FROM ai.user_memory
            WHERE staff_id = ? AND memory_key = ? AND is_active = 1
        """, (staff_id, key))

        if existing and existing > 0:
            db.execute_non_query("""
                UPDATE ai.user_memory
                SET memory_value = ?, updated_at = GETDATE()
                WHERE staff_id = ? AND memory_key = ? AND is_active = 1
            """, (value[:2000], staff_id, key))
        else:
            db.execute_non_query("""
                INSERT INTO ai.user_memory (staff_id, memory_key, memory_value)
                VALUES (?, ?, ?)
            """, (staff_id, key, value[:2000]))

    except Exception as e:
        logger.error("update_user_memory error: %s", e)


def track_conversation_patterns(
    staff_id: int,
    user_input: str,
    ai_had_clarification: bool = False,
    user_correction: Optional[str] = None,
) -> None:
    """Actualiza patrones de conversacion del usuario.

    - Si la IA pregunto clarificaciones, almacena el patron para futuro
    - Si el usuario corrigio la IA, almacena la correccion como few-shot de alta calidad
    - Actualiza patrones de consulta comunes
    """
    try:
        # Detectar idioma preferido (simple heuristic)
        spanish_words = len(re.findall(r"\b(el|la|los|las|que|por|para|con|como)\b", user_input.lower()))
        english_words = len(re.findall(r"\b(the|is|in|of|to|and|for|with|from|has)\b", user_input.lower()))

        if spanish_words > english_words and spanish_words > 2:
            update_user_memory(staff_id, "preferred_language", "es")
        elif english_words > spanish_words and english_words > 2:
            update_user_memory(staff_id, "preferred_language", "en")

        # Si hubo clarificaciones, almacenar patron para evitarlas en futuro
        if ai_had_clarification:
            keywords = _extract_keywords(user_input, max_keywords=5)
            pattern = ",".join(keywords)
            # Append al memory existente
            existing = db.execute_query("""
                SELECT memory_value FROM ai.user_memory
                WHERE staff_id = ? AND memory_key = 'clarification_patterns' AND is_active = 1
            """, (staff_id,))
            if existing:
                current = existing[0]["memory_value"]
                if pattern not in current:
                    updated = f"{current}; {pattern}"[-2000:]
                    update_user_memory(staff_id, "clarification_patterns", updated)
            else:
                update_user_memory(staff_id, "clarification_patterns", pattern)

        # Si hubo correccion, almacenarla como few-shot de alta calidad
        if user_correction:
            keywords = _extract_keywords(user_input + " " + user_correction, max_keywords=10)
            context_tags = ",".join(keywords)
            db.execute_non_query("""
                INSERT INTO ai.few_shot_examples
                    (category, user_input, ideal_response,
                     context_tags, quality_score, created_by)
                VALUES ('correction', ?, ?, ?, 1.0, ?)
            """, (user_input[:2000], user_correction[:4000], context_tags, str(staff_id)))
            logger.info("Correccion almacenada como few-shot: staff=%s", staff_id)

        # Actualizar patrones de consulta (keywords frecuentes)
        keywords = _extract_keywords(user_input, max_keywords=5)
        if keywords:
            existing = db.execute_query("""
                SELECT memory_value FROM ai.user_memory
                WHERE staff_id = ? AND memory_key = 'query_patterns' AND is_active = 1
            """, (staff_id,))
            if existing:
                current_patterns = existing[0]["memory_value"]
                new_patterns = f"{current_patterns},{','.join(keywords)}"
                # Mantener solo los ultimos 2000 chars
                update_user_memory(staff_id, "query_patterns", new_patterns[-2000:])
            else:
                update_user_memory(staff_id, "query_patterns", ",".join(keywords))

    except Exception as e:
        logger.error("track_conversation_patterns error: %s", e)


# ── Consolidacion periodica ──────────────────────────────────────────────────

def consolidate_learning() -> Dict[str, Any]:
    """Consolida el aprendizaje analizando few-shot examples.

    1. Analiza mensajes 5 estrellas
    2. Agrupa por context_tags
    3. Promueve mejores ejemplos (mas usados, mejor valorados)
    4. Demota ejemplos viejos con bajo usage_count

    Returns:
        Dict con estadisticas de la consolidacion.
    """
    stats: Dict[str, Any] = {
        "promoted": 0,
        "demoted": 0,
        "deactivated": 0,
        "total_examples": 0,
        "by_category": {},
    }

    try:
        # Total de ejemplos activos
        stats["total_examples"] = db.execute_scalar("""
            SELECT COUNT(*) FROM ai.few_shot_examples WHERE is_active = 1
        """) or 0

        # Promover: ejemplos con quality_score >= 0.9 y usage_count >= 3
        # SQL Server compatible: use IIF or CASE instead of LEAST
        promoted = db.execute_non_query("""
            UPDATE ai.few_shot_examples
            SET quality_score = IIF(quality_score + 0.05 > 1.0, 1.0, quality_score + 0.05)
            WHERE is_active = 1
              AND quality_score >= 0.9
              AND usage_count >= 3
        """)
        stats["promoted"] = promoted

        # Demotar: ejemplos con usage_count = 0 y mas de 30 dias sin uso
        demoted = db.execute_non_query("""
            UPDATE ai.few_shot_examples
            SET quality_score = IIF(quality_score - 0.1 < 0.1, 0.1, quality_score - 0.1)
            WHERE is_active = 1
              AND usage_count = 0
              AND created_at < DATEADD(DAY, -30, GETDATE())
              AND quality_score > 0.3
        """)
        stats["demoted"] = demoted

        # Desactivar ejemplos con quality_score muy bajo
        deactivated = db.execute_non_query("""
            UPDATE ai.few_shot_examples
            SET is_active = 0
            WHERE is_active = 1
              AND quality_score <= 0.2
              AND usage_count = 0
        """)
        stats["deactivated"] = deactivated

        # Stats por category
        by_ctx = db.execute_query("""
            SELECT category,
                   COUNT(*) AS total,
                   AVG(quality_score) AS avg_quality,
                   SUM(usage_count) AS total_usage
            FROM ai.few_shot_examples
            WHERE is_active = 1
            GROUP BY category
        """)
        for row in by_ctx:
            stats["by_category"][row["category"] or "general"] = {
                "total": row["total"],
                "avg_quality": round(float(row["avg_quality"]), 3) if row["avg_quality"] else 0,
                "total_usage": row["total_usage"] or 0,
            }

        logger.info(
            "Learning consolidation: promoted=%d, demoted=%d, deactivated=%d, total=%d",
            stats["promoted"], stats["demoted"], stats["deactivated"], stats["total_examples"],
        )

    except Exception as e:
        logger.error("consolidate_learning error: %s", e)
        stats["error"] = str(e)

    return stats


def get_learning_stats() -> Dict[str, Any]:
    """Devuelve estadisticas del sistema de aprendizaje.

    Returns:
        Dict con total_examples, by_category, avg_quality, top_examples.
    """
    stats: Dict[str, Any] = {
        "total_examples": 0,
        "active_examples": 0,
        "avg_quality": 0.0,
        "total_usage": 0,
        "by_category": {},
        "recent_examples": 0,
        "users_with_memory": 0,
    }

    try:
        # Totales
        totals = db.execute_query("""
            SELECT
                COUNT(*) AS total,
                SUM(CASE WHEN is_active = 1 THEN 1 ELSE 0 END) AS active,
                AVG(CASE WHEN is_active = 1 THEN CAST(quality_score AS FLOAT) END) AS avg_quality,
                SUM(CASE WHEN is_active = 1 THEN usage_count ELSE 0 END) AS total_usage,
                SUM(CASE WHEN is_active = 1 AND created_at > DATEADD(DAY, -7, GETDATE()) THEN 1 ELSE 0 END) AS recent
            FROM ai.few_shot_examples
        """)

        if totals:
            t = totals[0]
            stats["total_examples"] = t.get("total", 0) or 0
            stats["active_examples"] = t.get("active", 0) or 0
            stats["avg_quality"] = round(float(t.get("avg_quality") or 0), 3)
            stats["total_usage"] = t.get("total_usage", 0) or 0
            stats["recent_examples"] = t.get("recent", 0) or 0

        # Por categoria
        by_ctx = db.execute_query("""
            SELECT category,
                   COUNT(*) AS total,
                   AVG(CAST(quality_score AS FLOAT)) AS avg_quality,
                   SUM(usage_count) AS total_usage
            FROM ai.few_shot_examples
            WHERE is_active = 1
            GROUP BY category
            ORDER BY COUNT(*) DESC
        """)
        for row in by_ctx:
            stats["by_category"][row["category"] or "general"] = {
                "total": row["total"],
                "avg_quality": round(float(row["avg_quality"]), 3) if row["avg_quality"] else 0,
                "total_usage": row["total_usage"] or 0,
            }

        # User memory stats
        memory_count = db.execute_scalar("""
            SELECT COUNT(DISTINCT staff_id) FROM ai.user_memory WHERE is_active = 1
        """)
        stats["users_with_memory"] = memory_count or 0

    except Exception as e:
        logger.error("get_learning_stats error: %s", e)
        stats["error"] = str(e)

    return stats
