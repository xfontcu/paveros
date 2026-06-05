"""
Fix remaining TS errors from i18n migration:
1. Sub-components missing const { t } = useTranslation()
2. Unused t declarations (revert the import)
3. Variable name collisions with t()
"""
import re, os

PAGES_DIR = 'pages'

# Files where sub-components need t
SUB_COMPONENT_FILES = [
    'AuditPortal.tsx', 'CncProgramDetail.tsx', 'ComplianceDashboard.tsx',
    'ConvenioColectivo.tsx', 'DigitalThreadDashboard.tsx', 'DocumentUpload.tsx',
    'GeometryDetail.tsx', 'ItTickets.tsx', 'OperatorMachineBoard.tsx',
    'PpapManager.tsx', 'QuotationDetail.tsx', 'QuotationList.tsx',
    'RawMaterialDetail.tsx', 'SimulationDetail.tsx', 'StaffManagement.tsx',
    'SupplierContracts.tsx', 'SustainabilityDashboard.tsx',
]

def fix_sub_components(fpath):
    """Add const { t } = useTranslation() to sub-components that use t()"""
    with open(fpath, 'r', encoding='utf-8') as f:
        content = f.read()

    lines = content.split('\n')

    # Find all function declarations
    func_ranges = []
    for i, line in enumerate(lines):
        stripped = line.strip()
        if (re.match(r'^function [A-Z]\w*\s*\(', stripped) or
            re.match(r'^function [A-Z]\w*\s*<', stripped) or
            re.match(r'^export default function \w+\s*\(', stripped) or
            re.match(r'^export function \w+\s*\(', stripped)):
            func_ranges.append(i)

    if not func_ranges:
        return 0

    fixes = 0
    new_lines = list(lines)
    offset = 0

    for func_line_idx in func_ranges:
        actual_idx = func_line_idx + offset

        # Find the opening brace
        brace_idx = actual_idx
        while brace_idx < len(new_lines) and '{' not in new_lines[brace_idx]:
            brace_idx += 1

        if brace_idx >= len(new_lines):
            continue

        # Check if this function's body uses t() but doesn't have const { t } = useTranslation()
        # Look for t() usage in next ~200 lines (or until next function)
        func_end = min(brace_idx + 300, len(new_lines))
        for next_func in func_ranges:
            ni = next_func + offset
            if ni > actual_idx + 2:
                func_end = min(func_end, ni)
                break

        body = '\n'.join(new_lines[brace_idx:func_end])

        has_t_call = bool(re.search(r"\bt\('", body))
        has_t_decl = bool(re.search(r"const\s*\{\s*t\s*\}\s*=\s*useTranslation", body))

        if has_t_call and not has_t_decl:
            # Find first line after the opening brace
            insert_idx = brace_idx + 1
            indent = '  '  # default indent
            if insert_idx < len(new_lines):
                m = re.match(r'^(\s+)', new_lines[insert_idx])
                if m:
                    indent = m.group(1)

            new_lines.insert(insert_idx, f'{indent}const {{ t }} = useTranslation()')
            offset += 1
            fixes += 1

    if fixes > 0:
        with open(fpath, 'w', encoding='utf-8') as f:
            f.write('\n'.join(new_lines))
        print(f'  {os.path.basename(fpath)}: added {fixes} useTranslation() to sub-components')

    return fixes

def fix_unused_t(fpath):
    """Remove unused const { t } = useTranslation() declarations"""
    with open(fpath, 'r', encoding='utf-8') as f:
        content = f.read()

    # Find all t declarations and check if t is actually used
    lines = content.split('\n')
    fixes = 0

    for i, line in enumerate(lines):
        if re.search(r"const\s*\{\s*t\s*\}\s*=\s*useTranslation\(\)", line.strip()):
            # Check if t is used in the surrounding function scope
            # Simple heuristic: check next 200 lines for t(' calls
            scope_end = min(i + 200, len(lines))
            has_usage = False
            for j in range(i + 1, scope_end):
                if re.search(r"\bt\('", lines[j]):
                    has_usage = True
                    break
                # If we hit another function/component, stop
                if re.match(r'^(export\s+)?(default\s+)?function\s+[A-Z]', lines[j].strip()):
                    break

            if not has_usage:
                lines[i] = ''  # Remove the line
                fixes += 1

    if fixes > 0:
        with open(fpath, 'w', encoding='utf-8') as f:
            f.write('\n'.join(lines))
        print(f'  {os.path.basename(fpath)}: removed {fixes} unused t declarations')

    return fixes

def fix_variable_collision(fpath):
    """Fix variable name collision: t used as both translation function and iterator variable"""
    with open(fpath, 'r', encoding='utf-8') as f:
        content = f.read()

    original = content
    # Common pattern: .map((t, idx) or .map((t) where t is a template/item
    # Replace with tmpl, item, etc.
    content = re.sub(r'\.map\(\(t,\s*', '.map((tmpl, ', content)
    content = re.sub(r'\.map\(\(t\)', '.map((tmpl)', content)

    # Also fix references to t. properties (t.id, t.name etc) - but ONLY in map callbacks
    # This is tricky, skip for now - manual fix needed

    if content != original:
        with open(fpath, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f'  {os.path.basename(fpath)}: fixed variable collision')
        return 1
    return 0

# Process
total = 0
for root, dirs, files in os.walk(PAGES_DIR):
    for fname in files:
        if not fname.endswith('.tsx'):
            continue
        fpath = os.path.join(root, fname)

        if fname in SUB_COMPONENT_FILES:
            total += fix_sub_components(fpath)

        if fname in ['ThreeButtonKiosk.tsx', 'TimeEntryPanel.tsx']:
            total += fix_unused_t(fpath)

        if fname == 'MachiningTemplates.tsx':
            total += fix_variable_collision(fpath)

print(f'\nTotal fixes: {total}')
