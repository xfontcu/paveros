"""
Fix t() calls placed at module level (outside React components).
Reverts them to the original Spanish string from es.json.
"""
import json, re, os

LOCALES_DIR = 'locales'
PAGES_DIR = 'pages'

# Load es.json to get original values
with open(f'{LOCALES_DIR}/es.json', 'r', encoding='utf-8') as f:
    es = json.load(f)

def get_value(key):
    """Get Spanish value for a dot-notation key"""
    parts = key.split('.', 1)
    if len(parts) == 2 and parts[0] in es and parts[1] in es[parts[0]]:
        return es[parts[0]][parts[1]]
    return None

def fix_file(fpath):
    with open(fpath, 'r', encoding='utf-8') as f:
        lines = f.readlines()

    # Find line where first React component starts
    # Look for: export default function, function ComponentName(, const ComponentName =
    component_start = len(lines)  # default: assume all is component
    for i, line in enumerate(lines):
        stripped = line.strip()
        if (stripped.startswith('export default function') or
            stripped.startswith('export function') or
            (re.match(r'^function [A-Z]', stripped) and '(' in stripped)):
            component_start = i
            break

    # In lines before component_start, revert t() calls to original strings
    fixes = 0
    for i in range(component_start):
        line = lines[i]
        # Find t('namespace.key') patterns
        def revert_t(m):
            nonlocal fixes
            key = m.group(1)
            val = get_value(key)
            if val:
                fixes += 1
                # Determine if we need quotes
                # Check context: if it's in label: t('...') -> label: 'value'
                return f"'{val}'"
            return m.group(0)

        # Replace t('key') with 'value'
        new_line = re.sub(r"t\('([a-zA-Z][a-zA-Z0-9]*\.[a-zA-Z][a-zA-Z0-9]*)'\)", revert_t, line)

        # Also fix {t('key')} back to "value" in attribute context
        def revert_t_braces(m):
            nonlocal fixes
            key = m.group(1)
            val = get_value(key)
            if val:
                fixes += 1
                return f'"{val}"'
            return m.group(0)

        new_line = re.sub(r"\{t\('([a-zA-Z][a-zA-Z0-9]*\.[a-zA-Z][a-zA-Z0-9]*)'\)\}", revert_t_braces, new_line)
        lines[i] = new_line

    if fixes > 0:
        with open(fpath, 'w', encoding='utf-8') as f:
            f.writelines(lines)
        print(f'  {os.path.basename(fpath)}: reverted {fixes} module-level t() calls')

    return fixes

total = 0
for root, dirs, files in os.walk(PAGES_DIR):
    for fname in files:
        if fname.endswith('.tsx'):
            fpath = os.path.join(root, fname)
            total += fix_file(fpath)

print(f'\nTotal reverted: {total}')
