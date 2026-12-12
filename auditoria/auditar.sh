#!/bin/bash
# auditar.sh - Herramienta de auditoria de EduLFS
#
# Automatiza 8 controles: 6 del catalogo de la catedra y 2 propios.
# NO modifica la configuracion del sistema: solo lee y escribe sus informes en
# /root/auditoria. El hardening se aplica con aplicar_hardening.sh (aparte).
#
# Estados (apartado 18 del TP):
#   PASS  la evidencia confirma la condicion de cumplimiento
#   FAIL  la evidencia confirma un incumplimiento
#   WARN  no se pudo concluir (falta evidencia, privilegio, dependencia o archivo)
#
# Uso (como root):
#   auditar.sh --inicial    guarda el resultado como estado inicial
#   auditar.sh --final      guarda el resultado como estado final
#   auditar.sh --ver        muestra el resultado sin guardar
#   auditar.sh --comparar   compara el inicial con el final (conteos y tabla)
#   auditar.sh --version    muestra la version
#
# Codigo de salida: 0 si no hay FAIL ni WARN, 1 si hay FAIL, 3 si solo hay WARN,
# 2 si hay error de uso.

VERSION="1.1"
LC_ALL=C
export LC_ALL

# ---- Parametros del perfil (ajustar aqui si cambia algo) ----
ID_P1="PROP-PERFIL-01"          # aislamiento de sshd.service
ID_P2="PROP-PERFIL-02"          # estudiantes aislados entre si
DIR="${AUDITAR_DIR:-/root/auditoria}"
USUARIOS_SSH="docente estudiante1"
SUID_AUTORIZADOS="/usr/bin/passwd
/usr/bin/ping
/usr/bin/su
/usr/bin/sudo
/usr/libexec/dbus-daemon-launch-helper
/usr/sbin/unix_chkpwd"
DROPIN_SSHD="/etc/systemd/system/sshd.service.d/10-sandbox.conf"
PUERTOS_UMBRAL_SANDBOX="8.0"

# ---- Utilidades ----
TMP=""
n_pass=0; n_warn=0; n_fail=0

registrar() {   # registrar ID "Nombre" ESTADO "evidencia" "explicacion"
    local id="$1" nombre="$2" estado="$3" evid="$4" expl="$5"
    case "$estado" in
        PASS) n_pass=$((n_pass + 1)) ;;
        WARN) n_warn=$((n_warn + 1)) ;;
        FAIL) n_fail=$((n_fail + 1)) ;;
    esac
    printf '%-15s %-5s %s\n' "$id" "$estado" "$nombre"
    printf '    Evidencia:   %s\n    Explicacion: %s\n' "$evid" "$expl"
    printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$estado" "$nombre" "$evid" "$expl" >> "$TMP"
}

es_numero() { case "$1" in ''|*[!0-9]*) return 1 ;; *) return 0 ;; esac; }

# ---- CAT-SSH-01: Root sin acceso remoto directo ----
c_ssh01() {
    local id="CAT-SSH-01" nom="Root sin acceso remoto directo" v
    if [ ! -x /usr/sbin/sshd ]; then
        registrar "$id" "$nom" WARN "/usr/sbin/sshd no existe" \
            "Sin sshd no se puede leer la configuracion efectiva; no se concluye"; return
    fi
    v=$(/usr/sbin/sshd -T 2>/dev/null | awk 'tolower($1)=="permitrootlogin"{print tolower($2); exit}')
    case "$v" in
        no) registrar "$id" "$nom" PASS "PermitRootLogin no" \
                "La configuracion efectiva impide el login directo de root" ;;
        "") registrar "$id" "$nom" WARN "sshd -T no devolvio PermitRootLogin" \
                "No se pudo leer la configuracion efectiva (claves de host, sintaxis o privilegios)" ;;
        *)  registrar "$id" "$nom" FAIL "PermitRootLogin $v" \
                "Root puede iniciar sesion por SSH (valor efectivo: $v)" ;;
    esac
}

# ---- CAT-SSH-03: Acceso remoto limitado ----
SSHCFG=""
sshval() { printf '%s\n' "$SSHCFG" | awk -v k="$1" 'tolower($1)==k{print $2; exit}'; }

c_ssh03() {
    local id="CAT-SSH-03" nom="Acceso remoto limitado"
    local users esperado mat lgt ms cai cac fwd inc=""
    if [ ! -x /usr/sbin/sshd ]; then
        registrar "$id" "$nom" WARN "/usr/sbin/sshd no existe" \
            "Sin sshd no se puede leer la configuracion efectiva; no se concluye"; return
    fi
    SSHCFG=$(/usr/sbin/sshd -T 2>/dev/null)
    if [ -z "$SSHCFG" ]; then
        registrar "$id" "$nom" WARN "sshd -T no devolvio datos" \
            "No se pudo leer la configuracion efectiva (claves de host, sintaxis o privilegios)"; return
    fi
    users=$(printf '%s\n' "$SSHCFG" | awk 'tolower($1)=="allowusers"{for(i=2;i<=NF;i++) print $i}' | sort | tr '\n' ' ' | sed 's/ $//')
    esperado=$(printf '%s\n' $USUARIOS_SSH | sort | tr '\n' ' ' | sed 's/ $//')
    mat=$(sshval maxauthtries); lgt=$(sshval logingracetime); ms=$(sshval maxsessions)
    cai=$(sshval clientaliveinterval); cac=$(sshval clientalivecountmax); fwd=$(sshval allowtcpforwarding)

    [ "$users" = "$esperado" ] || inc="$inc AllowUsers=(${users:-sin definir})"
    { es_numero "$mat" && [ "$mat" -ge 1 ] && [ "$mat" -le 4 ]; }   || inc="$inc MaxAuthTries=${mat:-?}"
    { es_numero "$lgt" && [ "$lgt" -ge 1 ] && [ "$lgt" -le 60 ]; }  || inc="$inc LoginGraceTime=${lgt:-?}"
    { es_numero "$ms" && [ "$ms" -ge 1 ] && [ "$ms" -le 4 ]; }     || inc="$inc MaxSessions=${ms:-?}"
    { es_numero "$cai" && [ "$cai" -ge 1 ] && [ "$cai" -le 600 ]; } || inc="$inc ClientAliveInterval=${cai:-?}"
    { es_numero "$cac" && [ "$cac" -ge 1 ] && [ "$cac" -le 3 ]; }   || inc="$inc ClientAliveCountMax=${cac:-?}"
    [ "$fwd" = "no" ] || inc="$inc AllowTcpForwarding=${fwd:-?}"

    if [ -z "$inc" ]; then
        registrar "$id" "$nom" PASS \
            "AllowUsers=($users) MaxAuthTries=$mat LoginGraceTime=$lgt MaxSessions=$ms ClientAlive=$cai/$cac TcpForwarding=$fwd" \
            "SSH restringe usuarios y aplica limites de autenticacion y sesion. La prueba de rechazo se documenta en el plan de pruebas"
    else
        registrar "$id" "$nom" FAIL "no cumplen:$inc" \
            "Faltan restricciones de usuarios o limites razonables de autenticacion y sesion"
    fi
}

# ---- CAT-IDN-04: Escalada de privilegios controlada ----
c_idn04() {
    local id="CAT-IDN-04" nom="Escalada de privilegios controlada" m og grp
    if [ ! -e /usr/bin/su ]; then
        registrar "$id" "$nom" WARN "/usr/bin/su no existe" \
            "No hay evidencia para evaluar el control"; return
    fi
    m=$(stat -c '%a' /usr/bin/su 2>/dev/null); og=$(stat -c '%U:%G' /usr/bin/su 2>/dev/null)
    if [ -z "$m" ]; then
        registrar "$id" "$nom" WARN "no se pudo consultar /usr/bin/su" "No hay evidencia"; return
    fi
    grp=${og#*:}
    if [ "$grp" = "wheel" ] && [ $(( 8#$m & 1 )) -eq 0 ]; then
        registrar "$id" "$nom" PASS "su modo $m propietario $og" \
            "Solo el grupo wheel puede ejecutar su (objetivo 4750 root:wheel)"
    else
        registrar "$id" "$nom" FAIL "su modo $m propietario $og" \
            "Cualquier usuario puede ejecutar su, o el grupo autorizado no es wheel"
    fi
}

# ---- PROP-PERFIL-02: Estudiantes aislados entre si ----
c_perfil02() {
    local id="$ID_P2" nom="Estudiantes aislados entre si" d m malos="" n=0 hm
    if [ ! -r /etc/login.defs ]; then
        registrar "$id" "$nom" WARN "/etc/login.defs no se puede leer" "No hay evidencia de HOME_MODE"; return
    fi
    while IFS= read -r d; do
        n=$((n + 1))
        m=$(stat -c '%a' "$d")
        if [ $(( 8#$m & 077 )) -ne 0 ]; then malos="$malos $(basename "$d")=$m"; fi
    done < <(find /home -mindepth 1 -maxdepth 1 -type d ! -name 'lost+found' 2>/dev/null)
    hm=$(awk '$1=="HOME_MODE"{print $2}' /etc/login.defs 2>/dev/null | tail -1)

    if [ "$n" -eq 0 ]; then
        registrar "$id" "$nom" WARN "no hay directorios en /home" "No hay evidencia para evaluar el aislamiento"
    elif [ -n "$malos" ]; then
        registrar "$id" "$nom" FAIL "homes con permisos para grupo/otros:$malos" \
            "Un usuario puede leer el home de otro"
    else
        case "$hm" in
            0700|700) registrar "$id" "$nom" PASS "$n homes en 700; HOME_MODE=$hm" \
                          "Los homes existentes y los futuros quedan inaccesibles para otros usuarios" ;;
            *)        registrar "$id" "$nom" FAIL "$n homes en 700; HOME_MODE=${hm:-sin definir}" \
                          "Los usuarios nuevos no nacerian con el home protegido" ;;
        esac
    fi
}

# ---- CAT-PER-03: Inventario SUID/SGID ----
c_per03() {
    local id="CAT-PER-03" nom="Inventario SUID/SGID" enc aut extra falta n
    if ! command -v find >/dev/null 2>&1; then
        registrar "$id" "$nom" WARN "find no esta disponible" "No hay evidencia"; return
    fi
    enc=$(find / -xdev \( -perm -4000 -o -perm -2000 \) -type f 2>/dev/null | sort | sed '/^$/d')
    aut=$(printf '%s\n' "$SUID_AUTORIZADOS" | sort | sed '/^$/d')
    extra=$(comm -13 <(printf '%s\n' "$aut") <(printf '%s\n' "$enc") | sed '/^$/d' | tr '\n' ' ')
    falta=$(comm -23 <(printf '%s\n' "$aut") <(printf '%s\n' "$enc") | sed '/^$/d' | tr '\n' ' ')
    n=$(printf '%s\n' "$enc" | sed '/^$/d' | wc -l)
    if [ -n "$extra" ]; then
        registrar "$id" "$nom" FAIL "$n encontrados; fuera de la lista: $extra" \
            "Hay binarios con SUID/SGID que no estan justificados"
    else
        registrar "$id" "$nom" PASS "$n binarios con SUID/SGID${falta:+; de la lista no tienen el bit: $falta}" \
            "Todos los binarios SUID/SGID estan en la lista justificada"
    fi
}

# ---- CAT-RED-02: Parametros de red del kernel ----
sc() { sysctl -n "$1" 2>/dev/null; }

c_red02() {
    local id="CAT-RED-02" nom="Parametros de red del kernel"
    local bad="" fam i v leidos=0 k falta=""
    if ! command -v sysctl >/dev/null 2>&1; then
        registrar "$id" "$nom" WARN "sysctl no esta disponible" "No hay evidencia"; return
    fi

    chk() {   # familia interfaz parametro esperado
        v=$(sc "net.$1.conf.$2.$3")
        [ -z "$v" ] && return
        leidos=$((leidos + 1))
        [ "$v" != "$4" ] && bad="$bad $1/$2/$3=$v"
    }
    for fam in ipv4 ipv6; do
        [ -d "/proc/sys/net/$fam/conf" ] || continue
        for i in $(ls "/proc/sys/net/$fam/conf"); do
            chk "$fam" "$i" accept_redirects 0
            chk "$fam" "$i" accept_source_route 0
            if [ "$fam" = "ipv4" ]; then
                chk ipv4 "$i" send_redirects 0
                chk ipv4 "$i" rp_filter 1
            fi
        done
    done

    v=$(sc net.ipv4.ip_forward);      [ -n "$v" ] && leidos=$((leidos + 1)); [ "$v" != "0" ] && bad="$bad ip_forward=${v:-?}"
    v=$(sc net.ipv4.tcp_syncookies);  [ -n "$v" ] && leidos=$((leidos + 1)); [ "$v" != "1" ] && bad="$bad tcp_syncookies=${v:-?}"
    v=$(sc net.ipv6.conf.all.forwarding); [ -n "$v" ] && [ "$v" != "0" ] && bad="$bad ipv6.forwarding=$v"
    v=$(sc kernel.dmesg_restrict);    [ -n "$v" ] && leidos=$((leidos + 1)); [ "$v" != "1" ] && bad="$bad dmesg_restrict=${v:-?}"

    if [ "$leidos" -eq 0 ]; then
        registrar "$id" "$nom" WARN "no se pudo leer ningun parametro con sysctl" "No hay evidencia"; return
    fi
    for k in rp_filter accept_redirects dmesg_restrict; do
        grep -qsE "^[[:space:]]*[a-z0-9_.*]*${k}[[:space:]]*=" /etc/sysctl.d/*.conf /etc/sysctl.conf 2>/dev/null || falta="$falta $k"
    done
    [ -n "$falta" ] && bad="$bad sin-persistencia-en-/etc/sysctl.d:$falta"

    if [ -z "$bad" ]; then
        registrar "$id" "$nom" PASS "valores correctos en all, default e interfaces; persistentes en /etc/sysctl.d" \
            "El kernel no acepta redirecciones ni rutas de origen, usa rp_filter estricto y SYN cookies"
    else
        registrar "$id" "$nom" FAIL "incumple:$bad" \
            "Algun parametro no es el esperado o no esta configurado para persistir"
    fi
}

# ---- CAT-RED-01: Puertos autorizados ----
c_red01() {
    local id="CAT-RED-01" nom="Puertos autorizados"
    local line la addr port proc desc n=0 extra=""
    if ! command -v ss >/dev/null 2>&1; then
        registrar "$id" "$nom" WARN "ss no esta disponible" "No hay evidencia"; return
    fi
    while read -r line; do
        [ -z "$line" ] && continue
        n=$((n + 1))
        la=$(printf '%s' "$line" | awk '{print $5}')
        addr=${la%:*}; port=${la##*:}
        addr=${addr#[}; addr=${addr%]}
        proc=$(printf '%s' "$line" | sed -n 's/.*users:(("\([^"]*\)".*/\1/p')
        if [ "$port" = "22" ] && [ "$proc" = "sshd" ]; then continue; fi
        if [ "$port" = "53" ] && { [ "$addr" = "127.0.0.53" ] || [ "$addr" = "127.0.0.54" ]; } \
           && [ "${proc#systemd-resolve}" != "$proc" ]; then continue; fi
        desc="${port}(${proc:-?})@${addr}"
        extra="$extra $desc"
    done < <(ss -H -tulnp 2>/dev/null)

    if [ "$n" -eq 0 ]; then
        registrar "$id" "$nom" WARN "ss no devolvio sockets en escucha" \
            "No hay evidencia (falta de privilegios o sistema sin red)"
    elif [ -n "$extra" ]; then
        registrar "$id" "$nom" FAIL "$n sockets; no autorizados:$extra" \
            "Hay puertos en escucha que no corresponden a un servicio autorizado"
    else
        registrar "$id" "$nom" PASS "$n sockets, todos autorizados (22/sshd y 53 local de systemd-resolved)" \
            "Los puertos en escucha coinciden con los servicios autorizados y sus procesos"
    fi
}

# ---- PROP-PERFIL-01: Aislamiento de sshd.service ----
c_perfil01() {
    local id="$ID_P1" nom="Aislamiento de sshd.service" score pp
    if ! command -v systemd-analyze >/dev/null 2>&1; then
        registrar "$id" "$nom" WARN "systemd-analyze no esta disponible" "No hay evidencia"; return
    fi
    score=$(systemd-analyze security sshd.service --no-pager 2>/dev/null \
            | sed -n 's/.*exposure level for sshd.service: \([0-9][0-9.]*\).*/\1/p' | tail -1)
    pp=$(systemctl show sshd -p ProtectProc --value 2>/dev/null)
    if [ ! -f "$DROPIN_SSHD" ]; then
        registrar "$id" "$nom" FAIL "no existe $DROPIN_SSHD (puntaje: ${score:-?})" \
            "sshd.service no tiene el aislamiento propio"
    elif [ -z "$score" ]; then
        registrar "$id" "$nom" WARN "no se pudo medir el puntaje de systemd-analyze" "No hay evidencia del puntaje"
    elif [ "$pp" = "invisible" ] && awk -v s="$score" -v u="$PUERTOS_UMBRAL_SANDBOX" 'BEGIN{exit !(s <= u)}'; then
        registrar "$id" "$nom" PASS "ProtectProc=invisible; puntaje $score" \
            "El servicio corre con sandbox y las sesiones solo ven sus propios procesos"
    else
        registrar "$id" "$nom" FAIL "ProtectProc=${pp:-?}; puntaje $score (umbral $PUERTOS_UMBRAL_SANDBOX)" \
            "El aislamiento no alcanza el objetivo definido"
    fi
}

# ---- Ejecucion ----
escribir_md() {   # modo archivo_md
    local modo="$1" md="$2"
    {
        echo "# Informe de auditoria EduLFS - $modo"
        echo
        echo "- Herramienta: auditar.sh version $VERSION"
        echo "- Fecha y hora: $(date '+%F %T %z')"
        echo "- Equipo: $(hostname) - kernel $(uname -r)"
        echo "- Ejecutado por: $(id -un)"
        echo "- La herramienta no modifica la configuracion; solo escribe sus informes."
        echo
        echo "| Control | Estado | Evidencia | Explicacion |"
        echo "|---|---|---|---|"
        awk -F'\t' '$0 !~ /^#/ { gsub(/\|/, "/", $4); gsub(/\|/, "/", $5); printf "| %s - %s | %s | %s | %s |\n", $1, $3, $2, $4, $5 }' "$TMP"
        echo
        echo "Resumen: PASS=$n_pass FAIL=$n_fail WARN=$n_warn"
    } > "$md"
}

ejecutar() {
    local modo="$1" base=""
    TMP=$(mktemp)
    n_pass=0; n_warn=0; n_fail=0
    printf '# auditar.sh version=%s modo=%s fecha=%s kernel=%s host=%s\n' "$VERSION" "$modo" "$(date '+%F %T %z')" "$(uname -r)" "$(hostname)" > "$TMP"
    printf '== auditar.sh %s - %s - %s - kernel %s ==\n\n' "$VERSION" "$modo" "$(date '+%F %T')" "$(uname -r)"

    c_ssh01
    c_ssh03
    c_idn04
    c_per03
    c_red01
    c_red02
    c_perfil01
    c_perfil02

    printf '\nResumen: PASS=%d FAIL=%d WARN=%d\n' "$n_pass" "$n_fail" "$n_warn"
    printf '# resumen PASS=%d FAIL=%d WARN=%d\n' "$n_pass" "$n_fail" "$n_warn" >> "$TMP"

    case "$modo" in
        inicial|final)
            mkdir -p "$DIR" && chmod 700 "$DIR"
            base="$DIR/auditoria_$modo"
            cp "$TMP" "$base.tsv" && chmod 600 "$base.tsv"
            escribir_md "$modo" "$base.md" && chmod 600 "$base.md"
            printf 'Informes guardados: %s.md y %s.tsv\n' "$base" "$base"
            ;;
    esac
    rm -f "$TMP"
    if [ "$n_fail" -gt 0 ]; then return 1; fi
    if [ "$n_warn" -gt 0 ]; then return 3; fi
    return 0
}

# ---- Comparacion inicial / final ----
comparar() {
    local ini="$DIR/auditoria_inicial.tsv" fin="$DIR/auditoria_final.tsv" md="$DIR/comparacion.md"
    local id est nom ev ex pi=0 fi_=0 wi=0 pf=0 ff=0 wf=0 cambio
    declare -A EI EF NOM MEDIDA
    local ORDEN=()
    if [ ! -r "$ini" ] || [ ! -r "$fin" ]; then
        echo "Faltan $ini o $fin. Ejecute antes --inicial y --final." >&2
        return 2
    fi
    MEDIDA["CAT-SSH-01"]="PermitRootLogin no en sshd_config"
    MEDIDA["CAT-SSH-03"]="AllowUsers y limites de autenticacion y sesion en sshd_config"
    MEDIDA["CAT-IDN-04"]="su con modo 4750 root:wheel"
    MEDIDA["CAT-PER-03"]="Se quito SUID/SGID a los binarios no justificados"
    MEDIDA["CAT-RED-01"]="LLMNR=no y MulticastDNS=no en systemd-resolved"
    MEDIDA["CAT-RED-02"]="/etc/sysctl.d/99-edulfs-red.conf"
    MEDIDA["$ID_P1"]="Drop-in sshd.service.d/10-sandbox.conf"
    MEDIDA["$ID_P2"]="Homes en 700 y HOME_MODE 0700"

    while IFS=$'\t' read -r id est nom ev ex; do
        case "$id" in \#*|"") continue ;; esac
        EI["$id"]="$est"; NOM["$id"]="$nom"; ORDEN+=("$id")
        case "$est" in PASS) pi=$((pi+1)) ;; FAIL) fi_=$((fi_+1)) ;; WARN) wi=$((wi+1)) ;; esac
    done < "$ini"
    while IFS=$'\t' read -r id est nom ev ex; do
        case "$id" in \#*|"") continue ;; esac
        EF["$id"]="$est"
        case "$est" in PASS) pf=$((pf+1)) ;; FAIL) ff=$((ff+1)) ;; WARN) wf=$((wf+1)) ;; esac
    done < "$fin"

    {
        echo "# Comparacion de auditorias EduLFS (inicial vs final)"
        echo
        echo "- Herramienta: auditar.sh version $VERSION"
        echo "- Generado: $(date '+%F %T %z')"
        echo
        echo "| Ejecucion | PASS | FAIL | WARN |"
        echo "|---|---|---|---|"
        echo "| Inicial | $pi | $fi_ | $wi |"
        echo "| Final | $pf | $ff | $wf |"
        echo
        echo "| Control | Inicial | Final | Cambio | Medida que explica el cambio |"
        echo "|---|---|---|---|---|"
        for id in "${ORDEN[@]}"; do
            if [ "${EI[$id]}" = "${EF[$id]:-}" ]; then cambio="sin cambios"; else cambio="${EI[$id]} -> ${EF[$id]:--}"; fi
            echo "| $id - ${NOM[$id]} | ${EI[$id]} | ${EF[$id]:--} | $cambio | ${MEDIDA[$id]:--} |"
        done
    } > "$md"
    chmod 600 "$md"
    cat "$md"
    echo
    echo "Guardado en $md"
}

uso() {
    sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'
}

case "${1:-}" in
    --version) echo "auditar.sh version $VERSION"; exit 0 ;;
    -h|--ayuda|"") uso; exit 0 ;;
esac

if [ "$(id -u)" -ne 0 ]; then
    echo "auditar.sh debe ejecutarse como root (para leer sshd -T, ss -p y los homes)." >&2
    exit 2
fi

case "$1" in
    --inicial)  ejecutar inicial; exit $? ;;
    --final)    ejecutar final;   exit $? ;;
    --ver)      ejecutar ver;     exit $? ;;
    --comparar) comparar;         exit $? ;;
    *) echo "Opcion desconocida: $1" >&2; uso >&2; exit 2 ;;
esac
