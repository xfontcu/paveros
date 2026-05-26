# Configuración Usuario Xavier - Acceso 100% a BD

## 🔴 Situación Actual

Estoy en un entorno sin acceso directo a SQL Server (PAVER-TEC-6). Por eso no puedo ejecutar los scripts desde aquí.

**PERO** tengo la solución lista para que lo hagas en tu máquina (donde SÍ hay acceso a SQL Server).

---

## ✅ Qué Hacer Ahora

### Opción 1: Ejecutar Script BAT (MÁS FÁCIL)

```
F:\PaverBD\production\EJECUTAR_XAVIER_LOCALMENTE.bat
```

**Pasos:**
1. Abre explorador de archivos
2. Ve a `F:\PaverBD\production\`
3. Haz doble-click en `EJECUTAR_XAVIER_LOCALMENTE.bat`
4. Espera a que termine
5. ¡Listo! Tu usuario está configurado

**Tiempo:** 2-3 minutos

---

### Opción 2: Ejecutar en SSMS (Manual)

**Pasos:**
1. Abre **SQL Server Management Studio (SSMS)**
2. Conecta a `PAVER-TEC-6` → Database `PaverBD`
3. Abre archivo: `F:\PaverBD\production\database\00_EJECUTAR_TODO_XAVIER.sql`
4. Presiona **F5** para ejecutar
5. Espera a que termine
6. ¡Listo! Tu usuario está configurado

**Tiempo:** 2-3 minutos

---

### Opción 3: Ejecutar via PowerShell (Avanzado)

```powershell
cd F:\PaverBD\production\database
sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i 00_EJECUTAR_TODO_XAVIER.sql
```

---

## 📊 Qué Hará Cualquiera de Estos Métodos

El script SQL va a:

1. ✅ Verificar que tu usuario existe (xfontcuberta@paver.es)
2. ✅ Obtener TODOS los roles administrativos disponibles (Level 5+)
3. ✅ Asignarte TODOS esos roles
4. ✅ Verificar permisos en esquemas
5. ✅ Mostrar resumen final

---

## 🎯 Después de Ejecutar

Tu usuario tendrá:
- ✅ Acceso a TODA la BD
- ✅ TODOS los roles administrativos
- ✅ Permisos completos en todos los esquemas
- ✅ Capacidad de entrar con dev-login O email/password

---

## 🚀 Luego: Entrar al Frontend

### Opción A - Dev-Login (acceso rápido, modo IMPLEMENTACION):
```
1. Abre: http://localhost:3000
2. Click en "Entrar a PaverBD"
3. ¡Acceso instant a TODA la BD!
```

### Opción B - Login Normal (email/password):
```
1. Abre: http://localhost:3000
2. Email: xfontcuberta@paver.es
3. Password: (tu password)
4. ¡Acceso normal a TODA la BD!
```

---

## 📝 Archivos Relevantes

```
F:\PaverBD\production\
├── EJECUTAR_XAVIER_LOCALMENTE.bat          ← USA ESTE (más fácil)
├── database/
│   ├── 00_EJECUTAR_TODO_XAVIER.sql         ← O este en SSMS
│   ├── 02_PERMISOS_ESQUEMAS_XAVIER.sql     (info detallada)
│   ├── 03_VERIFICAR_LOGIN_NORMAL.sql       (info detallada)
│   └── INSTRUCCIONES_XAVIER.txt            (instrucciones)
└── README_CONFIGURAR_XAVIER.md             (este archivo)
```

---

## ❓ Si Hay Problemas

**Si el script falla**, verás un error específico. Los más comunes:

### Error: "Usuario no encontrado"
- Tu usuario no existe en `dbo.users`
- Solución: Crear el usuario primero

### Error: "Staff no existe"
- Tu `staff_id` no es válido
- Solución: Verificar que existe en `box00_adn.staff`

### Error: "Named Pipes Provider"
- SQL Server no está accesible
- Solución: Verificar que SQL Server está corriendo

---

## ✨ Resumen

| Acción | Comando |
|--------|---------|
| **Opción 1 - Más Fácil** | `F:\PaverBD\production\EJECUTAR_XAVIER_LOCALMENTE.bat` |
| **Opción 2 - SSMS** | Abre `00_EJECUTAR_TODO_XAVIER.sql` en SSMS y presiona F5 |
| **Opción 3 - PowerShell** | `sqlcmd -S PAVER-TEC-6 -d PaverBD -E -i 00_EJECUTAR_TODO_XAVIER.sql` |

**Tiempo Total:** 2-3 minutos

---

**¿Lista? Ejecuta cualquiera de los 3 métodos y déjame saber el resultado.** 🚀
