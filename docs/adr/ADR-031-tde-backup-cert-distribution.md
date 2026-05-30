# ADR-031 — Distribución TDE + Backup AES-256 Cert a Réplicas AG

- **Status:** `accepted`
- **Fecha:** 2026-05-30
- **Autor:** Opus 4.7 (Concilio Bloque C Experto 31 DBA + Experto 42 Legal/GDPR/TISAX)
- **Bibliografía**: V529 (TDE + backup encryption) · ADR-025 enjambre · ADR-030 Hub Sync · Concilio GAP-C-2

---

## Contexto

V529 (2026-05-28) configuró:
- TDE (Transparent Data Encryption) BD principal con cert `EXPIRY 2076-01-01`
- Backup encryption AES-256 con mismo cert
- Director custodia `.cer/.pvk` offline (Iron Mountain pendiente)

ADR-025 escala a Hub HA + 15 cajas. Concilio Bloque C Experto 31 DBA gap CRÍTICO: **el certificado TDE de Hub debe existir en CADA réplica AG/caja** o:
- Caja arranca y SQL Server NO puede desencriptar BD → caja inoperativa
- Backup desde réplica NO se puede restaurar (cert distinto)
- TISAX L4 marca hallazgo: cert custodia incompleta

ADR-025 dice "HSM físico Hub custodia toda la cadena cripto" pero NO documenta cómo distribuir el cert a cajas air-gapped.

---

## Decisión

### Protocolo distribución cert TDE (sneakernet cosign-firmado)

**Pre-requisito**: Director custodia private key (`.pvk` + password) en Iron Mountain offline. La distribución es solo de la **public key (`.cer`)** + clave DEK encriptada.

**Pasos por caja nueva**:

1. **Hub primary genera paquete distribución** (`hub_sync export-tde-cert --caja-id=X`):
   ```bash
   # Hub-side
   BACKUP CERTIFICATE TDECertificate
       TO FILE = 'F:\PaverOS\hsm\tde-{caja_id}.cer'
       WITH PRIVATE KEY (
           FILE = 'F:\PaverOS\hsm\tde-{caja_id}.pvk',
           ENCRYPTION BY PASSWORD = '$EPHEMERAL_PASS'
       );
   
   # cosign firma paquete
   cosign sign-blob \
       --key /hsm/cosign.key \
       F:\PaverOS\hsm\tde-{caja_id}.cer
   
   # Genera manifest JSON
   {
     "caja_id": "...",
     "cert_thumbprint": "...",
     "expiry": "2076-01-01",
     "cosign_signature": "...",
     "ephemeral_pass_hash": "sha256(...)"  # password se entrega aparte
   }
   ```

2. **Transporte sneakernet**:
   - USB cosign-firmado (USB protegido contra escritura)
   - $EPHEMERAL_PASS entregado en sobre cerrado SEPARADO al USB
   - Custodia DUAL: nadie tiene USB + password simultáneamente

3. **Caja recibe + instala**:
   ```bash
   # Caja-side
   # Verifica cosign signature primero
   cosign verify-blob \
       --key /caja/cosign-pub.key \
       --signature manifest.cosign.sig \
       tde-{caja_id}.cer
   
   # Restaura cert en SQL Server local de la caja
   CREATE CERTIFICATE TDECertificate
       FROM FILE = 'C:\PaverOS\hsm\tde-{caja_id}.cer'
       WITH PRIVATE KEY (
           FILE = 'C:\PaverOS\hsm\tde-{caja_id}.pvk',
           DECRYPTION BY PASSWORD = '$EPHEMERAL_PASS'
       );
   ```

4. **Verificación post-instalación**:
   - Cert thumbprint debe coincidir con manifest
   - Backup desde caja debe restaurarse en Hub (smoke E2E)
   - Eliminar `.cer/.pvk` del filesystem caja tras instalar (cert vive solo en SQL Server)
   - Audit trail: `dbo.cert_distribution_log` con caja_id, fecha, thumbprint, operario

5. **Rotación**: cuando cert original expire (2076), repetir proceso con nuevo cert.

### Topología AG > 8 réplicas

SQL Server Enterprise soporta hasta 8 réplicas legibles síncronas en AG. Con 15 cajas H5 necesitamos:

**Opción A — Sub-AGs por empresa (recomendada)**:
- AG_PaverOS_Pàver (Hub + cajas empresa Pàver: 5 cajas)
- AG_PaverOS_Relem (Hub + cajas Relem: 5 cajas)
- AG_PaverOS_Fontime (Hub + cajas Fontime: 5 cajas)
- Cada AG ≤ 6 réplicas (Hub primary + Hub secondary + 4 cajas)

**Opción B — Log shipping híbrido**:
- AG con 8 réplicas críticas (Hub + Ingeniería + Producción + Calidad + Mantenimiento + Recambios + Logística + Compras)
- Log shipping cada 5 min para 7 cajas restantes (más async)

**Decisión H3 POC**: validar Opción A con 1 sub-AG (Pàver) + 1 caja.

---

## Consecuencias

### Positivas
1. **TISAX L4 cumplido**: cada caja con cert propio + custodia auditable
2. **Backup restaurable**: cualquier réplica puede restaurar en cualquier otra (mismo cert)
3. **Defense-in-depth**: USB + password separados (custodia dual)
4. **Auditable**: log distribución + cosign signature en cada paso
5. **PGO**: procedimiento documentado paso a paso

### Negativas / Mitigación

| Trade-off | Mitigación |
|---|---|
| Sneakernet manual = operativo costoso | Solo se hace 1 vez por caja (setup) + rotación cada N años |
| $EPHEMERAL_PASS en sobre físico | Custodia dual + audit trail con firma operario |
| USB puede perderse | USB protegido escritura + cosign signature → manipulación detectable |
| Rotación cert 2076 lejana pero compleja | Documentar HOY el procedimiento para que sea reproducible |

### Operación de emergencia: cert lost

Si caja pierde cert (sin backup local):
1. Caja queda inoperativa (BD no desencripta)
2. Director autoriza re-emisión desde HSM Hub
3. Repetir protocolo sneakernet con cert original (mismo thumbprint)
4. RTO máximo emergencia: 4 horas (incluye traslado sobre+USB)

---

## Plan implementación

### Fase H2
1. ✅ ADR-031 (este archivo)
2. Script `hub_sync export-tde-cert.ps1` (próximo sprint)
3. Tabla `dbo.cert_distribution_log` (migración V593)
4. Run-book operativo PDF para operario IT

### Fase H3 POC
5. Generar cert para 1 caja POC (Ingeniería)
6. Drill sneakernet: USB + sobre password
7. Validar restore backup desde caja en Hub
8. Eliminar `.cer/.pvk` filesystem post-install

### Fase H4 escalado
9. 5 cajas con cert propio
10. Drill rotación cert (simulación 2076)

---

## Firma

**Director Xavier Fontcuberta** firma 2026-05-30. Custodia private key Iron Mountain offline.

**Concilio**: Experto 31 DBA · 42 Legal/GDPR/TISAX · 11 IT Director · 32 DevOps.

**ADRs**: V529 · ADR-025 · ADR-029 matriz · ADR-030 Hub Sync.
