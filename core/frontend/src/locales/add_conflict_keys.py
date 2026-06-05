#!/usr/bin/env python3
"""
Script para agregar keys i18n de conflict a todos los idiomas
"""
import json
import os

base_dir = os.path.dirname(os.path.abspath(__file__))

# Keys a agregar
conflict_keys = {
    "es": {
        "title": "Conflicto de edición",
        "message": "Otro usuario modificó este registro mientras lo editabas. Se recargará la información actualizada.",
        "reload_button": "Recargar",
        "detail_table": "Tabla afectada:",
        "detail_id": "ID:",
        "cancel_button": "Cancelar"
    },
    "en": {
        "title": "Edit conflict",
        "message": "Another user modified this record while you were editing it. The updated information will be reloaded.",
        "reload_button": "Reload",
        "detail_table": "Affected table:",
        "detail_id": "ID:",
        "cancel_button": "Cancel"
    },
    "ca": {
        "title": "Conflicte d'edició",
        "message": "Un altre usuari ha modificat aquest registre mentre el editaves. Es recarregarà la informació actualitzada.",
        "reload_button": "Recarrega",
        "detail_table": "Taula afectada:",
        "detail_id": "ID:",
        "cancel_button": "Cancel·lar"
    },
    "pt": {
        "title": "Conflito de edição",
        "message": "Outro usuário modificou este registro enquanto você o editava. A informação atualizada será recarregada.",
        "reload_button": "Recarregar",
        "detail_table": "Tabela afetada:",
        "detail_id": "ID:",
        "cancel_button": "Cancelar"
    }
}

for lang, keys in conflict_keys.items():
    file_path = os.path.join(base_dir, f"{lang}.json")

    # Leer el archivo actual
    try:
        with open(file_path, 'r', encoding='utf-8') as f:
            data = json.load(f)
    except (json.JSONDecodeError, FileNotFoundError):
        print(f"Error al leer {file_path}, creando nuevo...")
        data = {}

    # Agregar/actualizar keys
    if "conflict" not in data:
        data["conflict"] = {}

    data["conflict"].update(keys)

    # Escribir actualización
    with open(file_path, 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=2)

    print(f"Actualizado {lang}.json")

print("Completado!")
