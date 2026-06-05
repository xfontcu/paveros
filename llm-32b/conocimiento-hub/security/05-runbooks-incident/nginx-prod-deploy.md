# Runbook: Despliegue Nginx Produccion PaverOS

**Version:** 1.0  
**Fecha:** 2026-06-01  
**Autor:** Experto Redes Caja-30  
**Aplica a:** PAVER-TEC-6 (Windows 11 Pro, IP LAN 192.168.0.37)

---

## Resumen de la arquitectura

```
Cliente LAN (navegador)
        |
        | HTTPS :443 / HTTP :80
        v
  [Nginx 1.30.2 stable — PaverOS-Nginx service]
        |                      |
        | /api/v1/*             | /  (SPA estatica)
        | /ws                   |
        v                      v
  [FastAPI :8012          F:/PaverOS/GrupoPaver/core/frontend/dist/
   PaverOS-Backend]        (index.html + assets)
```

Certificado: autofirmado RSA 4096, SANs multi-host, valido 10 anos (hasta ~2036).  
Perfiles firewall: Domain + Private. NO Public (air-gapped LAN).

---

## 1. Instalacion desde cero

### Paso 0: Prerequisito — Frontend compilado

El Experto Programacion debe haber ejecutado:

```powershell
cd F:\PaverOS\frontend
npm run build
# Genera F:\PaverOS\GrupoPaver\core\frontend\dist\index.html y assets/
```

Si `dist/` no existe, nginx sirve error 404 en `/`. El backend `/api/v1/` seguira funcionando.

### Paso 1: Descargar nginx 1.30.2 stable

Desde un navegador o PowerShell (como Admin):

```powershell
$url = "https://nginx.org/download/nginx-1.30.2.zip"
$zip = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx-1.30.2.zip"
$bin = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin"

Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing

# Verificar hash antes de extraer (consultar https://nginx.org/download/sha256sums.txt)

$tmp = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\_tmp"
Expand-Archive -Path $zip -DestinationPath $tmp -Force
Copy-Item "$tmp\nginx-1.30.2\*" -Destination $bin -Recurse -Force
Remove-Item $tmp -Recurse -Force
Remove-Item $zip -Force

# Verificar
& "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe" -v
```

### Paso 2: Abrir puertos en Firewall (como Administrador)

```powershell
# PowerShell como Admin:
Set-ExecutionPolicy Bypass -Scope Process -Force
& "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\firewall_open_ports.ps1"
```

Verifica que se han creado las reglas:

```powershell
Get-NetFirewallRule -DisplayName "PaverOS*" | Select DisplayName, Enabled, Profile
```

### Paso 3: Instalar servicio Windows (como Administrador)

```cmd
# CMD como Admin:
"F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_install_nginx.bat"
```

El script:
1. Verifica NSSM (descargar de https://nssm.cc si no esta en `F:\PaverOS\GrupoPaver\core\tooling\nssm.exe`)
2. Verifica nginx.exe y sintaxis de nginx.conf
3. Instala y arranca el servicio `PaverOS-Nginx`
4. Comprueba puertos 80 y 443

### Paso 4: Confiar el certificado autofirmado en clientes LAN

Ver seccion "Confianza del certificado" mas abajo.

### Paso 5: Smoke test desde otra maquina LAN

```bash
# Linux/macOS (ignorando la verificacion SSL temporalmente):
curl -k https://192.168.0.37/health

# Con verificacion real (tras importar cert):
curl --cacert paveros.crt https://192.168.0.37/health

# Verificar redirect HTTP->HTTPS:
curl -I http://192.168.0.37/
# Debe responder: HTTP/1.1 301 Moved Permanently

# Verificar API:
curl -k https://192.168.0.37/api/v1/health

# Verificar SPA:
curl -k https://192.168.0.37/
# Debe responder: 200 con <!DOCTYPE html>
```

---

## 2. Confianza del certificado autofirmado en clientes LAN

El certificado esta en: `F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.crt`

Distribuirlo a los clientes LAN (pendrive, carpeta compartida, o script de despliegue).

### Windows (cliente)

**Metodo 1 — MMC (recomendado para confianza sistema):**

1. Abrir `mmc.exe` como Administrador
2. Archivo > Agregar complemento > Certificados > Cuenta de equipo > Equipo local
3. Entidades de certificacion raiz de confianza > clic derecho > Todas las tareas > Importar
4. Seleccionar `paveros.crt` > Finalizar

**Metodo 2 — PowerShell (Admin):**

```powershell
Import-Certificate -FilePath "paveros.crt" -CertStoreLocation "Cert:\LocalMachine\Root"
```

**Metodo 3 — certutil:**

```cmd
certutil -addstore Root paveros.crt
```

### macOS (cliente)

```bash
# Instalar en keychain del sistema (requiere sudo):
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain paveros.crt

# Para solo el usuario:
security add-trusted-cert -d -r trustRoot paveros.crt
```

O via Finder: doble clic en `paveros.crt` > Agregar al Llavero > Confiar siempre.

### Linux — Ubuntu/Debian (cliente)

```bash
sudo cp paveros.crt /usr/local/share/ca-certificates/paveros.crt
sudo update-ca-certificates
# Para Chrome/Chromium (usa NSS):
certutil -d sql:$HOME/.pki/nssdb -A -t "CT,," -n "PaverOS Internal" -i paveros.crt
```

### Linux — RHEL/CentOS/Fedora (cliente)

```bash
sudo cp paveros.crt /etc/pki/ca-trust/source/anchors/paveros.crt
sudo update-ca-trust extract
```

### Android (cliente)

1. Copiar `paveros.crt` al dispositivo (por cable o QR)
2. Ajustes > Seguridad > Cifrado y credenciales > Instalar certificado > Certificado CA
3. Seleccionar el archivo
4. Nota: Chrome Android requiere que el cert este instalado como CA de usuario Y que la aplicacion confie en CAs de usuario. En Android 7+ las apps no confian en CAs de usuario por defecto. Para uso interno en dispositivos gestionados, usar MDM para instalar como CA del sistema.

---

## 3. Reload de configuracion sin downtime

Tras modificar `nginx.conf`:

```powershell
# Verificar sintaxis primero:
& "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe" -t -c "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx.conf" -p "F:\PaverOS\GrupoPaver\core\infrastructure\nginx"

# Si OK, reload en caliente (sin reiniciar el servicio):
& "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe" -s reload -p "F:\PaverOS\GrupoPaver\core\infrastructure\nginx"
```

O via NSSM:

```powershell
# Reinicio completo del servicio (breve downtime):
nssm restart PaverOS-Nginx
```

---

## 4. Rotacion del certificado (antes de 2036)

El certificado caduca el 2036-06-01 (10 anos). Rotar al menos 30 dias antes.

### Procedimiento de rotacion

```powershell
# 1. Generar nuevo certificado (como Admin):
$certsDir = "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs"
$sanExt = "2.5.29.17={text}dns=localhost&dns=PAVER-TEC-6&dns=paver-tec-6.local&ipaddress=127.0.0.1&ipaddress=192.168.0.37"
$ekuExt  = "2.5.29.37={text}1.3.6.1.5.5.7.3.1"

$cert = New-SelfSignedCertificate `
    -Subject "CN=PaverOS Internal,O=Paver,L=Barcelona,C=ES" `
    -KeyAlgorithm RSA -KeyLength 4096 -HashAlgorithm SHA256 `
    -CertStoreLocation "Cert:\LocalMachine\My" `
    -NotAfter (Get-Date).AddYears(10) `
    -KeyUsage @("DigitalSignature","KeyEncipherment") `
    -TextExtension @($sanExt, $ekuExt)

# Exportar CRT
$bytes = $cert.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::Cert)
$b64   = [Convert]::ToBase64String($bytes, [Base64FormattingOptions]::InsertLineBreaks)
[IO.File]::WriteAllText("$certsDir\paveros.crt", "-----BEGIN CERTIFICATE-----`r`n$b64`r`n-----END CERTIFICATE-----", [Text.Encoding]::ASCII)

# Exportar KEY
$rsa  = [System.Security.Cryptography.X509Certificates.RSACertificateExtensions]::GetRSAPrivateKey($cert)
$keyBytes = $rsa.ExportRSAPrivateKey()
$b64key   = [Convert]::ToBase64String($keyBytes, [Base64FormattingOptions]::InsertLineBreaks)
[IO.File]::WriteAllText("$certsDir\paveros.key", "-----BEGIN RSA PRIVATE KEY-----`r`n$b64key`r`n-----END RSA PRIVATE KEY-----", [Text.Encoding]::ASCII)

# 2. Reload nginx:
& "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe" -s reload -p "F:\PaverOS\GrupoPaver\core\infrastructure\nginx"

# 3. Redistribuir paveros.crt a todos los clientes LAN (ver seccion 2).
```

**Alerta preventiva:** configurar recordatorio en calendario 9 anos desde hoy (2035-06-01).

---

## 5. Troubleshooting

### nginx no arranca — puerto ocupado

```powershell
# Verificar que proceso ocupa 443/80:
Get-NetTCPConnection -State Listen | Where-Object { $_.LocalPort -in @(80,443) } |
    Select-Object LocalPort, OwningProcess |
    ForEach-Object { $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue; [PSCustomObject]@{Port=$_.LocalPort; PID=$_.OwningProcess; Name=$p.Name} }

# IIS suele ocupar 80. Detenerlo:
Stop-Service -Name W3SVC -Force
# O deshabilitar IIS definitivamente si no se usa:
Disable-WindowsOptionalFeature -Online -FeatureName IIS-WebServer
```

### nginx no arranca — error en logs

```powershell
# Logs del servicio NSSM:
Get-Content "F:\PaverOS\GrupoPaver\logs\nginx-service.err.log" -Tail 50

# Logs propios nginx:
Get-Content "F:\PaverOS\GrupoPaver\logs\nginx\error.log" -Tail 50

# Test sintaxis manual:
& "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe" -t -c "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx.conf" -p "F:\PaverOS\GrupoPaver\core\infrastructure\nginx"
```

### Cert expirado — navegador muestra NET::ERR_CERT_DATE_INVALID

Seguir procedimiento de rotacion (seccion 4).

### 502 Bad Gateway — backend no responde

```powershell
# Verificar que backend esta escuchando en 8012:
Get-NetTCPConnection -State Listen | Where-Object { $_.LocalPort -eq 8012 }

# Si no escucha, arrancar backend:
Start-Service PaverOS-Backend

# Logs backend:
Get-Content "F:\PaverOS\GrupoPaver\logs\backend-service.err.log" -Tail 50

# Test directo al backend (sin nginx):
curl http://127.0.0.1:8012/health
```

### 429 Too Many Requests — rate limit disparado

```powershell
# Verificar en access.log quien esta siendo limitado:
Select-String "429" "F:\PaverOS\GrupoPaver\logs\nginx\access.log" | Select-Object -Last 20

# Rate limits actuales: api 30r/s burst 50 | login 5r/m burst 3
# Ajustar en nginx.conf si necesario y hacer reload.
```

### Frontend SPA carga pero rutas directas dan 404

Verificar que la seccion `try_files $uri $uri/ /index.html` esta activa en nginx.conf.
Asegurarse de que `F:\PaverOS\GrupoPaver\core\frontend\dist\index.html` existe (ejecutar `npm run build`).

### Clientes LAN no pueden acceder (timeout)

```powershell
# Verificar reglas firewall:
Get-NetFirewallRule -DisplayName "PaverOS*" | Select DisplayName, Enabled

# Si deshabilitadas, reejecutar:
powershell -ExecutionPolicy Bypass -File "F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\firewall_open_ports.ps1"

# Verificar que nginx escucha en 0.0.0.0 (todas las interfaces):
netstat -an | findstr ":443"
# Debe mostrar 0.0.0.0:443 en estado LISTENING
```

### Reload nginx falla (archivo PID bloqueado)

```powershell
# Parar y reiniciar el servicio:
nssm stop PaverOS-Nginx
Start-Sleep 3
nssm start PaverOS-Nginx
```

---

## 6. Referencia rapida de comandos

```powershell
# Estado del servicio:
Get-Service PaverOS-Nginx
sc query PaverOS-Nginx

# Reiniciar nginx:
nssm restart PaverOS-Nginx

# Reload sin downtime:
& "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe" -s reload -p "F:\PaverOS\GrupoPaver\core\infrastructure\nginx"

# Ver access log en tiempo real:
Get-Content "F:\PaverOS\GrupoPaver\logs\nginx\access.log" -Wait -Tail 20

# Ver error log:
Get-Content "F:\PaverOS\GrupoPaver\logs\nginx\error.log" -Tail 50

# Informacion del certificado activo:
openssl x509 -in "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.crt" -noout -text

# SHA-256 del cert:
Get-FileHash "F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.crt" -Algorithm SHA256
```

---

## 7. Inventario de archivos

| Archivo | Descripcion |
|---|---|
| `F:\PaverOS\GrupoPaver\core\infrastructure\nginx\nginx.conf` | Configuracion principal nginx (v2.0) |
| `F:\PaverOS\GrupoPaver\core\infrastructure\nginx\bin\nginx.exe` | Binario nginx 1.30.2 stable |
| `F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.crt` | Certificado TLS (PEM) |
| `F:\PaverOS\GrupoPaver\core\infrastructure\nginx\certs\paveros.key` | Clave privada RSA 4096 (PEM) |
| `F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\service_install_nginx.bat` | Instalador servicio Windows |
| `F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\firewall_open_ports.ps1` | Reglas firewall |
| `F:\PaverOS\GrupoPaver\logs\nginx\access.log` | Log accesos nginx |
| `F:\PaverOS\GrupoPaver\logs\nginx\error.log` | Log errores nginx |
| `F:\PaverOS\GrupoPaver\logs\nginx-service.out.log` | Stdout servicio NSSM |
| `F:\PaverOS\GrupoPaver\logs\nginx-service.err.log` | Stderr servicio NSSM |
| `F:\PaverOS\GrupoPaver\core\frontend\dist\` | Frontend React compilado (generado por Experto Programacion) |
