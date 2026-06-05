# Unsealing Instructions — Caja-16 Recambios

## Cuándo se aplica
Al provisioning H3 inicial de la caja física, o tras rotación de cert (ADR-031).

## Quién puede desenmascarar
- Director Xavier Fontcuberta (ROL47 L7) — única persona con `.priv` key cosign
- Custodio Iron Mountain (offsite) — backup keys
- DPO (`dpo@paver.es`) — copia legal

## Materiales requeridos (sneakernet)

| Archivo | Procedencia | Destino runtime |
|---|---|---|
| `cosign_pub.key` | Director USB sealed | `/etc/paveros/caja-16/secrets/` |
| `tde_cert_pub.cer` | Director USB sealed | `/etc/paveros/caja-16/secrets/` |
| `gpg_pub.asc` | Director USB sealed | `/etc/paveros/caja-16/secrets/` |
| `db_replica_password` | Vault dome_iam (sealed-secret) | env var runtime |
| `hub_api_token` | Vault dome_iam | env var runtime |

## Proceso unsealing (15 min, una vez por caja)

1. **Verificar identidad** Director (biometría WebAuthn + presencia física)
2. **Insertar USB sealed** en caja física
3. **Ejecutar** `scripts/unseal_caja_16.ps1` (interactivo con Director)
4. **Verificar permisos** `icacls /etc/paveros/caja-16/secrets/ /grant paveros:R`
5. **Test verify** descarga 1 modelo + cosign verify
6. **Audit ledger** registra evento `CAJA-16-UNSEALED` con hash USB
7. **Director firma** evidencia + archiva en `compliance/iso_evidence/27001_keys_provisioning.md`

## Rotación cert (cada 12 meses ADR-031)

1. Director genera nuevo cosign key pair
2. Re-firma blobs modelos IA en Hub
3. Distribuye `.pub` nueva a 123 cajas vía sneakernet
4. Caja-16 verifica firma con nueva pub
5. Cert anterior pasa a `revisions/cosign_pub_2026-05.key` por compliance
6. Audit ledger registra rotación

## Si caja comprometida (ADR-036 quarantine)

1. Mesh peers stop accepting traffic from caja-16
2. Director revoca cert caja-16 en Hub
3. Investigación forense (logs Loki + audit_ledger)
4. Re-provisioning con nuevas keys
5. Reintegración a mesh tras Director firma OK

## NUNCA hacer

- ❌ Commitear `.priv` keys a git
- ❌ Enviar keys por email / Slack / WhatsApp
- ❌ Reutilizar keys entre cajas (cada caja = cert único)
- ❌ Continuar operación si cosign verify falla en modelo descargado
