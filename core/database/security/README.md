# database/security/

Esta carpeta queda vacia.

El certificado TDE (.cer + .pvk) usado para cifrar BACKUPs de PaverBD se movio a
F:\PaverOS\.secrets\tde\ en el sprint 5S Concilio 2026-06-01 (ADR-041) para
proteger la clave privada con ACL Director only.

Ver memoria: feedback-nunca-borrar-mover-a-obsoleto + ADR-041.

Para recrear el cert en otro servidor:
- Importar PaverBD_Backup_Cert_2026.cer + PaverBD_Backup_Cert_2026.pvk desde .secrets\tde\
- USE master; CREATE CERTIFICATE [PaverBD_Backup_Cert_2026] FROM FILE = '.secrets\tde\PaverBD_Backup_Cert_2026.cer' WITH PRIVATE KEY (FILE = '.secrets\tde\PaverBD_Backup_Cert_2026.pvk', DECRYPTION BY PASSWORD = '...');
