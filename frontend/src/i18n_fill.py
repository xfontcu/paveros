"""Fill missing i18n keys in es.json from TSX t() calls"""
import json, re, os

LOCALES_DIR = 'locales'

# Load es.json
with open(f'{LOCALES_DIR}/es.json', 'r', encoding='utf-8') as f:
    es = json.load(f)

# Read all TSX files
pages_dir = 'pages'
key_context = {}

for root, dirs, files in os.walk(pages_dir):
    for fname in files:
        if not fname.endswith('.tsx'):
            continue
        fpath = os.path.join(root, fname)
        with open(fpath, 'r', encoding='utf-8') as f:
            content = f.read()

        # t('key', 'fallback')
        for m in re.finditer(r"t\('([a-zA-Z][a-zA-Z0-9]*\.[a-zA-Z][a-zA-Z0-9]*)',\s*'([^']*)'\)", content):
            key_context[m.group(1)] = m.group(2)

        # t('key') alone
        for m in re.finditer(r"t\('([a-zA-Z][a-zA-Z0-9]*\.[a-zA-Z][a-zA-Z0-9]*)'\)", content):
            key = m.group(1)
            if key not in key_context:
                key_context[key] = None

# Also scan components dir
for root, dirs, files in os.walk('components'):
    for fname in files:
        if not fname.endswith('.tsx'):
            continue
        fpath = os.path.join(root, fname)
        with open(fpath, 'r', encoding='utf-8') as f:
            content = f.read()
        for m in re.finditer(r"t\('([a-zA-Z][a-zA-Z0-9]*\.[a-zA-Z][a-zA-Z0-9]*)',\s*'([^']*)'\)", content):
            key_context[m.group(1)] = m.group(2)
        for m in re.finditer(r"t\('([a-zA-Z][a-zA-Z0-9]*\.[a-zA-Z][a-zA-Z0-9]*)'\)", content):
            key = m.group(1)
            if key not in key_context:
                key_context[key] = None

# Flatten existing
existing = set()
def flatten(obj, prefix=''):
    for k, v in obj.items():
        key = f'{prefix}.{k}' if prefix else k
        if isinstance(v, dict):
            flatten(v, key)
        else:
            existing.add(key)
flatten(es)

# Common translations for key parts
COMMON = {
    'title': 'Titulo', 'subtitle': 'Subtitulo', 'loading': 'Cargando...',
    'noData': 'Sin datos', 'empty': 'Sin resultados', 'search': 'Buscar',
    'searchPlaceholder': 'Buscar...', 'filters': 'Filtros', 'clearFilters': 'Limpiar filtros',
    'all': 'Todos', 'allStatuses': 'Todos los estados', 'allTypes': 'Todos los tipos',
    'allPriorities': 'Todas las prioridades', 'cancel': 'Cancelar', 'save': 'Guardar',
    'create': 'Crear', 'edit': 'Editar', 'delete': 'Eliminar', 'close': 'Cerrar',
    'back': 'Volver', 'next': 'Siguiente', 'previous': 'Anterior', 'refresh': 'Actualizar',
    'retry': 'Reintentar', 'status': 'Estado', 'priority': 'Prioridad', 'type': 'Tipo',
    'name': 'Nombre', 'description': 'Descripcion', 'notes': 'Notas', 'date': 'Fecha',
    'actions': 'Acciones', 'total': 'Total', 'active': 'Activo', 'inactive': 'Inactivo',
    'pending': 'Pendiente', 'completed': 'Completado', 'approved': 'Aprobado',
    'rejected': 'Rechazado', 'draft': 'Borrador', 'inProgress': 'En curso',
    'critical': 'Critico', 'high': 'Alta', 'medium': 'Media', 'low': 'Baja',
    'die': 'Troquel', 'machine': 'Maquina', 'operator': 'Operario', 'customer': 'Cliente',
    'supplier': 'Proveedor', 'material': 'Material', 'quantity': 'Cantidad',
    'cost': 'Coste', 'price': 'Precio', 'category': 'Categoria', 'code': 'Codigo',
    'version': 'Version', 'created': 'Creado', 'updated': 'Actualizado',
    'startDate': 'Fecha inicio', 'endDate': 'Fecha fin', 'deadline': 'Fecha limite',
    'saving': 'Guardando...', 'creating': 'Creando...', 'deleting': 'Eliminando...',
    'exportError': 'Error al exportar', 'createError': 'Error al crear',
    'noResults': 'Sin resultados', 'noItems': 'Sin elementos',
    'confirm': 'Confirmar', 'yes': 'Si', 'no': 'No',
    'page': 'Pagina', 'records': 'registros', 'items': 'elementos',
    'severity': 'Severidad', 'weight': 'Peso', 'location': 'Ubicacion',
    'responsible': 'Responsable', 'assigned': 'Asignado', 'order': 'Pedido',
    'invoice': 'Factura', 'product': 'Producto', 'component': 'Componente',
    'batch': 'Lote', 'position': 'Posicion', 'reference': 'Referencia',
    'notFound': 'No encontrado', 'error': 'Error', 'success': 'Exito',
    'noAlerts': 'Sin alertas', 'noPending': 'Sin pendientes',
    'totalCost': 'Coste total', 'estimatedCost': 'Coste estimado',
    'allCategories': 'Todas las categorias', 'allMachines': 'Todas las maquinas',
    'details': 'Detalles', 'general': 'General', 'info': 'Informacion',
    'documents': 'Documentos', 'history': 'Historial', 'timeline': 'Timeline',
    'settings': 'Configuracion', 'configuration': 'Configuracion',
    'tabGeneral': 'General', 'tabDocuments': 'Documentos', 'tabHistory': 'Historial',
    'newEntry': 'Nueva entrada', 'newItem': 'Nuevo elemento',
    'register': 'Registrar', 'registering': 'Registrando...',
    'validate': 'Validar', 'validated': 'Validado', 'notValidated': 'No validado',
    'execute': 'Ejecutar', 'executing': 'Ejecutando...',
    'apply': 'Aplicar', 'applying': 'Aplicando...',
    'duplicate': 'Duplicar', 'import': 'Importar', 'export': 'Exportar',
    'noOrders': 'Sin pedidos', 'noRecords': 'Sin registros',
    'noTemplates': 'Sin plantillas', 'noScenarios': 'Sin escenarios',
    'noInspections': 'Sin inspecciones', 'noComponents': 'Sin componentes',
    'noPhases': 'Sin fases', 'noSessions': 'Sin sesiones',
    'noMeetings': 'Sin reuniones', 'noPredictions': 'Sin predicciones',
    'noShipments': 'Sin envios', 'noInvoices': 'Sin facturas',
    'noExpeditions': 'Sin expediciones', 'noCertificates': 'Sin certificados',
    'noEpis': 'Sin EPIs', 'noScans': 'Sin escaneos',
    'noHandovers': 'Sin relevos', 'noForecasts': 'Sin pronosticos',
    'noContainers': 'Sin contenedores', 'noPickingOrders': 'Sin ordenes de picking',
    'allSeverities': 'Todas las severidades',
}

def camel_to_readable(key_part):
    if key_part in COMMON:
        return COMMON[key_part]
    # Split camelCase
    words = re.sub(r'([A-Z])', r' \1', key_part).strip().split()
    return ' '.join(w.capitalize() if i == 0 else w.lower() for i, w in enumerate(words))

# Add missing
added = 0
for key in sorted(key_context.keys()):
    if key in existing:
        continue

    parts = key.split('.', 1)
    ns = parts[0]
    kname = parts[1] if len(parts) > 1 else parts[0]

    value = key_context[key]
    if value is None:
        value = camel_to_readable(kname)

    if ns not in es:
        es[ns] = {}

    es[ns][kname] = value
    added += 1

# Sort
es = dict(sorted(es.items()))
for ns in es:
    if isinstance(es[ns], dict):
        es[ns] = dict(sorted(es[ns].items()))

# Write es.json
with open(f'{LOCALES_DIR}/es.json', 'w', encoding='utf-8') as f:
    json.dump(es, f, ensure_ascii=False, indent=2)

# Copy to other locales (same values for now, can be translated later)
for lang in ['en', 'ca', 'pt']:
    lpath = f'{LOCALES_DIR}/{lang}.json'
    with open(lpath, 'r', encoding='utf-8') as f:
        lang_data = json.load(f)

    lang_added = 0
    for key in sorted(key_context.keys()):
        parts = key.split('.', 1)
        ns = parts[0]
        kname = parts[1] if len(parts) > 1 else parts[0]

        if ns not in lang_data:
            lang_data[ns] = {}
        if kname not in lang_data[ns]:
            lang_data[ns][kname] = es[ns][kname]  # Use Spanish as fallback
            lang_added += 1

    lang_data = dict(sorted(lang_data.items()))
    for ns in lang_data:
        if isinstance(lang_data[ns], dict):
            lang_data[ns] = dict(sorted(lang_data[ns].items()))

    with open(lpath, 'w', encoding='utf-8') as f:
        json.dump(lang_data, f, ensure_ascii=False, indent=2)

    print(f'{lang}.json: added {lang_added} keys')

print(f'es.json: added {added} keys')
print(f'Total namespaces: {len(es)}')
