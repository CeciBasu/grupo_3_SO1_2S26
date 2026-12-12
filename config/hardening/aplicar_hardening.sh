#!/bin/bash
# aplicar_hardening.sh - Aplica y revierte las medidas de hardening de EduLFS
#
# Es independiente de auditar.sh (la auditoria no modifica nada; este script si).
# Cubre los 8 controles y el ajuste de longitud minima de contrasenas:
#   CAT-SSH-01, CAT-SSH-03, CAT-IDN-04, CAT-PER-03, CAT-RED-01, CAT-RED-02,
#   PROP-PERFIL-01, PROP-PERFIL-02  (+ minlen=8 en PAM)
#
# Uso (como root):
#   aplicar_hardening.sh --aplicar     aplica las medidas (con respaldo previo)
#   aplicar_hardening.sh --revertir    vuelve al estado respaldado
#   aplicar_hardening.sh --ayuda
#
# Respaldo: /root/hardening/respaldo-script (se crea una sola vez, en la primera ejecucion).
# Recomendacion: abrir una segunda sesion SSH antes de aplicar.

VERSION="1.0"
RESP="/root/hardening/respaldo-script"
USUARIOS_SSH="docente estudiante1"
CREADOS="/etc/sysctl.d/99-edulfs-red.conf
/etc/systemd/resolved.conf.d/99-edulfs.conf
/etc/systemd/system/sshd.service.d/10-sandbox.conf"
CAMBIAR_MODO="/usr/bin/chage /usr/bin/chfn /usr/bin/chsh /usr/bin/gpasswd /usr/bin/newgrp
/usr/bin/newuidmap /usr/bin/newgidmap /usr/bin/mount /usr/bin/umount /usr/bin/traceroute
/usr/bin/ping6 /usr/bin/wall /usr/libexec/ssh-keysign"

info() { printf '[%s] %s\n' "$1" "$2"; }
fallo() { printf '[ERROR] %s\n' "$1" >&2; exit 1; }

respaldar() {
    local f
    mkdir -p "$RESP" || fallo "no se pudo crear $RESP"
    for f in /etc/ssh/sshd_config /etc/login.defs /etc/pam.d/system-password; do
        [ -e "$f" ] && [ ! -e "$RESP/$(basename "$f")" ] && cp -p "$f" "$RESP/$(basename "$f")"
    done
    if [ ! -e "$RESP/modos_antes.txt" ]; then
        {
            for f in /usr/bin/su $CAMBIAR_MODO; do
                [ -e "$f" ] && stat -c '%a %U:%G %n' "$f"
            done
            find /home -mindepth 1 -maxdepth 1 -type d ! -name 'lost+found' -exec stat -c '%a %U:%G %n' {} \;
        } > "$RESP/modos_antes.txt"
    fi
}

# ---- SSH: CAT-SSH-01 y CAT-SSH-03 ----
hardening_ssh() {
    local f=/etc/ssh/sshd_config tmp blq
    [ -x /usr/sbin/sshd ] || fallo "sshd no esta instalado"
    tmp=$(mktemp); blq=$(mktemp)
    cat > "$blq" << EOF
# BEGIN EduLFS hardening (aplicar_hardening.sh)
PermitRootLogin no
AllowUsers $USUARIOS_SSH
MaxAuthTries 3
LoginGraceTime 30
MaxSessions 3
ClientAliveInterval 300
ClientAliveCountMax 2
AllowTcpForwarding no
# END EduLFS hardening
EOF
    # quitar un bloque previo y comentar directivas en conflicto (sshd usa la primera que lee)
    sed '/^# BEGIN EduLFS hardening/,/^# END EduLFS hardening/d' "$f" \
      | sed -E 's/^[[:space:]]*(PermitRootLogin|AllowUsers|MaxAuthTries|LoginGraceTime|MaxSessions|ClientAliveInterval|ClientAliveCountMax|AllowTcpForwarding)([[:space:]=])/# EduLFS-previo: \1\2/I' > "$tmp.base"
    { cat "$blq"; cat "$tmp.base"; } > "$tmp"
    if /usr/sbin/sshd -t -f "$tmp" 2>/dev/null; then
        cat "$tmp" > "$f"
        info OK "sshd_config actualizado (CAT-SSH-01 y CAT-SSH-03)"
    else
        rm -f "$tmp" "$tmp.base" "$blq"
        fallo "la configuracion nueva de sshd no valida; no se modifico sshd_config"
    fi
    rm -f "$tmp" "$tmp.base" "$blq"
}

# ---- CAT-IDN-04 ----
hardening_su() {
    [ -e /usr/bin/su ] || fallo "/usr/bin/su no existe"
    getent group wheel >/dev/null || fallo "el grupo wheel no existe"
    chown root:wheel /usr/bin/su && chmod 4750 /usr/bin/su
    info OK "su con modo 4750 root:wheel (CAT-IDN-04)"
}

# ---- PROP-PERFIL-02 ----
hardening_homes() {
    local d
    while IFS= read -r d; do chmod 700 "$d"; done < <(find /home -mindepth 1 -maxdepth 1 -type d ! -name 'lost+found')
    sed -i '/^HOME_MODE/d' /etc/login.defs
    echo "HOME_MODE 0700" >> /etc/login.defs
    info OK "homes en 700 y HOME_MODE 0700 (PROP-PERFIL-02)"
}

# ---- CAT-PER-03 ----
hardening_suid() {
    local f
    for f in $CAMBIAR_MODO; do
        [ -e "$f" ] && chmod u-s "$f"
    done
    [ -e /usr/bin/wall ] && chmod g-s /usr/bin/wall
    info OK "SUID/SGID quitado a los binarios no justificados (CAT-PER-03)"
}

# ---- CAT-RED-02 ----
hardening_sysctl() {
    cat > /etc/sysctl.d/99-edulfs-red.conf << "EOF"
# CAT-RED-02: parametros de red del kernel (EduLFS)
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.default.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.tcp_syncookies = 1
net.ipv4.ip_forward = 0
net.ipv6.conf.all.accept_redirects = 0
net.ipv6.conf.default.accept_redirects = 0
net.ipv6.conf.all.accept_source_route = 0
net.ipv6.conf.default.accept_source_route = 0
net.ipv6.conf.all.forwarding = 0
kernel.dmesg_restrict = 1

# Valores por interfaz (el kernel usa el mas permisivo entre all y la interfaz)
net.ipv4.conf.*.accept_redirects = 0
net.ipv4.conf.*.send_redirects = 0
net.ipv4.conf.*.accept_source_route = 0
net.ipv4.conf.*.rp_filter = 1
net.ipv6.conf.*.accept_redirects = 0
net.ipv6.conf.*.accept_source_route = 0
EOF
    sysctl --system > /dev/null 2>&1
    info OK "parametros de red aplicados y persistentes (CAT-RED-02)"
}

# ---- CAT-RED-01 ----
hardening_resolved() {
    mkdir -p /etc/systemd/resolved.conf.d
    cat > /etc/systemd/resolved.conf.d/99-edulfs.conf << "EOF"
# CAT-RED-01: cerrar mDNS (5353) y LLMNR (5355)
[Resolve]
LLMNR=no
MulticastDNS=no
EOF
    systemctl restart systemd-resolved
    info OK "mDNS y LLMNR desactivados (CAT-RED-01)"
}

# ---- PROP-PERFIL-01 ----
hardening_sandbox() {
    mkdir -p /etc/systemd/system/sshd.service.d
    cat > /etc/systemd/system/sshd.service.d/10-sandbox.conf << "EOF"
[Service]
UMask=0027
ProtectHostname=yes
ProtectClock=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
ProtectProc=invisible
ProtectKernelLogs=yes
EOF
    systemctl daemon-reload
    /usr/sbin/sshd -t || fallo "sshd -t fallo; no se reinicia sshd"
    systemctl restart sshd
    info OK "sandbox de sshd.service aplicado (PROP-PERFIL-01)"
}

# ---- Hallazgo H9: longitud minima de contrasenas ----
hardening_pam() {
    local f=/etc/pam.d/system-password
    if grep -q 'pam_unix.so.*obscure' "$f"; then
        info OK "PAM ya tiene obscure/minlen"
    else
        sed -i 's/^\(password[[:space:]]\+required[[:space:]]\+pam_unix.so.*\)$/\1 obscure minlen=8/' "$f"
        info OK "pam_unix con obscure minlen=8 (hallazgo H9)"
    fi
}

aplicar() {
    respaldar
    hardening_ssh
    hardening_su
    hardening_homes
    hardening_suid
    hardening_sysctl
    hardening_resolved
    hardening_sandbox
    hardening_pam
    info FIN "Hardening aplicado. Ejecute: auditar.sh --final"
}

revertir() {
    local f m o p
    [ -d "$RESP" ] || fallo "no existe $RESP: no hay respaldo del que revertir"
    [ -e "$RESP/sshd_config" ]      && cp -p "$RESP/sshd_config" /etc/ssh/sshd_config
    [ -e "$RESP/login.defs" ]       && cp -p "$RESP/login.defs" /etc/login.defs
    [ -e "$RESP/system-password" ]  && cp -p "$RESP/system-password" /etc/pam.d/system-password
    while IFS= read -r f; do rm -f "$f"; done <<< "$CREADOS"
    if [ -e "$RESP/modos_antes.txt" ]; then
        while read -r m o p; do
            [ -e "$p" ] && chown "$o" "$p" && chmod "$m" "$p"
        done < "$RESP/modos_antes.txt"
    fi
    systemctl daemon-reload
    /usr/sbin/sshd -t && systemctl restart sshd
    systemctl restart systemd-resolved
    info FIN "Revertido. Los valores de sysctl en memoria vuelven a los originales al reiniciar la VM."
}

case "${1:-}" in
    --aplicar)  [ "$(id -u)" -eq 0 ] || fallo "debe ejecutarse como root"; aplicar ;;
    --revertir) [ "$(id -u)" -eq 0 ] || fallo "debe ejecutarse como root"; revertir ;;
    -h|--ayuda|"") sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//' ;;
    *) echo "Opcion desconocida: $1" >&2; exit 2 ;;
esac
