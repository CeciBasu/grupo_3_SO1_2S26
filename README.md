# grupo_3_SO1_2S26 - EduLFS

Trabajo Práctico Integrador - Sistemas Operativos 1 - 2026

## Datos del grupo

- **Grupo:** 3
- **Integrante:** Cecilia Basualdo
- **Versión del libro LFS:** 13.1-systemd (publicada el 2026-09-01)
- **BLFS:** 13.1-systemd

## Qué es EduLFS

EduLFS es un Linux From Scratch (systemd) pensado como **estación de prácticas para un aula**: un docente administra el sistema y los estudiantes entran por SSH con cuentas sin privilegios.

| Aspecto | Definición |
|---|---|
| Nombre | EduLFS |
| Propósito | Sistema educativo accesible por SSH, con sesión gráfica ligera, auditable y endurecido |
| Usuario objetivo | `docente` (administra con `sudo`, grupo `wheel`) y `estudiante1`, ... (usuarios sin privilegios) |
| Hardware objetivo | Máquina virtual de VirtualBox, 4 vCPU, ~8 GiB de RAM, disco de 30 GB dedicado a LFS |
| Servicio principal | OpenSSH 10.6p2 con unidad systemd propia (`sshd.service`) |
| Entorno gráfico | Xorg + Fluxbox 1.3.7 (BLFS), iniciado con `startx` |

## Componentes principales

- **Kernel:** `7.1.8-gfx` (compilado con `DRM_VMWGFX` para la sesión gráfica).
- **Arranque:** GRUB (BIOS), instalado en el disco de LFS.
- **Init y servicios:** systemd como PID 1; red con `systemd-networkd`.
- **Acceso remoto:** OpenSSH, con reenvío de puertos de VirtualBox (anfitrión `2222` → LFS `22`).
- **Seguridad:** Linux-PAM, Sudo y Shadow con PAM.
- **Anfitrión de construcción:** Rocky Linux.

## Estructura del repositorio

| Carpeta / archivo | Contenido |
|---|---|
| `diario.md` | Diario de construcción (fecha, tarea, decisiones, problemas, solución, evidencia) |
| `docs/` | Informe técnico y manual técnico |
| `config/lfs/` | Archivos para reproducir el arranque y la base (`.config` del kernel, `grub.cfg`, `fstab`, red) |
| `config/perfil/` | Configuración del perfil (unidad `sshd.service`, `sshd_config`) |
| `config/hardening/` | `aplicar_hardening.sh` y la configuración que aplica |
| `auditoria/` | `auditar.sh`, la herramienta de auditoría |
| `controles/` | `fichas_controles.md`: ficha de cada uno de los 8 controles |
| `pruebas/` | `plan-de-pruebas.md` (casos PRU-01 a PRU-14) |
| `informes/` | Auditoría inicial, final y comparación |
| `evidencias/parte1/` | Evidencias de la construcción del LFS |
| `evidencias/parte2/` | Postura inicial, hardening y auditorías |
| `ia/registro-ia.md` | Registro de uso de inteligencia artificial |

## Controles de seguridad

Seis del catálogo de la cátedra y dos propios. Los identificadores son los mismos en las fichas, el código, los informes y las pruebas.

| ID | Control |
|---|---|
| CAT-SSH-01 | Root sin acceso remoto directo |
| CAT-SSH-03 | Acceso remoto limitado |
| CAT-IDN-04 | Escalada de privilegios controlada |
| CAT-PER-03 | Inventario SUID/SGID |
| CAT-RED-01 | Puertos autorizados |
| CAT-RED-02 | Parámetros de red del kernel |
| PROP-PERFIL-01 | Aislamiento de `sshd.service` (propio) |
| PROP-PERFIL-02 | Estudiantes aislados entre sí (propio) |

## Cómo usar la herramienta de auditoría

`auditar.sh` está escrita en Bash, solo lee el sistema (no modifica nada) y se ejecuta como root dentro del LFS. Informa cada control como **PASS**, **FAIL** o **WARN** (WARN = no se pudo concluir; nunca cuenta como cumplimiento).

```
auditar.sh --inicial     # guarda el resultado como estado inicial
auditar.sh --final       # guarda el resultado como estado final
auditar.sh --ver         # muestra el resultado sin guardar
auditar.sh --comparar    # compara inicial y final (conteos y tabla)
auditar.sh --version
```

Los informes se guardan en `/root/auditoria` dentro de la VM. Los resultados de esta entrega están en `informes/` y `evidencias/parte2/`.

## Cómo aplicar y revertir el hardening

El hardening está separado de la auditoría, en `config/hardening/aplicar_hardening.sh` (como root, de preferencia con una segunda sesión SSH abierta):

```
aplicar_hardening.sh --aplicar     # aplica las medidas, con respaldo previo
aplicar_hardening.sh --revertir    # vuelve al estado respaldado
```

El respaldo queda en `/root/hardening/respaldo-script`.

## Resultado de la comparación

| Ejecución | PASS | FAIL | WARN |
|---|---|---|---|
| Inicial | 0 | 8 | 0 |
| Final | 8 | 0 | 0 |

Detalle por control en `informes/comparacion.md`.

## Estado de la entrega

| Elemento | Estado |
|---|---|
| LFS construido, arranque independiente y systemd | Hecho |
| Servicio en red (SSH) y sesión gráfica | Hecho |
| Herramienta de auditoría y hardening | Hecho |
| Fichas de los 8 controles | Hecho |
| Informes de auditoría inicial y final | Hecho |
| Diario y registro de IA | Hecho |
| Plan de pruebas | Escrito; falta completar evidencias marcadas como pendientes |
| Archivos de `config/lfs/` y `config/perfil/` | Hecho |
| Informe técnico y manual técnico (`docs/`) | Hecho |

## Referencias

- Linux From Scratch 13.1 (edición systemd): https://www.linuxfromscratch.org/lfs/view/stable-systemd/
- Beyond Linux From Scratch 13.1 (systemd): https://www.linuxfromscratch.org/blfs/view/stable-systemd/
- Center for Internet Security. CIS Critical Security Controls v8.1.
