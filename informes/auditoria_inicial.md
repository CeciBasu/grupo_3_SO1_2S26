# Informe de auditoria EduLFS - inicial

- Herramienta: auditar.sh version 1.1
- Fecha y hora: 2026-12-12 09:58:59 -0300
- Equipo: mi-lfs - kernel 7.1.8-gfx
- Ejecutado por: root
- La herramienta no modifica la configuracion; solo escribe sus informes.

| Control | Estado | Evidencia | Explicacion |
|---|---|---|---|
| CAT-SSH-01 - Root sin acceso remoto directo | FAIL | PermitRootLogin prohibit-password | Root puede iniciar sesion por SSH (valor efectivo: prohibit-password) |
| CAT-SSH-03 - Acceso remoto limitado | FAIL | no cumplen: AllowUsers=(sin definir) MaxAuthTries=6 LoginGraceTime=120 MaxSessions=10 ClientAliveInterval=0 AllowTcpForwarding=yes | Faltan restricciones de usuarios o limites razonables de autenticacion y sesion |
| CAT-IDN-04 - Escalada de privilegios controlada | FAIL | su modo 4755 propietario root:root | Cualquier usuario puede ejecutar su, o el grupo autorizado no es wheel |
| CAT-PER-03 - Inventario SUID/SGID | FAIL | 19 encontrados; fuera de la lista: /usr/bin/chage /usr/bin/chfn /usr/bin/chsh /usr/bin/gpasswd /usr/bin/mount /usr/bin/newgidmap /usr/bin/newgrp /usr/bin/newuidmap /usr/bin/ping6 /usr/bin/traceroute /usr/bin/umount /usr/bin/wall /usr/libexec/ssh-keysign  | Hay binarios con SUID/SGID que no estan justificados |
| CAT-RED-01 - Puertos autorizados | FAIL | 12 sockets; no autorizados: 5353(systemd-resolve)@0.0.0.0 5355(systemd-resolve)@0.0.0.0 5353(systemd-resolve)@* 5355(systemd-resolve)@* 5355(systemd-resolve)@0.0.0.0 5355(systemd-resolve)@* | Hay puertos en escucha que no corresponden a un servicio autorizado |
| CAT-RED-02 - Parametros de red del kernel | FAIL | incumple: ipv4/all/accept_redirects=1 ipv4/all/send_redirects=1 ipv4/all/rp_filter=0 ipv4/default/accept_redirects=1 ipv4/default/send_redirects=1 ipv4/default/rp_filter=2 ipv4/eth0/accept_redirects=1 ipv4/eth0/send_redirects=1 ipv4/eth0/rp_filter=2 ipv4/eth1/accept_redirects=1 ipv4/eth1/send_redirects=1 ipv4/eth1/rp_filter=2 ipv4/lo/accept_redirects=1 ipv4/lo/send_redirects=1 ipv4/lo/rp_filter=2 ipv6/all/accept_redirects=1 ipv6/default/accept_redirects=1 ipv6/eth0/accept_redirects=1 ipv6/eth1/accept_redirects=1 ipv6/lo/accept_redirects=1 dmesg_restrict=0 sin-persistencia-en-/etc/sysctl.d: rp_filter accept_redirects dmesg_restrict | Algun parametro no es el esperado o no esta configurado para persistir |
| PROP-PERFIL-01 - Aislamiento de sshd.service | FAIL | no existe /etc/systemd/system/sshd.service.d/10-sandbox.conf (puntaje: 9.5) | sshd.service no tiene el aislamiento propio |
| PROP-PERFIL-02 - Estudiantes aislados entre si | FAIL | homes con permisos para grupo/otros: docente=755 estudiante1=755 | Un usuario puede leer el home de otro |

Resumen: PASS=0 FAIL=8 WARN=0
