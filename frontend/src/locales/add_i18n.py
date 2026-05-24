import json

data_es = {"ragPermissions": {"title": "Permisos RAG", "subtitle": "Gestiona que temas puede consultar cada usuario via asistente IA", "saving": "Guardando...", "saveChanges": "Guardar Cambios", "selectUser": "Seleccionar Usuario", "loadingUsers": "Cargando usuarios...", "searchPlaceholder": "Buscar por nombre, Código o email...", "noResults": "Sin resultados", "loadingPermissions": "Cargando permisos...", "ragTopics": "Temas RAG", "public": "Público", "restricted": "Restringido", "infoPublic": "Los temas públicos son accesibles para todos los usuarios y no se pueden desactivar.", "infoRestricted": "Los temas restringidos requieren permiso explícito del administrador.", "emptyStateText": "Elige un usuario del selector para ver y gestionar sus permisos de consulta IA (RAG)."}}

with open("es.json", "r", encoding="utf-8") as f:
    es = json.load(f)
es.update(data_es)
with open("es.json", "w", encoding="utf-8") as f:
    json.dump(es, f, ensure_ascii=False, indent=2)

print("Updated successfully")
