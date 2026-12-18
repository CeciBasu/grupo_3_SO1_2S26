# Plan de pruebas y resultados - EduLFS

Grupo 3 - SO1 2S26. Cada caso tiene: objetivo, pasos, resultado esperado, resultado obtenido y evidencia.

**Convenciones**
- Los identificadores `PRU-NN` se usan igual en el informe, el manual y el diario.
- Los 8 controles usan los mismos identificadores que `controles/fichas_controles.md` y `auditoria/auditar.sh`.
- Las rutas de evidencia son relativas a la raíz del repositorio.
- Los resultados "obtenidos" salen de los archivos de `evidencias/` y del `diario.md`. Al final hay una sección con otras evidencias (H9 y postura inicial del 09/12).

## Resumen

| ID | Prueba | Cubre | Estado |
|---|---|---|---|
| PRU-01 | Arranque independiente y systemd como PID 1 | Parte 1 | Completa |
| PRU-02 | Servicio en red después de reiniciar | Parte 1 | Completa |
| PRU-03 | Sesión gráfica ligera | Parte 1 | Completa |
| PRU-04 | Servicio principal (`sshd.service`): unidad, ciclo de vida y registros | Parte 2 | Completa |
| PRU-05 | CAT-SSH-01 | Control | Completa |
| PRU-06 | CAT-SSH-03 | Control | Completa |
| PRU-07 | CAT-IDN-04 | Control | Completa |
| PRU-08 | CAT-PER-03 | Control | Completa |
| PRU-09 | CAT-RED-01 | Control | Completa |
| PRU-10 | CAT-RED-02 | Control | Completa |
| PRU-11 | PROP-EDU-01 | Control propio | Completa |
| PRU-12 | PROP-EDU-02 | Control propio | Completa |
| PRU-13 | El hardening no rompió el servicio ni la administración | Hardening | Completa |
| PRU-14 | Repetición de la auditoría después del hardening | Auditoría | Completa |

---

## PRU-01 - Arranque independiente y systemd como PID 1

- **Objetivo:** demostrar que el LFS arranca solo (sin el anfitrión), con el kernel propio, y que systemd es el proceso 1.
- **Pasos:**
  1. Con el disco de LFS como disco de arranque, encender la VM; GRUB carga el kernel `7.1.8-gfx` (entrada por defecto, `set default=1`).
  2. Iniciar sesión.
  3. Ejecutar `uname -r`, `uptime -s`, `ps -p 1 -o pid,comm,args`, `findmnt /`, `lsblk -f` y `systemd-analyze`.
- **Resultado esperado:** el sistema llega al login de `mi-lfs`; el PID 1 es `systemd` (`/sbin/init`); la raíz es la partición ext4 de LFS.
- **Resultado obtenido:** kernel `7.1.8-gfx`, arranque a las 16:05:46 del 17/12. `ps -p 1` muestra `1 systemd /sbin/init`. La raíz `/` está en `/dev/sda1` (ext4, etiqueta `LFS`, UUID `57f1ff7d-a6e9-4644-943a-764f2767b6f5`, igual al de `grub.cfg`). `systemd-analyze`: 5,562 s de kernel + 1 min 9,250 s de userspace; `graphical.target` alcanzado.
- **Nota:** el disco de LFS se ve como `sdb` desde el anfitrión (Rocky) y como `sda` cuando LFS arranca solo; es el mismo disco.
- **Evidencia:** `evidencias/parte2/pruebas/pru01_arranque.txt`, `evidencias/parte1/recorrido_tecnico.txt` (fstab, montajes y recorrido del sistema), `config/lfs/grub.cfg`, `config/lfs/fstab`.

## PRU-02 - Servicio en red después de reiniciar

- **Objetivo:** comprobar que `sshd` arranca solo tras un reinicio y responde desde el anfitrión.
- **Pasos:**
  1. Reiniciar la VM.
  2. `systemctl is-enabled sshd`, `systemctl is-active sshd`, `systemctl status sshd`.
  3. `ss -tlnp` y `systemctl show -p MainPID sshd`.
  4. Desde el anfitrión: `ssh -p 2222 docente@127.0.0.1`.
- **Resultado esperado:** `sshd` habilitado y activo, escuchando en el puerto 22 con el mismo PID en `ss`, `systemctl show` y `systemctl status`; la conexión desde el anfitrión funciona.
- **Resultado obtenido:** `enabled` y `active`. `sshd.service` pasó a `active (running)` a las 16:05:58, 12 s después del arranque (16:05:46), sin intervención. `ss -tlnp` muestra `sshd` (pid 257) en `0.0.0.0:22` y `*:22`, y `systemd-resolve` solo en `127.0.0.53:53` y `127.0.0.54:53`. `MainPID=257` coincide con `ss` y con `systemctl status`. Hubo varias conexiones SSH aceptadas desde el anfitrión (10.0.2.2).
- **Evidencia:** `evidencias/parte2/pruebas/pru02_red.txt`, `evidencias/parte2/pruebas/pru04_servicio.txt`, `config/lfs/10-eth.network`.

## PRU-03 - Sesión gráfica ligera

- **Objetivo:** iniciar X con Fluxbox y ejecutar una aplicación gráfica, midiendo el consumo de recursos.
- **Pasos:**
  1. En la consola de la VM (tty1), como `docente`: `startx` (`~/.xinitrc` ejecuta `startfluxbox`).
  2. Abrir `xterm`.
  3. Por SSH: `ps -eo pid,user,%mem,%cpu,rss,comm,args --sort=-rss`, `free -h`, `df -h`, `systemctl is-active graphical.target`.
- **Resultado esperado:** aparece el escritorio Fluxbox con una terminal gráfica; X corre como `docente`; el consumo es bajo.
- **Resultado obtenido:**
  - Procesos: `startx`, `xinit`, `X :0 vt1` y `fluxbox`, todos como `docente`.
  - Memoria: 285 MiB usados de 7,8 GiB. Por proceso: X 114 060 KB, fluxbox 11 460 KB, xterm 11 016 KB.
  - Disco: 9,4 G usados (34 %).
  - `graphical.target` activo; systemd es el PID 1.
  - Medición anterior (07/12): 281 MiB con Fluxbox, frente a 153 MiB del sistema base sin X.
- **Evidencia:** `evidencias/parte2/pruebas/pru03_grafica.txt`, `evidencias/parte2/pruebas/evidencia-fluxbox.txt`, captura `evidencias/parte2/pruebas/pru03_fluxbox.png`, `evidencias/parte1/dependencias_X.txt` (bibliotecas de `/usr/bin/X`), `config/perfil/xinitrc` y `config/perfil/fluxbox/`.

## PRU-04 - Servicio principal: unidad propia y registros

- **Objetivo:** comprobar que `sshd.service` es una unidad escrita por el grupo, con el sandbox aplicado, y que sus eventos quedan en el journal.
- **Pasos:** `systemctl show sshd -p FragmentPath -p DropInPaths -p MainPID`; `systemctl status sshd`; `journalctl -u sshd -b`; ciclo `systemctl restart`, `stop` y `start` con `ss -tln` y `systemctl is-enabled`.
- **Resultado esperado:** la unidad es `/etc/systemd/system/sshd.service` con el drop-in `10-sandbox.conf`; el journal registra el inicio, las conexiones y las elevaciones con `sudo`.
- **Resultado obtenido:** `FragmentPath=/etc/systemd/system/sshd.service`, `DropInPaths=.../sshd.service.d/10-sandbox.conf`, `MainPID=257`. El journal muestra `Started Servicio SSH de EduLFS`, `Server listening on 0.0.0.0 port 22` y `:: port 22`, los logins `Accepted password for docente` y su desconexión, y el uso de `sudo` por `docente`. Las dos tareas previas (`ssh-keygen -A` y `sshd -t`) terminaron con `status=0/SUCCESS`. El ciclo de vida (18/12): tras `restart` el servicio queda `active (running)`; tras `stop` queda `inactive` y no hay escucha en el puerto 22; tras `start` vuelve a `active`, `enabled` y escuchando en `0.0.0.0:22` y `*:22` (PID 384). Las sesiones SSH abiertas sobreviven al reinicio porque la unidad usa `KillMode=process`, y por eso el journal muestra avisos "Found left-over process".
- **Evidencia:** `evidencias/parte2/pruebas/pru04_servicio.txt`, `evidencias/parte2/pruebas/pru02_red.txt`, `evidencias/parte2/pruebas/evidencia_sshd.txt` (ciclo de vida), `config/perfil/sshd.service`, `config/perfil/sshd_config`. La primera demostración del ciclo (28/11, PID 9261 a 9304) está en el `diario.md`.

---

## Pruebas de los 8 controles

En todas, la verificación automática es `auditar.sh` (la misma condición que describe la ficha). El estado inicial y el final salen de `informes/auditoria_inicial.md` y `informes/auditoria_final.md`.

## PRU-05 - CAT-SSH-01 Root sin acceso remoto directo

- **Objetivo:** comprobar que root no puede entrar por SSH.
- **Pasos:** `sshd -T | grep -i permitrootlogin`; intentar `ssh -p 2222 root@127.0.0.1`.
- **Esperado:** valor efectivo `no`; el login de root es rechazado.
- **Obtenido:** inicial `prohibit-password` (FAIL); final `PermitRootLogin no` (PASS); el intento de root fue rechazado ("maximum authentication attempts exceeded for invalid user root").
- **Evidencia:** `evidencias/parte2/hardening/ssh_despues.txt`, `evidencias/parte2/hardening/sshd_config.antes`, `evidencias/parte2/prueba_ssh_root_rechazado.txt`, `config/perfil/sshd_config`.

## PRU-06 - CAT-SSH-03 Acceso remoto limitado

- **Objetivo:** comprobar la restricción de usuarios y los límites de autenticación y sesión, con prueba de rechazo.
- **Pasos:** `sshd -T | grep -iE 'allowusers|maxauthtries|logingracetime|maxsessions|clientalive|allowtcpforwarding'`; intentar entrar como `root` y como `nobody`; entrar como `estudiante1`.
- **Esperado:** `AllowUsers docente estudiante1`, `MaxAuthTries 3`, `LoginGraceTime 30`, `MaxSessions 3`, `ClientAliveInterval 300`, `ClientAliveCountMax 2`, `AllowTcpForwarding no`; `root` y `nobody` rechazados; `estudiante1` entra.
- **Obtenido:** inicial FAIL (sin `AllowUsers`, `MaxAuthTries=6`, `LoginGraceTime=120`, `MaxSessions=10`, `AllowTcpForwarding=yes`); final PASS con los valores esperados; `root` y `nobody` rechazados y `estudiante1` entra.
- **Evidencia:** `evidencias/parte2/hardening/ssh_despues.txt`, `evidencias/parte2/prueba_ssh_root_rechazado.txt`, `config/perfil/sshd_config`.

## PRU-07 - CAT-IDN-04 Escalada de privilegios controlada

- **Objetivo:** comprobar que solo el grupo `wheel` puede usar `su`.
- **Pasos:** `stat -c '%a %U:%G' /usr/bin/su`; como `estudiante1` ejecutar `su`; como `docente` ejecutar `su -` y `sudo whoami`.
- **Esperado:** modo `4750 root:wheel`; `estudiante1` recibe "Permiso denegado"; `docente` puede.
- **Obtenido:** inicial `4755 root:root` (FAIL); final `4750 root:wheel` (PASS); `estudiante1` "Permiso denegado"; `docente` ejecuta `sudo whoami` y responde `root`.
- **Evidencia:** `evidencias/parte2/hardening/su_antes.txt`, `su_despues.txt`, `config/perfil/sudoers`, `config/perfil/sudoers.d/00-sudo`.

## PRU-08 - CAT-PER-03 Inventario SUID/SGID

- **Objetivo:** comprobar que solo tienen SUID/SGID los 6 binarios justificados.
- **Pasos:** `find / -xdev \( -perm -4000 -o -perm -2000 \) -type f` y comparar con la lista autorizada.
- **Esperado:** solo `passwd`, `sudo`, `su`, `ping`, `unix_chkpwd` y `dbus-daemon-launch-helper`.
- **Obtenido:** inicial FAIL (19 binarios; 13 fuera de la lista); final PASS (6 binarios).
- **Nota sobre los conteos:** `suid_antes.txt` tiene 20 líneas porque incluye la copia de respaldo `/root/hardening/su.antes`, que no es un binario del sistema; la auditoría cuenta 19. El 28/11 eran 16 (antes de instalar `sudo` y `unix_chkpwd`).
- **Evidencia:** `evidencias/parte2/hardening/suid_antes.txt`, `suid_despues.txt`, `suid_modos_antes.txt` (modos para revertir).

## PRU-09 - CAT-RED-01 Puertos autorizados

- **Objetivo:** comprobar que solo escuchan los puertos de servicios autorizados y asociados a procesos conocidos.
- **Pasos:** `ss -tulnp`; verificar que la resolución de nombres sigue funcionando (`getent hosts`).
- **Esperado:** solo `22/tcp` (sshd) y `53` local de `systemd-resolved`; sin `5353` ni `5355`.
- **Obtenido:** inicial FAIL (12 sockets, con 5353 y 5355 de `systemd-resolve`); final PASS (6 sockets); la resolución de nombres sigue funcionando. `pru02_red.txt` confirma el estado actual: solo `sshd` en el 22 y `systemd-resolve` en `127.0.0.53` y `127.0.0.54`.
- **Evidencia:** `evidencias/parte2/hardening/puertos_antes.txt`, `puertos_despues.txt`, `evidencias/parte2/pruebas/pru02_red.txt`, `config/hardening/99-edulfs.conf`.

## PRU-10 - CAT-RED-02 Parámetros de red del kernel

- **Objetivo:** comprobar redirects, source routing, `rp_filter`, SYN cookies y `dmesg_restrict`, y que persisten tras reiniciar.
- **Pasos:** `sysctl -a | grep -E '\.(rp_filter|accept_redirects|accept_source_route|send_redirects) '`; `sysctl net.ipv4.tcp_syncookies net.ipv4.ip_forward kernel.dmesg_restrict`; reiniciar y repetir; como `estudiante1` ejecutar `dmesg`.
- **Esperado:** valores seguros en `all`, `default` y cada interfaz, definidos en `/etc/sysctl.d/99-edulfs-red.conf`; `dmesg` rechazado para `estudiante1`.
- **Obtenido:** inicial FAIL (redirects aceptados, `rp_filter` en 0 y 2, `dmesg_restrict=0`, sin persistencia); final PASS, persistente tras reiniciar; `estudiante1` recibe "Operación no permitida" en `dmesg`.
- **Evidencia:** `evidencias/parte2/hardening/red_antes.txt`, `red_despues.txt`, `red_despues_sin_reinicio.txt`, `red_per_despues_reinicio.txt`, `99-edulfs-red.conf.antes`, `config/hardening/99-edulfs-red.conf`.

## PRU-11 - PROP-EDU-01 Aislamiento de sshd.service

- **Objetivo:** comprobar que `sshd.service` corre con el sandbox de systemd (drop-in propio) y que las sesiones solo ven sus procesos.
- **Pasos:** `systemctl show sshd -p ProtectProc -p UMask`; `systemd-analyze security sshd.service --no-pager | tail -1`; como `estudiante1` contar los procesos visibles.
- **Esperado:** existe `10-sandbox.conf`, `ProtectProc=invisible` y el puntaje es 8.0 o menos.
- **Obtenido:** puntaje 9.5 (FAIL) → 8.2 → 7.6 (PASS); `ProtectProc=invisible`; `estudiante1` ve 140 procesos fuera del sandbox y 4 dentro; el valor 7.6 se mantuvo tras reiniciar. `pru02_red.txt` muestra el drop-in cargado en la unidad.
- **Evidencia:** `evidencias/parte2/hardening/sandbox_antes.txt`, `sandbox_etapa1.txt`, `sandbox_etapa2.txt`, `sshd.service.antes`, `config/hardening/10-sandbox.conf`.

## PRU-12 - PROP-EDU-02 Estudiantes aislados entre sí

- **Objetivo:** comprobar que un estudiante no puede leer el home de otro usuario y que los usuarios nuevos nacen con home privado.
- **Pasos:** `stat -c '%a %n' /home/*`; `grep -E '^HOME_MODE' /etc/login.defs`; como `estudiante1` ejecutar `ls /home/docente` y usar su propio home.
- **Esperado:** homes en `700` y `HOME_MODE 0700`; "Permiso denegado" sobre el home ajeno; el propio funciona.
- **Obtenido:** inicial FAIL (homes en 755; `estudiante1` listaba `/home/docente`); final PASS (2 homes en 700, `HOME_MODE=0700`); `ls /home/docente` devuelve "Permiso denegado" y el home propio funciona.
- **Evidencia:** `evidencias/parte2/hardening/aislamiento_antes.txt`, `aislamiento_despues.txt`, `login.defs.antes`.

---

## PRU-13 - El hardening no rompió el servicio ni la administración autorizada

- **Objetivo:** demostrar que, con las 8 medidas aplicadas, el servicio principal y la administración siguen funcionando.
- **Pasos:** aplicar `aplicar_hardening.sh --aplicar`; reiniciar la VM; entrar por SSH como `docente` y `estudiante1`; ejecutar `sudo whoami` como `docente`; comprobar `systemctl status sshd` y que el home propio funciona.
- **Esperado:** `docente` y `estudiante1` entran y trabajan; `docente` obtiene privilegios con `sudo`; `root` y usuarios no autorizados quedan rechazados; `sshd` activo.
- **Obtenido:** tras el reinicio del 12/12 (arranque a las 10:04:16), `estudiante1` entra y recibe "Permiso denegado" en `su` y en `ls /home/docente`; `docente` ejecuta `sudo whoami` y responde `root`; `root` es rechazado. El 17/12 el servicio arrancó solo tras otro reinicio y `docente` usó `sudo` (PRU-02 y PRU-04). La VM mostró un aborto de VirtualBox tras `reboot` el 12/12 (errores `vmwgfx` "unsupported hypervisor", ya presentes el 9/12), que no se relacionó con el hardening.
- **Evidencia:** `evidencias/parte2/prueba_ssh_root_rechazado.txt`, `evidencias/parte2/hardening/ssh_despues.txt`, `su_despues.txt`, `aislamiento_despues.txt`, `evidencias/parte2/pruebas/pru04_servicio.txt`.

## PRU-14 - Repetición de la auditoría después del hardening

- **Objetivo:** ejecutar la misma auditoría (mismos 8 controles) antes y después y comparar.
- **Pasos:** restaurar la snapshot `antes_del_hardening`; `auditar.sh --inicial`; `aplicar_hardening.sh --aplicar`; `auditar.sh --final`; `auditar.sh --comparar`.
- **Esperado:** el conteo cambia de FAIL a PASS en los controles corregidos; la herramienta no modifica el sistema.
- **Obtenido:**

| Ejecución | PASS | FAIL | WARN |
|---|---|---|---|
| Inicial (12/12 09:58) | 0 | 8 | 0 |
| Final (12/12 10:00) | 8 | 0 | 0 |

  Tras el reinicio posterior, `auditar.sh --ver` también dio PASS=8.
- **Evidencia:** `informes/auditoria_inicial.md`, `informes/auditoria_final.md`, `informes/comparacion.md`, `evidencias/parte2/auditoria_inicial.tsv`, `auditoria_final.tsv`.

---

## Otras evidencias

- **Hallazgo H9 (longitud mínima de contraseñas).** `PASS_MIN_LEN` de `/etc/login.defs` no tiene efecto con PAM; se agregó `obscure minlen=8` a la línea `pam_unix.so` de `/etc/pam.d/system-password`. Pasos: respaldo del archivo, cambio con `sed`, `diff`, y prueba de `passwd` con un usuario temporal (borrado después). Resultado: una contraseña corta se rechaza ("Debe elegir una contraseña más larga") y una larga se acepta. El cambio se hizo el 10/12; se repitió el 18/12 en la VM para dejar evidencia con respaldo. Archivos: `evidencias/parte2/hardening/system-password.antes`, `system-password.despues`, `system-password.diff` y `prueba_passwd.txt`.
- **Postura inicial del sistema completo (09/12).** `evidencias/parte2/postura_inicial/20261209_1906/`, junto a la del 28/11 (`20261128_1538`).
