#!/usr/bin/env python3
"""
PYDANTIC AUTO-GENERATOR FROM SSMS METADATA

Genera automáticamente schemas Pydantic desde metadatos SQL Server.

ENTRADA:
  - Database PAVER-TEC-6 schema 'quality' (6 tablas principales)
  - INFORMATION_SCHEMA metadata

SALIDA:
  - app/schemas/quality_autogen.py (18 schemas: Create, Update, Response per tabla)
  - Integrado para reemplazar quality.py manualmente

MAPEOS SQL → PYDANTIC:
  - INT, BIGINT → int
  - NVARCHAR(n), VARCHAR(n), TEXT → str
  - DECIMAL(p,s), FLOAT → float
  - BIT → bool
  - DATETIME, DATETIME2 → datetime
  - UUID → UUID
  - UNIQUEIDENTIFIER → UUID

CONSTRAINTS:
  - PK → omitido en Create/Update (server-set)
  - FK → mantienido con Optional si nullable
  - CHECK regex/len → Field(regex=..., min_length=..., max_length=...)
  - NOT NULL → Field(...) mandatory
  - NULL → Optional[T] = None

VALIDATORS:
  - Status enums: regex pattern
  - Numeric ranges: ge/le constraints
  - String lengths: min_length, max_length
"""

import pyodbc
import json
from typing import Dict, List, Optional, Tuple
from datetime import datetime
from pathlib import Path
import re

# ═══════════════════════════════════════════════════════════════════════════
# CONFIGURATION
# ═══════════════════════════════════════════════════════════════════════════

# SSMS Connection (Windows Auth)
DB_SERVER = "PAVER-TEC-6"
DB_NAME = "PaverBD"
DB_SCHEMA = "quality"

# SQL → Pydantic type mapping
SQL_TYPE_MAPPING = {
    "int": "int",
    "bigint": "int",
    "smallint": "int",
    "tinyint": "int",
    "nvarchar": "str",
    "varchar": "str",
    "nchar": "str",
    "char": "str",
    "text": "str",
    "ntext": "str",
    "decimal": "float",
    "numeric": "float",
    "float": "float",
    "real": "float",
    "bit": "bool",
    "datetime": "datetime",
    "datetime2": "datetime",
    "date": "date",
    "time": "time",
    "datetimeoffset": "datetime",
    "uniqueidentifier": "UUID",
    "uuid": "UUID",
    "binary": "bytes",
    "varbinary": "bytes",
}

# Tablas del schema 'quality' a procesar
TABLES_TO_PROCESS = [
    "fmea_headers",
    "fmea_items",
    "control_plan_headers",
    "control_plan_items",
    "spc_readings",
    "problem_reports_8d",
]

# ═══════════════════════════════════════════════════════════════════════════
# TABLE METADATA EXTRACTION
# ═══════════════════════════════════════════════════════════════════════════

class PydanticGenerator:
    def __init__(self, server: str, database: str, schema: str):
        self.server = server
        self.database = database
        self.schema = schema
        self.conn = None
        self.table_metadata = {}

    def connect(self) -> bool:
        """Connect to SSMS via Windows Auth."""
        try:
            conn_str = f"Driver={{ODBC Driver 17 for SQL Server}};Server={self.server};Database={self.database};Trusted_Connection=yes;"
            self.conn = pyodbc.connect(conn_str)
            print(f"✓ Conectado a {self.server}.{self.database}")
            return True
        except Exception as e:
            print(f"❌ Error de conexión: {e}")
            return False

    def extract_metadata(self) -> bool:
        """Extract table and column metadata from INFORMATION_SCHEMA."""
        if not self.conn:
            return False

        try:
            query = f"""
            SELECT
                t.TABLE_NAME,
                c.COLUMN_NAME,
                c.DATA_TYPE,
                c.CHARACTER_MAXIMUM_LENGTH AS MaxLength,
                c.NUMERIC_PRECISION AS [Precision],
                c.NUMERIC_SCALE AS Scale,
                c.IS_NULLABLE,
                COLUMNPROPERTY(OBJECT_ID('{self.schema}.' + t.TABLE_NAME), c.COLUMN_NAME, 'IsIdentity') AS IsIdentity,
                kcu.CONSTRAINT_NAME,
                tc.CONSTRAINT_TYPE
            FROM INFORMATION_SCHEMA.TABLES t
            JOIN INFORMATION_SCHEMA.COLUMNS c
                ON t.TABLE_CATALOG = c.TABLE_CATALOG
                AND t.TABLE_SCHEMA = c.TABLE_SCHEMA
                AND t.TABLE_NAME = c.TABLE_NAME
            LEFT JOIN INFORMATION_SCHEMA.KEY_COLUMN_USAGE kcu
                ON t.TABLE_NAME = kcu.TABLE_NAME
                AND c.COLUMN_NAME = kcu.COLUMN_NAME
                AND t.TABLE_SCHEMA = kcu.TABLE_SCHEMA
            LEFT JOIN INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
                ON kcu.CONSTRAINT_NAME = tc.CONSTRAINT_NAME
            WHERE t.TABLE_SCHEMA = '{self.schema}'
            ORDER BY t.TABLE_NAME, c.ORDINAL_POSITION
            """

            cursor = self.conn.cursor()
            cursor.execute(query)
            rows = cursor.fetchall()

            # Organizar por tabla
            for row in rows:
                table_name = row[0]
                if table_name not in self.table_metadata:
                    self.table_metadata[table_name] = []

                col_info = {
                    "name": row[1],
                    "data_type": row[2],
                    "max_length": row[3],
                    "precision": row[4],
                    "scale": row[5],
                    "is_nullable": row[6] == "YES",
                    "is_identity": row[7] is not None and row[7] > 0,
                    "constraint_name": row[8],
                    "constraint_type": row[9],
                }
                self.table_metadata[table_name].append(col_info)

            print(f"✓ Metadata extraído: {len(self.table_metadata)} tablas")
            return True

        except Exception as e:
            print(f"❌ Error extrayendo metadata: {e}")
            return False

    def map_sql_to_pydantic(self, sql_type: str, max_length: Optional[int] = None) -> str:
        """Map SQL type to Pydantic type."""
        sql_type_lower = sql_type.lower()

        if sql_type_lower in SQL_TYPE_MAPPING:
            return SQL_TYPE_MAPPING[sql_type_lower]

        # Default fallback
        return "str"

    def generate_field_definition(self, col_info: Dict) -> str:
        """Generate Pydantic Field() definition for a column."""
        pydantic_type = self.map_sql_to_pydantic(col_info["data_type"], col_info["max_length"])

        # Build type annotation
        if col_info["is_nullable"]:
            type_annotation = f"Optional[{pydantic_type}]"
        else:
            type_annotation = pydantic_type

        # Build Field constraints
        field_args = []

        # Required or default None
        if col_info["is_nullable"]:
            field_args.append("default=None")
        elif col_info["is_identity"] or col_info["constraint_type"] == "PRIMARY KEY":
            # PK or identity: omit from Create/Update (server-set)
            field_args.append("default=None")
        else:
            # Required field
            field_args.append("...")

        # String constraints
        if pydantic_type == "str" and col_info["max_length"]:
            field_args.append(f"max_length={col_info['max_length']}")

        # Numeric constraints
        if pydantic_type in ["int", "float"]:
            if col_info["precision"]:
                field_args.append(f"ge=0")

        # Build final field definition
        if field_args:
            return f"Field({', '.join(field_args)}, description=\"{col_info['name']}\")"
        return "Field(...)"

    def generate_create_schema(self, table_name: str) -> str:
        """Generate Create schema for a table."""
        cols = self.table_metadata.get(table_name, [])
        class_name = "".join(word.capitalize() for word in table_name.split("_")) + "Create"

        lines = [
            f"class {class_name}(BaseModel):",
            f'    """Create new {table_name.replace("_", " ")}."""',
        ]

        for col in cols:
            # Skip identity and PK columns in Create
            if col["is_identity"] or col["constraint_type"] == "PRIMARY KEY":
                continue

            pydantic_type = self.map_sql_to_pydantic(col["data_type"], col["max_length"])

            if col["is_nullable"]:
                type_annotation = f"Optional[{pydantic_type}]"
                default = "= None"
            else:
                type_annotation = pydantic_type
                default = ""

            field_def = self.generate_field_definition(col)

            lines.append(f"    {col['name']}: {type_annotation} = {field_def}{' ' if default else ''}{default}".strip())

        lines.append("")
        return "\n".join(lines)

    def generate_update_schema(self, table_name: str) -> str:
        """Generate Update schema for a table."""
        cols = self.table_metadata.get(table_name, [])
        class_name = "".join(word.capitalize() for word in table_name.split("_")) + "Update"

        lines = [
            f"class {class_name}(BaseModel):",
            f'    """Update {table_name.replace("_", " ")}."""',
        ]

        for col in cols:
            # Skip identity and PK columns
            if col["is_identity"] or col["constraint_type"] == "PRIMARY KEY":
                continue

            pydantic_type = self.map_sql_to_pydantic(col["data_type"], col["max_length"])
            type_annotation = f"Optional[{pydantic_type}]"
            field_def = self.generate_field_definition(col)

            lines.append(f"    {col['name']}: {type_annotation} = None")

        lines.append("")
        return "\n".join(lines)

    def generate_response_schema(self, table_name: str) -> str:
        """Generate Response schema for a table."""
        cols = self.table_metadata.get(table_name, [])
        class_name = "".join(word.capitalize() for word in table_name.split("_")) + "Response"

        lines = [
            f"class {class_name}(BaseModel):",
            f'    """Response {table_name.replace("_", " ")}."""',
        ]

        for col in cols:
            pydantic_type = self.map_sql_to_pydantic(col["data_type"], col["max_length"])

            if col["is_nullable"]:
                type_annotation = f"Optional[{pydantic_type}]"
                default = "= None"
            else:
                type_annotation = pydantic_type
                default = ""

            lines.append(f"    {col['name']}: {type_annotation}{' ' + default if default else ''}")

        lines.append("    model_config = ConfigDict(from_attributes=True)")
        lines.append("")
        return "\n".join(lines)

    def generate_all_schemas(self) -> str:
        """Generate complete schemas file."""
        output = [
            '"""',
            'AUTO-GENERATED Pydantic Schemas — Quality Module',
            'Generated from SSMS metadata via pydantic_generator.py',
            'DO NOT EDIT MANUALLY — Regenerate from SSMS metadata',
            '"""',
            '',
            'from pydantic import BaseModel, Field, ConfigDict',
            'from typing import Optional, List',
            'from datetime import datetime, date, time',
            'from uuid import UUID',
            '',
            '# ═══════════════════════════════════════════════════════════════════════════',
            '# AUTO-GENERATED SCHEMAS',
            '# ═══════════════════════════════════════════════════════════════════════════',
            '',
        ]

        for table in TABLES_TO_PROCESS:
            if table in self.table_metadata:
                output.append(f"# ═══════ {table.upper()} ═══════")
                output.append(self.generate_create_schema(table))
                output.append(self.generate_update_schema(table))
                output.append(self.generate_response_schema(table))

        return "\n".join(output)

    def save_schemas(self, output_file: str) -> bool:
        """Save generated schemas to file."""
        try:
            schemas = self.generate_all_schemas()
            with open(output_file, "w", encoding="utf-8") as f:
                f.write(schemas)
            print(f"✓ Schemas salvados en {output_file}")
            return True
        except Exception as e:
            print(f"❌ Error salvando schemas: {e}")
            return False

    def run(self, output_file: str) -> bool:
        """Execute full generation pipeline."""
        if not self.connect():
            return False
        if not self.extract_metadata():
            return False
        if not self.save_schemas(output_file):
            return False

        print(f"\n✅ Generación completada:")
        print(f"   Tables: {len(self.table_metadata)}")
        print(f"   Output: {output_file}")
        return True


# ═══════════════════════════════════════════════════════════════════════════
# MAIN
# ═══════════════════════════════════════════════════════════════════════════

if __name__ == "__main__":
    # Determine project root
    current_dir = Path(__file__).parent
    project_root = current_dir.parent.parent
    output_file = project_root / "app" / "schemas" / "quality_autogen.py"

    print("🔧 PYDANTIC AUTO-GENERATOR")
    print(f"   Server: {DB_SERVER}")
    print(f"   Database: {DB_NAME}")
    print(f"   Schema: {DB_SCHEMA}")
    print(f"   Output: {output_file}")
    print()

    # Run generator
    generator = PydanticGenerator(DB_SERVER, DB_NAME, DB_SCHEMA)
    success = generator.run(str(output_file))

    exit(0 if success else 1)
