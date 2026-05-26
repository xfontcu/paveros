"""Generate PDF for IT department: M365 connection request."""
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.colors import HexColor
from reportlab.lib.units import cm
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, HRFlowable
from reportlab.lib.enums import TA_CENTER, TA_LEFT

OUTPUT = r"F:\PaverBD\production\docs\PETICION_IT_M365.pdf"

def build_pdf():
    doc = SimpleDocTemplate(OUTPUT, pagesize=A4,
                            topMargin=2*cm, bottomMargin=2*cm,
                            leftMargin=2.5*cm, rightMargin=2.5*cm)

    styles = getSampleStyleSheet()

    # Custom styles
    styles.add(ParagraphStyle('PaverTitle', parent=styles['Title'],
                              fontSize=20, textColor=HexColor('#1a1a2e'),
                              spaceAfter=6))
    styles.add(ParagraphStyle('PaverH1', parent=styles['Heading1'],
                              fontSize=14, textColor=HexColor('#d4a843'),
                              spaceBefore=16, spaceAfter=8))
    styles.add(ParagraphStyle('PaverH2', parent=styles['Heading2'],
                              fontSize=12, textColor=HexColor('#333333'),
                              spaceBefore=12, spaceAfter=6))
    styles.add(ParagraphStyle('PaverBody', parent=styles['Normal'],
                              fontSize=10, leading=14, spaceAfter=4))
    styles.add(ParagraphStyle('PaverStep', parent=styles['Normal'],
                              fontSize=10, leading=14, spaceAfter=2,
                              leftIndent=20))
    styles.add(ParagraphStyle('PaverNote', parent=styles['Normal'],
                              fontSize=9, leading=12, textColor=HexColor('#666666'),
                              spaceAfter=4))
    styles.add(ParagraphStyle('PaverCenter', parent=styles['Normal'],
                              fontSize=10, alignment=TA_CENTER))

    story = []

    # Header
    story.append(Paragraph("GRUPO PAVER", styles['PaverCenter']))
    story.append(Spacer(1, 4))
    story.append(Paragraph("Peticion al Departamento de IT", styles['PaverTitle']))
    story.append(Paragraph("Conexion PaverBD con Microsoft 365", styles['PaverH1']))
    story.append(HRFlowable(width="100%", thickness=2, color=HexColor('#d4a843')))
    story.append(Spacer(1, 12))

    # Intro
    story.append(Paragraph(
        "Necesitamos conectar nuestra aplicacion interna <b>PaverBD</b> (sistema de gestion industrial) "
        "con Microsoft 365 para que pueda leer correos, calendario y documentos de los usuarios "
        "de forma automatica. La aplicacion corre en el servidor <b>PAVER-TEC-6</b> dentro de nuestra red local.",
        styles['PaverBody']))
    story.append(Spacer(1, 12))

    # PASO 1
    story.append(Paragraph("Paso 1: Crear App Registration en Azure Portal", styles['PaverH1']))
    steps1 = [
        "1. Ir a <b>https://portal.azure.com</b>",
        "2. Azure Active Directory > App registrations > <b>New registration</b>",
        "3. Rellenar:",
        "    - Nombre: <b>PaverBD Industrial</b>",
        '    - Supported account types: <b>"Accounts in this organizational directory only"</b> (Single tenant)',
        "    - Redirect URI: Dejar vacio",
        '4. Click <b>"Register"</b>',
    ]
    for s in steps1:
        story.append(Paragraph(s, styles['PaverStep']))
    story.append(Spacer(1, 8))

    # PASO 2
    story.append(Paragraph("Paso 2: Configurar permisos (API Permissions)", styles['PaverH1']))
    steps2 = [
        '1. En la app creada, ir a <b>"API permissions"</b>',
        '2. Click <b>"Add a permission"</b> > <b>"Microsoft Graph"</b> > <b>"Application permissions"</b>',
        "3. Buscar y marcar estos permisos:",
    ]
    for s in steps2:
        story.append(Paragraph(s, styles['PaverStep']))

    # Permissions table
    perm_data = [
        ['Permiso', 'Para que'],
        ['Mail.Read', 'Leer correos de los usuarios'],
        ['Calendars.Read', 'Leer calendarios'],
        ['User.Read.All', 'Leer perfiles de usuarios'],
        ['Files.Read.All', 'Leer documentos SharePoint/OneDrive'],
        ['Chat.Read.All', 'Leer mensajes de Teams (opcional)'],
    ]
    perm_table = Table(perm_data, colWidths=[4*cm, 10*cm])
    perm_table.setStyle(TableStyle([
        ('BACKGROUND', (0, 0), (-1, 0), HexColor('#d4a843')),
        ('TEXTCOLOR', (0, 0), (-1, 0), HexColor('#1a1a2e')),
        ('FONTSIZE', (0, 0), (-1, -1), 9),
        ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
        ('GRID', (0, 0), (-1, -1), 0.5, HexColor('#cccccc')),
        ('ROWBACKGROUNDS', (0, 1), (-1, -1), [HexColor('#f9f9f9'), HexColor('#ffffff')]),
        ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ('LEFTPADDING', (0, 0), (-1, -1), 8),
    ]))
    story.append(Spacer(1, 4))
    story.append(perm_table)
    story.append(Spacer(1, 6))

    story.append(Paragraph(
        '4. Click <b>"Add permissions"</b>', styles['PaverStep']))
    story.append(Paragraph(
        '5. <b>IMPORTANTE</b>: Click en <b>"Grant admin consent for [nombre empresa]"</b> (boton azul). '
        "Solo un Global Admin puede hacer esto.", styles['PaverStep']))
    story.append(Spacer(1, 8))

    # PASO 3
    story.append(Paragraph("Paso 3: Crear Client Secret", styles['PaverH1']))
    steps3 = [
        '1. En la app, ir a <b>"Certificates &amp; secrets"</b>',
        '2. Click <b>"New client secret"</b>',
        '3. Descripcion: <b>"PaverBD Production"</b>',
        "4. Expira en: <b>24 meses</b>",
        '5. Click <b>"Add"</b>',
        "6. <b>COPIAR EL VALUE inmediatamente</b> (solo se muestra una vez)",
    ]
    for s in steps3:
        story.append(Paragraph(s, styles['PaverStep']))
    story.append(Spacer(1, 8))

    # PASO 4 - Datos que necesitamos
    story.append(Paragraph("Paso 4: Datos que necesitamos", styles['PaverH1']))
    story.append(Paragraph(
        "Una vez hecho todo, necesitamos estos <b>3 datos</b>:", styles['PaverBody']))

    data_table_content = [
        ['Dato', 'Donde encontrarlo'],
        ['Tenant ID', 'Azure AD > Overview > Tenant ID'],
        ['Client ID', 'App registration > Overview > Application (client) ID'],
        ['Client Secret', 'El valor copiado en el Paso 3'],
    ]
    data_table = Table(data_table_content, colWidths=[4*cm, 10*cm])
    data_table.setStyle(TableStyle([
        ('BACKGROUND', (0, 0), (-1, 0), HexColor('#1a1a2e')),
        ('TEXTCOLOR', (0, 0), (-1, 0), HexColor('#d4a843')),
        ('FONTSIZE', (0, 0), (-1, -1), 10),
        ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
        ('GRID', (0, 0), (-1, -1), 0.5, HexColor('#cccccc')),
        ('ROWBACKGROUNDS', (0, 1), (-1, -1), [HexColor('#f0f0f0'), HexColor('#ffffff')]),
        ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ('LEFTPADDING', (0, 0), (-1, -1), 8),
    ]))
    story.append(Spacer(1, 4))
    story.append(data_table)
    story.append(Spacer(1, 6))
    story.append(Paragraph(
        "<b>Enviad estos 3 valores de forma segura (NO por email normal).</b>",
        styles['PaverBody']))
    story.append(Spacer(1, 12))

    # Que hara / que NO hara
    story.append(HRFlowable(width="100%", thickness=1, color=HexColor('#d4a843')))
    story.append(Spacer(1, 8))

    story.append(Paragraph("Que hara PaverBD con este acceso", styles['PaverH2']))
    for item in [
        "Leer correos relacionados con produccion, mantenimiento y calidad",
        "Consultar calendarios para coordinar reuniones de planta",
        "Buscar documentos en SharePoint (planos, procedimientos, ISOs)",
        "La IA local usara este contexto para dar mejores respuestas a los operarios",
    ]:
        story.append(Paragraph(f"   + {item}", styles['PaverBody']))

    story.append(Spacer(1, 8))
    story.append(Paragraph("Que NO hara PaverBD", styles['PaverH2']))
    for item in [
        "NO enviara correos en nombre de nadie",
        "NO modificara calendarios ni documentos",
        "NO envia datos a servidores externos (todo en PAVER-TEC-6)",
        "Solo permisos de LECTURA (Read), nunca escritura",
    ]:
        story.append(Paragraph(f"   - {item}", styles['PaverBody']))

    # Seguridad
    story.append(Spacer(1, 12))
    story.append(Paragraph("Seguridad", styles['PaverH2']))
    for item in [
        "Tokens almacenados cifrados con AES-256 en base de datos local",
        "Cada consulta a M365 queda registrada en log de auditoria interno",
        "El acceso se puede revocar en cualquier momento desde Azure AD",
        "Ningun dato de la BD sale hacia Microsoft (solo consultas de lectura)",
    ]:
        story.append(Paragraph(f"   {item}", styles['PaverBody']))

    # Footer
    story.append(Spacer(1, 20))
    story.append(HRFlowable(width="100%", thickness=1, color=HexColor('#cccccc')))
    story.append(Spacer(1, 6))
    story.append(Paragraph(
        "Contacto: Xavier Fontcuberta (xfontcuberta@paver.es) | PaverBD v27 | Marzo 2026",
        styles['PaverNote']))

    doc.build(story)
    print(f"PDF generado: {OUTPUT}")


if __name__ == '__main__':
    build_pdf()
