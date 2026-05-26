"""
AI Quality Monitor — Supervisa y corrige las IAs locales en tiempo real.

Revisa cada respuesta de las IAs locales y:
1. Detecta respuestas malas (inventadas, incorrectas, vacias)
2. Corrige automaticamente con few-shots para que no se repita
3. Detecta patrones de confusion frecuentes
4. Reporta al log para revision humana

Uso: python ai_quality_monitor.py
(Ejecutar en background, monitoriza cada 10 segundos)
"""
import subprocess
import time
import json
import re
import os
from datetime import datetime

SQLCMD = "sqlcmd"
SERVER = "PAVER-TEC-6"
DB = "PaverBD"
POLL_INTERVAL = 10  # seconds
LOG_FILE = r"F:\PaverBD\production\logs\ai_quality.log"

# Patrones que indican respuesta mala
BAD_PATTERNS = [
    # Inventando datos
    (r'segun.*(?:fuentes|datos|registros).*(?:no disponibles|no tengo)', 'hallucination_dodge'),
    # Respuesta generica inutil
    (r'^(?:como|el|la|un|una)\s+\w+\s+es\s+(?:un|una)\s+(?:herramienta|sistema|modulo|proceso)', 'generic_academic'),
    # No entiende pero no lo dice
    (r'Vision General de PaverBD', 'wrong_tutorial_fallback'),
    # SQL incorrecto (sin schema prefix)
    (r'(?:FROM|JOIN|UPDATE|INSERT INTO|DELETE FROM)\s+(?![\w]+\.)\w+\s', 'sql_no_schema'),
    # Respuesta vacia o muy corta
    (r'^.{0,20}$', 'too_short'),
]

# Patrones que indican buena respuesta
GOOD_PATTERNS = [
    r'(?:Ve a|Menu|pagina|boton|click)',  # Accionable (dice donde ir)
    r'(?:\d+\.\s|\-\s)',  # Lista numerada o con guiones
    r'(?:engineering\.|production\.|maintenance\.|master\.)',  # Usa schema prefixes
    r'(?:Claro|Perfecto|Buena pregunta)',  # Tono PGO
]

last_checked_id = None


def sql_query(query: str) -> list:
    """Execute SQL and return rows as list of strings."""
    try:
        result = subprocess.run(
            [SQLCMD, "-S", SERVER, "-d", DB, "-I", "-W", "-h", "-1",
             "-s", "|", "-Q", f"SET NOCOUNT ON; {query}"],
            capture_output=True, text=True, timeout=15
        )
        rows = []
        for line in result.stdout.strip().split('\n'):
            line = line.strip()
            if line and not line.startswith('---'):
                rows.append(line)
        return rows
    except Exception:
        return []


def sql_exec(query: str):
    """Execute SQL without return."""
    try:
        subprocess.run(
            [SQLCMD, "-S", SERVER, "-d", DB, "-I", "-W", "-h", "-1",
             "-Q", f"SET NOCOUNT ON; {query}"],
            capture_output=True, text=True, timeout=15
        )
    except Exception:
        pass


def log(msg: str):
    """Log to file and console."""
    ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    line = f"[{ts}] {msg}"
    print(line)
    try:
        os.makedirs(os.path.dirname(LOG_FILE), exist_ok=True)
        with open(LOG_FILE, 'a', encoding='utf-8') as f:
            f.write(line + '\n')
    except Exception:
        pass


def check_response_quality(content: str) -> tuple:
    """
    Check AI response quality.
    Returns (quality_score: float, issues: list[str])
    """
    issues = []
    score = 0.7  # Base score

    # Check bad patterns
    for pattern, issue_type in BAD_PATTERNS:
        if re.search(pattern, content, re.IGNORECASE | re.MULTILINE):
            issues.append(issue_type)
            score -= 0.2

    # Check good patterns (bonus)
    for pattern in GOOD_PATTERNS:
        if re.search(pattern, content, re.IGNORECASE):
            score += 0.05

    # Length check
    if len(content) < 30:
        issues.append('too_short')
        score -= 0.3
    elif len(content) > 2000:
        issues.append('too_verbose')
        score -= 0.1

    return max(0.0, min(1.0, score)), issues


def add_correction(user_input: str, bad_response: str, issue_type: str):
    """Add a correction to few_shot_examples so the AI learns."""
    safe_input = user_input.replace("'", "''")[:500]
    safe_response = bad_response.replace("'", "''")[:500]

    # Create a negative example (what NOT to do)
    correction_note = {
        'hallucination_dodge': 'Responde con datos reales de la BD o di "no lo se". No inventes.',
        'generic_academic': 'Se conciso y practico. Di DONDE ir en PaverBD (pagina, menu). No hables como un manual.',
        'wrong_tutorial_fallback': 'Detecta la intencion real del usuario. "gamo"=GMAO, "ot"=Orden Trabajo. No caigas al tutorial generico.',
        'sql_no_schema': 'SIEMPRE usa schema.tabla (ej: engineering.dies, NO solo dies).',
        'too_short': 'Da una respuesta util y completa. No respondas con 2 palabras.',
        'too_verbose': 'Se mas conciso. El usuario esta en planta, no quiere leer un ensayo.',
    }.get(issue_type, 'Mejora la calidad de la respuesta.')

    sql = f"""
    SET QUOTED_IDENTIFIER ON;
    INSERT INTO ai.few_shot_examples (category, user_input, ideal_response, context_tags, quality_score)
    VALUES (
        'correction',
        N'[CORRECCION] {safe_input}',
        N'[NO HAGAS ESTO] {safe_response[:200]}... [MEJOR] {correction_note}',
        'correction,auto,{issue_type}',
        0.95
    );
    """
    sql_exec(sql)
    log(f"  CORRECTION added: {issue_type} for: {user_input[:60]}")


def get_new_messages() -> list:
    """Get new AI messages since last check."""
    global last_checked_id

    if last_checked_id:
        where = f"AND m.id > '{last_checked_id}'"
    else:
        where = f"AND m.created_at > DATEADD(HOUR, -1, SYSUTCDATETIME())"

    rows = sql_query(f"""
        SELECT TOP 20 m.id, m.content, m.conversation_id, m.rating,
               (SELECT TOP 1 m2.content FROM ai.messages m2
                WHERE m2.conversation_id = m.conversation_id
                AND m2.role = 'user' AND m2.created_at < m.created_at
                ORDER BY m2.created_at DESC) as user_question
        FROM ai.messages m
        WHERE m.role = 'assistant' {where}
        ORDER BY m.created_at ASC
    """)

    messages = []
    for row in rows:
        parts = row.split('|')
        if len(parts) >= 5:
            messages.append({
                'id': parts[0].strip(),
                'content': parts[1].strip(),
                'conversation_id': parts[2].strip(),
                'rating': parts[3].strip(),
                'user_question': parts[4].strip() if parts[4].strip() != 'NULL' else '',
            })
            last_checked_id = parts[0].strip()

    return messages


def monitor_loop():
    """Main monitoring loop."""
    log("=" * 50)
    log("AI Quality Monitor started")
    log(f"Polling every {POLL_INTERVAL}s")
    log("=" * 50)

    stats = {'checked': 0, 'good': 0, 'corrected': 0}

    try:
        while True:
            messages = get_new_messages()

            for msg in messages:
                stats['checked'] += 1
                score, issues = check_response_quality(msg['content'])

                if issues:
                    stats['corrected'] += 1
                    log(f"  LOW QUALITY ({score:.1f}): {issues} — Q: {msg['user_question'][:50]}")
                    if msg['user_question']:
                        add_correction(msg['user_question'], msg['content'], issues[0])
                else:
                    stats['good'] += 1

                # If user rated it low (1-2), also learn from it
                if msg['rating'] and msg['rating'].isdigit() and int(msg['rating']) <= 2:
                    log(f"  LOW RATING ({msg['rating']}): {msg['user_question'][:50]}")
                    if msg['user_question']:
                        add_correction(msg['user_question'], msg['content'], 'user_low_rating')
                        stats['corrected'] += 1

            if stats['checked'] % 100 == 0 and stats['checked'] > 0:
                log(f"  STATS: {stats['checked']} checked, {stats['good']} good, {stats['corrected']} corrected")

            time.sleep(POLL_INTERVAL)

    except KeyboardInterrupt:
        log(f"Monitor stopped. {stats['checked']} checked, {stats['corrected']} corrected.")


if __name__ == '__main__':
    monitor_loop()
