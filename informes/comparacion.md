# Comparacion de auditorias EduLFS (inicial vs final)

- Herramienta: auditar.sh version 1.1
- Generado: 2026-12-12 10:00:52 -0300

| Ejecucion | PASS | FAIL | WARN |
|---|---|---|---|
| Inicial | 0 | 8 | 0 |
| Final | 8 | 0 | 0 |

| Control | Inicial | Final | Cambio | Medida que explica el cambio |
|---|---|---|---|---|
| CAT-SSH-01 - Root sin acceso remoto directo | FAIL | PASS | FAIL -> PASS | PermitRootLogin no en sshd_config |
| CAT-SSH-03 - Acceso remoto limitado | FAIL | PASS | FAIL -> PASS | AllowUsers y limites de autenticacion y sesion en sshd_config |
| CAT-IDN-04 - Escalada de privilegios controlada | FAIL | PASS | FAIL -> PASS | su con modo 4750 root:wheel |
| CAT-PER-03 - Inventario SUID/SGID | FAIL | PASS | FAIL -> PASS | Se quito SUID/SGID a los binarios no justificados |
| CAT-RED-01 - Puertos autorizados | FAIL | PASS | FAIL -> PASS | LLMNR=no y MulticastDNS=no en systemd-resolved |
| CAT-RED-02 - Parametros de red del kernel | FAIL | PASS | FAIL -> PASS | /etc/sysctl.d/99-edulfs-red.conf |
| PROP-PERFIL-01 - Aislamiento de sshd.service | FAIL | PASS | FAIL -> PASS | Drop-in sshd.service.d/10-sandbox.conf |
| PROP-PERFIL-02 - Estudiantes aislados entre si | FAIL | PASS | FAIL -> PASS | Homes en 700 y HOME_MODE 0700 |
