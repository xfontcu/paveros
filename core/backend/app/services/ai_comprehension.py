"""
AI Comprehension Service — PaverBD
Preprocessing layer that normalizes, corrects, and enriches user input
before it reaches the LLM. Gives the 7B model "intuition".

Pure Python, no DB queries — must be FAST (<5ms).
"""
import re
import logging
from typing import Optional, Tuple, List, Dict
from difflib import SequenceMatcher

logger = logging.getLogger(__name__)

# === DOMAIN DICTIONARY ===
# Every term the system knows about, with variations and what it means
DOMAIN_TERMS: Dict[str, Dict] = {
    # --- Core production concepts ---
    "of": {"canonical": "OF (Orden de Fabricacion)", "aliases": ["orden fabricacion", "orden de fabricacion", "ofs", "o.f.", "orden fab"], "category": "production"},
    "ot": {"canonical": "OT (Orden de Trabajo)", "aliases": ["orden trabajo", "orden de trabajo", "ots", "o.t.", "orden trab"], "category": "maintenance"},
    "oee": {"canonical": "OEE (Overall Equipment Effectiveness)", "aliases": ["eficiencia", "rendimiento maquina", "disponibilidad"], "category": "production"},
    "troquel": {"canonical": "troquel", "aliases": ["troqueles", "die", "dies", "molde", "matriz", "utillaje", "trokel", "troqel", "trokl", "troq"], "category": "engineering"},
    "prensa": {"canonical": "Prensa", "aliases": ["prensas", "press", "maquina estampacion", "estampadora", "premsa", "premsas"], "category": "production"},
    "turno": {"canonical": "Turno", "aliases": ["turnos", "shift", "jornada", "horario", "torn", "torns"], "category": "production"},
    "operario": {"canonical": "Operario", "aliases": ["operarios", "trabajador", "empleado", "operator", "persona", "operari", "operaris"], "category": "rrhh"},
    "kiosco": {"canonical": "Kiosco de Produccion", "aliases": ["kiosko", "quiosco", "pantalla produccion", "terminal produccion", "tablet produccion", "quiosc"], "category": "production"},
    "golpe": {"canonical": "Golpe (stroke)", "aliases": ["golpes", "strokes", "ciclos", "cops", "cop"], "category": "production"},

    # --- Maintenance ---
    "gmao": {"canonical": "GMAO (Gestion de Mantenimiento)", "aliases": ["gamo", "mantenimiento", "cmms", "gestion mantenimiento"], "category": "maintenance"},
    "him": {"canonical": "HIM (Hoja de Instruccion de Mantenimiento)", "aliases": ["hoja instruccion", "instruccion mantenimiento", "manual maquina"], "category": "maintenance"},
    "smed": {"canonical": "SMED (Single Minute Exchange of Die)", "aliases": ["cambio rapido", "cambio troquel", "cambio utillaje", "cambio molde", "canvi rapid"], "category": "production"},
    "kanban": {"canonical": "Kanban de Mantenimiento", "aliases": ["tablero kanban", "tarjetas", "panel mantenimiento"], "category": "maintenance"},
    "preventivo": {"canonical": "Mantenimiento Preventivo", "aliases": ["mto preventivo", "preventiu", "planificado"], "category": "maintenance"},
    "correctivo": {"canonical": "Mantenimiento Correctivo", "aliases": ["mto correctivo", "correctiu", "averia", "avaria"], "category": "maintenance"},
    "predictivo": {"canonical": "Mantenimiento Predictivo", "aliases": ["mto predictivo", "predictiu", "sensor", "vibraciones"], "category": "maintenance"},
    "recambio": {"canonical": "Recambio", "aliases": ["recambios", "spare", "spare part", "repuesto", "pieza repuesto", "componente recambio", "recanvi", "recanvis"], "category": "maintenance"},
    "afilado": {"canonical": "Afilado (Sharpening)", "aliases": ["afilar", "sharpening", "regrind", "esmolar", "rectificar"], "category": "maintenance"},
    "weibull": {"canonical": "Modelo Weibull (Desgaste)", "aliases": ["desgaste", "prediccion fallo", "vida util", "curva desgaste"], "category": "maintenance"},

    # --- Quality ---
    "spc": {"canonical": "SPC (Control Estadistico de Procesos)", "aliases": ["control estadistico", "cpk", "carta control", "graficos control", "cp"], "category": "quality"},
    "ppap": {"canonical": "PPAP (Production Part Approval Process)", "aliases": ["aprobacion pieza", "homologacion", "homologacio"], "category": "quality"},
    "ncr": {"canonical": "NCR (No Conformidad)", "aliases": ["no conformidad", "nc", "reclamacion", "disconformidad", "noconformidad", "no conformitat"], "category": "quality"},
    "aql": {"canonical": "AQL (Nivel de Calidad Aceptable)", "aliases": ["inspeccion muestreo", "muestreo", "nivel aceptacion", "mostreig"], "category": "quality"},
    "8d": {"canonical": "8D (8 Disciplinas)", "aliases": ["ocho disciplinas", "eight d", "analisis causa raiz", "resolucion problemas"], "category": "quality"},
    "pauta": {"canonical": "Pauta de Control", "aliases": ["pautas", "control plan", "plan control", "inspeccion", "pauta control"], "category": "quality"},
    "metrologia": {"canonical": "Metrologia", "aliases": ["cmm", "medicion", "dimensional", "mitutoyo", "crysta", "metrologia"], "category": "quality"},
    "cascada": {"canonical": "Cascada Documental", "aliases": ["cascada documentos", "generacion documentos", "documentos automaticos", "cascada doc"], "category": "quality"},
    "amfe": {"canonical": "AMFE/FMEA (Analisis Modos de Fallo)", "aliases": ["fmea", "analisis fallos", "modos fallo", "analisis modos fallo"], "category": "quality"},

    # --- Engineering ---
    "strip": {"canonical": "Strip Design (Diseno de Banda)", "aliases": ["diseno banda", "estudio banda", "strip study", "banda", "tira"], "category": "engineering"},
    "feasibility": {"canonical": "Estudio de Viabilidad", "aliases": ["viabilidad", "factibilidad", "estudio viabilidad", "feasibilidad", "viabilitat"], "category": "engineering"},
    "cnc": {"canonical": "CNC (Control Numerico)", "aliases": ["mecanizado", "mecanizado cnc", "programa cnc", "fresadora", "mecanitzat"], "category": "engineering"},
    "visi": {"canonical": "VISI (CAD/CAM Hexagon)", "aliases": ["hexagon", "cad", "cam", "diseno 3d", "modelado", "disseny 3d"], "category": "engineering"},
    "tonnage": {"canonical": "Tonnage Gate (Control Tonelaje)", "aliases": ["tonelaje", "capacidad prensa", "fuerza prensa", "gate tonelaje", "tonatge"], "category": "engineering"},
    "bom": {"canonical": "BOM (Bill of Materials)", "aliases": ["lista materiales", "bill of materials", "componentes troquel"], "category": "engineering"},
    "plano": {"canonical": "Plano 2D", "aliases": ["planos", "dibujo", "drawing", "planol", "planols"], "category": "engineering"},

    # --- RRHH ---
    "iluo": {"canonical": "ILUO (Matriz de Cualificacion)", "aliases": ["cualificacion", "calificacion", "nivel operario", "certificacion operario", "qualificacio"], "category": "rrhh"},
    "ifc": {"canonical": "IFC (Indice de Fatiga Cognitiva)", "aliases": ["fatiga", "cansancio", "fatiga cognitiva", "indice fatiga"], "category": "rrhh"},
    "chr": {"canonical": "CHR (Coste Hora Real)", "aliases": ["coste hora", "coste real", "precio hora", "tarifa hora", "cost hora"], "category": "rrhh"},
    "badge": {"canonical": "Badge (Insignia)", "aliases": ["insignia", "medalla", "logro", "reconocimiento", "badget", "bache"], "category": "rrhh"},
    "onboarding": {"canonical": "Onboarding (Incorporacion)", "aliases": ["incorporacion", "alta empleado", "nuevo empleado", "acollida"], "category": "rrhh"},

    # --- Commercial ---
    "escandallo": {"canonical": "Escandallo (Desglose Costes)", "aliases": ["desglose costes", "presupuesto", "estimacion costes", "coste estimado"], "category": "commercial"},
    "oferta": {"canonical": "Oferta/Cotizacion", "aliases": ["cotizacion", "presupuesto cliente", "quotation", "quote", "pressupost"], "category": "commercial"},
    "pedido": {"canonical": "Pedido", "aliases": ["pedidos", "order", "encargo", "solicitud cliente", "comanda", "comandes"], "category": "commercial"},
    "factura": {"canonical": "Factura", "aliases": ["facturas", "invoice", "facturacion", "albaran", "albara"], "category": "commercial"},
    "envio": {"canonical": "Envio", "aliases": ["envios", "shipment", "expedicion", "logistica", "transporte", "enviament"], "category": "commercial"},
    "cliente": {"canonical": "Cliente", "aliases": ["clientes", "customer", "comprador", "client", "clients"], "category": "commercial"},
    "rentabilidad": {"canonical": "Rentabilidad", "aliases": ["margen", "beneficio", "profit", "rendibilitat"], "category": "commercial"},

    # --- General / System ---
    "pgo": {"canonical": "PGO (Pasion, Generosidad, Obsesion)", "aliases": ["pasion generosidad obsesion", "filosofia paver", "valores"], "category": "general"},
    "dashboard": {"canonical": "Dashboard", "aliases": ["cuadro mando", "panel control", "tablero", "resumen", "vista general", "quadre comandament"], "category": "general"},
    "cupula": {"canonical": "Cupula (Centro de Control)", "aliases": ["centro control", "torre control", "dome", "control central"], "category": "general"},
    "simulation": {"canonical": "Simulacion", "aliases": ["simulacion", "simular", "what if", "escenario", "scenario", "simulacio"], "category": "general"},
    "aprobacion": {"canonical": "Aprobacion", "aliases": ["aprobar", "autorizar", "validar", "firmar", "visto bueno", "aprovacio"], "category": "general"},
    "buzon": {"canonical": "Buzon de Sugerencias", "aliases": ["buzon sugerencias", "bustia", "bustia suggeriments", "sugerencias", "suggeriments"], "category": "general"},
    "informe": {"canonical": "Informe", "aliases": ["informes", "report", "reporte", "documento", "word"], "category": "general"},
    "maquina": {"canonical": "Maquina", "aliases": ["maquinas", "machine", "equipo", "equipos", "maquinaria"], "category": "production"},
    "stock": {"canonical": "Stock", "aliases": ["inventario", "almacen", "existencias", "magatzem", "estoc"], "category": "maintenance"},
    "materia prima": {"canonical": "Materia Prima", "aliases": ["mp", "material", "coil", "bobina", "flejes", "materia primera"], "category": "production"},
    "subcontratacion": {"canonical": "Subcontratacion", "aliases": ["subcontrata", "subcontratar", "tratamiento termico", "tt", "recubrimiento", "subcontractacio"], "category": "procurement"},
}

# === COMMON TYPOS & PHONETIC PATTERNS (Spanish + Catalan) ===
PHONETIC_MAP = {
    # --- b/v confusion ---
    "troqueles": "troqueles",
    # --- h silent ---
    "oja": "hoja", "acer": "hacer", "ay": "hay", "emos": "hemos",
    "aver": "a ver",
    # --- ll/y confusion ---
    "yave": "llave", "yegar": "llegar",
    # --- Missing accents (for matching) ---
    "maquina": "maquina", "produccion": "produccion", "fabricacion": "fabricacion",
    # --- Common letter swaps / typos ---
    "troqule": "troquel", "maqiuna": "maquina", "prdouccion": "produccion",
    "mantenmiento": "mantenimiento", "mnatenimiento": "mantenimiento",
    "mantenimineto": "mantenimiento", "amntenimiento": "mantenimiento",
    "caliad": "calidad", "calidd": "calidad", "calidda": "calidad",
    "ingeniria": "ingenieria", "ingernieria": "ingenieria",
    "recmabiо": "recambio", "recamboi": "recambio", "recmabio": "recambio",
    "porduccion": "produccion", "producion": "produccion",
    "coemrcial": "comercial", "comerical": "comercial",
    "trebajar": "trabajar", "traabjo": "trabajo",
    "peido": "pedido", "peiddo": "pedido",
    "presupuesto": "presupuesto", "rpesupuesto": "presupuesto",
    "almacne": "almacen", "almaceen": "almacen",
    "opreario": "operario", "opeario": "operario",
    "trqouel": "troquel", "troqule": "troquel",
    "factrua": "factura", "fcatura": "factura",
    "clietn": "cliente", "cleinte": "cliente",
    "matnenimineto": "mantenimiento",
    "mecnaizado": "mecanizado", "mecanizdo": "mecanizado",
    "dimnesional": "dimensional", "dimensioanl": "dimensional",
    "sugerncia": "sugerencia", "sugernecia": "sugerencia",
    "aprboacion": "aprobacion", "aprobacoin": "aprobacion",
    "qualitat": "calidad",
    # --- Catalan → Spanish industrial terms ---
    "feina": "trabajo", "treballar": "trabajar",
    "qualitat": "calidad", "qualitatiu": "cualitativo",
    "manteniment": "mantenimiento",
    "produccio": "produccion", "producció": "produccion",
    "enginyer": "ingeniero", "enginyeria": "ingenieria",
    "magatzem": "almacen",
    "encarrec": "pedido", "encàrrec": "pedido",
    "comanda": "pedido", "comandes": "pedidos",
    "peça": "pieza", "peces": "piezas",
    "motlle": "molde", "motlles": "moldes",
    "premsa": "prensa", "premses": "prensas",
    "recanvi": "recambio", "recanvis": "recambios",
    "torn": "turno", "torns": "turnos",
    "operari": "operario", "operaris": "operarios",
    "avaria": "averia", "avaries": "averias",
    "aprovacio": "aprobacion",
    "suggeriment": "sugerencia", "suggeriments": "sugerencias",
    "bustia": "buzon",
    "proveidors": "proveedores", "proveidor": "proveedor",
    "factura": "factura", "factures": "facturas",
    "albara": "albaran", "albarans": "albaranes",
    "quadre": "cuadro", "quadre comandament": "cuadro de mando",
    "rendibilitat": "rentabilidad",
    "tonatge": "tonelaje",
    "disseny": "diseno", "dissenys": "disenos",
    "planol": "plano", "planols": "planos",
    "mecanitzat": "mecanizado",
    "mostreig": "muestreo",
    "homologacio": "homologacion",
    "simulacio": "simulacion",
    "acollida": "incorporacion",
    "enviament": "envio",
    "estoc": "stock",
    # --- Common abbreviations ---
    "mto": "mantenimiento", "prod": "produccion", "ing": "ingenieria",
    "cal": "calidad", "com": "comercial", "admin": "administracion",
    "maq": "maquina", "tro": "troquel", "rec": "recambio",
    "prev": "preventivo", "corr": "correctivo", "pred": "predictivo",
    "doc": "documento", "docs": "documentos",
    "info": "informacion", "config": "configuracion",
    "fab": "fabricacion", "trab": "trabajo",
    "cert": "certificado", "insp": "inspeccion",
    "dim": "dimensional", "presup": "presupuesto",
    "fact": "factura", "alb": "albaran",
}

# === INTENT PATTERNS WITH CONFIDENCE ===
INTENT_PATTERNS = [
    # (pattern, intent, confidence, description)
    # -- Greetings & social --
    (r"^(hola|buenos?\s*d[ií]as?|buenas?\s*tardes?|buenas?\s*noches?|hey|ei|bon\s*dia|bona\s*tarda|bon\s*vespre|que\s*tal|ke\s*tal|ktal|wenas)", "GREETING", 0.99, "Saludo"),
    (r"^(gracias|gra[cs]ias?|merci|thanks?|thx|grax|gras|moltes?\s*gracies)", "THANKS", 0.99, "Agradecimiento"),
    (r"^(adi[oó]s|hasta\s*luego|nos\s*vemos|bye|adeu|fins?\s*despres|dew)", "GOODBYE", 0.99, "Despedida"),
    (r"(que\s*puedes|en\s*que\s*me|ayud[ea]|help|com\s*puc|que\s*saps\s*fer|que\s*fas)", "CAPABILITIES", 0.95, "Preguntar capacidades"),
    (r"(quien\s*eres|que\s*eres|qui\s*ets|com\s*et\s*dius)", "IDENTITY", 0.95, "Preguntar identidad"),

    # -- Navigation --
    (r"(abre|abrir|ir\s*a|ve\s*a|ll[ée]vame|navega|obre|ves\s*a|porta'm|portam|entra\s*a|voy\s*a|quiero\s*ir)", "NAVIGATE", 0.90, "Navegacion"),
    (r"(donde\s*(esta|encuentro|hay|queda)|on\s*(es|esta|trobo)|como\s*llego)", "FIND_PAGE", 0.88, "Buscar pagina"),

    # -- Data queries --
    (r"(cu[áa]nt[oa]s?|quant[se]?|how\s*many|total\s*de|n[uú]mero\s*de|lista\s*de|dame\s*los?|enseñame|mostra'm|mostram|diga'm|digam|cuantos?|cuantas?)", "DATA_QUERY", 0.85, "Consulta datos"),
    (r"(estado\s*de|estat\s*de|situaci[oó]n|que\s*tal\s*va|como\s*va|com\s*va|como\s*esta)", "STATUS_QUERY", 0.85, "Consulta estado"),
    (r"(ultimo|ultima|ultimos|ultimas|recent|mas\s*nuevo|darrer|darrers)", "RECENT_QUERY", 0.82, "Consulta reciente"),

    # -- Explanations --
    (r"(que\s*es|qu[eè]\s*[eé]s|what\s*is|como\s*funciona|com\s*funciona|de\s*donde\s*sale|que\s*significa|explain|per\s*que\s*serveix)", "EXPLAIN", 0.90, "Pedir explicacion"),
    (r"(como\s*(se\s*)?(crea|hace|calcula|configura|genera)|com\s*(es\s*)?(crea|fa|calcula)|de\s*que\s*manera)", "HOW_TO", 0.88, "Pedir instrucciones"),
    (r"(pasos\s*para|tutorial|aprend|ensenyar|enseñar|paso\s*a\s*paso)", "TUTORIAL", 0.85, "Pedir tutorial"),
    (r"(diferencia\s*entre|vs\s|versus|comparar?\s)", "COMPARE", 0.85, "Comparar conceptos"),

    # -- Problems --
    (r"(no\s*(me\s*)?funciona|no\s*(me\s*)?va|no\s*carga|error|falla|problema|no\s*puc|no\s*surt|peta|s'ha\s*penjat|se\s*ha\s*colgado|bloqueado)", "PROBLEM", 0.92, "Reportar problema"),
    (r"(no\s*puedo|no\s*me\s*deja|no\s*aparece|no\s*sale|no\s*encuentro|no\s*trobo|no\s*veig)", "BLOCKED", 0.88, "Bloqueado"),
    (r"(lento|tarda\s*mucho|va\s*lent|slow|cuelga|congela)", "PERFORMANCE", 0.85, "Problema rendimiento"),

    # -- Analysis --
    (r"(tendencia|evoluci[oó]n|compara|analiz|rendimiento|eficiencia|mejora|millora|evolucio)", "ANALYSIS", 0.82, "Analisis"),
    (r"(gr[aá]fic[oa]|chart|diagrama|visualiz|dibuj|pint|grafic)", "CHART", 0.90, "Grafico"),

    # -- Actions --
    (r"(crear?|nova?\s|nuevo|nueva|afegir|afegeix|anadir|anyadir|generar?|registrar?)", "CREATE", 0.85, "Crear/Nuevo"),
    (r"(modific|cambi|editar?|actualiz|canvi|update)", "MODIFY", 0.83, "Modificar"),
    (r"(borrar?|elimina|treure|quitar|suprimir|delete)", "DELETE", 0.88, "Eliminar"),
    (r"(imprimi|exporta|descargar?|download|pdf|word|excel)", "EXPORT", 0.87, "Exportar/Imprimir"),
]


def normalize_input(text: str) -> str:
    """Normalize user input: lowercase, strip, collapse spaces, fix common issues."""
    if not text:
        return ""
    text = text.strip()
    # Collapse multiple spaces
    text = re.sub(r'\s+', ' ', text)
    return text


def _similarity(a: str, b: str) -> float:
    """Calculate similarity ratio between two strings."""
    return SequenceMatcher(None, a.lower(), b.lower()).ratio()


def fuzzy_match_term(word: str, threshold: float = 0.75) -> Optional[Dict]:
    """Find the closest domain term using fuzzy matching."""
    word_lower = word.lower().strip()
    if not word_lower:
        return None

    # 1. Exact match on key or canonical
    for key, term in DOMAIN_TERMS.items():
        if word_lower == key or word_lower == term["canonical"].lower():
            return {"match": key, "term": term, "confidence": 1.0, "method": "exact"}
        for alias in term["aliases"]:
            if word_lower == alias.lower():
                return {"match": key, "term": term, "confidence": 1.0, "method": "alias"}

    # 2. Phonetic/typo dictionary
    if word_lower in PHONETIC_MAP:
        corrected = PHONETIC_MAP[word_lower]
        for key, term in DOMAIN_TERMS.items():
            if corrected.lower() == key or corrected.lower() in [a.lower() for a in term["aliases"]]:
                return {"match": key, "term": term, "confidence": 0.90, "method": "phonetic"}

    # 3. Substring match (word contained in key/alias or vice versa)
    for key, term in DOMAIN_TERMS.items():
        if len(word_lower) >= 3 and word_lower in key:
            return {"match": key, "term": term, "confidence": 0.80, "method": "substring"}
        for alias in term["aliases"]:
            if len(word_lower) >= 3 and word_lower in alias.lower():
                return {"match": key, "term": term, "confidence": 0.78, "method": "substring_alias"}

    # 4. Fuzzy matching (SequenceMatcher)
    best_match = None
    best_score = 0.0
    for key, term in DOMAIN_TERMS.items():
        score = _similarity(word_lower, key)
        if score > best_score:
            best_score = score
            best_match = {"match": key, "term": term, "confidence": score, "method": "fuzzy"}
        for alias in term["aliases"]:
            score = _similarity(word_lower, alias.lower())
            if score > best_score:
                best_score = score
                best_match = {"match": key, "term": term, "confidence": score, "method": "fuzzy_alias"}

    if best_match and best_score >= threshold:
        return best_match
    return None


# Stop words that should NOT be fuzzy-matched as entities
_STOP_WORDS = {
    "a", "al", "bon", "com", "con", "da", "de", "del", "el", "en", "es", "et",
    "ha", "he", "hi", "ho", "ja", "la", "le", "lo", "me", "mi", "no", "ni",
    "o", "oh", "os", "per", "que", "se", "si", "su", "te", "tu", "un", "va",
    "ve", "yo", "dia", "dos", "hoy", "mas", "muy", "eso", "ese", "esta",
    "esto", "son", "ser", "las", "los", "una", "uno", "del", "por", "para",
    "con", "sin", "hay", "les", "nos", "sus", "fue", "que", "como", "pero",
    "bien", "asi", "tan", "vez", "todo", "toda", "ayer", "avui", "ahora",
    "cada", "esas", "esos", "aqui", "alla",
}


def detect_entities(text: str) -> List[Dict]:
    """Detect PaverBD domain entities in text."""
    entities = []
    words = text.lower().split()

    # Single words
    for word in words:
        if len(word) < 2 or word in _STOP_WORDS:
            continue
        match = fuzzy_match_term(word, threshold=0.78)
        if match:
            entities.append(match)

    # Bigrams (two-word phrases)
    for i in range(len(words) - 1):
        bigram = f"{words[i]} {words[i+1]}"
        match = fuzzy_match_term(bigram, threshold=0.78)
        if match:
            entities.append(match)

    # Trigrams
    for i in range(len(words) - 2):
        trigram = f"{words[i]} {words[i+1]} {words[i+2]}"
        match = fuzzy_match_term(trigram, threshold=0.78)
        if match:
            entities.append(match)

    # Deduplicate by match key, keeping highest confidence
    seen: Dict[str, Dict] = {}
    for e in entities:
        key = e["match"]
        if key not in seen or e["confidence"] > seen[key]["confidence"]:
            seen[key] = e

    return list(seen.values())


def detect_intent(text: str) -> Tuple[str, float, str]:
    """Detect user intent with confidence score. Returns (intent, confidence, description)."""
    text_lower = text.lower().strip()

    # Very short input
    if len(text_lower) < 3:
        return ("CLARIFY", 0.95, "Entrada muy corta, necesita aclaracion")

    # Check patterns in priority order
    for pattern, intent, confidence, description in INTENT_PATTERNS:
        if re.search(pattern, text_lower):
            return (intent, confidence, description)

    # ID references (M-xxxx, OT-xxxx, OF-xxxx, etc.)
    if re.search(r'[A-Z]{1,3}-\d{3,6}', text):
        return ("ENTITY_LOOKUP", 0.88, "Busqueda por codigo de entidad")

    # Default: question mark → question, else general
    if "?" in text:
        return ("QUESTION", 0.60, "Pregunta general")

    return ("GENERAL", 0.50, "Mensaje general")


def build_comprehension_context(user_input: str) -> str:
    """
    Build a comprehension context block that helps the LLM understand the user better.
    This is injected into the system prompt before the LLM processes the message.
    Returns empty string if nothing useful to add.
    """
    text = normalize_input(user_input)
    if not text:
        return ""

    lines = []

    # 1. Detect intent
    intent, confidence, description = detect_intent(text)
    lines.append(f"[COMPRENSION] Intent detectado: {intent} (confianza: {confidence:.0%}) -- {description}")

    # 2. Detect entities
    entities = detect_entities(text)
    if entities:
        entity_strs = []
        for e in entities[:5]:  # Max 5
            if e["confidence"] < 1.0:
                entity_strs.append(f"'{e['match']}' -> {e['term']['canonical']} ({e['confidence']:.0%}, {e['term']['category']})")
            else:
                entity_strs.append(f"'{e['match']}' -> {e['term']['canonical']} ({e['term']['category']})")
        lines.append(f"[COMPRENSION] Entidades detectadas: {'; '.join(entity_strs)}")

    # 3. Typo/fuzzy corrections
    corrections = []
    for word in text.split():
        if len(word) < 3:
            continue
        word_low = word.lower()
        if word_low in _STOP_WORDS:
            continue
        # Check phonetic map for actual corrections (not identity mappings)
        if word_low in PHONETIC_MAP and word_low != PHONETIC_MAP[word_low].lower():
            corrections.append(f"'{word}' -> '{PHONETIC_MAP[word_low]}'")
        else:
            # Check fuzzy with lower threshold
            match = fuzzy_match_term(word, threshold=0.70)
            if match and match["confidence"] < 1.0 and match["confidence"] >= 0.70:
                corrections.append(f"'{word}' ~ '{match['term']['canonical']}' ({match['confidence']:.0%})")

    if corrections:
        lines.append(f"[COMPRENSION] Posibles correcciones: {', '.join(corrections[:5])}")

    # 4. Clarification hints
    if intent == "CLARIFY" or confidence < 0.65:
        lines.append("[COMPRENSION] ACCION: Pregunta al usuario que quiere decir exactamente. Ofrece 2-3 opciones concretas basadas en las entidades detectadas.")
    elif confidence < 0.80:
        lines.append("[COMPRENSION] ACCION: Responde, pero confirma al final: 'Es esto lo que necesitabas?'")

    # 5. If fuzzy matches found with medium confidence, suggest "did you mean?"
    fuzzy_entities = [e for e in entities if 0.70 <= e["confidence"] < 0.95]
    if fuzzy_entities:
        suggestions = [f"'{e['match']}' ({e['term']['canonical']})" for e in fuzzy_entities[:3]]
        lines.append(f"[COMPRENSION] SUGERENCIA: Pregunta si se refiere a: {', '.join(suggestions)}")

    if not lines:
        return ""

    return "\n".join(lines)
