# 07-cosign-keys/ - Claves publicas cosign (placeholder)

Esta carpeta acumulara las claves publicas cosign vigentes para
verificar firmas en el mesh PaverOS:

- Firmas en blobs Modelfile (Modelfile.paverbd-security, etc.).
- Firmas en payloads NATS entre cajas.
- Firmas en backups TDE distribuidos (ADR-031).
- Firmas en updates de modelos LLM federados (ADR-036).
- Firmas en migraciones SQL antes de ejecutar.

## Estado actual: VACIO (2026-06-03)

Las claves publicas vigentes viven en `F:/PaverOS/.secrets/cosign/`
(ACL Director-only segun feedback-secrets-solo-director). NUNCA se
copian aqui las claves privadas. Solo las PUBLICAS pueden replicarse
al corpus.

## Politica de rotacion

- Rotacion anual obligatoria.
- Rotacion inmediata si compromise sospechado.
- Doble cadena: clave Hub + clave HSM.
- Director firma cada clave nueva con clave anterior (chain of trust).

## Anti-patron

- NUNCA copiar `.secret` o `.priv` aqui.
- NUNCA commitear claves privadas al git.
- NUNCA enviar claves por canales sin cifrado E2E.

## Referencias

- ADR-031 TDE backup + cert distribution.
- ADR-036 mesh federated learning bidireccional.
- feedback-secrets-solo-director (ACL Director-only).
- feedback-claude-code-sin-admin-separation-of-duties.
