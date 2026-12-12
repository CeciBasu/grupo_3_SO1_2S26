# Informe de auditoria EduLFS - final

- Herramienta: auditar.sh version 1.1
- Fecha y hora: 2026-12-12 10:00:52 -0300
- Equipo: mi-lfs - kernel 7.1.8-gfx
- Ejecutado por: root
- La herramienta no modifica la configuracion; solo escribe sus informes.

| Control | Estado | Evidencia | Explicacion |
|---|---|---|---|
| CAT-SSH-01 - Root sin acceso remoto directo | PASS | PermitRootLogin no | La configuracion efectiva impide el login directo de root |
| CAT-SSH-03 - Acceso remoto limitado | PASS | AllowUsers=(docente estudiante1) MaxAuthTries=3 LoginGraceTime=30 MaxSessions=3 ClientAlive=300/2 TcpForwarding=no | SSH restringe usuarios y aplica limites de autenticacion y sesion. La prueba de rechazo se documenta en el plan de pruebas |
| CAT-IDN-04 - Escalada de privilegios controlada | PASS | su modo 4750 propietario root:wheel | Solo el grupo wheel puede ejecutar su (objetivo 4750 root:wheel) |
| CAT-PER-03 - Inventario SUID/SGID | PASS | 6 binarios con SUID/SGID | Todos los binarios SUID/SGID estan en la lista justificada |
| CAT-RED-01 - Puertos autorizados | PASS | 6 sockets, todos autorizados (22/sshd y 53 local de systemd-resolved) | Los puertos en escucha coinciden con los servicios autorizados y sus procesos |
| CAT-RED-02 - Parametros de red del kernel | PASS | valores correctos en all, default e interfaces; persistentes en /etc/sysctl.d | El kernel no acepta redirecciones ni rutas de origen, usa rp_filter estricto y SYN cookies |
| PROP-PERFIL-01 - Aislamiento de sshd.service | PASS | ProtectProc=invisible; puntaje 7.6 | El servicio corre con sandbox y las sesiones solo ven sus propios procesos |
| PROP-PERFIL-02 - Estudiantes aislados entre si | PASS | 2 homes en 700; HOME_MODE=0700 | Los homes existentes y los futuros quedan inaccesibles para otros usuarios |

Resumen: PASS=8 FAIL=0 WARN=0
