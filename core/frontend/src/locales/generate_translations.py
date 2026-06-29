#!/usr/bin/env python3
"""
GENERADOR AUTOMÁTICO DE TRADUCCIONES MULTIIDIOMA
Convierte en.json a es.json, ca.json, pt.json
"""

import json
import re
from pathlib import Path

# Diccionario de términos comunes para traducción RÁPIDA
SPANISH_DICT = {
    # Login & Auth
    "Sign in": "Iniciar sesión",
    "Sign up": "Registrarse",
    "Email": "Email",
    "Password": "Contraseña",
    "Login": "Acceso",
    "Logout": "Cerrar sesión",
    "Change password": "Cambiar contraseña",
    "Forgot password": "Olvidé la contraseña",
    "Reset password": "Restablecer contraseña",
    "Enter system": "Acceder al sistema",
    "PaverOS Access": "Acceso a PaverOS",
    "Department": "Departamento",
    "Company": "Empresa",
    "Group": "Grupo",
    "Continue": "Continuar",
    "Dashboard": "Panel",

    # Common UI
    "Save": "Guardar",
    "Cancel": "Cancelar",
    "Delete": "Eliminar",
    "Edit": "Editar",
    "Add": "Agregar",
    "Remove": "Quitar",
    "Confirm": "Confirmar",
    "Close": "Cerrar",
    "Send": "Enviar",
    "Submit": "Enviar",
    "Filter": "Filtrar",
    "Search": "Buscar",
    "Sort": "Ordenar",
    "Clear": "Limpiar",
    "Export": "Exportar",
    "Import": "Importar",
    "Download": "Descargar",
    "Upload": "Cargar",
    "Next": "Siguiente",
    "Previous": "Anterior",
    "First": "Primero",
    "Last": "Último",
    "Today": "Hoy",
    "Yesterday": "Ayer",
    "Tomorrow": "Mañana",

    # Status
    "Active": "Activo",
    "Inactive": "Inactivo",
    "Pending": "Pendiente",
    "Approved": "Aprobado",
    "Rejected": "Rechazado",
    "Draft": "Borrador",
    "Open": "Abierto",
    "Closed": "Cerrado",
    "Complete": "Completado",
    "In Progress": "En progreso",
    "On Hold": "En espera",
    "Urgent": "Urgente",
    "Critical": "Crítico",
    "Warning": "Advertencia",
    "Error": "Error",
    "Success": "Éxito",

    # Operations
    "Production": "Producción",
    "Quality": "Calidad",
    "Maintenance": "Mantenimiento",
    "Machine": "Máquina",
    "Die": "Troquel",
    "Component": "Componente",
    "Part": "Pieza",
    "Assembly": "Ensamble",
    "Order": "Orden",
    "Work Order": "Orden de Trabajo",
    "PO": "Orden de Compra",
    "Invoice": "Factura",
    "Delivery": "Entrega",
    "Stock": "Stock",
    "Inventory": "Inventario",

    # Dates & Time
    "Date": "Fecha",
    "Time": "Hora",
    "Duration": "Duración",
    "Deadline": "Plazo",
    "Start": "Inicio",
    "End": "Fin",
    "Schedule": "Programar",
    "Calendar": "Calendario",
    "Week": "Semana",
    "Month": "Mes",
    "Year": "Año",
    "Day": "Día",
    "Hour": "Hora",
    "Minute": "Minuto",

    # Common Messages
    "Loading": "Cargando",
    "No data": "Sin datos",
    "No results": "Sin resultados",
    "No items": "Sin elementos",
    "Empty": "Vacío",
    "Created": "Creado",
    "Updated": "Actualizado",
    "Deleted": "Eliminado",
    "Saved": "Guardado",
    "Error occurred": "Error ocurrido",
    "Please try again": "Intenta de nuevo",

    # Dashboard
    "Dashboard": "Panel",
    "My": "Mi",
    "My Actions": "Mis Acciones",
    "Pending Actions": "Acciones Pendientes",
    "Recent": "Reciente",
    "Summary": "Resumen",
    "Total": "Total",
    "Count": "Cantidad",
}

CATALAN_DICT = {
    "Sign in": "Iniciar sessió",
    "Sign up": "Registrar-se",
    "Email": "Email",
    "Password": "Contrasenya",
    "Login": "Accés",
    "Logout": "Tancar sessió",
    "Change password": "Canviar contrasenya",
    "Forgot password": "He oblidat la contrasenya",
    "Reset password": "Restablir contrasenya",
    "Enter system": "Accedir al sistema",
    "PaverOS Access": "Accés a PaverOS",
    "Department": "Departament",
    "Company": "Empresa",
    "Group": "Grup",
    "Continue": "Continuar",
    "Dashboard": "Tauler",
    "Save": "Guardar",
    "Cancel": "Cancel·lar",
    "Delete": "Eliminar",
    "Edit": "Editar",
    "Add": "Afegir",
    "Remove": "Treure",
    "Confirm": "Confirmar",
    "Close": "Tancar",
    "Send": "Enviar",
    "Submit": "Enviar",
    "Filter": "Filtrar",
    "Search": "Cercar",
    "Sort": "Ordenar",
    "Clear": "Netejar",
    "Production": "Producció",
    "Quality": "Qualitat",
    "Maintenance": "Manteniment",
    "Machine": "Màquina",
    "Die": "Troquell",
    "Component": "Component",
    "Part": "Peça",
    "Active": "Actiu",
    "Inactive": "Inactiu",
    "Pending": "Pendent",
    "Approved": "Aprovat",
}

PORTUGUESE_DICT = {
    "Sign in": "Entrar",
    "Sign up": "Registrar",
    "Email": "Email",
    "Password": "Senha",
    "Login": "Acesso",
    "Logout": "Sair",
    "Change password": "Alterar senha",
    "Forgot password": "Esqueci minha senha",
    "Reset password": "Redefinir senha",
    "Enter system": "Acessar sistema",
    "PaverOS Access": "Acesso ao PaverOS",
    "Department": "Departamento",
    "Company": "Empresa",
    "Group": "Grupo",
    "Continue": "Continuar",
    "Dashboard": "Painel",
    "Save": "Salvar",
    "Cancel": "Cancelar",
    "Delete": "Excluir",
    "Edit": "Editar",
    "Add": "Adicionar",
    "Remove": "Remover",
    "Confirm": "Confirmar",
    "Close": "Fechar",
    "Send": "Enviar",
    "Submit": "Enviar",
    "Filter": "Filtrar",
    "Search": "Procurar",
    "Sort": "Ordenar",
    "Clear": "Limpar",
    "Production": "Produção",
    "Quality": "Qualidade",
    "Maintenance": "Manutenção",
    "Machine": "Máquina",
    "Die": "Estampo",
    "Component": "Componente",
    "Part": "Peça",
    "Active": "Ativo",
    "Inactive": "Inativo",
    "Pending": "Pendente",
    "Approved": "Aprovado",
}

def smart_translate(text, language):
    """Traduce texto usando diccionario + heurísticas"""
    if not text:
        return text

    # Buscar coincidencia exacta
    if language == 'es':
        if text in SPANISH_DICT:
            return SPANISH_DICT[text]
    elif language == 'ca':
        if text in CATALAN_DICT:
            return CATALAN_DICT[text]
    elif language == 'pt':
        if text in PORTUGUESE_DICT:
            return PORTUGUESE_DICT[text]

    # Si no encuentra coincidencia exacta, devuelve el original
    # En producción, aquí usarías una API de traducción
    return text

def translate_json(en_data, language):
    """Traduce recursivamente un JSON completo"""
    if isinstance(en_data, dict):
        result = {}
        for key, value in en_data.items():
            if isinstance(value, dict):
                result[key] = translate_json(value, language)
            elif isinstance(value, str):
                result[key] = smart_translate(value, language)
            else:
                result[key] = value
        return result
    return en_data

def main():
    locales_dir = Path(__file__).parent
    en_file = locales_dir / "en.json"

    print("📖 Leyendo en.json...")
    with open(en_file, 'r', encoding='utf-8') as f:
        en_data = json.load(f)

    # Generar traducciones
    print("🌍 Generando traducciones...")

    es_data = translate_json(en_data, 'es')
    ca_data = translate_json(en_data, 'ca')
    pt_data = translate_json(en_data, 'pt')

    # Guardar archivos traducidos
    for lang, data, filename in [
        ('ES', es_data, 'es_TRADUCCION_AUTO.json'),
        ('CA', ca_data, 'ca_TRADUCCION_AUTO.json'),
        ('PT', pt_data, 'pt_TRADUCCION_AUTO.json'),
    ]:
        output_file = locales_dir / filename
        print(f"  ✍️  {lang}: {filename}...")
        with open(output_file, 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, indent=2)

    print("\n✅ TRADUCCIONES GENERADAS")
    print(f"   📄 es_TRADUCCION_AUTO.json ({len(es_data)} categorías)")
    print(f"   📄 ca_TRADUCCION_AUTO.json ({len(ca_data)} categorías)")
    print(f"   📄 pt_TRADUCCION_AUTO.json ({len(pt_data)} categorías)")
    print("\n⚠️  Nota: Estas son traducciones automáticas. Revisa manualmente antes de producción.")

if __name__ == "__main__":
    main()
