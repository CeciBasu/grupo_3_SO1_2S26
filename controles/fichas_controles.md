# EduLFS - Fichas de los 8 controles (apartado 16)

Perfil: distribución educativa. `docente` administra (sudo vía `wheel`); los estudiantes (`estudiante1`, ...) son usuarios sin privilegios. Servicio principal: OpenSSH con unidad systemd propia (`sshd.service`).

Criterio de estados (apartado 18 del TP): **PASS** = la evidencia confirma el cumplimiento; **FAIL** = la evidencia confirma el incumplimiento; **WARN** = no se pudo concluir (falta evidencia, privilegio, dependencia o archivo). No hay puntaje ponderado.

Convenciones: las evidencias están en `/root/hardening/`. Salvo que se indique otra cosa, las verificaciones requieren **root**. En las pruebas con SSH, los comandos se ejecutan desde Windows con `ssh -p 2222 usuario@127.0.0.1`.

---

## 1. CAT-SSH-01 - Root sin acceso remoto directo

- **Aplicabilidad y riesgo:** el sistema se administra por SSH. Root es el usuario más conocido y el blanco de los ataques de fuerza bruta; permitir su login remoto elimina el paso de identificar a una persona y deja el sistema a un solo secreto de distancia.
- **Condición esperada:** `PermitRootLogin no`.
- **Verificación:** `/usr/sbin/sshd -T | grep -i '^permitrootlogin'` (root).
- **PASS / FAIL / WARN:**
  - PASS: el valor efectivo es `no`.
  - FAIL: el valor es cualquier otro (`yes`, `prohibit-password`, `forced-commands-only`).
  - WARN: no se pudo leer la configuración (falta `sshd`, no hay claves de host, error de sintaxis o falta de privilegios).
- **Hardening:** `PermitRootLogin no` en `/etc/ssh/sshd_config`; reiniciar `sshd`. Reversión: restaurar `/root/hardening/sshd_config.antes` y `systemctl restart sshd`.
- **Evidencia:** diff de `sshd_config.antes` contra `/etc/ssh/sshd_config`; `ssh_despues.txt`; prueba de `ssh root@127.0.0.1` rechazada.
- **Adaptación a LFS:** la directiva es estándar de OpenSSH. En LFS el `sshd_config` y la unidad `sshd.service` los escribe el grupo (no vienen de un paquete de distribución), y el control se verifica con `sshd -T`, que muestra la configuración efectiva.

## 2. CAT-SSH-03 - Acceso remoto limitado

- **Aplicabilidad y riesgo:** en un aula solo deben conectarse las cuentas conocidas. Limitar usuarios, intentos y sesiones, y cortar las sesiones inactivas, reduce la superficie del único servicio expuesto a la red.
- **Condición esperada:** `AllowUsers docente estudiante1`, `MaxAuthTries 3`, `LoginGraceTime 30`, `MaxSessions 3`, `ClientAliveInterval 300`, `ClientAliveCountMax 2`, `AllowTcpForwarding no`.
- **Verificación:** `/usr/sbin/sshd -T | grep -i -E '^(allowusers|maxauthtries|logingracetime|maxsessions|clientaliveinterval|clientalivecountmax|allowtcpforwarding)'` (root).
- **PASS / FAIL / WARN:**
  - PASS: `AllowUsers` es exactamente `docente estudiante1`, `MaxAuthTries` 1 a 4, `LoginGraceTime` 60 o menos, `MaxSessions` 4 o menos, `ClientAliveInterval` 1 a 600, `ClientAliveCountMax` 3 o menos y `AllowTcpForwarding no`.
  - FAIL: cualquiera de esos valores no cumple (la evidencia lista cuáles).
  - WARN: no se pudo leer la configuración efectiva (falta `sshd` o `sshd -T` no devuelve datos).
- **Hardening:** las directivas en `/etc/ssh/sshd_config`. Reversión: restaurar `sshd_config.antes` y reiniciar `sshd`.
- **Evidencia:** diff del archivo; prueba de rechazo (root y `nobody` rechazados, `estudiante1` entra).
- **Adaptación a LFS:** mismas directivas de OpenSSH, con `AllowUsers docente estudiante1` por el perfil educativo. Se validó con `sshd -t` antes de reiniciar y se probó el rechazo de `root` y `nobody` desde un cliente externo.

## 3. CAT-IDN-04 - Escalada de privilegios controlada

- **Aplicabilidad y riesgo:** `su` permite probar contraseñas de root desde cualquier cuenta. En un sistema con estudiantes, solo quien administra debe poder invocarlo.
- **Condición esperada:** `/usr/bin/su` con modo `4750`, propietario `root:wheel`; `sudo` solo para el grupo `wheel` (`%wheel ALL=(ALL) ALL`).
- **Verificación:** `stat -c '%a %U:%G' /usr/bin/su` (root).
- **PASS / FAIL / WARN:**
  - PASS: `/usr/bin/su` tiene grupo `wheel` y ningún permiso de ejecución para "otros" (objetivo `4750 root:wheel`).
  - FAIL: "otros" puede ejecutarlo (por ejemplo `4755`) o el grupo no es `wheel`.
  - WARN: `/usr/bin/su` no existe o no se puede consultar.
- **Hardening:** `chown root:wheel /usr/bin/su && chmod 4750 /usr/bin/su`. Reversión: `chmod 4755 /usr/bin/su && chown root:root /usr/bin/su`.
- **Evidencia:** `su_antes.txt` (4755 root:root) y `su_despues.txt` (4750 root:wheel; `estudiante1` recibe "Permiso denegado" y `docente` puede ejecutarlo).
- **Adaptación a LFS:** se restringió `su` por permisos del archivo (`root:wheel`, modo `4750`), porque en este LFS no se configuró `pam_wheel` para `su`. `sudo` ya estaba limitado al grupo `wheel`.

## 4. PROP-PERFIL-02 - Estudiantes aislados entre sí (control propio)

- **Aplicabilidad y riesgo:** en el perfil educativo conviven varios estudiantes en el mismo sistema. Si los homes son legibles por todos, un estudiante puede ver los trabajos de otro y los archivos del docente.
- **Condición esperada:** todos los homes con modo `700`; `HOME_MODE 0700` en `/etc/login.defs` para que los usuarios nuevos nazcan igual.
- **Verificación:** `stat -c '%a %n' /home/*` y `grep -E '^HOME_MODE' /etc/login.defs` (root).
- **PASS / FAIL / WARN:**
  - PASS: todos los homes son `700` y `HOME_MODE 0700` está definido.
  - FAIL: algún home tiene permisos para grupo u otros, o `HOME_MODE` no está definido (los usuarios nuevos nacerían en 755).
  - WARN: no se puede leer `/etc/login.defs` o no hay directorios en `/home`.
- **Hardening:** `chmod 700 /home/docente /home/estudiante1` y `HOME_MODE 0700` al final de `/etc/login.defs`. Reversión: `chmod 755` en los homes y borrar la línea de `HOME_MODE`.
- **Evidencia:** `aislamiento_antes.txt` (homes en 755, `estudiante1` listaba `/home/docente`) y `aislamiento_despues.txt` (homes en 700, `Permiso denegado`; cada usuario sigue usando su propio home).
- **Adaptación a LFS:** los homes nacían en 755 y `HOME_MODE` no estaba definido en `/etc/login.defs`, por lo que se agregó `HOME_MODE 0700` a mano y se aplicó `chmod 700` a los homes existentes.

## 5. CAT-PER-03 - Inventario y reducción de SUID/SGID

- **Aplicabilidad y riesgo:** cada binario con SUID/SGID corre con privilegios de root o de grupo y es un camino posible para escalar. En una estación de prácticas la mayoría no tiene función.
- **Condición esperada:** solo tienen SUID/SGID los seis binarios justificados: `passwd`, `sudo`, `su`, `ping`, `unix_chkpwd` y `dbus-daemon-launch-helper`.
- **Verificación:** `find / -xdev \( -perm -4000 -o -perm -2000 \) -type f` y comparar con la lista autorizada (root).
- **PASS / FAIL / WARN:**
  - PASS: todo binario con SUID/SGID encontrado está en la lista autorizada (la evidencia indica si falta alguno de la lista).
  - FAIL: aparece algún archivo SUID/SGID que no está en la lista.
  - WARN: no se pudo ejecutar `find` o recorrer el sistema.
- **Hardening:** `chmod u-s` sobre `chage`, `chfn`, `chsh`, `gpasswd`, `newgrp`, `newuidmap`, `newgidmap`, `mount`, `umount`, `traceroute`, `ping6` y `ssh-keysign`; `chmod g-s /usr/bin/wall`. Reversión: restaurar los modos guardados en `suid_modos_antes.txt` (`while read m o f; do chmod "$m" "$f"; done < suid_modos_antes.txt`).
- **Evidencia:** `suid_antes.txt` (20 entradas) y `suid_despues.txt` (6).
- **Limitación a documentar:** reinstalar un paquete restaura los bits; por eso la herramienta de auditoría comprueba el estado real.
- **Adaptación a LFS:** LFS no tiene gestor de paquetes que verifique permisos, así que el inventario se hace con `find` y la reducción con `chmod u-s`/`g-s`. Reinstalar un paquete restaura los bits, y por eso la auditoría comprueba el estado real.

## 6. CAT-RED-02 - Parámetros de red del kernel

- **Aplicabilidad y riesgo:** aceptar redirecciones ICMP o rutas de origen permite desviar el tráfico del sistema; `rp_filter` estricto descarta paquetes con origen falsificado. El sistema está expuesto por SSH, así que conviene que el kernel no confíe en la red.
- **Condición esperada:** en `all`, `default` y cada interfaz: `accept_redirects=0` (IPv4 e IPv6), `send_redirects=0`, `accept_source_route=0`, `rp_filter=1`; además `tcp_syncookies=1`, `ip_forward=0` y `kernel.dmesg_restrict=1`.
- **Verificación:** `sysctl -a 2>/dev/null | grep -E '\.(rp_filter|accept_redirects|accept_source_route|send_redirects) '` y `sysctl net.ipv4.tcp_syncookies net.ipv4.ip_forward kernel.dmesg_restrict` (root).
- **PASS / FAIL / WARN:**
  - PASS: todos los valores son los esperados en `all`, `default` y cada interfaz, y hay configuración persistente en `/etc/sysctl.d` para `rp_filter`, `accept_redirects` y `dmesg_restrict`.
  - FAIL: algún valor difiere (incluida una interfaz) o falta la persistencia.
  - WARN: `sysctl` no está disponible o no devuelve ningún parámetro.
- **Hardening:** `/etc/sysctl.d/99-edulfs-red.conf`, con valores para `all`, `default` y comodines `net.ipv4.conf.*`. En LFS hizo falta el comodín porque el archivo `50-default.conf` de systemd fija `rp_filter=2` en cada interfaz. Reversión: borrar el archivo y reiniciar.
- **Nota:** `kernel.dmesg_restrict=1` se verificó con `dmesg` como `estudiante1` ("Operación no permitida"). La persistencia se comprobó tras reiniciar (`red_per_despues_reinicio.txt`).
- **Evidencia:** `red_antes.txt` (aceptaba redirecciones; `rp_filter` en 0 y 2), `red_despues.txt` y `red_per_despues_reinicio.txt` (persistencia tras reinicio).
- **Adaptación a LFS:** se usó `/etc/sysctl.d/99-edulfs-red.conf`. Hizo falta agregar comodines por interfaz (`net.ipv4.conf.*`), porque systemd aplica de nuevo valores por interfaz (`rp_filter=2`) al levantar cada una. Se añadió `kernel.dmesg_restrict=1`.

## 7. CAT-RED-01 - Puertos autorizados

- **Aplicabilidad y riesgo:** cada puerto que escucha es un servicio atacable. El sistema solo necesita SSH; `systemd-resolved` abría además mDNS y LLMNR, que no se usan.
- **Condición esperada:** solo escuchan el `22/tcp` (sshd) y el `53` en `127.0.0.53` y `127.0.0.54` (resolución local); no hay `5353` ni `5355`.
- **Verificación:** `ss -tulnp` (root, para ver el proceso).
- **PASS / FAIL / WARN:**
  - PASS: solo escuchan el `22/tcp` de `sshd` y el `53` local de `systemd-resolved`.
  - FAIL: hay cualquier otro socket en escucha.
  - WARN: `ss` no está disponible o no devuelve sockets (falta de privilegios o de evidencia).
- **Hardening:** `/etc/systemd/resolved.conf.d/99-edulfs.conf` con `LLMNR=no` y `MulticastDNS=no`; reiniciar `systemd-resolved`. Reversión: borrar el archivo y reiniciar el servicio.
- **Evidencia:** `puertos_antes.txt` (12 sockets) y `puertos_despues.txt` (6); la resolución de nombres sigue funcionando (`getent hosts`).
- **Adaptación a LFS:** este LFS no tiene firewall (CAT-RED-03 quedó fuera de alcance), por lo que el control se resolvió cerrando los servicios innecesarios: `LLMNR=no` y `MulticastDNS=no` en `systemd-resolved`.

## 8. PROP-PERFIL-01 - Aislamiento de sshd.service (control propio)

- **Aplicabilidad y riesgo:** `sshd` es el único servicio expuesto y corre como root. Si se compromete, el sandbox de systemd limita lo que puede ver y modificar. Además, las sesiones de los estudiantes heredan el aislamiento y no pueden ver los procesos de otros.
- **Condición esperada:** drop-in `/etc/systemd/system/sshd.service.d/10-sandbox.conf` con `UMask=0027`, `ProtectHostname`, `ProtectClock`, `ProtectKernelModules`, `ProtectControlGroups`, `ProtectProc=invisible` y `ProtectKernelLogs`; puntaje de `systemd-analyze security` de 8.0 o menos.
- **Verificación:** `systemctl show sshd -p ProtectProc -p UMask` y `systemd-analyze security sshd.service --no-pager | tail -1` (root).
- **PASS / FAIL / WARN:**
  - PASS: existe el drop-in, `ProtectProc=invisible` y el puntaje es 8.0 o menos.
  - FAIL: no existe el drop-in, o `ProtectProc` no es `invisible`, o el puntaje es mayor que 8.0.
  - WARN: `systemd-analyze` no está disponible o no se pudo medir el puntaje.
- **Hardening:** el drop-in descrito arriba. Reversión: `rm /etc/systemd/system/sshd.service.d/10-sandbox.conf && systemctl daemon-reload && systemctl restart sshd`.
- **Evidencia:** `sandbox_antes.txt` (9.5), `sandbox_etapa1.txt` (8.2), `sandbox_etapa2.txt` (7.6); un `estudiante1` ve 140 procesos fuera del sandbox y 4 dentro.
- **Limitaciones a documentar:** (1) el systemd de este LFS se compiló sin seccomp (`-SECCOMP`), por lo que las directivas que dependen de él (`LockPersonality`, `RestrictRealtime`, `SystemCallArchitectures`, etc.) no tienen efecto y no se usaron; (2) las sesiones de usuario heredan el sandbox, por eso no se aplican `NoNewPrivileges`, `ProtectHome`, `ProtectSystem` ni `PrivateTmp`, que romperían `sudo`, los homes o la administración por SSH; (3) `ProtectKernelLogs` no bloquea `dmesg`: la restricción real la da `kernel.dmesg_restrict=1` (CAT-RED-02).
- **Adaptación a LFS:** se usó un drop-in de systemd para `sshd.service`. El systemd de este LFS se compiló sin seccomp (`-SECCOMP`), por lo que las directivas que dependen de él no tienen efecto y no se usaron; tampoco hay SELinux.