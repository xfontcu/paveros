"""
Automatic i18n replacement for PaverBD TSX files.
Finds hardcoded Spanish strings and replaces them with t() calls.
"""
import json, re, os, sys

PAGES_DIR = 'pages'
LOCALES_DIR = 'locales'

# Load existing translations
with open(f'{LOCALES_DIR}/es.json', 'r', encoding='utf-8') as f:
    es_data = json.load(f)

def file_to_namespace(fname):
    """Convert filename to camelCase namespace"""
    name = fname.replace('.tsx', '')
    # Already camelCase mostly, just lowercase first letter
    return name[0].lower() + name[1:]

def make_key(text):
    """Convert Spanish text to a camelCase key"""
    # Remove special chars, keep alphanumeric and spaces
    clean = re.sub(r'[^a-zA-ZáéíóúñÁÉÍÓÚÑü0-9\s]', '', text.strip())
    words = clean.split()
    if not words:
        return None
    # camelCase: first word lowercase, rest capitalized
    result = words[0].lower()
    for w in words[1:]:
        result += w.capitalize()
    # Remove accents for key
    accent_map = {'á':'a','é':'e','í':'i','ó':'o','ú':'u','ñ':'n','ü':'u',
                  'Á':'A','É':'E','Í':'I','Ó':'O','Ú':'U','Ñ':'N'}
    for a, b in accent_map.items():
        result = result.replace(a, b)
    # Limit length
    if len(result) > 40:
        result = result[:40]
    return result

# Patterns to match Spanish strings in JSX
# 1. JSX text: >Spanish text<
# 2. String attributes: label="Spanish", placeholder="Spanish"
# 3. String literals in arrays/objects: 'Spanish text' or "Spanish text"

# Spanish detection: contains common Spanish words or accented chars
SPANISH_INDICATORS = re.compile(
    r'[áéíóúñÁÉÍÓÚÑ]|'
    r'\b(Nombre|Descripción|Guardar|Cancelar|Eliminar|Crear|Editar|Estado|'
    r'Fecha|Total|Detalles|Configuración|Historial|Pendiente|Activo|'
    r'Cargando|Buscar|Filtrar|Exportar|Importar|Añadir|Nuevo|Nueva|'
    r'Informe|Resultado|Error|Sin |Todos|Todas|Seleccionar|Confirmar|'
    r'Acciones|Resumen|Período|Observaciones|Cantidad|Proveedor|'
    r'Cliente|Referencia|Código|Precio|Coste|Factura|Pedido|'
    r'Orden|Lote|Material|Máquina|Operario|Turno|Departamento|'
    r'Empresa|Categoría|Versión|Tipo|Notas|Ubicación|Nivel|'
    r'Peso|Dureza|Recubrimiento|Longitud|Tolerancia|Inspección|'
    r'Certificado|Prioridad|Urgente|Crítico|Obligatorio|Opcional|'
    r'Borrador|Completado|Aprobado|Rechazado|Cerrado|Abierto|'
    r'Enviado|Recibido|Procesando|Generando|Guardando|Eliminando)\b',
    re.IGNORECASE
)

def is_spanish(text):
    """Check if text looks like Spanish content"""
    if len(text.strip()) < 2:
        return False
    # Skip if it looks like code/technical
    if re.match(r'^[a-z_]+$', text) or re.match(r'^[A-Z_]+$', text):
        return False
    if text.startswith('/') or text.startswith('http') or text.startswith('0x'):
        return False
    if re.match(r'^#[0-9a-fA-F]+$', text):
        return False
    return bool(SPANISH_INDICATORS.search(text))

def process_file(fpath, ns):
    """Process a TSX file and replace Spanish strings with t() calls"""
    with open(fpath, 'r', encoding='utf-8') as f:
        content = f.read()

    original = content
    new_keys = {}
    replacements = 0

    # Pattern 1: JSX text content between tags: >Spanish text<
    def replace_jsx_text(m):
        nonlocal replacements
        text = m.group(1).strip()
        if not is_spanish(text) or len(text) < 3:
            return m.group(0)
        # Skip if already has t() or {
        if '{' in text or 't(' in text:
            return m.group(0)
        key = make_key(text)
        if not key:
            return m.group(0)
        full_key = f'{ns}.{key}'
        new_keys[key] = text
        replacements += 1
        return f'>{{{t_call(full_key)}}}<'

    def t_call(key):
        return f"t('{key}')"

    # Pattern 2: String attributes with Spanish text
    # label="Spanish" or placeholder="Spanish" etc
    ATTR_PATTERN = re.compile(
        r'((?:label|placeholder|title|alt|aria-label)\s*=\s*)"([^"]{3,})"'
    )

    def replace_attr(m):
        nonlocal replacements
        prefix = m.group(1)
        text = m.group(2)
        if not is_spanish(text):
            return m.group(0)
        if 't(' in text or '{' in text:
            return m.group(0)
        key = make_key(text)
        if not key:
            return m.group(0)
        full_key = f'{ns}.{key}'
        new_keys[key] = text
        replacements += 1
        return f'{prefix}{{{t_call(full_key)}}}'

    content = ATTR_PATTERN.sub(replace_attr, content)

    # Pattern 3: Object/array label values: label: 'Spanish text'
    LABEL_PATTERN = re.compile(
        r"(label:\s*)'([^']{3,})'"
    )

    def replace_label(m):
        nonlocal replacements
        prefix = m.group(1)
        text = m.group(2)
        if not is_spanish(text):
            return m.group(0)
        key = make_key(text)
        if not key:
            return m.group(0)
        full_key = f'{ns}.{key}'
        new_keys[key] = text
        replacements += 1
        return f"{prefix}{t_call(full_key)}"

    content = LABEL_PATTERN.sub(replace_label, content)

    # Pattern 4: Object label with double quotes: label: "Spanish text"
    LABEL_DQ_PATTERN = re.compile(
        r'(label:\s*)"([^"]{3,})"'
    )
    content = LABEL_DQ_PATTERN.sub(replace_label, content)

    if replacements > 0 and content != original:
        with open(fpath, 'w', encoding='utf-8') as f:
            f.write(content)

    return new_keys, replacements

# Process all files
total_replacements = 0
total_keys = 0
all_new_keys = {}

files = []
for root, dirs, fnames in os.walk(PAGES_DIR):
    for fname in fnames:
        if fname.endswith('.tsx'):
            files.append((os.path.join(root, fname), fname))

for fpath, fname in sorted(files):
    ns = file_to_namespace(fname)
    new_keys, replacements = process_file(fpath, ns)

    if replacements > 0:
        print(f'  {fname}: {replacements} replacements, {len(new_keys)} new keys')
        total_replacements += replacements
        total_keys += len(new_keys)

        # Add to es.json
        if ns not in es_data:
            es_data[ns] = {}
        for k, v in new_keys.items():
            if k not in es_data[ns]:
                es_data[ns][k] = v

        all_new_keys[ns] = new_keys

# Write updated es.json
es_data = dict(sorted(es_data.items()))
for ns in es_data:
    if isinstance(es_data[ns], dict):
        es_data[ns] = dict(sorted(es_data[ns].items()))

with open(f'{LOCALES_DIR}/es.json', 'w', encoding='utf-8') as f:
    json.dump(es_data, f, ensure_ascii=False, indent=2)

# Propagate to other locales
for lang in ['en', 'ca', 'pt']:
    lpath = f'{LOCALES_DIR}/{lang}.json'
    with open(lpath, 'r', encoding='utf-8') as f:
        ld = json.load(f)

    for ns, keys in all_new_keys.items():
        if ns not in ld:
            ld[ns] = {}
        for k, v in keys.items():
            if k not in ld[ns]:
                ld[ns][k] = v  # Spanish as fallback

    ld = dict(sorted(ld.items()))
    for ns in ld:
        if isinstance(ld[ns], dict):
            ld[ns] = dict(sorted(ld[ns].items()))

    with open(lpath, 'w', encoding='utf-8') as f:
        json.dump(ld, f, ensure_ascii=False, indent=2)

print(f'\nTotal: {total_replacements} replacements, {total_keys} new keys')
print(f'es.json: {sum(len(v) if isinstance(v, dict) else 1 for v in es_data.values())} total keys')
