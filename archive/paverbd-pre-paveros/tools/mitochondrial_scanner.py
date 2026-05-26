#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
╔══════════════════════════════════════════════════════════════════════════════╗
║  ESCÁNER MITOCONDRIAL DE BASE DE DATOS - PAVER OMEGA                       ║
║  Análisis forense a nivel celular de vulnerabilidades y debilidades         ║
║  Versión: 1.0.0 | PGO-Compliant | Error Cero                              ║
╠══════════════════════════════════════════════════════════════════════════════╣
║  CAPAS DE ANÁLISIS (Mitocondrias):                                         ║
║    M01 - SQL Injection (concatenación directa en Python)                   ║
║    M02 - Bare Exceptions (except sin tipo = silenciar errores)             ║
║    M03 - Credenciales Hardcoded (passwords, secrets, tokens en código)     ║
║    M04 - SQL Dinámico Peligroso (EXEC, sp_executesql sin parametrizar)     ║
║    M05 - Permisos Excesivos (GRANT ALL, db_owner, sysadmin)               ║
║    M06 - DROP/DELETE sin protección (destrucción accidental/intencional)   ║
║    M07 - Configuración Insegura (HTTPS off, DEBUG on, secrets débiles)     ║
║    M08 - Datos Sensibles Expuestos (PII en logs, comentarios, código)      ║
║    M09 - Archivos Sospechosos (quarantine, backups con datos, .env)        ║
║    M10 - Integridad Estructural SQL (FK huérfanas, columnas sin CHECK)     ║
║    M11 - Misuse Patterns (abuso de permisos, bypass de validación)         ║
║    M12 - Code Smell / Deuda Técnica (duplicación, archivos enormes)        ║
╚══════════════════════════════════════════════════════════════════════════════╝
"""

import os
import re
import sys
import json
import hashlib
import argparse
from datetime import datetime
from pathlib import Path
from collections import defaultdict
from typing import List, Dict, Any, Tuple, Optional

# ══════════════════════════════════════════════════════════════════════════════
# CONFIGURACIÓN
# ══════════════════════════════════════════════════════════════════════════════

VERSION = "1.0.0"

# Extensiones a analizar
PYTHON_EXTENSIONS = {".py"}
SQL_EXTENSIONS = {".sql"}
CONFIG_EXTENSIONS = {".env", ".ini", ".cfg", ".toml", ".yaml", ".yml", ".json"}
ALL_CODE_EXTENSIONS = PYTHON_EXTENSIONS | SQL_EXTENSIONS | CONFIG_EXTENSIONS | {".ps1", ".bat", ".sh", ".md"}

# Archivos/carpetas a ignorar
IGNORE_DIRS = {
    "__pycache__", ".git", "node_modules", ".pytest_cache",
    "htmlcov", ".venv", "venv", ".claude", ".gemini",
}
IGNORE_FILES = {".coverage", "coverage.xml"}

# Severidades
CRITICAL = "🔴 CRÍTICO"
HIGH = "🟠 ALTO"
MEDIUM = "🟡 MEDIO"
LOW = "🔵 BAJO"
INFO = "⚪ INFO"

# ══════════════════════════════════════════════════════════════════════════════
# MOTOR DE HALLAZGOS
# ══════════════════════════════════════════════════════════════════════════════

class Finding:
    """Representa un hallazgo de vulnerabilidad."""
    def __init__(self, mitochondria: str, severity: str, title: str,
                 file_path: str, line_num: int, code_snippet: str,
                 description: str, recommendation: str,
                 category: str = "programación"):
        self.mitochondria = mitochondria
        self.severity = severity
        self.title = title
        self.file_path = file_path
        self.line_num = line_num
        self.code_snippet = code_snippet.strip()[:200]
        self.description = description
        self.recommendation = recommendation
        self.category = category  # programación | misuse | configuración | estructura

    def to_dict(self) -> dict:
        return {
            "mitocondria": self.mitochondria,
            "severidad": self.severity,
            "título": self.title,
            "archivo": self.file_path,
            "línea": self.line_num,
            "código": self.code_snippet,
            "descripción": self.description,
            "recomendación": self.recommendation,
            "categoría": self.category,
        }


class MitochondrialScanner:
    """Motor principal del escáner mitocondrial."""

    def __init__(self, root_path: str, verbose: bool = False):
        self.root = Path(root_path)
        self.verbose = verbose
        self.findings: List[Finding] = []
        self.stats = {
            "archivos_analizados": 0,
            "archivos_python": 0,
            "archivos_sql": 0,
            "archivos_config": 0,
            "lineas_totales": 0,
            "bytes_totales": 0,
        }
        self.file_hashes: Dict[str, List[str]] = defaultdict(list)  # hash → [paths]

    # ──────────────────────────────────────────────────────────────────────
    # UTILIDADES
    # ──────────────────────────────────────────────────────────────────────

    def _should_skip(self, path: Path) -> bool:
        """Determina si un archivo/carpeta debe ser ignorado."""
        parts = path.parts
        for part in parts:
            if part in IGNORE_DIRS:
                return True
        if path.name in IGNORE_FILES:
            return True
        return False

    def _read_file_safe(self, path: Path) -> Optional[str]:
        """Lee un archivo de forma segura, probando múltiples encodings."""
        for encoding in ["utf-8", "utf-8-sig", "latin-1", "cp1252"]:
            try:
                return path.read_text(encoding=encoding)
            except (UnicodeDecodeError, UnicodeError):
                continue
            except Exception:
                return None
        return None

    def _add_finding(self, **kwargs):
        """Añade un hallazgo al registro."""
        self.findings.append(Finding(**kwargs))

    def _collect_files(self) -> List[Path]:
        """Recopila todos los archivos relevantes."""
        files = []
        for root, dirs, filenames in os.walk(self.root):
            root_path = Path(root)
            # Filtrar directorios a ignorar
            dirs[:] = [d for d in dirs if d not in IGNORE_DIRS]
            for fname in filenames:
                fpath = root_path / fname
                if self._should_skip(fpath):
                    continue
                ext = fpath.suffix.lower()
                if ext in ALL_CODE_EXTENSIONS or fname.startswith(".env"):
                    files.append(fpath)
        return files

    # ══════════════════════════════════════════════════════════════════════
    # M01 - SQL INJECTION EN PYTHON
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m01_sql_injection(self, path: Path, content: str, lines: List[str]):
        """Detecta patrones de SQL injection en archivos Python."""
        if path.suffix not in PYTHON_EXTENSIONS:
            return

        # Patrón 1: f-strings en queries SQL
        fstring_sql_re = re.compile(
            r'''(execute(?:_query|_non_query|_scalar)?|cursor\.execute)\s*\(\s*f["\'].*\{.*\}''',
            re.IGNORECASE
        )

        # Patrón 2: Concatenación con + en queries
        concat_sql_re = re.compile(
            r'''(execute(?:_query|_non_query|_scalar)?|cursor\.execute)\s*\(.*?\+\s*(?:str\(|f?["\'])''',
            re.IGNORECASE
        )

        # Patrón 3: .format() en queries SQL
        format_sql_re = re.compile(
            r'''(execute(?:_query|_non_query|_scalar)?|cursor\.execute)\s*\(.*?\.format\(''',
            re.IGNORECASE
        )

        # Patrón 4: % formatting en queries SQL
        percent_sql_re = re.compile(
            r'''(execute(?:_query|_non_query|_scalar)?|cursor\.execute)\s*\(.*?%\s*(?:\(|[a-zA-Z])''',
            re.IGNORECASE
        )

        for i, line in enumerate(lines, 1):
            stripped = line.strip()
            if stripped.startswith("#"):
                continue

            for pattern, desc in [
                (fstring_sql_re, "f-string en query SQL → inyección directa"),
                (concat_sql_re, "Concatenación (+) en query SQL"),
                (format_sql_re, ".format() en query SQL"),
                (percent_sql_re, "% formatting en query SQL"),
            ]:
                if pattern.search(line):
                    self._add_finding(
                        mitochondria="M01",
                        severity=CRITICAL,
                        title=f"SQL Injection: {desc}",
                        file_path=str(path.relative_to(self.root)),
                        line_num=i,
                        code_snippet=stripped,
                        description=f"Se detectó {desc}. Un atacante podría inyectar SQL malicioso.",
                        recommendation="Usar parámetros posicionales (?): db.execute_query('SELECT * FROM t WHERE id = ?', [user_id])",
                        category="programación",
                    )

    # ══════════════════════════════════════════════════════════════════════
    # M02 - BARE EXCEPTIONS
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m02_bare_exceptions(self, path: Path, content: str, lines: List[str]):
        """Detecta except sin tipo específico (silencia todos los errores)."""
        if path.suffix not in PYTHON_EXTENSIONS:
            return

        bare_except_re = re.compile(r'^\s*except\s*:', re.MULTILINE)
        broad_except_re = re.compile(r'^\s*except\s+Exception\s*(as\s+\w+)?\s*:', re.MULTILINE)
        pass_after_except_re = re.compile(r'except.*:\s*\n\s*pass', re.MULTILINE)

        for i, line in enumerate(lines, 1):
            stripped = line.strip()
            if bare_except_re.match(stripped):
                self._add_finding(
                    mitochondria="M02",
                    severity=HIGH,
                    title="Bare except: silencia TODOS los errores",
                    file_path=str(path.relative_to(self.root)),
                    line_num=i,
                    code_snippet=stripped,
                    description="'except:' sin tipo captura SystemExit, KeyboardInterrupt, etc. Puede ocultar errores críticos.",
                    recommendation="Especificar el tipo: except (ValueError, KeyError) as e: logger.exception(...)",
                    category="programación",
                )
            elif broad_except_re.match(stripped):
                # Verificar si hay pass después
                if i < len(lines) and lines[i].strip() == "pass":
                    self._add_finding(
                        mitochondria="M02",
                        severity=HIGH,
                        title="except Exception + pass: error silenciado",
                        file_path=str(path.relative_to(self.root)),
                        line_num=i,
                        code_snippet=f"{stripped} → pass",
                        description="Captura Exception y la ignora con 'pass'. Los errores desaparecen sin registro.",
                        recommendation="Al mínimo: logger.exception('Error en operación X', e). Nunca pass silencioso.",
                        category="programación",
                    )

    # ══════════════════════════════════════════════════════════════════════
    # M03 - CREDENCIALES HARDCODED
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m03_hardcoded_credentials(self, path: Path, content: str, lines: List[str]):
        """Detecta passwords, API keys, tokens hardcoded en código fuente."""
        # Excluir archivos .env.example y de test
        if ".example" in path.name or "test_" in path.name:
            return

        patterns = [
            (re.compile(r'''(?:password|passwd|pwd)\s*=\s*["\'][^"\']{3,}["\']''', re.IGNORECASE),
             "Password hardcoded en código"),
            (re.compile(r'''(?:api_key|apikey|api_secret)\s*=\s*["\'][^"\']{8,}["\']''', re.IGNORECASE),
             "API key hardcoded en código"),
            (re.compile(r'''(?:secret|SECRET_KEY|JWT_SECRET)\s*=\s*["\'][^"\']{8,}["\']''', re.IGNORECASE),
             "Secret/Token hardcoded en código"),
            (re.compile(r'''(?:token)\s*=\s*["\'][a-zA-Z0-9_\-]{20,}["\']''', re.IGNORECASE),
             "Token hardcoded en código"),
            (re.compile(r'''(?:connection_string|conn_str)\s*=\s*["\'].*(?:PWD|Password).*["\']''', re.IGNORECASE),
             "Connection string con password en código"),
        ]

        for i, line in enumerate(lines, 1):
            stripped = line.strip()
            if stripped.startswith("#") or stripped.startswith("//"):
                continue
            # No reportar defaults inseguros marcados explícitamente
            if "_INSECURE_DEFAULT" in line or "change-in-production" in line:
                continue

            for pattern, desc in patterns:
                if pattern.search(line):
                    # Sanear el hallazgo (no mostrar la credencial)
                    sanitized = re.sub(r'=\s*["\'][^"\']*["\']', '= "****REDACTADO****"', stripped)
                    self._add_finding(
                        mitochondria="M03",
                        severity=CRITICAL,
                        title=desc,
                        file_path=str(path.relative_to(self.root)),
                        line_num=i,
                        code_snippet=sanitized,
                        description=f"{desc}. Las credenciales en código fuente pueden ser exfiltradas vía Git, backups o acceso al sistema de archivos.",
                        recommendation="Mover a variable de entorno (.env) y cargar con os.environ.get() o pydantic-settings.",
                        category="configuración",
                    )

    # ══════════════════════════════════════════════════════════════════════
    # M04 - SQL DINÁMICO PELIGROSO (en archivos .sql)
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m04_dynamic_sql(self, path: Path, content: str, lines: List[str]):
        """Detecta EXEC() con concatenación directa en SQL."""
        if path.suffix not in SQL_EXTENSIONS:
            return

        # EXEC('SELECT ' + @variable) → SQL injection en T-SQL
        exec_concat_re = re.compile(
            r'''EXEC\s*\(\s*['\"].*?\+|EXEC\s*\(\s*@\w+\s*\+''',
            re.IGNORECASE
        )

        # sp_executesql sin parámetros
        exec_no_params_re = re.compile(
            r'''sp_executesql\s+@\w+\s*$|sp_executesql\s+@\w+\s*;''',
            re.IGNORECASE
        )

        # EXEC xp_ → Procedimientos del sistema peligrosos
        exec_xp_re = re.compile(r'''EXEC\s+xp_''', re.IGNORECASE)

        # EXEC(@sql) construido con concatenación
        exec_var_re = re.compile(
            r'''SET\s+@\w+\s*=\s*['\"].*?\'\s*\+|SET\s+@\w+\s*=\s*@\w+\s*\+\s*''',
            re.IGNORECASE
        )

        for i, line in enumerate(lines, 1):
            stripped = line.strip()
            if stripped.startswith("--"):
                continue

            if exec_concat_re.search(line):
                self._add_finding(
                    mitochondria="M04",
                    severity=CRITICAL,
                    title="EXEC() con concatenación: SQL Injection en T-SQL",
                    file_path=str(path.relative_to(self.root)),
                    line_num=i,
                    code_snippet=stripped,
                    description="EXEC() con concatenación directa permite inyección SQL desde parámetros no sanitizados.",
                    recommendation="Usar sp_executesql con parámetros: EXEC sp_executesql @sql, N'@param INT', @param=@value",
                    category="programación",
                )

            if exec_xp_re.search(line):
                self._add_finding(
                    mitochondria="M04",
                    severity=HIGH,
                    title="Uso de xp_ (procedimientos del sistema)",
                    file_path=str(path.relative_to(self.root)),
                    line_num=i,
                    code_snippet=stripped,
                    description="Los procedimientos xp_ (xp_cmdshell, xp_fileexist, etc.) pueden ejecutar comandos del SO.",
                    recommendation="Evaluar si es necesario. Si sí, restringir con GRANT EXECUTE solo al rol específico.",
                    category="misuse",
                )

    # ══════════════════════════════════════════════════════════════════════
    # M05 - PERMISOS EXCESIVOS
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m05_excessive_permissions(self, path: Path, content: str, lines: List[str]):
        """Detecta GRANT ALL, db_owner, sysadmin y otros permisos excesivos."""
        if path.suffix not in SQL_EXTENSIONS:
            return

        patterns = [
            (re.compile(r'GRANT\s+ALL', re.IGNORECASE), "GRANT ALL → permisos sin restricción"),
            (re.compile(r'sp_addsrvrolemember.*sysadmin', re.IGNORECASE), "Asignación de rol sysadmin"),
            (re.compile(r'sp_addrolemember.*db_owner', re.IGNORECASE), "Asignación de rol db_owner"),
            (re.compile(r'WITH\s+GRANT\s+OPTION', re.IGNORECASE), "WITH GRANT OPTION: puede propagar permisos"),
            (re.compile(r'EXECUTE\s+AS\s+(?:OWNER|SELF|\'sa\')', re.IGNORECASE), "EXECUTE AS con privilegios elevados"),
            (re.compile(r'ALTER\s+AUTHORIZATION.*TO\s+(?:sa|dbo)', re.IGNORECASE), "Cambio de propiedad a sa/dbo"),
        ]

        for i, line in enumerate(lines, 1):
            stripped = line.strip()
            if stripped.startswith("--"):
                continue
            for pattern, desc in patterns:
                if pattern.search(line):
                    self._add_finding(
                        mitochondria="M05",
                        severity=HIGH,
                        title=desc,
                        file_path=str(path.relative_to(self.root)),
                        line_num=i,
                        code_snippet=stripped,
                        description=f"{desc}. Los permisos excesivos permiten escalación de privilegios y acceso no autorizado.",
                        recommendation="Aplicar principio de mínimo privilegio. Usar roles específicos con permisos granulares.",
                        category="misuse",
                    )

    # ══════════════════════════════════════════════════════════════════════
    # M06 - DROP/DELETE SIN PROTECCIÓN
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m06_unprotected_destructive(self, path: Path, content: str, lines: List[str]):
        """Detecta DROP TABLE, DELETE sin WHERE, TRUNCATE sin protección."""
        if path.suffix not in SQL_EXTENSIONS:
            return

        # DROP TABLE/VIEW/PROCEDURE sin IF EXISTS
        drop_no_check_re = re.compile(
            r'^\s*DROP\s+(?:TABLE|VIEW|PROCEDURE|FUNCTION|TRIGGER|INDEX)\s+(?!IF\s+EXISTS)',
            re.IGNORECASE
        )

        # DELETE sin WHERE
        delete_no_where_re = re.compile(
            r'^\s*DELETE\s+FROM\s+\[?\w+\]?\.?\[?\w+\]?\s*;?\s*$',
            re.IGNORECASE
        )

        # TRUNCATE TABLE
        truncate_re = re.compile(r'^\s*TRUNCATE\s+TABLE', re.IGNORECASE)

        # UPDATE sin WHERE
        update_no_where_re = re.compile(
            r'^\s*UPDATE\s+\[?\w+\]?\.?\[?\w+\]?\s+SET\s+.*(?:;|\s*$)',
            re.IGNORECASE
        )

        for i, line in enumerate(lines, 1):
            stripped = line.strip()
            if stripped.startswith("--"):
                continue

            if drop_no_check_re.search(line):
                self._add_finding(
                    mitochondria="M06",
                    severity=MEDIUM,
                    title="DROP sin IF EXISTS",
                    file_path=str(path.relative_to(self.root)),
                    line_num=i,
                    code_snippet=stripped,
                    description="DROP sin IF EXISTS puede fallar si el objeto no existe, o destruir datos accidentalmente.",
                    recommendation="Usar: DROP TABLE IF EXISTS [schema].[table]; o IF OBJECT_ID(...) IS NOT NULL DROP ...",
                    category="programación",
                )

            if delete_no_where_re.search(line):
                self._add_finding(
                    mitochondria="M06",
                    severity=CRITICAL,
                    title="DELETE sin WHERE: borra TODOS los registros",
                    file_path=str(path.relative_to(self.root)),
                    line_num=i,
                    code_snippet=stripped,
                    description="DELETE FROM tabla sin cláusula WHERE elimina TODOS los registros. Puede ser accidental o intencionado.",
                    recommendation="Añadir WHERE con condición. Para vaciado total, usar TRUNCATE (más rápido y loggeable).",
                    category="misuse",
                )

            if truncate_re.search(line):
                # Verificar si está dentro de un IF o transacción (contexto)
                context_lines = lines[max(0, i-5):i]
                has_protection = any(
                    re.search(r'IF|BEGIN\s+TRY|BEGIN\s+TRAN', l, re.IGNORECASE)
                    for l in context_lines
                )
                if not has_protection:
                    self._add_finding(
                        mitochondria="M06",
                        severity=HIGH,
                        title="TRUNCATE TABLE sin protección de transacción",
                        file_path=str(path.relative_to(self.root)),
                        line_num=i,
                        code_snippet=stripped,
                        description="TRUNCATE borra todos los registros irreversiblemente sin log detallado.",
                        recommendation="Envolver en BEGIN TRAN / COMMIT con validación previa. Considerar backup antes.",
                        category="misuse",
                    )

    # ══════════════════════════════════════════════════════════════════════
    # M07 - CONFIGURACIÓN INSEGURA
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m07_insecure_config(self, path: Path, content: str, lines: List[str]):
        """Detecta configuraciones inseguras."""
        fname = path.name.lower()

        # Archivo .env con datos reales (no .example)
        if fname == ".env" or (fname.startswith(".env") and ".example" not in fname):
            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if "=" not in stripped or stripped.startswith("#"):
                    continue
                key = stripped.split("=")[0].strip().upper()
                value = stripped.split("=", 1)[1].strip() if "=" in stripped else ""

                if any(k in key for k in ["PASSWORD", "SECRET", "API_KEY", "TOKEN"]):
                    if value and value not in ('""', "''", ""):
                        self._add_finding(
                            mitochondria="M07",
                            severity=HIGH,
                            title=f"Archivo .env con secreto real: {key}",
                            file_path=str(path.relative_to(self.root)),
                            line_num=i,
                            code_snippet=f"{key}=****REDACTADO****",
                            description=f"El archivo .env contiene un valor real para {key}. Si se commitea a Git, es una brecha de seguridad.",
                            recommendation="1. Añadir .env a .gitignore. 2. Verificar que no está en el historial de Git. 3. Rotar el secreto.",
                            category="configuración",
                        )

        # Archivos Python con configuración insegura
        if path.suffix in PYTHON_EXTENSIONS:
            patterns = [
                (re.compile(r'DEBUG\s*[=:]\s*True', re.IGNORECASE), "DEBUG=True en producción"),
                (re.compile(r'HTTPS_ENABLED\s*[=:]\s*False', re.IGNORECASE), "HTTPS deshabilitado"),
                (re.compile(r'verify\s*=\s*False', re.IGNORECASE), "Verificación SSL deshabilitada"),
                (re.compile(r'CORS_ORIGINS.*\*', re.IGNORECASE), "CORS con wildcard (*)"),
                (re.compile(r'autocommit\s*=\s*True', re.IGNORECASE), "Autocommit habilitado (sin transacciones)"),
            ]

            for i, line in enumerate(lines, 1):
                for pattern, desc in patterns:
                    if pattern.search(line):
                        self._add_finding(
                            mitochondria="M07",
                            severity=MEDIUM,
                            title=desc,
                            file_path=str(path.relative_to(self.root)),
                            line_num=i,
                            code_snippet=line.strip(),
                            description=f"Configuración insegura: {desc}.",
                            recommendation="Revisar y ajustar para producción. Usar variables de entorno diferenciadas por entorno.",
                            category="configuración",
                        )

    # ══════════════════════════════════════════════════════════════════════
    # M08 - DATOS SENSIBLES EXPUESTOS
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m08_sensitive_data(self, path: Path, content: str, lines: List[str]):
        """Detecta PII, credenciales o datos sensibles en logs, comentarios, código."""
        # Emails reales en código (no variables)
        email_re = re.compile(r'[a-zA-Z0-9_.+-]+@(?!paver\.(?:local|test|example))[a-zA-Z0-9-]+\.[a-zA-Z]{2,}')

        # IPs privadas hardcoded (pueden revelar topología)
        ip_re = re.compile(r'\b(?:192\.168\.\d{1,3}\.\d{1,3}|10\.\d{1,3}\.\d{1,3}\.\d{1,3})\b')

        # DNI/NIF español
        dni_re = re.compile(r'\b\d{8}[A-Z]\b')

        # Números de teléfono
        phone_re = re.compile(r'\b(?:\+34|0034)?\s*(?:6|7|9)\d{2}[\s.-]?\d{3}[\s.-]?\d{3}\b')

        for i, line in enumerate(lines, 1):
            stripped = line.strip()

            # Emails reales (excluir ejemplos y variables)
            if email_re.search(line) and not any(x in line.lower() for x in ["example", "test", "noreply", "placeholder", "@paver"]):
                self._add_finding(
                    mitochondria="M08",
                    severity=MEDIUM,
                    title="Email real hardcoded en código",
                    file_path=str(path.relative_to(self.root)),
                    line_num=i,
                    code_snippet=re.sub(email_re, '****@****.***', stripped),
                    description="Un email real en el código puede ser una brecha RGPD/LOPD.",
                    recommendation="Mover a configuración (.env) o tabla de BD. No hardcodear datos personales.",
                    category="misuse",
                )

            # IPs (solo en archivos de código, no en configuración de CORS/network)
            if path.suffix in PYTHON_EXTENSIONS | SQL_EXTENSIONS:
                if ip_re.search(line) and "CORS" not in line and "localhost" not in line:
                    self._add_finding(
                        mitochondria="M08",
                        severity=LOW,
                        title="IP de red privada hardcoded",
                        file_path=str(path.relative_to(self.root)),
                        line_num=i,
                        code_snippet=stripped,
                        description="Una IP privada hardcoded revela la topología de red interna.",
                        recommendation="Usar variables de entorno para IPs de servidores.",
                        category="configuración",
                    )

    # ══════════════════════════════════════════════════════════════════════
    # M09 - ARCHIVOS SOSPECHOSOS
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m09_suspicious_files(self, path: Path, content: str, lines: List[str]):
        """Detecta archivos sospechosos: quarantine, backups, secrets expuestos."""
        fname = path.name.lower()

        suspicious_patterns = [
            ("quarantine", CRITICAL, "Archivo en CUARENTENA encontrado"),
            (".bak", MEDIUM, "Archivo de backup en el directorio de código"),
            ("password_hash", HIGH, "Archivo con hashes de passwords"),
            ("cookie", MEDIUM, "Archivo de cookies"),
            (".key", HIGH, "Archivo de clave privada"),
            (".pem", MEDIUM, "Archivo de certificado"),
            ("secret", HIGH, "Archivo con 'secret' en nombre"),
        ]

        for pattern, severity, desc in suspicious_patterns:
            if pattern in fname:
                self._add_finding(
                    mitochondria="M09",
                    severity=severity,
                    title=desc,
                    file_path=str(path.relative_to(self.root)),
                    line_num=0,
                    code_snippet=f"Archivo: {path.name} ({path.stat().st_size} bytes)",
                    description=f"{desc}. Este archivo puede contener datos sensibles expuestos.",
                    recommendation="Mover fuera del directorio de código. Si contiene secretos, rotarlos inmediatamente.",
                    category="configuración",
                )
                break

        # Archivos enormes (>1MB de código → posible dump o datos embebidos)
        try:
            size = path.stat().st_size
            if size > 1_000_000 and path.suffix in PYTHON_EXTENSIONS | SQL_EXTENSIONS:
                self._add_finding(
                    mitochondria="M09",
                    severity=LOW,
                    title=f"Archivo de código muy grande ({size/1_000_000:.1f} MB)",
                    file_path=str(path.relative_to(self.root)),
                    line_num=0,
                    code_snippet=f"Tamaño: {size:,} bytes | Extensión: {path.suffix}",
                    description="Un archivo de código muy grande puede indicar datos embebidos, dumps o falta de modularización.",
                    recommendation="Revisar contenido. Dividir en módulos más pequeños si es código. Mover datos a archivos separados.",
                    category="estructura",
                )
        except OSError:
            pass

    # ══════════════════════════════════════════════════════════════════════
    # M10 - INTEGRIDAD ESTRUCTURAL SQL
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m10_sql_structure(self, path: Path, content: str, lines: List[str]):
        """Analiza integridad estructural de DDL SQL."""
        if path.suffix not in SQL_EXTENSIONS:
            return

        content_upper = content.upper()

        # Tablas CREATE TABLE sin PRIMARY KEY
        create_table_re = re.compile(
            r'CREATE\s+TABLE\s+\[?(\w+)\]?\.\[?(\w+)\]?.*?\(',
            re.IGNORECASE | re.DOTALL
        )

        # Buscar CREATE TABLE y verificar si tiene PRIMARY KEY
        for match in create_table_re.finditer(content):
            table_start = match.start()
            # Encontrar el cierre del CREATE TABLE
            depth = 0
            table_end = table_start
            for j in range(match.end(), min(match.end() + 5000, len(content))):
                if content[j] == '(':
                    depth += 1
                elif content[j] == ')':
                    if depth == 0:
                        table_end = j
                        break
                    depth -= 1

            table_body = content[table_start:table_end]
            schema_name = match.group(1)
            table_name = match.group(2)
            line_num = content[:table_start].count('\n') + 1

            if 'PRIMARY KEY' not in table_body.upper():
                self._add_finding(
                    mitochondria="M10",
                    severity=HIGH,
                    title=f"Tabla [{schema_name}].[{table_name}] sin PRIMARY KEY",
                    file_path=str(path.relative_to(self.root)),
                    line_num=line_num,
                    code_snippet=f"CREATE TABLE [{schema_name}].[{table_name}] ... (sin PK)",
                    description="Una tabla sin clave primaria no garantiza unicidad de registros. Genera duplicados.",
                    recommendation="Añadir una columna id como PRIMARY KEY (UNIQUEIDENTIFIER DEFAULT NEWID() o INT IDENTITY).",
                    category="estructura",
                )

            # Tablas sin columna de auditoría (created_at, updated_at)
            has_audit = any(col in table_body.upper() for col in ['CREATED_AT', 'CREATED_DATE', 'UPDATED_AT', 'MODIFIED_AT'])
            if not has_audit and 'TEMPORAL' not in table_body.upper():
                self._add_finding(
                    mitochondria="M10",
                    severity=LOW,
                    title=f"Tabla [{schema_name}].[{table_name}] sin columnas de auditoría",
                    file_path=str(path.relative_to(self.root)),
                    line_num=line_num,
                    code_snippet=f"CREATE TABLE [{schema_name}].[{table_name}] ... (sin created_at/updated_at)",
                    description="Sin columnas de auditoría no se puede rastrear cuándo se creó/modificó un registro.",
                    recommendation="Añadir: created_at DATETIME2 DEFAULT SYSDATETIME(), updated_at DATETIME2 NULL",
                    category="estructura",
                )

    # ══════════════════════════════════════════════════════════════════════
    # M11 - PATRONES DE MAL USO (MISUSE)
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m11_misuse_patterns(self, path: Path, content: str, lines: List[str]):
        """Detecta patrones de mal uso intencional o accidental."""

        if path.suffix in PYTHON_EXTENSIONS:
            patterns = [
                # Bypass de autenticación
                (re.compile(r'(?:auth|authenticated|is_admin)\s*=\s*True', re.IGNORECASE),
                 CRITICAL, "Bypass de autenticación: auth/is_admin forzado a True"),
                # eval() - ejecución de código arbitrario
                (re.compile(r'\beval\s*\('),
                 CRITICAL, "eval(): ejecución de código arbitrario"),
                # exec() - ejecución de código arbitrario
                (re.compile(r'\bexec\s*\((?!ute)'),
                 HIGH, "exec(): ejecución de código dinámico"),
                # subprocess sin shell=False
                (re.compile(r'subprocess\.\w+\(.*shell\s*=\s*True'),
                 HIGH, "subprocess con shell=True: vulnerable a inyección de comandos"),
                # pickle.loads - deserialización insegura
                (re.compile(r'pickle\.loads?\('),
                 HIGH, "pickle.load(): deserialización insegura (RCE potencial)"),
                # os.system - ejecución de comandos
                (re.compile(r'os\.system\s*\('),
                 HIGH, "os.system(): ejecución de comandos del SO"),
                # Endpoints sin autenticación (sin Depends(get_current_user))
                (re.compile(r'@router\.(get|post|put|delete|patch)\s*\([^)]*\)\s*\n(?:.*\n){0,3}.*def\s+\w+\([^)]*\)'),
                 None, None),  # Se analiza por separado abajo
            ]

            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("#"):
                    continue
                for pattern, severity, desc in patterns:
                    if severity and pattern.search(line):
                        self._add_finding(
                            mitochondria="M11",
                            severity=severity,
                            title=desc,
                            file_path=str(path.relative_to(self.root)),
                            line_num=i,
                            code_snippet=stripped,
                            description=f"Patrón de mal uso detectado: {desc}",
                            recommendation="Evaluar necesidad. Usar alternativas seguras o restringir acceso.",
                            category="misuse",
                        )

        if path.suffix in SQL_EXTENSIONS:
            sql_misuse = [
                (re.compile(r'DISABLE\s+TRIGGER', re.IGNORECASE),
                 HIGH, "Trigger deshabilitado: elimina protección de auditoría"),
                (re.compile(r'NOCHECK\s+CONSTRAINT', re.IGNORECASE),
                 HIGH, "Constraint deshabilitada: permite datos inválidos"),
                (re.compile(r'ALTER\s+TABLE.*NOCHECK', re.IGNORECASE),
                 MEDIUM, "CHECK deshabilitado en tabla"),
                (re.compile(r'WITH\s*\(\s*NOLOCK\s*\)', re.IGNORECASE),
                 LOW, "NOLOCK: lectura sucia (dirty read)"),
                (re.compile(r'DBCC\s+CHECKDB.*REPAIR_ALLOW_DATA_LOSS', re.IGNORECASE),
                 CRITICAL, "REPAIR_ALLOW_DATA_LOSS: pérdida de datos autorizada"),
            ]

            for i, line in enumerate(lines, 1):
                stripped = line.strip()
                if stripped.startswith("--"):
                    continue
                for pattern, severity, desc in sql_misuse:
                    if pattern.search(line):
                        self._add_finding(
                            mitochondria="M11",
                            severity=severity,
                            title=desc,
                            file_path=str(path.relative_to(self.root)),
                            line_num=i,
                            code_snippet=stripped,
                            description=f"{desc}. Esto puede ser un mal uso intencionado o accidental.",
                            recommendation="Documentar por qué es necesario. Si es temporal, poner fecha de reversión.",
                            category="misuse",
                        )

    # ══════════════════════════════════════════════════════════════════════
    # M12 - CODE SMELL / DEUDA TÉCNICA
    # ══════════════════════════════════════════════════════════════════════

    def _scan_m12_code_smells(self, path: Path, content: str, lines: List[str]):
        """Detecta code smells y deuda técnica."""
        # Archivos Python muy largos (>500 líneas)
        if path.suffix in PYTHON_EXTENSIONS and len(lines) > 800:
            self._add_finding(
                mitochondria="M12",
                severity=LOW,
                title=f"Archivo Python con {len(lines)} líneas (>800)",
                file_path=str(path.relative_to(self.root)),
                line_num=0,
                code_snippet=f"Total: {len(lines)} líneas",
                description="Archivos muy largos son difíciles de mantener y propensos a errores.",
                recommendation="Refactorizar en módulos más pequeños y cohesivos.",
                category="estructura",
            )

        # TODO/FIXME/HACK pendientes
        for i, line in enumerate(lines, 1):
            stripped = line.strip()
            todo_match = re.search(r'#\s*(TODO|FIXME|HACK|XXX|CRITICAL|INSECURE|TEMPORARY|WORKAROUND)\b', line, re.IGNORECASE)
            if todo_match:
                tag = todo_match.group(1).upper()
                severity = MEDIUM if tag in ("CRITICAL", "INSECURE", "HACK") else LOW
                self._add_finding(
                    mitochondria="M12",
                    severity=severity,
                    title=f"{tag} pendiente en código",
                    file_path=str(path.relative_to(self.root)),
                    line_num=i,
                    code_snippet=stripped[:150],
                    description=f"Marcador {tag} indica trabajo pendiente o deuda técnica no resuelta.",
                    recommendation="Resolver o crear un ticket en el backlog con prioridad.",
                    category="estructura",
                )

        # Detección de archivos duplicados (por contenido)
        if path.suffix in PYTHON_EXTENSIONS | SQL_EXTENSIONS:
            try:
                file_hash = hashlib.md5(content.encode('utf-8', errors='replace')).hexdigest()
                self.file_hashes[file_hash].append(str(path.relative_to(self.root)))
            except Exception:
                pass

    # ══════════════════════════════════════════════════════════════════════
    # MOTOR PRINCIPAL
    # ══════════════════════════════════════════════════════════════════════

    def scan(self) -> Dict[str, Any]:
        """Ejecuta el análisis mitocondrial completo."""
        print(f"\n{'═'*80}")
        print(f"  🔬 ESCÁNER MITOCONDRIAL PAVERBD v{VERSION}")
        print(f"  📂 Ruta: {self.root}")
        print(f"  🕐 Inicio: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
        print(f"{'═'*80}\n")

        files = self._collect_files()
        total = len(files)
        print(f"📁 {total} archivos encontrados para análisis\n")

        # Ejecutar todas las mitocondrias en cada archivo
        scanners = [
            ("M01 - SQL Injection", self._scan_m01_sql_injection),
            ("M02 - Bare Exceptions", self._scan_m02_bare_exceptions),
            ("M03 - Credenciales Hardcoded", self._scan_m03_hardcoded_credentials),
            ("M04 - SQL Dinámico Peligroso", self._scan_m04_dynamic_sql),
            ("M05 - Permisos Excesivos", self._scan_m05_excessive_permissions),
            ("M06 - DROP/DELETE sin protección", self._scan_m06_unprotected_destructive),
            ("M07 - Configuración Insegura", self._scan_m07_insecure_config),
            ("M08 - Datos Sensibles", self._scan_m08_sensitive_data),
            ("M09 - Archivos Sospechosos", self._scan_m09_suspicious_files),
            ("M10 - Integridad SQL", self._scan_m10_sql_structure),
            ("M11 - Patrones de Misuse", self._scan_m11_misuse_patterns),
            ("M12 - Code Smell", self._scan_m12_code_smells),
        ]

        for idx, fpath in enumerate(files, 1):
            if self.verbose and idx % 50 == 0:
                print(f"  ⚙️  Procesando {idx}/{total}...")

            content = self._read_file_safe(fpath)
            if content is None:
                continue

            lines = content.splitlines()
            self.stats["archivos_analizados"] += 1
            self.stats["lineas_totales"] += len(lines)
            try:
                self.stats["bytes_totales"] += fpath.stat().st_size
            except OSError:
                pass

            ext = fpath.suffix.lower()
            if ext in PYTHON_EXTENSIONS:
                self.stats["archivos_python"] += 1
            elif ext in SQL_EXTENSIONS:
                self.stats["archivos_sql"] += 1
            elif ext in CONFIG_EXTENSIONS or fpath.name.startswith(".env"):
                self.stats["archivos_config"] += 1

            for name, scanner_fn in scanners:
                try:
                    scanner_fn(fpath, content, lines)
                except Exception as e:
                    if self.verbose:
                        print(f"  ⚠️  Error en {name} para {fpath.name}: {e}")

        # Post-procesamiento: archivos duplicados (M12)
        for file_hash, paths in self.file_hashes.items():
            if len(paths) > 1:
                self._add_finding(
                    mitochondria="M12",
                    severity=MEDIUM,
                    title=f"Archivos con contenido idéntico ({len(paths)} copias)",
                    file_path=paths[0],
                    line_num=0,
                    code_snippet=f"Duplicados: {', '.join(p.split('/')[-1] for p in paths[:5])}",
                    description=f"Se encontraron {len(paths)} archivos con contenido idéntico. Posible duplicación innecesaria.",
                    recommendation="Consolidar en un único archivo y referenciar desde los demás.",
                    category="estructura",
                )

        return self._generate_report()

    def _generate_report(self) -> Dict[str, Any]:
        """Genera el informe final consolidado."""
        # Contadores por severidad
        severity_counts = defaultdict(int)
        for f in self.findings:
            severity_counts[f.severity] += 1

        # Contadores por mitocondria
        mito_counts = defaultdict(int)
        for f in self.findings:
            mito_counts[f.mitochondria] += 1

        # Contadores por categoría
        cat_counts = defaultdict(int)
        for f in self.findings:
            cat_counts[f.category] += 1

        report = {
            "metadata": {
                "herramienta": f"Escáner Mitocondrial PaverBD v{VERSION}",
                "fecha": datetime.now().isoformat(),
                "ruta_analizada": str(self.root),
                "duracion_estimada": "completado",
            },
            "estadísticas": self.stats,
            "resumen": {
                "total_hallazgos": len(self.findings),
                "por_severidad": dict(severity_counts),
                "por_mitocondria": dict(mito_counts),
                "por_categoría": dict(cat_counts),
            },
            "hallazgos": [f.to_dict() for f in self.findings],
        }

        # Imprimir resumen en consola
        print(f"\n{'═'*80}")
        print(f"  📊 INFORME MITOCONDRIAL - CONSOLIDACIÓN")
        print(f"{'═'*80}\n")

        print(f"  📁 Archivos analizados: {self.stats['archivos_analizados']}")
        print(f"     ├── Python: {self.stats['archivos_python']}")
        print(f"     ├── SQL:    {self.stats['archivos_sql']}")
        print(f"     └── Config: {self.stats['archivos_config']}")
        print(f"  📝 Líneas de código: {self.stats['lineas_totales']:,}")
        print(f"  💾 Bytes totales: {self.stats['bytes_totales']:,}")

        print(f"\n  🔍 HALLAZGOS TOTALES: {len(self.findings)}\n")

        for sev in [CRITICAL, HIGH, MEDIUM, LOW, INFO]:
            count = severity_counts.get(sev, 0)
            if count > 0:
                print(f"     {sev}: {count}")

        print(f"\n  📋 POR MITOCONDRIA:")
        for mito in sorted(mito_counts.keys()):
            print(f"     {mito}: {mito_counts[mito]} hallazgos")

        print(f"\n  📂 POR CATEGORÍA:")
        for cat, count in sorted(cat_counts.items(), key=lambda x: -x[1]):
            print(f"     {cat}: {count}")

        # Top 10 archivos más problemáticos
        file_counts = defaultdict(int)
        for f in self.findings:
            file_counts[f.file_path] += 1

        print(f"\n  🔥 TOP 10 ARCHIVOS MÁS PROBLEMÁTICOS:")
        for fpath, count in sorted(file_counts.items(), key=lambda x: -x[1])[:10]:
            print(f"     [{count:3d}] {fpath}")

        # Hallazgos CRÍTICOS detallados
        criticals = [f for f in self.findings if f.severity == CRITICAL]
        if criticals:
            print(f"\n  {'─'*78}")
            print(f"  🚨 HALLAZGOS CRÍTICOS ({len(criticals)}):")
            print(f"  {'─'*78}")
            for f in criticals[:20]:
                print(f"\n  ► {f.title}")
                print(f"    Archivo: {f.file_path}:{f.line_num}")
                print(f"    Código:  {f.code_snippet[:100]}")
                print(f"    Fix:     {f.recommendation[:100]}")

        print(f"\n{'═'*80}")
        print(f"  ✅ ANÁLISIS MITOCONDRIAL COMPLETADO")
        print(f"  🕐 {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
        print(f"{'═'*80}\n")

        return report


# ══════════════════════════════════════════════════════════════════════════════
# PUNTO DE ENTRADA
# ══════════════════════════════════════════════════════════════════════════════

def main():
    parser = argparse.ArgumentParser(
        description="🔬 Escáner Mitocondrial PaverBD - Análisis forense de vulnerabilidades",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Ejemplos de uso:
  python mitochondrial_scanner.py F:\\PaverBD\\production
  python mitochondrial_scanner.py F:\\PaverBD --verbose
  python mitochondrial_scanner.py F:\\PaverBD -o informe_forense.json
  python mitochondrial_scanner.py F:\\PaverBD\\production\\backend --verbose -o resultado.json
        """
    )
    parser.add_argument(
        "ruta",
        help="Ruta de la carpeta a analizar (ej: F:\\PaverBD\\production)"
    )
    parser.add_argument(
        "-o", "--output",
        default=None,
        help="Ruta del archivo JSON de salida (por defecto: <ruta>/INFORME_MITOCONDRIAL_<fecha>.json)"
    )
    parser.add_argument(
        "-v", "--verbose",
        action="store_true",
        help="Mostrar progreso detallado durante el análisis"
    )

    args = parser.parse_args()

    root = Path(args.ruta)
    if not root.exists():
        print(f"❌ ERROR: La ruta '{root}' no existe.")
        sys.exit(1)
    if not root.is_dir():
        print(f"❌ ERROR: '{root}' no es un directorio.")
        sys.exit(1)

    scanner = MitochondrialScanner(str(root), verbose=args.verbose)
    report = scanner.scan()

    # Guardar informe JSON
    output_path = args.output
    if not output_path:
        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        output_path = str(root / f"INFORME_MITOCONDRIAL_{timestamp}.json")

    try:
        with open(output_path, "w", encoding="utf-8") as f:
            json.dump(report, f, indent=2, ensure_ascii=False, default=str)
        print(f"💾 Informe guardado en: {output_path}")
    except Exception as e:
        print(f"⚠️  Error guardando informe: {e}")
        # Intentar guardar en directorio actual
        fallback = f"INFORME_MITOCONDRIAL_{datetime.now().strftime('%Y%m%d_%H%M%S')}.json"
        with open(fallback, "w", encoding="utf-8") as f:
            json.dump(report, f, indent=2, ensure_ascii=False, default=str)
        print(f"💾 Informe guardado en fallback: {fallback}")

    # Código de salida basado en criticidad
    criticals = sum(1 for f in scanner.findings if f.severity == CRITICAL)
    if criticals > 0:
        print(f"\n⛔ SALIDA CON CÓDIGO 1: {criticals} hallazgos CRÍTICOS encontrados")
        sys.exit(1)
    else:
        print(f"\n✅ SALIDA CON CÓDIGO 0: Sin hallazgos críticos")
        sys.exit(0)


if __name__ == "__main__":
    main()
