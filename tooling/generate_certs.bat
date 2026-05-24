@echo off
echo Generando certificado autofirmado para PaverBD...
mkdir "F:\PaverBD\production\certs" 2>nul
openssl req -x509 -nodes -days 365 -newkey rsa:2048 ^
  -keyout "F:\PaverBD\production\certs\key.pem" ^
  -out "F:\PaverBD\production\certs\cert.pem" ^
  -subj "/C=ES/ST=Barcelona/L=Terrassa/O=Grupo Paver/CN=paverbd.local"
echo [OK] Certificados generados en F:\PaverBD\production\certs\
echo     Validos por 365 dias
pause
