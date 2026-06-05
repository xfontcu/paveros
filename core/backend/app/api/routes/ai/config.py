"""Configuración global del módulo IA: modelos Ollama, mapas, cache, mapa de expertos."""
from __future__ import annotations
import os
from app.config import settings

# ── Endpoints y modelos Ollama ───────────────────────────────────────────────
OLLAMA_BASE = "http://127.0.0.1:11434"
OLLAMA_MODEL = "qwen2.5-coder:7b"              # 4.7 GB — cabe en GPU 8GB, rápido
OLLAMA_MODEL_EXPERTS = "paverbd-experts:7b"    # 7B rápido — chat, saludos, consultas simples
OLLAMA_MODEL_VISION = "llama3.2-vision:latest" # 7.8 GB — visión industrial
OLLAMA_MODEL_72B = "paverbd-unified:72b"       # 72B — análisis complejos, SQL, gráficos
OLLAMA_MODEL_32B = OLLAMA_MODEL_72B            # Alias compat (antes era 32B)

MODEL_ALIAS_MAP = {
    "7b": OLLAMA_MODEL_EXPERTS,
    "72b": OLLAMA_MODEL_72B,
    "32b": OLLAMA_MODEL_72B,
    "vision": OLLAMA_MODEL_VISION,
}

# ── Cache compartido de auto-detección 72B/7B ────────────────────────────────
_model_cache: dict = {
    "available_model": None,
    "model_tier": "unknown",
    "last_check": 0.0,
    "ram_gb": 0.0,
    "72b_ready": False,
    "check_interval": 300,
    "consecutive_failures": 0,
}

# ── Extensiones soportadas para upload IA ────────────────────────────────────
_TEXT_EXTENSIONS = {'.csv', '.txt', '.md', '.sql', '.json', '.xml', '.py', '.js', '.ts', '.html', '.css', '.log'}
_EXCEL_EXTENSIONS = {'.xlsx', '.xls'}
_WORD_EXTENSIONS = {'.docx', '.doc'}
_PDF_EXTENSIONS = {'.pdf'}
_IMAGE_EXTENSIONS = {'.png', '.jpg', '.jpeg', '.bmp', '.gif', '.webp', '.tif', '.tiff'}
_CAD_EXTENSIONS = {'.wkf', '.step', '.stp', '.igs', '.iges', '.dxf'}
_ALL_SUPPORTED_EXTENSIONS = (
    _TEXT_EXTENSIONS | _EXCEL_EXTENSIONS | _WORD_EXTENSIONS |
    _PDF_EXTENSIONS | _IMAGE_EXTENSIONS | _CAD_EXTENSIONS
)

_AI_UPLOADS_DIR = os.path.join(settings.STORAGE_ROOT, "ai_uploads")

_MAX_FILE_SIZE = 50 * 1024 * 1024
_MAX_TEXT_CONTENT = 50000
_LARGE_FILE_THRESHOLD = 10000

_file_analysis_store: dict = {}

# ── Mapa de los 45 expertos del Consejo ──────────────────────────────────────
EXPERTOS_MAP: dict = {
    1:  ("Arquitecto de Bases de Datos",       "I",   "Normalizacion y Diccionario de Datos"),
    2:  ("Cientifico de Datos (IA)",            "I",   "Calidad del Dato de Entrada"),
    3:  ("Ciberseguridad Industrial",           "I",   "Gestion de Identidades y Accesos"),
    4:  ("DevOps / Infraestructura",            "I",   "Automatizacion de Backups y Recuperacion"),
    5:  ("UI/UX Planta de Automocion",          "II",  "Reduccion de Carga Cognitiva"),
    6:  ("Ingeniero PLC/SCADA",                 "II",  "Sincronizacion en Tiempo Real"),
    7:  ("Mantenimiento Predictivo",            "II",  "Integridad de las Senales"),
    8:  ("Calidad IATF 16949",                  "II",  "Evidencia de la Verdad"),
    9:  ("Logistica y Cadena Suministro",       "II",  "Respeto al Tiempo y Espacio"),
    10: ("Desarrollador Backend",               "I",   "Rendimiento y Robustez a 50 anos"),
    11: ("Desarrollador Frontend",              "I",   "Consistencia y Claridad visual"),
    12: ("Hardware / Longevidad",               "I",   "Continuidad Fisica del Dato (2075)"),
    13: ("Procesos de Estampacion",             "II",  "Trazabilidad de Causa Raiz"),
    14: ("Documentacion Tecnica",               "I",   "Semantica y Claridad Absoluta"),
    15: ("Gestion del Cambio",                  "II",  "Tasa de Adopcion Real"),
    16: ("Business Analyst / KPIs",             "III", "Relevancia del Dato"),
    17: ("Sostenibilidad Industrial",           "III", "Generosidad Intergeneracional"),
    18: ("Propiedad Industrial",                "III", "Seguridad Juridica a Largo Plazo"),
    19: ("QA / Tester Forense",                 "IV",  "Escenario de Fallo Catastrofico"),
    20: ("Especialista IoT",                    "IV",  "Latencia y Perdida de Paquetes"),
    21: ("Analista Financiero",                 "III", "Desperdicio de Recursos"),
    22: ("Formacion L&D",                       "III", "Brecha de Conocimiento"),
    23: ("Continuidad Digital y Arqueologia",   "IV",  "Obsolescencia de Formatos (legibilidad 2075)"),
    24: ("Calidad Automotriz (Vision Cliente)", "III", "Satisfaccion Cliente via Verdad del Dato"),
    25: ("Diseno de Troqueles",                 "IV",  "Estandarizacion Inteligente"),
    26: ("Mecanizacion de Precision",           "IV",  "Precision Micronica"),
    27: ("Mantenimiento de Troqueles",          "IV",  "Historial de Intervenciones"),
    28: ("Matricero de Ajuste",                 "IV",  "A Punto a la Primera"),
    29: ("Seguimiento Diseno Global",           "IV",  "Homogeneidad del Estandar"),
    30: ("Organizador Industrial",              "III", "Fluidez del Proceso"),
    31: ("RRHH / Capital Humano",               "III", "Relevo Generacional"),
    32: ("Gestion de Conflictos",               "III", "Cohesion del Grupo"),
    33: ("CAD/CAM/CAE VISI",                    "IV",  "Continuidad del Flujo Digital"),
    34: ("Estampacion Dinamica",                "IV",  "Estabilidad del Proceso"),
    35: ("Mejora Continua y MTM",               "III", "Economia de Movimientos"),
    36: ("Psicologia Positiva Industrial",      "III", "Estado de Flow del Companero"),
    37: ("ISA-95",                              "V",   "Semantica de Datos de Produccion"),
    38: ("ISO/IEC 25010 Calidad Software",      "V",   "Mantenibilidad a Largo Plazo"),
    39: ("ISO 30401 Gestion Conocimiento",      "V",   "Fuga de Conocimiento"),
    40: ("ISO 55001 Gestion Activos",           "V",   "Coste Total de Propiedad (TCO)"),
    41: ("ISO/IEC 30186 IA y Gemelos",          "V",   "Fidelidad del Gemelo Digital"),
    42: ("Industria 5.0",                       "V",   "Sinergia Hombre-Maquina"),
    43: ("VDA 6.3",                             "V",   "Robustez del Proceso"),
    44: ("Control Acceso Biometrico",           "V",   "Identidad Inequivoca"),
    45: ("Automatizacion VISI Python",          "IV",  "Traduccion sin Errores CAM"),
}
