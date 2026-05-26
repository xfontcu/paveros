# Peticion a IT: Conexion PaverBD con Microsoft 365

## Que necesitamos

Conectar nuestra aplicacion interna **PaverBD** (gestion industrial) con Microsoft 365 para que pueda leer correos, calendario y documentos de los usuarios de forma automatica.

**La aplicacion corre en el servidor PAVER-TEC-6 dentro de nuestra red local.**
**Ningun dato sale de nuestra red excepto las consultas a Microsoft Graph API.**

## Pasos que necesitamos que hagais

### Paso 1: Crear App Registration en Azure Portal

1. Ir a https://portal.azure.com
2. Azure Active Directory > App registrations > New registration
3. Rellenar:
   - **Nombre**: `PaverBD Industrial`
   - **Supported account types**: "Accounts in this organizational directory only" (Single tenant)
   - **Redirect URI**: Dejar vacio (no necesario para permisos de aplicacion)
4. Click "Register"

### Paso 2: Configurar permisos (API Permissions)

1. En la app creada, ir a "API permissions"
2. Click "Add a permission" > "Microsoft Graph" > "Application permissions"
3. Buscar y marcar estos permisos:
   - `Mail.Read` — Leer correos de los usuarios
   - `Calendars.Read` — Leer calendarios
   - `User.Read.All` — Leer perfiles de usuarios
   - `Files.Read.All` — Leer documentos SharePoint/OneDrive
   - `Chat.Read.All` — Leer mensajes de Teams (opcional)
4. Click "Add permissions"
5. **IMPORTANTE**: Click en "Grant admin consent for [nombre empresa]" (boton azul)
   - Esto autoriza la app para todos los usuarios de una sola vez
   - Solo un Global Admin puede hacer esto

### Paso 3: Crear Client Secret

1. En la app, ir a "Certificates & secrets"
2. Click "New client secret"
3. Descripcion: "PaverBD Production"
4. Expira en: 24 meses (o lo que vuestras politicas permitan)
5. Click "Add"
6. **COPIAR EL VALUE** inmediatamente (solo se muestra una vez)

### Paso 4: Datos que necesitamos

Una vez hecho todo, necesitamos estos 3 datos:

| Dato | Donde encontrarlo |
|------|-------------------|
| **Tenant ID** | Azure AD > Overview > Tenant ID |
| **Client ID** (Application ID) | App registration > Overview > Application (client) ID |
| **Client Secret** | El valor copiado en el Paso 3 |

Enviadnos estos 3 valores de forma segura (NO por email normal).

## Que hara PaverBD con este acceso

- Leer correos relacionados con produccion, mantenimiento y calidad
- Consultar calendarios para coordinar reuniones de planta
- Buscar documentos en SharePoint (planos, procedimientos, ISOs)
- La IA local de PaverBD usara este contexto para dar mejores respuestas

## Que NO hara PaverBD

- NO enviara correos en nombre de nadie
- NO modificara calendarios ni documentos
- NO accede a datos fuera de Microsoft Graph (solo lectura)
- NO envia datos a servidores externos (todo se procesa en PAVER-TEC-6)

## Seguridad

- La app solo tiene permisos de LECTURA (Read), nunca de escritura
- Los tokens se almacenan cifrados con AES-256 en la base de datos local
- Cada consulta a M365 queda registrada en un log de auditoria interno
- El acceso se puede revocar en cualquier momento desde Azure AD

## Contacto

Si teneis dudas, contactad con Xavier Fontcuberta (xfontcuberta@paver.es)
