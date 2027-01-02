#!/bin/bash

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
DIM='\033[2m'
BOLD='\033[1m'
NC='\033[0m'
if [ ! -t 1 ] || [ "${TERM:-dumb}" = dumb ] || [ -n "${NO_COLOR+x}" ]; then
    RED='' GREEN='' YELLOW='' CYAN='' MAGENTA='' DIM='' BOLD='' NC=''
fi

LAUNCHER="/usr/local/bin/DaggerLauncher"
TRANSPORT_MIN_VERSION="v5.0.0"
LAUNCHER_BASE_URL="https://daggerconnect.site/dc-v432/assets/latest"
LAUNCHER_MIRROR_IR1="https://ir.daggerconnect.site/dc-v432/assets/latest"
LAUNCHER_MIRROR_IR2="https://ir2.daggerconnect.site/dc-v432/assets/latest"
LAUNCHER_MIRROR_MAIN="https://daggerconnect.site/dc-v432/assets/latest"
LAUNCHER_MIRROR_BACKUP="https://backup.daggerconnect.site/dc-v432/assets/latest"
LAUNCHER_MIRROR_GITHUB="https://github.com/itsFLoKi/daggerConnect/releases/latest/download"
# The launcher for this machine; it then fetches the core of the same architecture by itself.
case "$(uname -m)" in
    x86_64|amd64)  LAUNCHER_ARCH="amd64"; LAUNCHER_ELF_MACHINE="3e00"; LAUNCHER_ASSET="DaggerLauncher";       LAUNCHER_LATEST_URL="${LAUNCHER_BASE_URL}/DaggerLauncher" ;;
    aarch64|arm64) LAUNCHER_ARCH="arm64"; LAUNCHER_ELF_MACHINE="b700"; LAUNCHER_ASSET="DaggerLauncher-arm64"; LAUNCHER_LATEST_URL="${LAUNCHER_BASE_URL}/DaggerLauncher-arm64" ;;
    *)             LAUNCHER_ARCH="";      LAUNCHER_ELF_MACHINE="";     LAUNCHER_ASSET="";                     LAUNCHER_LATEST_URL="" ;;
esac
CONFIG_DIR="/etc/DaggerConnect"
CONFIG=""
CONFIG_FMT=""
SERVICE_NAME=""
SERVICE_FILE=""
TRANSPORT=""
XHTTP_CDN="false"
XHTTP_CDN_HOST=""
XHTTP_CDN_PORT="443"
XHTTP_CDN_IPS=""
XHTTP_INSECURE="true"
XHTTP_ORIGIN_PORT="8443"
XHTTP_PEER_IP=""
XHTTP_PUBLIC_IP=""
XHTTP_CDN_POOL="6"
XHTTP_UP_MAX_BYTES="65536"
XHTTP_BUFFER_BYTES="131072"
XHTTP_PROBE_MS="8000"
XHTTP_SOCKET_BUF_BYTES="131072"
CHANNEL=""
VERSION=""
SERVER_PUBLIC_IP=""
SSL_MODE=""
DOMAIN=""
CERT_FILE=""
KEY_FILE=""

info()  { printf '  %s\n' "$*"; }
ok()    { printf '%b  OK%b  %s\n' "$GREEN" "$NC" "$*"; }
warn()  { printf '%b  !%b  %s\n' "$YELLOW" "$NC" "$*"; }
step()  { printf '\n%b  %s%b\n' "$BOLD" "$*" "$NC"; }

error() { printf '%b  Error:%b %s\n' "$RED" "$NC" "$*" >&2; exit 1; }
hr()    { printf '\n%b  %s%b\n\n' "$BOLD" "$*" "$NC"; }

have_libpcap() {
    if command -v ldconfig >/dev/null 2>&1 && ldconfig -p 2>/dev/null | grep -q 'libpcap\.so'; then
        return 0
    fi
    local d
    for d in /usr/lib /usr/lib64 /lib /lib64 /usr/lib/x86_64-linux-gnu /usr/lib/aarch64-linux-gnu              /lib/x86_64-linux-gnu /lib/aarch64-linux-gnu /usr/local/lib; do
        compgen -G "${d}/libpcap.so*" >/dev/null 2>&1 && return 0
    done
    return 1
}

install_packages() {
    local -a apt=() rpm=() apk=() pac=()
    local mode=apt arg
    for arg in "$@"; do
        if [ "$arg" = "--" ]; then
            case "$mode" in apt) mode=rpm ;; rpm) mode=apk ;; apk) mode=pac ;; esac
            continue
        fi
        case "$mode" in apt) apt+=("$arg") ;; rpm) rpm+=("$arg") ;; apk) apk+=("$arg") ;; pac) pac+=("$arg") ;; esac
    done
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update -qq >/dev/null 2>&1
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${apt[@]}" >/dev/null 2>&1
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y -q "${rpm[@]}" >/dev/null 2>&1
    elif command -v yum >/dev/null 2>&1; then
        yum install -y -q "${rpm[@]}" >/dev/null 2>&1
    elif command -v zypper >/dev/null 2>&1; then
        zypper --non-interactive install "${rpm[@]}" >/dev/null 2>&1
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache "${apk[@]}" >/dev/null 2>&1
    elif command -v pacman >/dev/null 2>&1; then
        pacman -Sy --noconfirm --needed "${pac[@]}" >/dev/null 2>&1
    else
        return 1
    fi
}

ensure_runtime_dependencies() {
    local missing=0 cmd
    for cmd in curl od cmp wc python3 iptables ip; do
        command -v "$cmd" >/dev/null 2>&1 || missing=1
    done
    have_libpcap || missing=1
    [ "$missing" -eq 0 ] && return 0

    info "Installing required system packages..."
    if ! install_packages ca-certificates curl coreutils python3 iptables iproute2 --             ca-certificates curl coreutils python3 iptables iproute --             ca-certificates curl coreutils python3 iptables iproute2 --             ca-certificates curl coreutils python gawk iptables iproute2; then
        command -v curl >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1 ||
            error "Missing curl/coreutils/python3 and no supported package manager was found."
    fi
    if ! have_libpcap; then
        install_packages libpcap0.8t64 -- libpcap -- libpcap -- libpcap ||
            install_packages libpcap0.8 -- libpcap -- libpcap -- libpcap || true
    fi
    for cmd in curl od cmp wc python3; do
        command -v "$cmd" >/dev/null 2>&1 || error "Required command is still missing after installation: ${cmd}"
    done
    command -v iptables >/dev/null 2>&1 || warn "iptables is not installed: raw transports may disconnect soon after they connect."
    command -v ip >/dev/null 2>&1 || warn "iproute2 (ip) is not installed: the tun transport cannot create its device."
    have_libpcap || warn "libpcap is not installed: install it (libpcap0.8 / libpcap) before starting the service."
}

ask() {
    local var="$1" prompt="$2" default="$3" input
    while true; do
        if [ -n "$default" ]; then
            printf '%b  ?%b %s [%s]: ' "$CYAN" "$NC" "$prompt" "$default"
        else
            printf '%b  ?%b %s: ' "$CYAN" "$NC" "$prompt"
        fi
        if ! read -r input; then
            printf '\n' >&2
            exit 130
        fi
        [ -z "$input" ] && [ -n "$default" ] && input="$default"
        case "$prompt" in
            *'(y/n)'*)
                case "${input,,}" in
                    y|yes) input=y ;;
                    n|no) input=n ;;
                    *) warn "Enter y or n."; continue ;;
                esac ;;
            *'(yes/no)'*)
                case "${input,,}" in
                    yes) input=yes ;;
                    no) input=no ;;
                    *) warn "Enter yes or no."; continue ;;
                esac ;;
        esac
        break
    done
    printf -v "$var" '%s' "$input"
}

ask_required() {
    local var="$1" prompt="$2"
    while true; do
        ask "$var" "$prompt" ""
        [ -n "${!var}" ] && break
        warn "This field cannot be empty."
    done
}

validate_label() {
    echo "$1" | grep -qE '^[A-Za-z0-9_-]+$'
}

service_name_taken_by_system() {
    local f="/etc/systemd/system/$1.service"
    if [ -f "/lib/systemd/system/$1.service" ] || [ -f "/usr/lib/systemd/system/$1.service" ]; then
        return 0
    fi
    [ -f "$f" ] && ! grep -qE 'DaggerConnect|DaggerLauncher' "$f"
}

ask_psk() {
    while true; do
        ask_required PSK "$1"
        case "$PSK" in
            *\"*|*\\*) warn "The PSK cannot contain double quotes or backslashes." ;;
            *) break ;;
        esac
    done
}

ask_service_name() {
    local svc_name svc_file

    while true; do
        ask LABEL "Service name" ""
        if [ -z "$LABEL" ]; then
            warn "Service Name cannot be empty."
            continue
        fi
        if ! validate_label "$LABEL"; then
            warn "Only letters, numbers, - and _ are allowed."
            continue
        fi
        if service_name_taken_by_system "$LABEL"; then
            warn "A system service is already called ${LABEL}. Choose another name."
            continue
        fi

        svc_name="${LABEL}"
        svc_file="/etc/systemd/system/${svc_name}.service"

        if [ -f "$svc_file" ] || \
           [ -f "${CONFIG_DIR}/${svc_name}.json" ] || \
           [ -f "${CONFIG_DIR}/${svc_name}.yaml" ]; then
            echo ""
            warn "Already exists: ${svc_name}"
            ask OVERWRITE "Overwrite? (y/n)" "n"
            if [ "$OVERWRITE" = "y" ] || [ "$OVERWRITE" = "Y" ]; then
                break
            fi
            info "Enter a different service name."
            echo ""
            continue
        fi

        break
    done

    CONFIG_FMT="json"
    SERVICE_NAME="${LABEL}"
    SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"
    CONFIG="${CONFIG_DIR}/${SERVICE_NAME}.${CONFIG_FMT}"

    echo ""
    info "Service Name : ${SERVICE_NAME}"
    info "Config File  : ${CONFIG}"
}

detect_server_public_ip() {
    if [ -n "$DC_SERVER_PUBLIC_IP" ] && validate_public_ip "$DC_SERVER_PUBLIC_IP"; then
        echo "$DC_SERVER_PUBLIC_IP"
        return 0
    fi

    local ip
    ip=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<NF;i++) if($i=="src") {print $(i+1); exit}}')
    if validate_public_ip "$ip"; then
        echo "$ip"
        return 0
    fi

    return 1
}

validate_ip() {
    local value="$1" part
    [[ "$value" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1
    local -a octets
    IFS=. read -r -a octets <<< "$value"
    for part in "${octets[@]}"; do
        [[ "$part" = "0" || "$part" != 0* ]] || return 1
        (( 10#$part <= 255 )) || return 1
    done
}

validate_public_ip() {
    validate_ip "$1" || return 1
    local a b c d
    IFS=. read -r a b c d <<< "$1"
    (( a > 0 && a < 224 && a != 10 && a != 127 )) || return 1
    (( a != 100 || b < 64 || b > 127 )) || return 1
    (( a != 169 || b != 254 )) || return 1
    (( a != 172 || b < 16 || b > 31 )) || return 1
    (( a != 192 || b != 168 )) || return 1
    (( a != 198 || (b != 18 && b != 19) )) || return 1
    (( a != 192 || b != 0 || (c != 0 && c != 2) )) || return 1
    (( a != 198 || b != 51 || c != 100 )) || return 1
    (( a != 203 || b != 0 || c != 113 )) || return 1
    return 0
}

ask_server_public_ip() {
    echo ""
    local detected
    detected=$(detect_server_public_ip)

    if [ -n "$detected" ]; then
        info "Server IP : ${detected}  (local configuration)"
        ask USE_DETECTED "Use this IP? (y/n)" "y"
        if [ "$USE_DETECTED" = "y" ] || [ "$USE_DETECTED" = "Y" ]; then
            SERVER_PUBLIC_IP="$detected"
            return
        fi
    else
        warn "No public IPv4 found in local routing. Behind NAT, enter the mapped public IP."
    fi

    while true; do
        ask SERVER_PUBLIC_IP "Enter server public IP manually" "$detected"
        if [ -z "$SERVER_PUBLIC_IP" ]; then
            warn "IP cannot be empty."
            continue
        fi
        if validate_public_ip "$SERVER_PUBLIC_IP"; then
            break
        fi
        warn "Enter a public IPv4 address, not a private, loopback or reserved address."
    done
    info "Public IP : ${SERVER_PUBLIC_IP}  (manual)"
}

ask_transport() {
    echo ""
    echo -e "  ${BOLD}Transport${NC}"
    local index=1 name
    AUTOTUNNEL="false"
    QM_PROFILE=""
    QM_MODE="auto"
    TLSX_SNI="www.microsoft.com"
    DIRECTION="reverse"
    DIRECT_TARGET_ADDR=""
    for name in tcp ws wss http https quantum quantum+ tun xhttp xhttps dc6 quantum-gaming nova tlsx "autotunnel (recommended)"; do
        printf '   %2d) %s
' "$index" "$name"
        index=$((index + 1))
    done
    echo ""
    while true; do
        ask T_CHOICE "Transport" "15"
        case "$T_CHOICE" in
            1|tcp)     TRANSPORT="tcp";     break ;;
            2|ws)      TRANSPORT="ws";      break ;;
            3|wss)     TRANSPORT="wss";     break ;;
            4|http)    TRANSPORT="http";    break ;;
            5|https)   TRANSPORT="https";   break ;;
            6|quantum) TRANSPORT="quantum"; break ;;
            7|quantum+|quantumplus|qplus) TRANSPORT="quantum+"; break ;;
            8|tun)     TRANSPORT="tun";     break ;;
            9|xhttp)   TRANSPORT="xhttp";   break ;;
            10|xhttps) TRANSPORT="xhttps";  break ;;
            11|dc6) TRANSPORT="dc6"; break ;;
            12|quantum-gaming|quantumgaming|qgaming)
                TRANSPORT="quantum"; QM_PROFILE="gaming"
                info "Quantum Gaming is Quantum with quantum.profile=gaming. Use it on BOTH endpoints."
                break ;;
            13|nova) TRANSPORT="nova"; break ;;
            14|tlsx|reality)
                TRANSPORT="tlsx"
                info "TLSX: no domain or SSL certificate required."
                break ;;
            15|autotunnel|auto|smart_sticky)
                AUTOTUNNEL="true"
                TRANSPORT="tlsx"
                CLIENT_CONN_POOL=8
                info "AutoTunnel: tlsx + quantum (auto) + nova (smart_sticky)"
                break ;;
            *) warn "Please enter 1-15 or transport name." ;;
        esac
    done
    if [ "$AUTOTUNNEL" != "true" ]; then
        case "$TRANSPORT" in
            tcp|ws|wss|http|https|xhttp|xhttps|tlsx)
                info "If this does not stay connected on your route, use quantum, nova or tun instead." ;;
        esac
    fi
}

select_transport_release() {
    CHANNEL="release"
    VERSION="latest"
    info "Core    : latest (auto)"
}

version_at_least() {
    python3 -c '
import re, sys
def version(s):
    if not re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", s): raise ValueError()
    return tuple(map(int, s[1:].split(".")))
try:
    sys.exit(0 if version(sys.argv[1]) >= version(sys.argv[2]) else 1)
except ValueError:
    sys.exit(1)
' "$1" "$2"
}

config_needs_new_transport_core() {
    python3 -c '
import json, re, sys
targets = tuple(sys.argv[2].split(",")) if len(sys.argv) > 2 and sys.argv[2] else ("dc6",)
try:
    text = open(sys.argv[1], encoding="utf-8").read()
    try:
        doc = json.loads(text)
        nodes = [doc] + doc.get("paths", []) + doc.get("listeners", [])
        found = any(n.get("transport") in targets for n in nodes)
    except (ValueError, TypeError, AttributeError):
        found = re.search(r"(?m)^\s*(?:-\s*)?transport\s*:\s*[\x22\x27]?(?:" + "|".join(map(re.escape, targets)) + r")[\x22\x27]?\s*(?:#.*)?$", text) is not None
    sys.exit(0 if found else 1)
except OSError:
    sys.exit(1)
' "$1" "${2:-}"
}

validate_transport_ip() {
    python3 -c '
import ipaddress, sys
try:
    value, family, side = sys.argv[1:]
    if "%" in value: raise ValueError()
    ip = ipaddress.ip_address(value)
    valid = ip.version == int(family) and not ip.is_multicast and not ip.is_loopback and not ip.is_link_local
    if ip.version == 6:
        valid = valid and ip.ipv4_mapped is None and (not ip.is_unspecified or side == "server")
    else:
        valid = valid and not ip.is_unspecified and str(ip) != "255.255.255.255"
    sys.exit(0 if valid else 1)
except ValueError:
    sys.exit(1)
' "$1" "$2" "$3"
}

local_has_transport_ip() {
    ip -j addr show 2>/dev/null | python3 -c '
import ipaddress, json, sys
try:
    wanted = ipaddress.ip_address(sys.argv[1])
    found = any(ipaddress.ip_address(a["local"]) == wanted
                for iface in json.load(sys.stdin) for a in iface.get("addr_info", []) if "local" in a)
    sys.exit(0 if found else 1)
except (ValueError, KeyError):
    sys.exit(1)
' "$1"
}

ask_dc6_address() {
    local side="$1" value default=""
    [ "$side" = "server" ] && default="::"
    info "IPv4 for licensing; IPv6 for the tunnel."
    while true; do
        if [ "$side" = "server" ]; then
            ask value "Local IPv6 to listen on (:: = all IPv6 interfaces, no port)" "$default"
        else
            ask_required value "Server IPv6 for tunnel traffic (address only, no port)"
        fi
        value="${value#[}"; value="${value%]}"
        if ! validate_transport_ip "$value" 6 "$side"; then
            warn "Enter an IPv6 unicast address; no IPv4, zone, link-local address or port."
            continue
        fi
        if [ "$side" = "server" ] && [ "$value" != "::" ] && ! local_has_transport_ip "$value"; then
            warn "That IPv6 is not assigned locally. Choose a local address or ::."
            continue
        fi
        DC6_IPV6="$value"
        break
    done
}

lane_tcp_port() {
    local p="$1"
    if [ $((p + 256)) -le 65535 ]; then echo $((p + 256)); else echo $((p - 257)); fi
}

show_firewall_note() {
    local port="$1" lane knock
    lane=$(lane_tcp_port "$port")
    knock=$((port + 10000)); [ "$knock" -gt 65535 ] && knock=$((port - 1000))
    case "$TRANSPORT" in
        tcp|ws|wss|http|https|tlsx)
            echo -e "  ${DIM}Firewall: TCP ${port}.${NC}" ;;
        xhttp|xhttps)
            [ "$XHTTP_CDN" = "true" ] || echo -e "  ${DIM}Firewall: TCP ${port}.${NC}" ;;
        quantum+)
            echo -e "  ${YELLOW}Firewall: UDP ${port}, UDP ${knock} (knock) and TCP ${lane} (lane, used where UDP is cut).${NC}" ;;
        quantum)
            echo -e "  ${YELLOW}Firewall: TCP ${port}..$((port + 255)) (raw range) and TCP ${lane} (lane).${NC}" ;;
        nova)
            echo -e "  ${YELLOW}Firewall: TCP ${port}..$((port + 255)) (raw range) and TCP ${lane} (lane).${NC}"
            echo -e "  ${DIM}Client side: TCP ${lane} in is optional; the lanes pick whichever side opens them faster.${NC}" ;;
        tun)
            echo -e "  ${YELLOW}Firewall: TCP $(lane_tcp_port "${TUN_L4_PORT:-443}") (lane; the raw wire needs no port).${NC}" ;;
    esac
    if [ "${MP_MODE:-off}" != "off" ] && [ -n "${MP_EXTRAS:-}" ]; then
        local _ex _etr _ep _elane
        IFS=',' read -r -a _ex_arr <<< "$MP_EXTRAS"
        for _ex in "${_ex_arr[@]}"; do
            _etr="${_ex%%:*}"; _ep="${_ex##*:}"
            [ -n "$_etr" ] && [ -n "$_ep" ] || continue
            _elane=$(lane_tcp_port "$_ep")
            case "$_etr" in
                quantum|nova)
                    echo -e "  ${YELLOW}Firewall (${_etr}): TCP ${_ep}..$((_ep + 255)) and TCP ${_elane}.${NC}" ;;
                *)
                    echo -e "  ${DIM}Firewall (${_etr}): TCP ${_ep}.${NC}" ;;
            esac
        done
    fi
}

show_new_transport_summary() {
    local side="$1" port
    if [ "$side" = "server" ]; then port="$PORT"; else port="$SERVER_PORT"; fi
    case "$TRANSPORT" in
        dc6)
            info "IPv6 tunnel endpoint : [${DC6_IPV6}]:${port}"
            info "License IPv4 : ${SERVER_PUBLIC_IP:-${SERVER_IP}}"
            warn "Allow TCP and UDP on the tunnel port in the server's IPv6 firewall; both hosts need working IPv6 routing."
            ;;
    esac
    return 0
}

ask_xhttp() {
    local side="$1"
    echo ""
    echo -e "  ${BOLD}xhttp settings${NC}"
    ask XHTTP_PATH "URL path  (must match the other side)" "/api/v2"
    case "$XHTTP_PATH" in
        /*) ;;
        *) XHTTP_PATH="/$XHTTP_PATH" ;;
    esac

    if [ "$side" = "client" ]; then
        echo ""
        echo -e "  ${BOLD}Upload mode${NC}"
        printf '    1) auto\n    2) streaming\n    3) sequenced\n\n'
        while true; do
            ask XHTTP_MODE_CHOICE "Upload mode" "1"
            case "$XHTTP_MODE_CHOICE" in
                1|auto) XHTTP_MODE="auto"; break ;;
                2|stream|streaming|stream-up) XHTTP_MODE="stream-up"; break ;;
                3|packet|sequenced|packet-up) XHTTP_MODE="packet-up"; break ;;
                *) warn "Choose 1-3." ;;
            esac
        done
    else
        XHTTP_MODE="auto"
    fi
}

ask_xhttp_cdn() {
    local side="$1"
    XHTTP_CDN="false"
    XHTTP_CDN_HOST=""
    XHTTP_CDN_PORT="443"
    XHTTP_CDN_IPS=""
    XHTTP_INSECURE="true"
    XHTTP_ORIGIN_PORT="8443"
    XHTTP_PEER_IP=""
    XHTTP_PUBLIC_IP=""

    echo ""
    echo -e "  ${YELLOW}Answer the same on both sides.${NC}"
    echo ""
    ask XHTTP_CDN_CHOICE "Use Cloudflare (y/n)" "n"
    case "$XHTTP_CDN_CHOICE" in
        y|Y|yes) ;;
        *) return ;;
    esac

    XHTTP_CDN="true"
    XHTTP_INSECURE="false"

    if [ "$side" = "client" ]; then
        echo ""
        echo -e "  ${BOLD}This side is the origin${NC}"
        echo -e "  ${DIM}Cloudflare connects to THIS machine. Point your domain's DNS record${NC}"
        echo -e "  ${DIM}here, orange cloud on, and open the port below in the firewall.${NC}"
        echo ""
        ask_num_range XHTTP_ORIGIN_PORT "Origin port" 8443 1 65535

        echo ""
        local mine
        mine=$(detect_server_public_ip)
        while true; do
            ask XHTTP_PUBLIC_IP "Client IP  (blank = skip)" "$mine"
            [ -z "$XHTTP_PUBLIC_IP" ] && break
            validate_ip "$XHTTP_PUBLIC_IP" && break
            warn "That is not an IP address."
        done
        return
    fi

    ask_required XHTTP_CDN_HOST "Your Cloudflare-proxied domain  (e.g. cdn.example.com)"
    echo ""
    echo -e "  ${YELLOW}That domain's DNS record must point at the FOREIGN server,${NC}"
    echo -e "  ${YELLOW}not at this one, with the orange cloud on.${NC}"
    echo ""
    echo -e "  ${DIM}Cloudflare forwards these HTTPS ports only:${NC}"
    echo -e "  ${DIM}443, 2053, 2083, 2087, 2096, 8443${NC}"
    echo -e "  ${DIM}Use the same port the far side waits on.${NC}"
    ask_num_range XHTTP_CDN_PORT "Port" 443 1 65535
    echo ""
    echo -e "  ${BOLD}Edge IPv4 addresses (comma-separated)${NC}"
    echo ""
    while true; do
        ask_required XHTTP_CDN_IPS "Edge addresses"
        if validate_edge_ips "$XHTTP_CDN_IPS"; then
            break
        fi
    done
    XHTTP_CDN_IPS="$(normalize_edge_ips "$XHTTP_CDN_IPS")"
    ok "Edge addresses: ${XHTTP_CDN_IPS}"

    echo ""
    echo ""
    ask_num_range XHTTP_CDN_POOL "Connections" 6 1 64

    echo ""
    while true; do
        ask XHTTP_PEER_IP "Client IPv4 (blank = any)" ""
        [ -z "$XHTTP_PEER_IP" ] && break
        validate_ip "$XHTTP_PEER_IP" && break
        warn "Enter a valid IPv4 address."
    done
    [ -n "$XHTTP_PEER_IP" ] && ok "Only ${XHTTP_PEER_IP} will be accepted"
    return 0
}

validate_edge_ips() {
    local list="$1" ip bad=0 count=0
    IFS=',' read -ra _VIPS <<< "$list"
    for ip in "${_VIPS[@]}"; do
        ip="$(echo "$ip" | xargs)"
        [ -z "$ip" ] && continue
        count=$((count + 1))
        if ! [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
            warn "\"${ip}\" is not an IP address."
            bad=1
            continue
        fi
        local o
        for o in ${ip//./ }; do
            if [ "$o" -gt 255 ] 2>/dev/null; then
                warn "\"${ip}\" is not a valid IP address (${o} is above 255)."
                bad=1
                break
            fi
        done
    done
    if [ "$count" -eq 0 ]; then
        warn "Enter at least one address."
        return 1
    fi
    [ "$bad" -eq 0 ]
}

normalize_edge_ips() {
    local list="$1" out="" ip
    local -a _NIPS
    IFS=',' read -ra _NIPS <<< "$list"
    for ip in "${_NIPS[@]}"; do
        ip="$(echo "$ip" | xargs)"
        [ -z "$ip" ] && continue
        case ",${out}," in *",${ip},"*) continue ;; esac
        [ -n "$out" ] && out="${out},"
        out="${out}${ip}"
    done
    printf '%s' "$out"
}

build_edge_ips_json() {
    local ips="$1" out="" ip
    [ -z "$ips" ] && { printf ''; return; }
    IFS=',' read -ra _EIPS <<< "$ips"
    for ip in "${_EIPS[@]}"; do
        ip="$(echo "$ip" | xargs)"
        [ -z "$ip" ] && continue
        [ -n "$out" ] && out="${out}, "
        out="${out}\"${ip}\""
    done
    printf '%s' "$out"
}

build_edge_ips_yaml() {
    printf '[%s]' "$(build_edge_ips_json "$1")"
}

install_certbot() {
    if command -v certbot &>/dev/null; then
        ok "certbot already installed."
        return
    fi
    info "Installing certbot..."
    if command -v apt-get &>/dev/null; then
        apt-get update -qq
        apt-get install -y -qq certbot
    elif command -v yum &>/dev/null; then
        yum install -y -q certbot
    elif command -v dnf &>/dev/null; then
        dnf install -y -q certbot
    else
        error "Cannot install certbot — package manager not found. Install it manually."
    fi
    ok "certbot installed."
}

obtain_cert_auto() {
    local domain="$1"
    local cert_dir="/etc/letsencrypt/live/${domain}"

    install_certbot

    if ss -tlnp 2>/dev/null | grep -q ':80 '; then
        error "Port 80 is busy. Free it before requesting a certificate."
    fi

    info "Obtaining SSL certificate for: ${domain}"
    if certbot certonly \
        --standalone \
        --non-interactive \
        --agree-tos \
        --register-unsafely-without-email \
        -d "$domain" \
        --http-01-port 80; then
        ok "Certificate obtained successfully."
    else
        error "certbot failed. Make sure port 80 is open and domain points to this server."
    fi

    CERT_FILE="${cert_dir}/fullchain.pem"
    KEY_FILE="${cert_dir}/privkey.pem"

    if [ ! -f "$CERT_FILE" ] || [ ! -f "$KEY_FILE" ]; then
        error "Certificate files not found at ${cert_dir}"
    fi

    ok "Cert : ${CERT_FILE}"
    ok "Key  : ${KEY_FILE}"

    local hook_dir="/etc/letsencrypt/renewal-hooks/deploy"
    mkdir -p "$hook_dir"
    cat > "${hook_dir}/daggerconnect-${SERVICE_NAME}.sh" << EOF
#!/bin/bash
systemctl restart ${SERVICE_NAME} 2>/dev/null || true
EOF
    chmod +x "${hook_dir}/daggerconnect-${SERVICE_NAME}.sh"
    ok "Auto-renew hook installed."
}

install_openssl() {
    command -v openssl &>/dev/null && return
    info "Installing openssl..."
    if command -v apt-get &>/dev/null; then
        apt-get update -qq && apt-get install -y -qq openssl
    elif command -v yum &>/dev/null; then
        yum install -y -q openssl
    elif command -v dnf &>/dev/null; then
        dnf install -y -q openssl
    else
        error "Cannot install openssl — package manager not found. Install it manually."
    fi
}

make_self_signed_cert() {
    local domain="$1"
    local dir="/etc/daggerconnect/tls"

    install_openssl
    mkdir -p "$dir"
    CERT_FILE="${dir}/${SERVICE_NAME}.crt"
    KEY_FILE="${dir}/${SERVICE_NAME}.key"

    info "Creating a self-signed certificate for ${domain} ..."
    if ! openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
            -keyout "$KEY_FILE" -out "$CERT_FILE" \
            -subj "/CN=${domain}" \
            -addext "subjectAltName=DNS:${domain}" >/dev/null 2>&1; then
        openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
            -keyout "$KEY_FILE" -out "$CERT_FILE" \
            -subj "/CN=${domain}" >/dev/null 2>&1 \
            || error "openssl could not create the certificate."
    fi
    chmod 600 "$KEY_FILE"
    chmod 644 "$CERT_FILE"
    ok "Cert : ${CERT_FILE}"
    ok "Key  : ${KEY_FILE}"
    ok "Valid for 10 years. Set Cloudflare's SSL mode to \"Full\"."
}

ask_ssl_cert() {
    echo ""
    echo -e "  ${BOLD}Certificate:${NC}"
    echo "    1)  Self-signed"
    echo "    2)  Let's Encrypt"
    echo "    3)  Custom"
    echo ""
    while true; do
        ask SSL_CHOICE "Certificate" "1"
        case "$SSL_CHOICE" in
            1|self|selfsigned) SSL_MODE="self";   break ;;
            2|auto|letsencrypt) SSL_MODE="auto";  break ;;
            3|custom)          SSL_MODE="custom"; break ;;
            *) warn "Please enter 1, 2 or 3." ;;
        esac
    done

    case "$SSL_MODE" in
        self)
            echo ""
            local def_domain="${XHTTP_CDN_HOST:-daggerconnect.local}"
            ask DOMAIN "Domain name" "$def_domain"
            echo ""
            make_self_signed_cert "$DOMAIN"
            ;;
        auto)
            echo ""
            info "DNS must point here and TCP port 80 must be reachable."
            ask_required DOMAIN "Domain name  (e.g. tunnel.example.com)"
            echo ""
            obtain_cert_auto "$DOMAIN"
            ;;
        custom)
            echo ""
            while true; do
                ask_required CERT_FILE "Certificate file path  (e.g. /etc/ssl/certs/cert.pem)"
                [ -f "$CERT_FILE" ] && break
                warn "File not found: ${CERT_FILE}"
            done
            while true; do
                ask_required KEY_FILE "Private key file path  (e.g. /etc/ssl/private/key.pem)"
                [ -f "$KEY_FILE" ] && break
                warn "File not found: ${KEY_FILE}"
            done
            echo ""
            ok "Cert : ${CERT_FILE}"
            ok "Key  : ${KEY_FILE}"
            ;;
    esac
}

tune_network() {
    info "This core tunes kernel buffer/queue ceilings automatically at tunnel startup."
    info "Existing sysctl files, congestion control and interface queues are preserved."
}

launcher_mirror_fallback_ip() {
    case "$1" in
        ir.daggerconnect.site)     echo "94.184.40.23" ;;
        ir2.daggerconnect.site)    echo "37.202.228.169" ;;
        daggerconnect.site)        echo "91.107.155.118" ;;
        backup.daggerconnect.site) echo "45.13.226.33" ;;
        *)                         echo "" ;;
    esac
}

launcher_curl_fetch() {
    local url="$1" out="$2" max_time="${3:-60}" host ip rc=0
    if curl -4 --fail --silent --location --noproxy '*' \
        --connect-timeout 6 --max-time "$max_time" \
        -o "$out" "$url" 2>/dev/null; then
        return 0
    fi
    rc=$?
    # If OS DNS (e.g. 8.8.8.8 during outages) failed, retry with pinned emergency IP while keeping full TLS SNI/cert check.
    host=$(printf '%s' "$url" | sed -E 's#^https?://([^/:]+).*#\1#')
    ip=$(launcher_mirror_fallback_ip "$host")
    if [ -n "$ip" ]; then
        if curl -4 --fail --silent --location --noproxy '*' \
            --resolve "${host}:443:${ip}" \
            --connect-timeout 6 --max-time "$max_time" \
            -o "$out" "$url" 2>/dev/null; then
            return 0
        fi
        rc=$?
    fi
    return "$rc"
}

launcher_is_iran_hint() {
    local role="${1:-}"
    [ "$role" = "server" ] && return 0
    [ "$role" = "client" ] && return 1
    if [ -d "${CONFIG_DIR:-/etc/DaggerConnect}" ] && \
        grep -qE '"mode"[[:space:]]*:[[:space:]]*"server"|^[[:space:]]*mode:[[:space:]]*server' \
            "${CONFIG_DIR:-/etc/DaggerConnect}"/*.json "${CONFIG_DIR:-/etc/DaggerConnect}"/*.yaml 2>/dev/null; then
        return 0
    fi
    if [ -r /etc/timezone ] && grep -qi 'Asia/Tehran' /etc/timezone 2>/dev/null; then
        return 0
    fi
    return 1
}

download_latest_launcher() {
    local role="${1:-}" tmp sum_tmp magic size machine want got cur_sha=""
    local base url host rc mirrors=()
    if [ -z "$LAUNCHER_ARCH" ] || [ -z "$LAUNCHER_ASSET" ]; then
        warn "Only amd64 and arm64 servers are supported (this one reports: $(uname -m))."
        return 1
    fi
    mkdir -p "$(dirname "$LAUNCHER")"
    if [ -f "$LAUNCHER" ] && command -v sha256sum >/dev/null 2>&1; then
        cur_sha=$(sha256sum "$LAUNCHER" 2>/dev/null | awk '{print tolower($1)}')
    fi

    if [ -n "${DC_LAUNCHER_MIRROR:-}" ]; then
        mirrors+=("${DC_LAUNCHER_MIRROR%/}")
    fi
    if launcher_is_iran_hint "$role"; then
        mirrors+=("$LAUNCHER_MIRROR_IR1" "$LAUNCHER_MIRROR_IR2" "$LAUNCHER_MIRROR_MAIN" "$LAUNCHER_MIRROR_BACKUP" "$LAUNCHER_MIRROR_GITHUB")
    elif [ "$role" = "client" ]; then
        mirrors+=("$LAUNCHER_MIRROR_MAIN" "$LAUNCHER_MIRROR_BACKUP" "$LAUNCHER_MIRROR_GITHUB" "$LAUNCHER_MIRROR_IR2" "$LAUNCHER_MIRROR_IR1")
    else
        mirrors+=("$LAUNCHER_MIRROR_MAIN" "$LAUNCHER_MIRROR_IR1" "$LAUNCHER_MIRROR_IR2" "$LAUNCHER_MIRROR_BACKUP" "$LAUNCHER_MIRROR_GITHUB")
    fi

    tmp=$(mktemp "${LAUNCHER}.XXXXXX")
    sum_tmp=$(mktemp "${LAUNCHER}.sum.XXXXXX")

    for base in "${mirrors[@]}"; do
        url="${base}/${LAUNCHER_ASSET}"
        host=$(printf '%s' "$base" | sed -E 's#^https?://([^/:]+).*#\1#')
        want=""
        : > "$sum_tmp"
        if launcher_curl_fetch "${url}.sha256" "$sum_tmp" 10; then
            want=$(awk 'NR==1{print tolower($1)}' "$sum_tmp" 2>/dev/null)
            case "$want" in
                [0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f]*)
                    if [ "${#want}" -ne 64 ]; then want=""; fi ;;
                *) want="" ;;
            esac
            if [ -n "$cur_sha" ] && [ -n "$want" ] && [ "$cur_sha" = "$want" ] && [ -x "$LAUNCHER" ]; then
                rm -f "$tmp" "$sum_tmp"
                info "DaggerLauncher is already the latest published release (${host})."
                return 0
            fi
        else
            rc=$?
            # Non-404 network/DNS/TLS failure: skip straight to next mirror without burning another timeout.
            if [ "$rc" -ne 22 ]; then
                continue
            fi
        fi

        : > "$tmp"
        if ! launcher_curl_fetch "$url" "$tmp" 90; then
            continue
        fi

        size=$(wc -c < "$tmp" 2>/dev/null || echo 0)
        magic=$(LC_ALL=C od -An -tx1 -N4 "$tmp" 2>/dev/null | tr -d ' \n')
        if [ "$magic" != "7f454c46" ] || [ "$size" -lt 1048576 ]; then
            warn "Launcher from ${host} is not a valid Linux ELF binary (size=${size}); trying next mirror..."
            continue
        fi

        machine=$(LC_ALL=C od -An -tx1 -j18 -N2 "$tmp" 2>/dev/null | tr -d ' \n')
        if [ "$machine" != "$LAUNCHER_ELF_MACHINE" ]; then
            warn "Launcher from ${host} does not match ${LAUNCHER_ARCH}; trying next mirror..."
            continue
        fi

        if [ -n "$want" ] && command -v sha256sum >/dev/null 2>&1; then
            got=$(sha256sum "$tmp" | awk '{print tolower($1)}')
            if [ "$want" != "$got" ]; then
                warn "Launcher checksum mismatch on ${host}; trying next mirror..."
                continue
            fi
        fi

        chmod 0755 "$tmp"
        rm -f "$sum_tmp"
        if [ -f "$LAUNCHER" ] && cmp -s "$tmp" "$LAUNCHER"; then
            rm -f "$tmp"
            info "DaggerLauncher is already the latest published release (${host})."
            return 0
        fi
        mv -f "$tmp" "$LAUNCHER"
        info "Downloaded DaggerLauncher from ${host}."
        return 0
    done

    rm -f "$tmp" "$sum_tmp"
    return 1
}

# Services pinned to a core older than this installer supports (printed as "name version").
old_pinned_services() {
    local svc pinned
    while read -r svc; do
        [ -n "$svc" ] || continue
        pinned=$(sed -n 's/^Environment=DC_VERSION=//p' "${SYSTEMD_DIR:-/etc/systemd/system}/${svc}" 2>/dev/null | head -1)
        case "$pinned" in
            v[0-9]*) version_at_least "$pinned" "$TRANSPORT_MIN_VERSION" || printf '%s %s\n' "$svc" "$pinned" ;;
        esac
    done < <(list_services)
}

warn_old_pinned_services() {
    local rows svc pinned
    rows=$(old_pinned_services)
    [ -n "$rows" ] || return 0
    echo ""
    while read -r svc pinned; do
        warn "${svc} is still on core ${pinned}, which the new launcher cannot start."
    done <<< "$rows"
    info "Before restarting it: menu 9 (Core Version) -> ${TRANSPORT_MIN_VERSION}, on BOTH servers of that tunnel."
    echo ""
}

ensure_launcher() {
    local role="${1:-}"
    info "Checking the latest DaggerLauncher release (${LAUNCHER_ARCH:-unsupported architecture})..."
    if download_latest_launcher "$role"; then
        ok "DaggerLauncher ready : ${LAUNCHER}"
        warn_old_pinned_services
        return 0
    fi
    if [ -x "$LAUNCHER" ]; then
        warn "Could not fetch the latest launcher; keeping the existing executable."
        return 0
    fi
    error "Failed to download DaggerLauncher -- check network/DNS, or place a Linux launcher at ${LAUNCHER}, chmod +x it, and re-run."
}

update_launcher() {
    hr "Update Launcher"
    echo ""

    step "Downloading latest DaggerLauncher..."
    if ! download_latest_launcher; then
        error "Download failed -- check network/DNS. ${LAUNCHER} was left untouched."
    fi
    ok "DaggerLauncher updated : ${LAUNCHER}"

    mapfile -t SERVICES < <(list_services)
    local running=()
    warn_old_pinned_services
    local old
    old=$(old_pinned_services | cut -d" " -f1)
    for svc in "${SERVICES[@]}"; do
        grep -qxF -- "$svc" <<< "$old" && continue
        systemctl is-active --quiet "$svc" && running+=("$svc")
    done

    if [ ${#running[@]} -eq 0 ]; then
        info "No running services to restart. The new launcher will be used the next time a service starts."
        return 0
    fi

    echo ""
    echo -e "  ${DIM}A running service keeps using the OLD launcher process in memory until${NC}"
    echo -e "  ${DIM}it restarts -- the file on disk alone isn't enough.${NC}"
    echo "    Currently running: ${running[*]}"
    echo ""
    ask RESTART_NOW "Restart these now so the update takes effect? (y/n)" "y"
    if [ "$RESTART_NOW" = "y" ] || [ "$RESTART_NOW" = "Y" ]; then
        for svc in "${running[@]}"; do
            step "Restarting ${svc} ..."
            systemctl restart "$svc"
            sleep 2
            if systemctl is-active --quiet "$svc"; then ok "Running."; else warn "Failed to start -- check: journalctl -u ${svc}"; fi
        done
    else
        warn "Not restarted -- the update won't take effect until you restart manually (menu option 4, or 'systemctl restart <service>')."
    fi
}

parse_version_list() {
    python3 -c '
import json, re, sys
try:
    data = json.load(sys.stdin)
    if not isinstance(data, dict) or data.get("ok") is False:
        raise ValueError("version service returned an error")
    channels = data.get("channels", data)
    if not isinstance(channels, dict):
        raise ValueError("invalid channels object")
    rows = []
    for channel in ("release", "beta"):
        entry = channels.get(channel, [])
        versions = entry.get("versions", []) if isinstance(entry, dict) else entry
        if not isinstance(versions, list):
            raise ValueError("invalid versions array")
        for version in versions:
            if isinstance(version, str) and re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", version):
                row = channel + "\t" + version
                if row not in rows:
                    rows.append(row)
    print("\n".join(rows))
except (ValueError, TypeError) as exc:
    print("Cannot parse version list: " + str(exc), file=sys.stderr)
    sys.exit(1)
'
}

ask_version() {
    local role="$1" required_min="${2:-}" release_min="${3:-${2:-}}" selected_min

    echo ""
    info "Fetching available versions..."

    local json rows channel version
    if ! json=$("$LAUNCHER" --list-versions --role "$role"); then
        warn "Launcher could not retrieve versions for role=${role}; see the error above."
        ask_channel_manual "$required_min" "$release_min"
        return
    fi
    if ! rows=$(printf '%s' "$json" | parse_version_list); then
        warn "Version-list parsing failed; falling back to manual entry."
        ask_channel_manual "$required_min" "$release_min"
        return
    fi

    local labels=() chans=() vers=() ch ver
    local -a rel_list=() beta_list=()

    while IFS=$'\t' read -r channel version; do
        version="${version%$'\r'}"
        [ -n "$version" ] || continue
        selected_min="$required_min"
        [ "$channel" != release ] || selected_min="$release_min"
        if [ -n "$selected_min" ] && ! version_at_least "$version" "$selected_min"; then
            continue
        fi
        case "$channel" in
            release) rel_list+=("$version") ;;
            beta)    beta_list+=("$version") ;;
        esac
    done <<< "$rows"

    if [ "$(( ${#rel_list[@]} + ${#beta_list[@]} ))" -eq 0 ]; then
        warn "No published versions meet this selection. Check the releases directory or enter a published version manually."
        ask_channel_manual "$required_min" "$release_min"
        return
    fi

    if [ "${#rel_list[@]}" -gt 0 ]; then
        mapfile -t rel_list < <(printf '%s\n' "${rel_list[@]}" | sort -V -r -u)
    fi
    if [ "${#beta_list[@]}" -gt 0 ]; then
        mapfile -t beta_list < <(printf '%s\n' "${beta_list[@]}" | sort -V -r -u)
    fi

    if [ -n "$required_min" ]; then
        info "Minimum: stable ${release_min}, beta ${required_min}. Pick a numbered version."
    fi

    echo ""
    echo -e "  ${BOLD}Core version${NC}"
    local i=1
    local -a sections=("release:Stable" "beta:Beta")
    local sec name list_ref
    for sec in "${sections[@]}"; do
        ch="${sec%%:*}"; name="${sec#*:}"
        if [ "$ch" = release ]; then list_ref=("${rel_list[@]}"); else list_ref=("${beta_list[@]}"); fi
        if [ -z "$required_min" ]; then
            :
        elif [ "${#list_ref[@]}" -eq 0 ]; then
            continue
        fi
        echo ""
        echo -e "  ${BOLD}${name}${NC}"
        if [ -z "$required_min" ]; then
            echo "    ${i})  latest ${name,,}   (follows new ${name,,} builds on each start)"
            chans+=("$ch"); vers+=("latest"); labels+=("latest")
            i=$((i + 1))
        fi
        for ver in "${list_ref[@]}"; do
            echo "    ${i})  ${ver}"
            chans+=("$ch"); vers+=("$ver"); labels+=("$ver")
            i=$((i + 1))
        done
    done

    echo ""

    while true; do
        ask VER_CHOICE "Pick a version" "1"

        if [[ "$VER_CHOICE" =~ ^[0-9]{1,9}$ ]] \
            && (( 10#$VER_CHOICE >= 1 && 10#$VER_CHOICE <= ${#labels[@]} )); then

            local idx=$((10#$VER_CHOICE - 1))

            CHANNEL="${chans[$idx]}"
            VERSION="${vers[$idx]}"

            break
        fi

        warn "Please enter a number between 1 and ${#labels[@]}."
    done

    info "Selected : ${VERSION}  ($([ "$CHANNEL" = release ] && echo stable || echo beta))"
}

ask_channel_manual() {
    local required_min="${1:-}" release_min="${2:-${1:-}}"
    echo ""
    echo -e "  ${BOLD}Release Channel:${NC}"
    echo "    1)  release"
    echo "    2)  beta"
    echo ""
    while true; do
        ask CH_CHOICE "Channel" "1"
        case "$CH_CHOICE" in
            1|release) CHANNEL="release"; break ;;
            2|beta)    CHANNEL="beta";    break ;;
            *) warn "Please enter 1 (release) or 2 (beta)." ;;
        esac
    done
    info "Channel : ${CHANNEL}"
    [ "$CHANNEL" != release ] || required_min="$release_min"

    echo ""
    if [ -n "$required_min" ]; then
        info "Enter a published version >= ${required_min}; 'latest' cannot be verified here."
    else
        info "Enter vN.N.N, or leave empty to track latest on ${CHANNEL}."
    fi
    while true; do
        ask VER_INPUT "Version${required_min:+ (minimum ${required_min})}" ""
        if [ -z "$VER_INPUT" ] && [ -z "$required_min" ]; then
            VERSION="latest"
            break
        fi
        if echo "$VER_INPUT" | grep -qE '^v[0-9]+\.[0-9]+\.[0-9]+$'; then
            if [ -n "$required_min" ] && ! version_at_least "$VER_INPUT" "$required_min"; then
                warn "This transport requires ${required_min} or newer."
                continue
            fi
            VERSION="$VER_INPUT"
            break
        fi
        warn "Use vN.N.N${required_min:+ at or above ${required_min}}."
    done
    info "Version : ${VERSION}"
}

switch_channel() {
    hr "Update Core / Select Version"
    echo ""
    pick_service "Update core for" || return 0
    local svc="${PICKED_SVC%.service}"
    local svc_file="/etc/systemd/system/${PICKED_SVC}"

    local cur_channel="release" cur_version="latest"
    if grep -q '^Environment=DC_CHANNEL=' "$svc_file" 2>/dev/null; then
        cur_channel=$(grep '^Environment=DC_CHANNEL=' "$svc_file" | head -1 | sed -E 's/^Environment=DC_CHANNEL=//')
    fi
    if grep -q '^Environment=DC_VERSION=' "$svc_file" 2>/dev/null; then
        cur_version=$(grep '^Environment=DC_VERSION=' "$svc_file" | head -1 | sed -E 's/^Environment=DC_VERSION=//')
    fi
    echo ""
    info "Current: channel=${cur_channel} version=${cur_version}"

    local svc_role="" svc_min=""
    for cfg_candidate in "${CONFIG_DIR}/${svc}.json" "${CONFIG_DIR}/${svc}.yaml"; do
        [ -f "$cfg_candidate" ] || continue
        if config_needs_new_transport_core "$cfg_candidate" "dc6,nova,quantum,quantum+"; then
            svc_min="$TRANSPORT_MIN_VERSION"
        fi
        if grep -qE '"mode"[[:space:]]*:[[:space:]]*"server"|^[[:space:]]*mode[[:space:]]*:[[:space:]]*server' "$cfg_candidate"; then
            svc_role="server"; break
        elif grep -qE '"mode"[[:space:]]*:[[:space:]]*"client"|^[[:space:]]*mode[[:space:]]*:[[:space:]]*client' "$cfg_candidate"; then
            svc_role="client"; break
        fi
    done

    if [ -n "$svc_role" ]; then
        ask_version "$svc_role" "$svc_min" "$svc_min"
    else
        warn "Could not determine whether '${svc}' is a server or client from its config -- falling back to manual entry."
        ask_channel_manual "$svc_min" "$svc_min"
    fi
    local new_channel="$CHANNEL" new_version="$VERSION"

    if [ "$new_channel" = "$cur_channel" ] && [ "$new_version" = "$cur_version" ]; then
        info "Same version selection: restarting will fetch and verify it again (latest will be resolved again)."
    fi
    warn "Applying this selection restarts the selected service and briefly interrupts its connections."
    local apply_core=""
    ask apply_core "Apply channel=${new_channel} version=${new_version} and restart now? (y/n)" "n"
    case "$apply_core" in
        y|Y) ;;
        *) info "Cancelled; service and version selection left unchanged."; return 0 ;;
    esac

    set_unit_env() {
        local key="$1" val="$2"
        if grep -q "^Environment=${key}=" "$svc_file"; then
            sed -i "s|^Environment=${key}=.*|Environment=${key}=${val}|" "$svc_file"
        else
            sed -i "/^\[Service\]/a Environment=${key}=${val}" "$svc_file"
        fi
    }

    set_unit_env DC_CHANNEL "$new_channel"
    set_unit_env DC_VERSION "$new_version"

    # Remove stale stability drop-in overrides that hardcoded an older DC_VERSION
    # via ExecStart=/usr/bin/env ..., otherwise systemd ignores unit env changes.
    local stale_dropin
    for stale_dropin in "/etc/systemd/system/${PICKED_SVC}.d"/90-dagger-stability-*.conf; do
        [ -f "$stale_dropin" ] || continue
        mv -f "$stale_dropin" "${stale_dropin}.disabled" 2>/dev/null || rm -f "$stale_dropin"
        info "Disabled stale version override: $(basename "$stale_dropin")"
    done

    if grep -q '^RestartSec=' "$svc_file" 2>/dev/null; then
        sed -i 's/^RestartSec=.*/RestartSec=10/' "$svc_file"
    else
        sed -i '/^Restart=/a RestartSec=10' "$svc_file"
    fi
    if grep -q '^RestartPreventExitStatus=' "$svc_file" 2>/dev/null; then
        sed -i 's/^RestartPreventExitStatus=.*/RestartPreventExitStatus=78/' "$svc_file"
    else
        sed -i '/^RestartSec=/a RestartPreventExitStatus=78' "$svc_file"
    fi
    systemctl daemon-reload

    step "Restarting ${svc} on channel=${new_channel} version=${new_version} ..."
    systemctl restart "$svc"
    sleep 2
    if systemctl is-active --quiet "$svc"; then
        ok "Service is active with channel=${new_channel} version=${new_version}."
        info "Active alone does not confirm a working tunnel: look for 'Connected !' in its logs."
    else
        warn "Service failed to start on the new setting -- reverting. Logs:"
        journalctl -u "$svc" -n 20 --no-pager
        set_unit_env DC_CHANNEL "$cur_channel"
        set_unit_env DC_VERSION "$cur_version"
        systemctl daemon-reload
        systemctl restart "$svc"
        warn "Previous version selection restored. 'latest' or a replaced same-version artifact cannot roll back to the previous binary automatically."
    fi
}

ask_ports() {
    local default_type=tcp ptype _p parsed normalized previous duplicate
    local -a _parts
    echo ""
    info "Port mappings: 8080 or 8080=80, separated by commas. Blank to finish."
    PORTS=()
    while true; do
        ask P "Port" ""
        [ -z "$P" ] && break
        while true; do
            ask ptype "Type for '$P' - tcp or udp" "$default_type"
            ptype="$(echo "$ptype" | tr '[:upper:]' '[:lower:]')"
            case "$ptype" in
                tcp|udp) break ;;
                *) warn "Please type 'tcp' or 'udp'." ;;
            esac
        done
        IFS="," read -ra _parts <<< "$P"
        for _p in "${_parts[@]}"; do
            _p="${_p// /}"
            [ -z "$_p" ] && continue
            [[ "$_p" == */* ]] || _p="${_p}/${ptype}"
            if ! parsed=$(parse_port_entry "$_p"); then
                warn "Invalid mapping: $_p. Use ports 1-65535 and tcp/udp/both."
                continue
            fi
            local protocol bind target
            IFS='|' read -r protocol bind target <<< "$parsed"
            normalized="${bind}=${target}/${protocol}"
            duplicate=false
            for previous in "${PORTS[@]}"; do
                if [ "$previous" = "$normalized" ]; then duplicate=true; break; fi
                if [[ "$previous" == "$bind="* ]] &&
                   { [[ "$previous" == */both ]] || [ "$protocol" = both ] || [[ "$previous" == */"$protocol" ]]; }; then
                    warn "Port ${bind}/${protocol} already has a mapping."
                    duplicate=true
                    break
                fi
            done
            [ "$duplicate" = true ] || PORTS+=("$normalized")
        done
    done
    if [ ${#PORTS[@]} -eq 0 ]; then
        info "No port mappings."
    fi
}

parse_port_entry() {
    local entry="$1" ptype="tcp" pbind ptarget
    if [[ "$entry" == */* ]]; then
        ptype="${entry##*/}"
        entry="${entry%/*}"
        ptype="$(echo "$ptype" | tr '[:upper:]' '[:lower:]')"
        case "$ptype" in
            tcp|udp|both) ;;
            any) ptype=both ;;
            *) return 1 ;;
        esac
    fi
    if [[ "$entry" == *=* ]]; then
        pbind="${entry%%=*}"
        ptarget="${entry#*=}"
    else
        pbind="$entry"
        ptarget="$entry"
    fi
    [[ "$pbind" =~ ^[0-9]{1,5}$ && "$ptarget" =~ ^[0-9]{1,5}$ ]] || return 1
    pbind=$((10#$pbind)); ptarget=$((10#$ptarget))
    (( pbind >= 1 && pbind <= 65535 && ptarget >= 1 && ptarget <= 65535 )) || return 1
    printf '%s|%s|%s\n' "$ptype" "$pbind" "$ptarget"
}

build_ports_json() {
    local first=1 p ptype pbind ptarget parsed target_host="${MAP_TARGET_HOST:-127.0.0.1}"
    for p in "$@"; do
        parsed=$(parse_port_entry "$p") || return 1
        IFS='|' read -r ptype pbind ptarget <<< "$parsed"
        if [ "$first" = "1" ]; then
            printf '    { "type": "%s", "bind": "0.0.0.0:%s", "target": "%s:%s" }' "$ptype" "$pbind" "$target_host" "$ptarget"
            first=0
        else
            printf ',
    { "type": "%s", "bind": "0.0.0.0:%s", "target": "%s:%s" }' "$ptype" "$pbind" "$target_host" "$ptarget"
        fi
    done
    echo ""
}

build_ports_yaml() {
    local p ptype pbind ptarget parsed target_host="${MAP_TARGET_HOST:-127.0.0.1}"
    for p in "$@"; do
        parsed=$(parse_port_entry "$p") || return 1
        IFS='|' read -r ptype pbind ptarget <<< "$parsed"
        printf '      - type: "%s"
        bind: "0.0.0.0:%s"
        target: "%s:%s"
' "$ptype" "$pbind" "$target_host" "$ptarget"
    done
}

SOCKS5_ENABLED="false"
SOCKS5_BIND=""
SOCKS5_USERNAME=""
SOCKS5_PASSWORD=""

CLIENT_CONN_POOL="6"

ask_connection_pool() {
    local default_pool=6
    echo ""
    echo -e "  ${BOLD}Connection Pool:${NC}"
    echo ""
    info "This is the MINIMUM (the core keeps at least 3). Under load the server asks for more"
    info "carriers by itself (up to 16) and idle extra ones are closed again after a few minutes."
    ask_num_range CLIENT_CONN_POOL "Minimum connections per path" "$default_pool" 1 64
}

# Virtual IP: a private /30 pair between the two servers of one tunnel. The core
# creates the device; both ends must name each other's addresses (mirrored).
virtual_ip_tool() {
    python3 -c '
import glob, ipaddress, json, sys
mode, directory, current = sys.argv[1:4]
nets, names = [], set()
for path in glob.glob(directory + "/*.json"):
    if path == current:
        continue
    try:
        with open(path, encoding="utf-8") as handle:
            v = json.load(handle).get("virtual_ip") or {}
        if v.get("enabled"):
            names.add(v.get("name") or "dcvip0")
            nets.append(ipaddress.ip_interface(v["local"]).network)
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        pass
if mode == "name":
    print(next("dcvip%d" % i for i in range(1000) if "dcvip%d" % i not in names))
elif mode == "free":
    print(next(i for i in range(256) if not any(ipaddress.ip_network("10.88.%d.0/30" % i).overlaps(n) for n in nets)))
else:
    try:
        local, peer = (ipaddress.ip_interface(a + "/30") for a in sys.argv[4:6])
        ok = (local.version == 4 and peer.version == 4 and local.network == peer.network and local.ip != peer.ip
              and all(i.ip.is_private and not i.ip.is_loopback and not i.ip.is_link_local
                      and i.ip not in (i.network.network_address, i.network.broadcast_address) for i in (local, peer)))
        if not ok:
            sys.exit(1)
        if any(local.network.overlaps(n) for n in nets):
            sys.exit(2)
    except ValueError:
        sys.exit(1)
' "$1" "$CONFIG_DIR" "$CONFIG" "${@:2}"
}

ask_virtual_ip() {
    local role="$1" free mine=1 other=2 rc
    VIP_ENABLED="false"
    [ "$TRANSPORT" = "tun" ] && return 0
    echo ""
    echo -e "  ${BOLD}Virtual IP:${NC}"
    echo ""
    info "A private IP pair between the two servers of this tunnel; programs on them"
    info "reach each other directly on it. Enable it on BOTH ends."
    ask VIP_CHOICE "Enable Virtual IP? (y/n)" "n"
    case "$VIP_CHOICE" in y|Y) ;; *) return 0 ;; esac
    [ "$role" = "server" ] || { mine=2; other=1; }
    free=$(virtual_ip_tool free) || error "Cannot choose a Virtual IP pair."
    info "The other end must use the same two addresses, swapped."
    while true; do
        ask VIP_LOCAL "Virtual IP of THIS server" "10.88.${free}.${mine}"
        ask VIP_PEER  "Virtual IP of the OTHER server" "10.88.${free}.${other}"
        VIP_LOCAL="${VIP_LOCAL%%/*}"; VIP_PEER="${VIP_PEER%%/*}"
        rc=0
        virtual_ip_tool check "$VIP_LOCAL" "$VIP_PEER" || rc=$?
        [ "$rc" -eq 0 ] && break
        if [ "$rc" -eq 2 ]; then
            warn "That range is already used by another tunnel on this server."
        else
            warn "Use two private IPv4 addresses of one /30, e.g. 10.88.0.1 and 10.88.0.2."
        fi
    done
    VIP_NAME=$(virtual_ip_tool name) || error "Cannot choose a Virtual IP device name."
    VIP_ENABLED="true"
}

apply_virtual_ip() {
    [ "${VIP_ENABLED:-false}" = "true" ] || return 0
    python3 -c '
import json, os, sys
path, name, local, peer = sys.argv[1:]
with open(path, encoding="utf-8") as handle:
    doc = json.load(handle)
doc["virtual_ip"] = {"enabled": True, "name": name, "local": local + "/30", "peer": peer + "/30", "mtu": 1280}
tmp = path + ".vip"
with open(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as handle:
    json.dump(doc, handle, indent=2)
    handle.write("\n")
os.replace(tmp, path)
' "$CONFIG" "$VIP_NAME" "$VIP_LOCAL" "$VIP_PEER" || warn "Virtual IP could not be added to the config."
}

show_virtual_ip_summary() {
    [ "${VIP_ENABLED:-false}" = "true" ] || return 0
    echo -e "  Virtual IP: ${BOLD}${VIP_LOCAL}${NC}  other end ${BOLD}${VIP_PEER}${NC}  ${DIM}(device ${VIP_NAME}; set the mirrored pair there)${NC}"
}

socks5_escape_quoted() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    printf '%s' "$s"
}

ask_socks5() {
    echo ""
    echo -e "  ${BOLD}Standalone SOCKS5 Proxy:${NC}"
    echo ""
    SOCKS5_USERNAME=""
    SOCKS5_PASSWORD=""
    ask SOCKS5_CHOICE "Enable SOCKS5 proxy? (y/n)" "n"
    if [ "$SOCKS5_CHOICE" = "y" ] || [ "$SOCKS5_CHOICE" = "Y" ]; then
        SOCKS5_ENABLED="true"
        ask SOCKS5_BIND "SOCKS5 bind address  (e.g. 127.0.0.1:6060 or 0.0.0.0:6060 with auth)" "127.0.0.1:6060"
        local auth_default="n"
        case "$SOCKS5_BIND" in
            127.0.0.1:*|"[::1]":*|localhost:*) auth_default="n" ;;
            *) auth_default="y" ;;
        esac
        ask SOCKS5_AUTH_CHOICE "Enable SOCKS5 username/password authentication? (y/n)" "$auth_default"
        if [ "$SOCKS5_AUTH_CHOICE" = "y" ] || [ "$SOCKS5_AUTH_CHOICE" = "Y" ]; then
            while true; do
                ask SOCKS5_USERNAME "SOCKS5 username (1-255 chars)" "dagger"
                if [ -n "$SOCKS5_USERNAME" ] && [ "${#SOCKS5_USERNAME}" -le 255 ]; then
                    break
                fi
                warn "Username must be between 1 and 255 characters."
            done
            local gen_pass=""
            gen_pass=$(tr -dc 'A-Za-z0-9' </dev/urandom 2>/dev/null | head -c 16 || true)
            while true; do
                ask SOCKS5_PASSWORD "SOCKS5 password (1-255 chars)" "${gen_pass:-daggerpass123}"
                if [ -n "$SOCKS5_PASSWORD" ] && [ "${#SOCKS5_PASSWORD}" -le 255 ]; then
                    break
                fi
                warn "Password must be between 1 and 255 characters."
            done
        fi
    else
        SOCKS5_ENABLED="false"
        SOCKS5_BIND=""
    fi
}

ask_num_range() {
    local __var="$1" prompt="$2" def="$3" lo="$4" hi="$5" val
    while true; do
        ask val "$prompt" "$def"
        case "$val" in
            ''|*[!0-9]*) warn "Enter a whole number." ; continue ;;
        esac
        if [ "${#val}" -gt 9 ]; then
            warn "Number is too large."
            continue
        fi
        val=$((10#$val))
        if [ "$val" -lt "$lo" ] || [ "$val" -gt "$hi" ]; then
            warn "Out of range — expected ${lo}..${hi}."
            continue
        fi
        printf -v "$__var" '%s' "$val"
        return
    done
}

ask_tun_encapsulation() {
    printf '\n  TUN encapsulation\n    1) tcp\n    2) udp\n    3) icmp\n    4) gre\n    5) ipip\n    6) bip\n\n'
    while true; do
        ask TUN_PROFILE_CHOICE "Profile (match both ends)" 1
        case "$TUN_PROFILE_CHOICE" in
            1|tcp) TUN_PROFILE=tcp; break ;;
            2|udp) TUN_PROFILE=udp; break ;;
            3|icmp) TUN_PROFILE=icmp; break ;;
            4|gre) TUN_PROFILE=gre; break ;;
            5|ipip) TUN_PROFILE=ipip; break ;;
            6|bip) TUN_PROFILE=bip; break ;;
            *) warn "Choose 1-6." ;;
        esac
    done
    TUN_ENCAP=ipx
    TUN_L4_PORT=""
    case "$TUN_PROFILE" in
        tcp|udp) ask_num_range TUN_L4_PORT "Service port (match both ends)" 443 1 65535 ;;
    esac
    return 0
}

quantum_profile_json() {
    local out=""
    if [ -n "${QM_MODE:-}" ]; then
        out+=$(printf ',\n    "mode": "%s"' "$QM_MODE")
    fi
    if [ "${QM_PROFILE:-}" = gaming ]; then
        out+=$(printf ',\n    "profile": "gaming"')
    fi
    printf '%s' "$out"
    return 0
}

quantum_profile_yaml() {
    local out=""
    if [ -n "${QM_MODE:-}" ]; then
        out+=$(printf '\n  mode: %s' "$QM_MODE")
    fi
    if [ "${QM_PROFILE:-}" = gaming ]; then
        out+=$(printf '\n  profile: gaming')
    fi
    printf '%s' "$out"
    return 0
}

ask_quantum_settings() {
    echo ""
    echo -e "  ${BOLD}Quantum Mode${NC}"
    echo "    1) auto  (recommended)"
    echo "    2) btr   (faster speed)"
    echo "    3) drc   (high resilience)"
    echo ""
    while true; do
        ask QM_MODE_CHOICE "Mode (auto/btr/drc)" "auto"
        case "${QM_MODE_CHOICE,,}" in
            1|auto|"") QM_MODE="auto"; break ;;
            2|btr)     QM_MODE="btr";  break ;;
            3|drc)     QM_MODE="drc";  break ;;
            *) warn "Choose 1 (auto), 2 (btr) or 3 (drc)." ;;
        esac
    done
    ask_num_range QM_MTU "MTU" 1350 512 9000
    while true; do
        ask QM_BLOCK "Header cipher (aes/salsa20/none; match both ends)" aes
        case "$QM_BLOCK" in
            aes|salsa20|none) break ;;
            *) warn "Choose aes, salsa20 or none." ;;
        esac
    done
}

ask_direction() {
    local role="$1"
    DIRECTION="reverse"
    DIRECT_TARGET_ADDR=""
    case "$TRANSPORT" in
        tun) return 0 ;;
    esac
    echo ""
    echo -e "  ${BOLD}Direction${NC}  ${DIM}(must match on BOTH servers)${NC}"
    echo "    1) reverse  (default: Client/Foreign -> Server/Iran)"
    echo "    2) direct   (Server/Iran -> Client/Foreign)"
    echo ""
    while true; do
        ask DIR_CHOICE "Direction (reverse/direct)" "1"
        case "${DIR_CHOICE,,}" in
            1|reverse|"") DIRECTION="reverse"; break ;;
            2|direct)     DIRECTION="direct";  break ;;
            *) warn "Choose 1 (reverse) or 2 (direct)." ;;
        esac
    done
    if [ "$DIRECTION" = "direct" ] && [ "$role" = "server" ]; then
        if [ "$TRANSPORT" = "dc6" ]; then
            while true; do
                ask DIRECT_TARGET_ADDR "Client public IPv6:port (e.g. [2001:db8::2]:8443)" ""
                local dip="" dport=""
                if [[ "$DIRECT_TARGET_ADDR" =~ ^\[([0-9a-fA-F:]+)\]:([0-9]{1,5})$ ]]; then
                    dip="${BASH_REMATCH[1]}"
                    dport="${BASH_REMATCH[2]}"
                fi
                if [ -n "$dip" ] && validate_transport_ip "$dip" 6 client && [ "$dport" -ge 1 ] && [ "$dport" -le 65535 ]; then
                    PORT="$((10#$dport))"
                    DIRECT_TARGET_ADDR="[${dip}]:${PORT}"
                    break
                fi
                warn "Enter Client [IPv6]:port, e.g. [2001:db8::2]:8443."
            done
        else
            while true; do
                ask DIRECT_TARGET_ADDR "Client public IPv4:port (server dials this address)" ""
                local dip="${DIRECT_TARGET_ADDR%%:*}" dport="${DIRECT_TARGET_ADDR##*:}"
                if validate_ip "$dip" && [[ "$dport" =~ ^[0-9]{1,5}$ ]] && [ "$dip" != "$dport" ] && [ "$dport" -ge 1 ] && [ "$dport" -le 65535 ]; then
                    PORT="$((10#$dport))"
                    DIRECT_TARGET_ADDR="${dip}:${PORT}"
                    break
                fi
                warn "Enter Client IPv4:port, e.g. 203.0.113.20:8443."
            done
        fi
    fi
}

apply_direction_config() {
    [ "${DIRECTION:-reverse}" = "direct" ] || return 0
    python3 - "$CONFIG" "$1" "${DIRECT_TARGET_ADDR:-}" "${PORT:-8443}" "${SERVER_PORT:-8443}" "${CERT_FILE:-}" "${KEY_FILE:-}" <<'PY'
import json, os, sys
path, role, target_addr, srv_port, cli_port, cert_file, key_file = sys.argv[1:]
with open(path, encoding="utf-8") as fh:
    doc = json.load(fh)
doc["direction"] = "direct"
tr_global = str(doc.get("transport", "")).lower()
if role == "server":
    for lst in doc.get("listeners", []):
        lst["direction"] = "direct"
        if target_addr:
            lst["target_addr"] = target_addr
        lst.setdefault("connection_pool", 6)
else:
    lp = cli_port or srv_port or "8443"
    for p in doc.get("paths", []):
        p["direction"] = "direct"
        tr_p = str(p.get("transport", tr_global)).lower()
        p["listen_addr"] = f"[::]:{lp}" if tr_p == "dc6" else f"0.0.0.0:{lp}"
        if tr_p == "dc6" and str(p.get("ipv6_addr", "")).startswith("[::]:"):
            p.pop("ipv6_addr", None)
        if cert_file and key_file and tr_p in ("wss", "https", "xhttps"):
            p["cert_file"] = cert_file
            p["key_file"] = key_file
tmp = path + ".dir"
with open(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as fh:
    json.dump(doc, fh, indent=2)
    fh.write("\n")
os.replace(tmp, path)
PY
}

MP_MODE="off"
MP_BACKUP=""
MP_PORT=""
MP_EXTRAS=""

setup_autotunnel_ports() {
    local base_port="${1:-8443}" preset keep tr_list extras="" cur_p next_p p_list=""
    MP_MODE="smart_sticky"
    echo ""
    echo -e "  ${BOLD}AutoTunnel Profile${NC}  ${DIM}(match on both servers; supports multiple AutoTunnels per server)${NC}"
    echo "    1) Balanced 5-path      (recommended: tlsx + xhttp + ws + quantum + nova)"
    echo "    2) Datacenter-Safe 4    (TCP/HTTP only, zero raw/UDP: tlsx + xhttp + ws + http)"
    echo "    3) Lite 3-path          (low RAM/CPU: tlsx + xhttp + quantum)"
    echo "    4) Classic 3-path       (tlsx + quantum + nova)"
    echo ""
    ask preset "Profile" "1"
    case "${preset,,}" in
        2|safe|safe_tcp) tr_list="xhttp ws http" ;;
        3|lite)          tr_list="xhttp quantum" ;;
        4|classic)       tr_list="quantum nova" ;;
        *)               tr_list="xhttp ws quantum nova" ;;
    esac

    cur_p="$base_port"
    local step=400
    local raw_used=0
    local t
    for t in $tr_list; do
        next_p=$((cur_p + step))
        [ "$next_p" -gt 58000 ] && next_p=$((16000 + raw_used * 500))
        [ "$next_p" -lt 2000 ] && next_p=$((9443 + raw_used * 500))
        # Avoid currently listening ports and existing /etc/DaggerConnect configs when creating 2nd/3rd AutoTunnels.
        while ss -tuln 2>/dev/null | grep -qE ":${next_p}\b" || grep -qE ":${next_p}\"" /etc/DaggerConnect/*.json 2>/dev/null; do
            next_p=$((next_p + 400))
            [ "$next_p" -gt 60000 ] && next_p=18000
        done
        cur_p="$next_p"
        raw_used=$((raw_used + 1))
        [ -n "$extras" ] && extras="${extras},"
        extras="${extras}${t}:${next_p}"
        p_list="${p_list} + ${t}:${next_p}"
    done
    echo ""
    info "AutoTunnel paths: tlsx:${base_port}${p_list}"
    ask keep "Use these ports on both servers? (y/n)" "y"
    if [ "${keep,,}" = "n" ] || [ "${keep,,}" = "no" ]; then
        extras=""
        local custom_p prev_ports=" ${base_port} "
        for t in $tr_list; do
            local def_p=$((base_port + 400))
            while [[ "$prev_ports" == *" ${def_p} "* ]]; do def_p=$((def_p + 400)); done
            while true; do
                ask_num_range custom_p "${t} port" "$def_p" 1 65535
                [[ "$prev_ports" != *" ${custom_p} "* ]] && break
                warn "Port ${custom_p} already chosen in this AutoTunnel."
            done
            prev_ports="${prev_ports}${custom_p} "
            [ -n "$extras" ] && extras="${extras},"
            extras="${extras}${t}:${custom_p}"
        done
    fi
    MP_EXTRAS="$extras"
    MP_BACKUP="${extras%%:*}"
    local first_pair="${extras%%,*}"
    MP_PORT="${first_pair#*:}"
}

pick_extra_transport() {
    local _var="$1" _prompt="$2" _def="${3:-1}" _c
    echo ""
    echo -e "  ${BOLD}${_prompt}${NC}"
    echo "    1) tlsx"
    echo "    2) quantum"
    echo "    3) nova"
    echo "    4) tcp"
    echo "    5) ws"
    echo "    6) http"
    echo "    7) xhttp"
    echo ""
    while true; do
        ask _c "$_prompt" "$_def"
        case "${_c,,}" in
            1|tlsx)    printf -v "$_var" '%s' "tlsx"; break ;;
            2|quantum) printf -v "$_var" '%s' "quantum"; break ;;
            3|nova)    printf -v "$_var" '%s' "nova"; break ;;
            4|tcp)     printf -v "$_var" '%s' "tcp"; break ;;
            5|ws)      printf -v "$_var" '%s' "ws"; break ;;
            6|http)    printf -v "$_var" '%s' "http"; break ;;
            7|xhttp)   printf -v "$_var" '%s' "xhttp"; break ;;
            *) warn "Choose 1 to 7." ;;
        esac
    done
}

ask_multipath() {
    local role="$1" base_port="${2:-8443}"
    MP_MODE="off"
    MP_BACKUP=""
    MP_PORT=""
    MP_EXTRAS=""
    if [ "${AUTOTUNNEL:-false}" = "true" ]; then
        setup_autotunnel_ports "$base_port"
        return 0
    fi
    case "$TRANSPORT" in
        tun|dc6|xhttp|xhttps) return 0 ;;
    esac
    echo ""
    echo -e "  ${BOLD}Multi-Path / Failover${NC}  ${DIM}(optional — match both servers)${NC}"
    echo "    1) Single path       (default)"
    echo "    2) Smart Sticky      (recommended: stays on last healthy best path, zero flap)"
    echo "    3) Failover          (auto switch to backup if primary drops)"
    echo "    4) Active / Active   (use both paths together)"
    echo "    5) Load Balance      (split traffic by path quality)"
    echo "    6) Bonding           (combine both paths)"
    echo ""
    local mc def_p2 add3 tr3 p3 def_p3
    while true; do
        ask mc "Mode" "1"
        case "${mc,,}" in
            1|single|off|"")           MP_MODE="off"; return 0 ;;
            2|smart|smart_sticky)      MP_MODE="smart_sticky"; break ;;
            3|failover|active_backup)  MP_MODE="active_backup"; break ;;
            4|active_active)           MP_MODE="active_active"; break ;;
            5|load_balance)            MP_MODE="load_balance"; break ;;
            6|bonding)                 MP_MODE="bonding"; break ;;
            *) warn "Choose 1 to 6." ;;
        esac
    done
    pick_extra_transport MP_BACKUP "Backup transport" "2"
    def_p2=$((base_port + 1000))
    [ "$def_p2" -gt 58000 ] && def_p2=$((base_port - 1000))
    [ "$def_p2" -lt 2000 ] && def_p2=9443
    while true; do
        ask_num_range MP_PORT "Backup transport port" "$def_p2" 1 65535
        [ "$MP_PORT" != "$base_port" ] && break
        warn "Backup port must be different from primary port (${base_port})."
    done
    MP_EXTRAS="${MP_BACKUP}:${MP_PORT}"
    ask add3 "Add a 3rd transport? (y/n)" "n"
    if [ "${add3,,}" = "y" ] || [ "${add3,,}" = "yes" ]; then
        pick_extra_transport tr3 "3rd transport" "3"
        def_p3=$((MP_PORT + 1000))
        [ "$def_p3" -gt 58000 ] && def_p3=$((base_port - 2000))
        [ "$def_p3" -lt 2000 ] && def_p3=10443
        while true; do
            ask_num_range p3 "3rd transport port" "$def_p3" 1 65535
            [ "$p3" != "$base_port" ] && [ "$p3" != "$MP_PORT" ] && break
            warn "Port must differ from ${base_port} and ${MP_PORT}."
        done
        MP_EXTRAS="${MP_EXTRAS},${tr3}:${p3}"
    fi
    info "Multi-Path : ${MP_MODE} (${TRANSPORT}:${base_port} + ${MP_EXTRAS//,/ + })"
}

apply_multipath_config() {
    local role="$1"
    [ "${MP_MODE:-off}" != "off" ] || return 0
    local extras="${MP_EXTRAS:-}"
    if [ -z "$extras" ] && [ -n "${MP_BACKUP:-}" ] && [ -n "${MP_PORT:-}" ]; then
        extras="${MP_BACKUP}:${MP_PORT}"
    fi
    [ -n "$extras" ] || return 0
    python3 - "$CONFIG" "$role" "$MP_MODE" "$extras" "${SERVER_IP:-}" "${DIRECT_TARGET_ADDR:-}" <<'PY'
import json, os, sys
path, role, mp_mode, extras_s, srv_ip, direct_target = sys.argv[1:]
extra_list = []
for item in extras_s.split(","):
    item = item.strip()
    if ":" not in item:
        continue
    tr, p_s = item.rsplit(":", 1)
    tr = tr.strip()
    p_i = int(p_s.strip())
    if tr and 1 <= p_i <= 65535:
        extra_list.append((tr, p_i))
if not extra_list:
    sys.exit(0)

with open(path, encoding="utf-8") as fh:
    doc = json.load(fh)

for ex_tr, _ in extra_list:
    if ex_tr == "quantum" and "quantum" not in doc:
        doc["quantum"] = {"mode": "auto", "mtu": 1350, "block": "aes"}
    elif ex_tr == "tlsx" and "http_settings" not in doc:
        doc["http_settings"] = {"fake_domain": "www.microsoft.com"}
    elif ex_tr == "ws" and "ws_settings" not in doc:
        doc["ws_settings"] = {"path": "/ws"}
    elif ex_tr == "http" and "http_settings" not in doc:
        doc["http_settings"] = {"fake_domain": "www.google.com", "path": "/search"}
    elif ex_tr == "xhttp" and "xhttp" not in doc:
        doc["xhttp"] = {"mode": "packet-up", "path": "/"}

mp_group = "mp_" + os.path.splitext(os.path.basename(path))[0]
lean_standby = 1 if len(extra_list) >= 3 else 2
entries = []
if role == "server":
    l0 = doc["listeners"][0]
    tr1 = l0.get("transport", doc.get("transport", "tcp"))
    l0["id"] = "path1"
    l0["priority"] = 1
    l0["weight"] = 100
    l0["failover_group"] = mp_group
    entries.append({"id": "path1", "transport": tr1, "addr": l0["addr"], "priority": 1, "weight": 100, "enabled": True, "role": "primary"})
    for idx, (ex_tr, ex_port) in enumerate(extra_list, start=2):
        pid = f"path{idx}"
        l_ex = {"id": pid, "addr": f"0.0.0.0:{ex_port}", "transport": ex_tr,
                "priority": idx, "weight": 100, "failover_group": mp_group}
        if l0.get("direction") == "direct":
            l_ex["direction"] = "direct"
            if direct_target and ":" in direct_target:
                dip = direct_target.rsplit(":", 1)[0]
                l_ex["target_addr"] = f"{dip}:{ex_port}"
            l_ex["connection_pool"] = lean_standby if mp_mode in ("smart_sticky", "active_backup") else min(int(l0.get("connection_pool", 6)), 4)
        doc["listeners"].append(l_ex)
        entries.append({"id": pid, "transport": ex_tr, "addr": l_ex["addr"], "priority": idx, "weight": 100, "enabled": True, "role": "backup"})
else:
    p0 = doc["paths"][0]
    tr1 = p0.get("transport", doc.get("transport", "tcp"))
    p0["id"] = "path1"
    p0["priority"] = 1
    p0["weight"] = 100
    p0["role"] = "primary"
    host = srv_ip or p0.get("addr", "").rsplit(":", 1)[0]
    entries.append({"id": "path1", "transport": tr1, "addr": p0["addr"], "priority": 1, "weight": 100, "enabled": True, "role": "primary"})
    base_pool = int(p0.get("connection_pool", 6))
    backup_pool = lean_standby if mp_mode in ("smart_sticky", "active_backup") else min(base_pool, 4)
    for idx, (ex_tr, ex_port) in enumerate(extra_list, start=2):
        pid = f"path{idx}"
        p_ex = {"id": pid, "transport": ex_tr, "addr": f"{host}:{ex_port}",
                "priority": idx, "weight": 100, "role": "backup",
                "connection_pool": backup_pool,
                "aggressive_pool": False, "retry_interval": 3, "dial_timeout": 10}
        if p0.get("direction") == "direct":
            p_ex["direction"] = "direct"
            p_ex["listen_addr"] = f"0.0.0.0:{ex_port}"
        doc["paths"].append(p_ex)
        entries.append({"id": pid, "transport": ex_tr, "addr": p_ex["addr"], "priority": idx, "weight": 100, "enabled": True, "role": "backup"})

mp_block = {
    "enabled": True,
    "mode": mp_mode,
    "direct": {
        "name": mp_group,
        "direction": "both",
        "mode": mp_mode,
        "entries": entries,
    },
}
if mp_mode == "smart_sticky":
    mp_block["failover_loss_pct"] = 5.0
    mp_block["failover_rtt_ms"] = 280
    mp_block["failback_hold_sec"] = 25
    mp_block["probe_interval_sec"] = 2

doc["multipath"] = mp_block
tmp = path + ".mp"
with open(os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as fh:
    json.dump(doc, fh, indent=2)
    fh.write("\n")
os.replace(tmp, path)
PY
}

ask_server_endpoint() {
    while true; do
        ask SERVER_ADDR "Server IPv4:port" ""
        SERVER_IP="${SERVER_ADDR%%:*}"
        SERVER_PORT="${SERVER_ADDR##*:}"
        if ! validate_ip "$SERVER_IP" || ! [[ "$SERVER_PORT" =~ ^[0-9]{1,5}$ ]] ||
           [ "$SERVER_IP" = "$SERVER_PORT" ] || [ "$SERVER_PORT" -lt 1 ] || [ "$SERVER_PORT" -gt 65535 ]; then
            warn "Use IPv4:port, with a port between 1 and 65535."
            continue
        fi
        if [ "$TRANSPORT" = dc6 ] && ! validate_transport_ip "$SERVER_IP" 4 client; then
            warn "Enter a unicast IPv4 address."
            continue
        fi
        SERVER_PORT=$((10#$SERVER_PORT))
        break
    done
}

ask_direct_client_endpoint() {
    while true; do
        ask_required SERVER_IP "Server licensed IPv4 (Iran server IP)"
        if ! validate_ip "$SERVER_IP"; then
            warn "Enter a valid IPv4 address."
            continue
        fi
        if [ "$TRANSPORT" = dc6 ] && ! validate_transport_ip "$SERVER_IP" 4 client; then
            warn "Enter a unicast IPv4 address."
            continue
        fi
        break
    done
    ask_num_range SERVER_PORT "Client listen port (Server dials this port)" 8443 1 65535
}

ask_tun_liveness() {
    local device_default
    device_default="dc$(printf '%s' "$SERVICE_NAME" | cksum | awk '{print $1}')"
    while true; do
        ask TUN_NAME "TUN device name (unique for this profile)" "$device_default"
        [[ "$TUN_NAME" =~ ^[A-Za-z0-9_-]{1,15}$ ]] && break
        warn "Use 1-15 letters, digits, underscores or hyphens."
    done
    ask_num_range TUN_HEARTBEAT_SEC "Heartbeat interval (sec)" 10 1 60
    local min_idle=$((TUN_HEARTBEAT_SEC * 3))
    local default_idle=90
    [ "$default_idle" -lt "$min_idle" ] && default_idle=$min_idle
    ask_num_range TUN_IDLE_TIMEOUT_SEC "Peer silence before confirmation (sec)" "$default_idle" "$min_idle" 3600
}

build_socks5_json() {
    if [ "$SOCKS5_ENABLED" = "true" ] && [ -n "$SOCKS5_USERNAME" ] && [ -n "$SOCKS5_PASSWORD" ]; then
        printf '  "socks5": {
    "enabled": %s,
    "bind": "%s",
    "username": "%s",
    "password": "%s"
  },
' "$SOCKS5_ENABLED" "$(socks5_escape_quoted "$SOCKS5_BIND")" "$(socks5_escape_quoted "$SOCKS5_USERNAME")" "$(socks5_escape_quoted "$SOCKS5_PASSWORD")"
    else
        printf '  "socks5": {
    "enabled": %s,
    "bind": "%s"
  },
' "$SOCKS5_ENABLED" "$(socks5_escape_quoted "$SOCKS5_BIND")"
    fi
}

build_socks5_yaml() {
    if [ "$SOCKS5_ENABLED" = "true" ] && [ -n "$SOCKS5_USERNAME" ] && [ -n "$SOCKS5_PASSWORD" ]; then
        printf "socks5:
  enabled: %s
  bind: \"%s\"
  username: \"%s\"
  password: \"%s\"

" "$SOCKS5_ENABLED" "$(socks5_escape_quoted "$SOCKS5_BIND")" "$(socks5_escape_quoted "$SOCKS5_USERNAME")" "$(socks5_escape_quoted "$SOCKS5_PASSWORD")"
    else
        printf "socks5:
  enabled: %s
  bind: \"%s\"

" "$SOCKS5_ENABLED" "$(socks5_escape_quoted "$SOCKS5_BIND")"
    fi
}

build_dc_json() {
    printf '  "profile_id": "%s"\n' "${PAIR_PROFILE_ID:-default}"
}

build_dc_yaml() {
    printf 'profile_id: "%s"\n' "${PAIR_PROFILE_ID:-default}"
}

write_native_dc_config() {
    local role="$1" transport="$2" endpoint="$3" license_addr="$4" ipv6_addr="$5" psk="$6"
    shift 6
    local common maps socks tmp
    common="{$(build_dc_json)}"
    maps=$(build_ports_json "$@") || error "Invalid port mapping; config unchanged."
    maps="[$maps]"
    socks="{$(build_socks5_json)\"_end\":0}"
    if [ ! -d "$CONFIG_DIR" ]; then
        mkdir -p "$CONFIG_DIR" || error "Cannot create config directory."
    fi
    tmp=$(umask 077; mktemp "${CONFIG}.XXXXXX") || error "Cannot create temporary config."
    if ! python3 -c '
import ipaddress, json, sys
role, transport, endpoint, license_addr, ipv6_addr, psk, common, maps, socks, pool = sys.argv[1:]
def address(value, family, wildcard=False):
    host, port = value.rsplit(":", 1)
    if family == 6:
        if not (host.startswith("[") and host.endswith("]")): raise ValueError("IPv6 brackets required")
        host = host[1:-1]
    ip = ipaddress.ip_address(host)
    if ("%" in host or ip.version != family or ip.is_multicast or ip.is_loopback or ip.is_link_local
        or (ip.is_unspecified and not wildcard) or (family == 6 and ip.ipv4_mapped is not None)
        or str(ip) == "255.255.255.255" or not port.isascii() or not port.isdigit() or not 1 <= int(port) <= 65535):
        raise ValueError("invalid transport endpoint")
    return int(port)
if role not in ("server", "client") or transport != "dc6" or not psk:
    raise ValueError("invalid transport configuration")
port = address(endpoint, 6 if transport == "dc6" else 4, role == "server" and transport == "dc6")
doc = json.loads(common)
doc.update(mode=role, transport=transport, psk=psk, log_level="info")
if role == "server":
    mappings = json.loads(maps)
    for m in mappings:
        for key in ("bind", "target"):
            mp = m[key].rsplit(":", 1)[-1]
            if not mp.isascii() or not mp.isdigit() or not 1 <= int(mp) <= 65535:
                raise ValueError("mapped ports must be 1..65535")
    doc["listeners"] = [dict(addr=endpoint, transport=transport, maps=mappings)]
    doc["socks5"] = json.loads(socks)["socks5"]
else:
    address(license_addr, 4)
    pool = int(pool)
    if not 1 <= pool <= 64: raise ValueError("invalid connection pool")
    path = dict(transport=transport, addr=license_addr, connection_pool=pool, retry_interval=3, dial_timeout=10)
    if transport == "dc6":
        address(ipv6_addr, 6)
        path["ipv6_addr"] = ipv6_addr
    doc["paths"] = [path]
print(json.dumps(doc, indent=2))
' "$role" "$transport" "$endpoint" "$license_addr" "$ipv6_addr" "$psk" \
        "$common" "$maps" "$socks" "${CLIENT_CONN_POOL:-2}" > "$tmp"; then
        rm -f "$tmp"
        error "Invalid transport configuration; existing config left unchanged."
    fi
    mv -f "$tmp" "$CONFIG" || error "Cannot install configuration."
}

write_server_config_dc6() {
    local port="$1" psk="$2" ipv6="$3"
    shift 3
    write_native_dc_config server dc6 "[${ipv6}]:${port}" "" "" "$psk" "$@"
}

write_client_config_dc6() {
    write_native_dc_config client dc6 "[$4]:$2" "$1:$2" "[$4]:$2" "$3"
}



write_server_config_tcp() {
    local port="$1" psk="$2"
    shift 2
    local ports_json ports_yaml
    ports_json=$(build_ports_json "$@")
    ports_yaml=$(build_ports_yaml "$@")
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "server",
  "transport": "tcp",
  "psk": "%s",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "transport": "tcp",
      "maps": [
%s
      ]
    }
  ],
' "$psk" "$port" "$ports_json"; build_socks5_json; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: server
transport: tcp
psk: "%s"
log_level: info
listeners:
  - addr: "0.0.0.0:%s"
    transport: tcp
    maps:
%s
' "$psk" "$port" "$ports_yaml"; build_socks5_yaml; build_dc_yaml; } > "$CONFIG"
    fi
}

finalize_nova_config() {
    python3 - "$CONFIG" "$CONFIG_FMT" <<'PY'
import json, re, sys
file, fmt = sys.argv[1:]
text = open(file, encoding="utf-8").read()
if fmt == "json":
    data = json.loads(text)
    data["transport"] = "nova"
    for entry in data.get("listeners", []) + data.get("paths", []):
        entry["transport"] = "nova"
    text = json.dumps(data, indent=2) + "\n"
else:
    text = re.sub(r'(?m)^(\s*(?:- )?transport:)\s*"?tcp"?\s*$', r'\1 nova', text)
with open(file, "w", encoding="utf-8") as out:
    out.write(text)
PY
}

write_server_config_nova() { write_server_config_tcp "$@" && finalize_nova_config; }
write_client_config_nova() { write_client_config_tcp "$@" && finalize_nova_config; }

finalize_tlsx_config() {
    python3 - "$CONFIG" "$CONFIG_FMT" "${TLSX_SNI:-www.microsoft.com}" <<'PY'
import json, re, sys
file, fmt, sni = sys.argv[1:]
text = open(file, encoding="utf-8").read()
if fmt == "json":
    data = json.loads(text)
    data["transport"] = "tlsx"
    for entry in data.get("listeners", []) + data.get("paths", []):
        entry["transport"] = "tlsx"
    if sni:
        data["http_settings"] = {"fake_domain": sni}
    text = json.dumps(data, indent=2) + "\n"
else:
    text = re.sub(r'(?m)^(\s*(?:- )?transport:)\s*"?tcp"?\s*$', r'\1 tlsx', text)
with open(file, "w", encoding="utf-8") as out:
    out.write(text)
PY
}

write_server_config_tlsx() { write_server_config_tcp "$@" && finalize_tlsx_config; }
write_client_config_tlsx() { write_client_config_tcp "$@" && finalize_tlsx_config; }

write_client_config_tcp() {
    local server_ip="$1" server_port="$2" psk="$3"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "client",
  "transport": "tcp",
  "psk": "%s",
  "log_level": "info",
  "paths": [
    {
      "transport": "tcp",
      "addr": "%s:%s",
      "connection_pool": %s,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL"; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: client
transport: tcp
psk: "%s"
log_level: info
paths:
  - transport: tcp
    addr: "%s:%s"
    connection_pool: %s
    retry_interval: 3
    dial_timeout: 10

' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL"; build_dc_yaml; } > "$CONFIG"
    fi
}

write_server_config_ws() {
    local port="$1" psk="$2" ws_path="$3"
    shift 3
    local ports_json ports_yaml
    ports_json=$(build_ports_json "$@")
    ports_yaml=$(build_ports_yaml "$@")
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "server",
  "transport": "ws",
  "psk": "%s",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "transport": "ws",
      "maps": [
%s
      ]
    }
  ],
  "ws_settings": {
    "path": "%s"
  },
' "$psk" "$port" "$ports_json" "$ws_path"; build_socks5_json; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: server
transport: ws
psk: "%s"
log_level: info
listeners:
  - addr: "0.0.0.0:%s"
    transport: ws
    maps:
%s
ws_settings:
  path: "%s"

' "$psk" "$port" "$ports_yaml" "$ws_path"; build_socks5_yaml; build_dc_yaml; } > "$CONFIG"
    fi
}

write_client_config_ws() {
    local server_ip="$1" server_port="$2" psk="$3" ws_path="$4"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "client",
  "transport": "ws",
  "psk": "%s",
  "log_level": "info",
  "paths": [
    {
      "transport": "ws",
      "addr": "%s:%s",
      "connection_pool": %s,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "ws_settings": {
    "path": "%s"
  },
' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$ws_path"; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: client
transport: ws
psk: "%s"
log_level: info
paths:
  - transport: ws
    addr: "%s:%s"
    connection_pool: %s
    retry_interval: 3
    dial_timeout: 10

ws_settings:
  path: "%s"

' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$ws_path"; build_dc_yaml; } > "$CONFIG"
    fi
}

write_server_config_wss() {
    local port="$1" psk="$2" ws_path="$3" cert="$4" key="$5"
    shift 5
    local ports_json ports_yaml
    ports_json=$(build_ports_json "$@")
    ports_yaml=$(build_ports_yaml "$@")
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "server",
  "transport": "wss",
  "psk": "%s",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "transport": "wss",
      "cert_file": "%s",
      "key_file": "%s",
      "maps": [
%s
      ]
    }
  ],
  "ws_settings": {
    "path": "%s"
  },
' "$psk" "$port" "$cert" "$key" "$ports_json" "$ws_path"; build_socks5_json; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: server
transport: wss
psk: "%s"
log_level: info
listeners:
  - addr: "0.0.0.0:%s"
    transport: wss
    cert_file: "%s"
    key_file: "%s"
    maps:
%s
ws_settings:
  path: "%s"

' "$psk" "$port" "$cert" "$key" "$ports_yaml" "$ws_path"; build_socks5_yaml; build_dc_yaml; } > "$CONFIG"
    fi
}

write_client_config_wss() {
    local server_ip="$1" server_port="$2" psk="$3" ws_path="$4"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "client",
  "transport": "wss",
  "psk": "%s",
  "log_level": "info",
  "paths": [
    {
      "transport": "wss",
      "addr": "%s:%s",
      "connection_pool": %s,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "ws_settings": {
    "path": "%s"
  },
' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$ws_path"; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: client
transport: wss
psk: "%s"
log_level: info
paths:
  - transport: wss
    addr: "%s:%s"
    connection_pool: %s
    retry_interval: 3
    dial_timeout: 10

ws_settings:
  path: "%s"


' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$ws_path"; build_dc_yaml; } > "$CONFIG"
    fi
}

write_server_config_http() {
    local port="$1" psk="$2" http_domain="$3" http_path="$4"
    shift 4
    local ports_json ports_yaml
    ports_json=$(build_ports_json "$@")
    ports_yaml=$(build_ports_yaml "$@")
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "server",
  "transport": "http",
  "psk": "%s",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "transport": "http",
      "maps": [
%s
      ]
    }
  ],
  "http_settings": {
    "fake_domain": "%s",
    "path": "%s"
  },
' "$psk" "$port" "$ports_json" "$http_domain" "$http_path"; build_socks5_json; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: server
transport: http
psk: "%s"
log_level: info
listeners:
  - addr: "0.0.0.0:%s"
    transport: http
    maps:
%s
http_settings:
  fake_domain: "%s"
  path: "%s"

' "$psk" "$port" "$ports_yaml" "$http_domain" "$http_path"; build_socks5_yaml; build_dc_yaml; } > "$CONFIG"
    fi
}

write_server_config_xhttp() {
    local port="$1" psk="$2" path="$3" secure="$4" cert="$5" key="$6"
    local cdn="$7" cdn_host="$8" cdn_port="$9" cdn_ips="${10}" insecure="${11}"
    local pool="${12}" peer_ip="${13}"
    shift 13
    local ports_json ports_yaml transport edge_json edge_yaml peer_json peer_yaml up_concurrency
    local cert_json cert_yaml

    ports_json=$(build_ports_json "$@")
    ports_yaml=$(build_ports_yaml "$@")
    edge_json=$(build_edge_ips_json "$cdn_ips")
    edge_yaml=$(build_edge_ips_yaml "$cdn_ips")
    peer_json=$(build_edge_ips_json "$peer_ip")
    peer_yaml=$(build_edge_ips_yaml "$peer_ip")

    transport="xhttp"
    [ "$secure" = "true" ] && transport="xhttps"
    [ -z "$pool" ] && pool=6
    up_concurrency=2
    [ "$cdn" = "true" ] && up_concurrency=8

    cert_json=""
    cert_yaml=""
    if [ "$cdn" != "true" ] && [ "$secure" = "true" ]; then
        cert_json=$(printf '\n  "cert_file": "%s",\n  "key_file": "%s",' "$cert" "$key")
        cert_yaml=$(printf '\ncert_file: "%s"\nkey_file: "%s"' "$cert" "$key")
    fi

    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {
        if [ "$cdn" = "true" ]; then
            printf '{
  "mode": "server",
  "transport": "%s",
  "psk": "%s",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "connection_pool": %s,
      "peer_ips": [%s],
      "maps": [
%s
      ]
    }
  ],
  "xhttp": {
    "path": "%s",
    "mode": "auto",
    "up_max_bytes": %s,
    "up_concurrency": %s,
    "buffer_bytes": %s,
    "separate_conns": true,
    "probe_ms": %s,
    "socket_buf_bytes": %s,
    "allow_insecure_tls": %s,
    "cdn": {
      "enabled": true,
      "host": "%s",
      "port": %s,
      "edge_ips": [%s]
    }
  },
' "$transport" "$psk" "$port" "$pool" "$peer_json" "$ports_json" \
  "$path" "$XHTTP_UP_MAX_BYTES" "$up_concurrency" "$XHTTP_BUFFER_BYTES" "$XHTTP_PROBE_MS" "$XHTTP_SOCKET_BUF_BYTES" \
  "$insecure" "$cdn_host" "$cdn_port" "$edge_json"
        else
            printf '{
  "mode": "server",
  "transport": "%s",
  "psk": "%s",
  "log_level": "info",%s
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "maps": [
%s
      ]
    }
  ],
  "xhttp": {
    "path": "%s",
    "mode": "auto",
    "up_max_bytes": %s,
    "up_concurrency": %s,
    "buffer_bytes": %s,
    "separate_conns": true,
    "probe_ms": %s,
    "socket_buf_bytes": %s
  },
' "$transport" "$psk" "$cert_json" "$port" "$ports_json" "$path" \
  "$XHTTP_UP_MAX_BYTES" "$up_concurrency" "$XHTTP_BUFFER_BYTES" "$XHTTP_PROBE_MS" "$XHTTP_SOCKET_BUF_BYTES"
        fi
        build_socks5_json; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {
        if [ "$cdn" = "true" ]; then
            printf 'mode: server
transport: %s
psk: "%s"
log_level: info
listeners:
  - addr: "0.0.0.0:%s"
    connection_pool: %s
    peer_ips: %s
    maps:
%s
xhttp:
  path: "%s"
  mode: auto
  up_max_bytes: %s
  up_concurrency: %s
  buffer_bytes: %s
  separate_conns: true
  probe_ms: %s
  socket_buf_bytes: %s
  allow_insecure_tls: %s
  cdn:
    enabled: true
    host: "%s"
    port: %s
    edge_ips: %s

' "$transport" "$psk" "$port" "$pool" "$peer_yaml" "$ports_yaml" \
  "$path" "$XHTTP_UP_MAX_BYTES" "$up_concurrency" "$XHTTP_BUFFER_BYTES" "$XHTTP_PROBE_MS" "$XHTTP_SOCKET_BUF_BYTES" \
  "$insecure" "$cdn_host" "$cdn_port" "$edge_yaml"
        else
            printf 'mode: server
transport: %s
psk: "%s"
log_level: info%s
listeners:
  - addr: "0.0.0.0:%s"
    maps:
%s
xhttp:
  path: "%s"
  mode: auto
  up_max_bytes: %s
  up_concurrency: %s
  buffer_bytes: %s
  separate_conns: true
  probe_ms: %s
  socket_buf_bytes: %s

' "$transport" "$psk" "$cert_yaml" "$port" "$ports_yaml" "$path" \
  "$XHTTP_UP_MAX_BYTES" "$up_concurrency" "$XHTTP_BUFFER_BYTES" "$XHTTP_PROBE_MS" "$XHTTP_SOCKET_BUF_BYTES"
        fi
        build_socks5_yaml; build_dc_yaml; } > "$CONFIG"
    fi
}

write_client_config_xhttp() {
    local server_ip="$1" server_port="$2" psk="$3" path="$4" mode="$5" secure="$6"
    local insecure="$7" cdn="$8" cdn_host="$9" cdn_port="${10}" cdn_ips="${11}"
    local origin_port="${12}" cert="${13}" key="${14}" public_ip="${15}"
    local transport addr peer_json peer_yaml cert_json cert_yaml up_concurrency

    transport="xhttp"
    [ "$secure" = "true" ] && transport="xhttps"
    up_concurrency=2
    [ "$cdn" = "true" ] && up_concurrency=8

    addr="${server_ip}:${server_port}"
    peer_json=$(build_edge_ips_json "$(echo "$server_ip" | xargs)")
    peer_yaml=$(build_edge_ips_yaml "$(echo "$server_ip" | xargs)")

    cert_json=""
    cert_yaml=""
    if [ "$cdn" = "true" ] && [ -n "$cert" ] && [ -n "$key" ]; then
        cert_json=$(printf '\n  "cert_file": "%s",\n  "key_file": "%s",' "$cert" "$key")
        cert_yaml=$(printf '\ncert_file: "%s"\nkey_file: "%s"' "$cert" "$key")
    fi

    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {
        if [ "$cdn" = "true" ]; then
            printf '{
  "mode": "client",
  "transport": "%s",
  "psk": "%s",
  "log_level": "info",%s
  "paths": [
    {
      "addr": "%s",
      "peer_ips": [%s],
      "public_ip": "%s",
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "xhttp": {
    "path": "%s",
    "mode": "%s",
    "up_max_bytes": %s,
    "up_concurrency": %s,
    "buffer_bytes": %s,
    "separate_conns": true,
    "probe_ms": %s,
    "socket_buf_bytes": %s,
    "cdn": {
      "enabled": true,
      "origin_bind": "0.0.0.0:%s"
    }
  },
' "$transport" "$psk" "$cert_json" "$addr" "$peer_json" "$public_ip" \
  "$path" "$mode" "$XHTTP_UP_MAX_BYTES" "$up_concurrency" "$XHTTP_BUFFER_BYTES" "$XHTTP_PROBE_MS" "$XHTTP_SOCKET_BUF_BYTES" "$origin_port"
        else
            printf '{
  "mode": "client",
  "transport": "%s",
  "psk": "%s",
  "log_level": "info",
  "paths": [
    {
      "addr": "%s",
      "connection_pool": %s,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "xhttp": {
    "path": "%s",
    "mode": "%s",
    "up_max_bytes": %s,
    "up_concurrency": %s,
    "buffer_bytes": %s,
    "separate_conns": true,
    "probe_ms": %s,
    "socket_buf_bytes": %s,
    "allow_insecure_tls": %s
  },
' "$transport" "$psk" "$addr" "$CLIENT_CONN_POOL" "$path" "$mode" \
  "$XHTTP_UP_MAX_BYTES" "$up_concurrency" "$XHTTP_BUFFER_BYTES" "$XHTTP_PROBE_MS" "$XHTTP_SOCKET_BUF_BYTES" "$insecure"
        fi
        build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {
        if [ "$cdn" = "true" ]; then
            printf 'mode: client
transport: %s
psk: "%s"
log_level: info%s
paths:
  - addr: "%s"
    peer_ips: %s
    public_ip: "%s"
    retry_interval: 3
    dial_timeout: 10

xhttp:
  path: "%s"
  mode: "%s"
  up_max_bytes: %s
  up_concurrency: %s
  buffer_bytes: %s
  separate_conns: true
  probe_ms: %s
  socket_buf_bytes: %s
  cdn:
    enabled: true
    origin_bind: "0.0.0.0:%s"

' "$transport" "$psk" "$cert_yaml" "$addr" "$peer_yaml" "$public_ip" \
  "$path" "$mode" "$XHTTP_UP_MAX_BYTES" "$up_concurrency" "$XHTTP_BUFFER_BYTES" "$XHTTP_PROBE_MS" "$XHTTP_SOCKET_BUF_BYTES" "$origin_port"
        else
            printf 'mode: client
transport: %s
psk: "%s"
log_level: info
paths:
  - addr: "%s"
    connection_pool: %s
    retry_interval: 3
    dial_timeout: 10

xhttp:
  path: "%s"
  mode: "%s"
  up_max_bytes: %s
  up_concurrency: %s
  buffer_bytes: %s
  separate_conns: true
  probe_ms: %s
  socket_buf_bytes: %s
  allow_insecure_tls: %s

' "$transport" "$psk" "$addr" "$CLIENT_CONN_POOL" "$path" "$mode" \
  "$XHTTP_UP_MAX_BYTES" "$up_concurrency" "$XHTTP_BUFFER_BYTES" "$XHTTP_PROBE_MS" "$XHTTP_SOCKET_BUF_BYTES" "$insecure"
        fi
        build_dc_yaml; } > "$CONFIG"
    fi
}

write_server_config_https() {
    local port="$1" psk="$2" http_domain="$3" http_path="$4" cert="$5" key="$6"
    shift 6
    local ports_json ports_yaml
    ports_json=$(build_ports_json "$@")
    ports_yaml=$(build_ports_yaml "$@")
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "server",
  "transport": "https",
  "psk": "%s",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "transport": "https",
      "cert_file": "%s",
      "key_file": "%s",
      "maps": [
%s
      ]
    }
  ],
  "http_settings": {
    "fake_domain": "%s",
    "path": "%s"
  },
' "$psk" "$port" "$cert" "$key" "$ports_json" "$http_domain" "$http_path"; build_socks5_json; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: server
transport: https
psk: "%s"
log_level: info
listeners:
  - addr: "0.0.0.0:%s"
    transport: https
    cert_file: "%s"
    key_file: "%s"
    maps:
%s
http_settings:
  fake_domain: "%s"
  path: "%s"

' "$psk" "$port" "$cert" "$key" "$ports_yaml" "$http_domain" "$http_path"; build_socks5_yaml; build_dc_yaml; } > "$CONFIG"
    fi
}

write_client_config_https() {
    local server_ip="$1" server_port="$2" psk="$3" http_domain="$4" http_path="$5"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "client",
  "transport": "https",
  "psk": "%s",
  "log_level": "info",
  "paths": [
    {
      "transport": "https",
      "addr": "%s:%s",
      "connection_pool": %s,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "http_settings": {
    "fake_domain": "%s",
    "path": "%s"
  },
' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$http_domain" "$http_path"; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: client
transport: https
psk: "%s"
log_level: info
paths:
  - transport: https
    addr: "%s:%s"
    connection_pool: %s
    retry_interval: 3
    dial_timeout: 10

http_settings:
  fake_domain: "%s"
  path: "%s"


' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$http_domain" "$http_path"; build_dc_yaml; } > "$CONFIG"
    fi
}

write_server_config_quantum() {
    local port="$1" psk="$2" mtu="$3" block="$4"
    shift 4
    local ports_json ports_yaml
    ports_json=$(build_ports_json "$@")
    ports_yaml=$(build_ports_yaml "$@")
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "server",
  "transport": "quantum",
  "psk": "%s",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "transport": "quantum",
      "maps": [
%s
      ]
    }
  ],
  "quantum": {
    "mtu": %s,
    "block": "%s"%s
  },
' "$psk" "$port" "$ports_json" "$mtu" "$block" "$(quantum_profile_json)"; build_socks5_json; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: server
transport: quantum
psk: "%s"
log_level: info
listeners:
  - addr: "0.0.0.0:%s"
    transport: quantum
    maps:
%s
quantum:
  mtu: %s
  block: "%s"%s

' "$psk" "$port" "$ports_yaml" "$mtu" "$block" "$(quantum_profile_yaml)"; build_socks5_yaml; build_dc_yaml; } > "$CONFIG"
    fi
}

write_client_config_quantum() {
    local server_ip="$1" server_port="$2" psk="$3" mtu="$4" block="$5"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "client",
  "transport": "quantum",
  "psk": "%s",
  "log_level": "info",
  "paths": [
    {
      "transport": "quantum",
      "addr": "%s:%s",
      "connection_pool": %s,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "quantum": {
    "mtu": %s,
    "block": "%s"%s
  },
' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$mtu" "$block" "$(quantum_profile_json)"; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: client
transport: quantum
psk: "%s"
log_level: info
paths:
  - transport: quantum
    addr: "%s:%s"
    connection_pool: %s
    retry_interval: 3
    dial_timeout: 10

quantum:
  mtu: %s
  block: "%s"%s

' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$mtu" "$block" "$(quantum_profile_yaml)"; build_dc_yaml; } > "$CONFIG"
    fi
}

write_server_config_quantumplus() {
    local port="$1" psk="$2"
    shift 2
    local ports_json ports_yaml
    ports_json=$(build_ports_json "$@")
    ports_yaml=$(build_ports_yaml "$@")
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "server",
  "transport": "quantum+",
  "psk": "%s",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:%s",
      "transport": "quantum+",
      "maps": [
%s
      ]
    }
  ],
' "$psk" "$port" "$ports_json"; build_socks5_json; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: server
transport: "quantum+"
psk: "%s"
log_level: info
listeners:
  - addr: "0.0.0.0:%s"
    transport: "quantum+"
    maps:
%s
' "$psk" "$port" "$ports_yaml"; build_socks5_yaml; build_dc_yaml; } > "$CONFIG"
    fi
}

write_client_config_quantumplus() {
    local server_ip="$1" server_port="$2" psk="$3"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "client",
  "transport": "quantum+",
  "psk": "%s",
  "log_level": "info",
  "paths": [
    {
      "transport": "quantum+",
      "addr": "%s:%s",
      "connection_pool": %s,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL"; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: client
transport: "quantum+"
psk: "%s"
log_level: info
paths:
  - transport: "quantum+"
    addr: "%s:%s"
    connection_pool: %s
    retry_interval: 3
    dial_timeout: 10

' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL"; build_dc_yaml; } > "$CONFIG"
    fi
}

write_client_config_http() {
    local server_ip="$1" server_port="$2" psk="$3" http_domain="$4" http_path="$5"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {         printf '{
  "mode": "client",
  "transport": "http",
  "psk": "%s",
  "log_level": "info",
  "paths": [
    {
      "transport": "http",
      "addr": "%s:%s",
      "connection_pool": %s,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "http_settings": {
    "fake_domain": "%s",
    "path": "%s"
  },
' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$http_domain" "$http_path"; build_dc_json; printf '}\n'; } > "$CONFIG"
    else
        {         printf 'mode: client
transport: http
psk: "%s"
log_level: info
paths:
  - transport: http
    addr: "%s:%s"
    connection_pool: %s
    retry_interval: 3
    dial_timeout: 10

http_settings:
  fake_domain: "%s"
  path: "%s"

' "$psk" "$server_ip" "$server_port" "$CLIENT_CONN_POOL" "$http_domain" "$http_path"; build_dc_yaml; } > "$CONFIG"
    fi
}

write_server_config_tun() {
    local port="$1" psk="$2" listen_ip="$3" dst_ip="$4" local_addr="$5" remote_addr="$6"
    local encap="$7" profile="$8" iface="$9" spoof_src="${10}" spoof_dst="${11}" dcpi="${12}" tun_name="${13}"
    local heartbeat_sec="${14}" idle_timeout_sec="${15}"
    shift 15
    local ports_json ports_yaml tun_target="${remote_addr%%/*}"
    [ -z "$tun_target" ] && tun_target="127.0.0.1"
    ports_json=$(MAP_TARGET_HOST="$tun_target" build_ports_json "$@")
    ports_yaml=$(MAP_TARGET_HOST="$tun_target" build_ports_yaml "$@")
    [ -z "$tun_name" ] && tun_name="dagger0"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {
            printf '{
'
            printf '  "mode": "server",
'
            printf '  "transport": "tun",
'
            printf '  "psk": "%s",
'       "$psk"
            printf '  "log_level": "info",
'
            printf '  "listeners": [
'
            printf '    {
'
            printf '      "addr": "0.0.0.0:%s",\n' "$port"
            printf '      "transport": "tun",
'
            printf '      "maps": [
'
            printf '%s
'                   "$ports_json"
            printf '      ]
'
            printf '    }
'
            printf '  ],
'
            printf '  "tun": {
'
            printf '    "encapsulation": "%s",
' "$encap"
            printf '    "name": "%s",
'           "$tun_name"
            printf '    "local_addr": "%s",
'     "$local_addr"
            printf '    "remote_addr": "%s",
'    "$remote_addr"
            printf '    "encrypt": true,
'
            printf '    "heartbeat_sec": %s,
' "$heartbeat_sec"
            printf '    "idle_timeout_sec": %s
' "$idle_timeout_sec"
            printf '  },
'
            printf '  "ipx": {
'
            printf '    "mode": "server",
'
            printf '    "profile": "%s",
'        "$profile"
            { [ "$profile" = "tcp" ] || [ "$profile" = "udp" ]; } && [ -n "$TUN_L4_PORT" ] && printf '    "l4_port": %s,
' "$TUN_L4_PORT"
            printf '    "listen_ip": "%s",
'      "$listen_ip"
            printf '    "dst_ip": "%s",
'         "$dst_ip"
            [ -n "$iface"     ] && printf '    "interface": "%s",
'   "$iface"
            [ "$dcpi" = "yes" ] && printf '    "dcpi_mode": true,
'
            [ -n "$spoof_src" ] && printf '    "spoof_src_ip": "%s",
' "$spoof_src"
            [ -n "$spoof_dst" ] && printf '    "spoof_dst_ip": "%s",
' "$spoof_dst"
            printf '    "sock_buf": %s
' 0
            printf '  },
'
            build_socks5_json
            build_dc_json
            printf '}
'
        } > "$CONFIG"
    else
        {
            printf 'mode: server
'
            printf 'transport: tun
'
            printf 'psk: "%s"
'        "$psk"
            printf 'log_level: info
'
            printf 'listeners:
'
            printf '  - addr: "0.0.0.0:%s"\n' "$port"
            printf '    transport: tun
'
            if [ -n "$ports_yaml" ]; then
            printf '    maps:
'
            printf '%s
'               "$ports_yaml"
            else
                printf '    maps: []\n'
            fi
            printf 'tun:
'
            printf '  encapsulation: "%s"
' "$encap"
            printf '  name: "%s"
'          "$tun_name"
            printf '  local_addr: "%s"
'    "$local_addr"
            printf '  remote_addr: "%s"
'   "$remote_addr"
            printf '  encrypt: true
'
            printf '  heartbeat_sec: %s
' "$heartbeat_sec"
            printf '  idle_timeout_sec: %s

' "$idle_timeout_sec"
            printf 'ipx:
'
            printf '  mode: server
'
            printf '  profile: "%s"
'       "$profile"
            { [ "$profile" = "tcp" ] || [ "$profile" = "udp" ]; } && [ -n "$TUN_L4_PORT" ] && printf '  l4_port: %s
' "$TUN_L4_PORT"
            printf '  listen_ip: "%s"
'     "$listen_ip"
            printf '  dst_ip: "%s"
'        "$dst_ip"
            [ -n "$iface"     ] && printf '  interface: "%s"
'   "$iface"
            [ "$dcpi" = "yes" ] && printf '  dcpi_mode: true
'
            [ -n "$spoof_src" ] && printf '  spoof_src_ip: "%s"
' "$spoof_src"
            [ -n "$spoof_dst" ] && printf '  spoof_dst_ip: "%s"
' "$spoof_dst"
            printf '  sock_buf: %s

' 0
            build_socks5_yaml
            build_dc_yaml
        } > "$CONFIG"
    fi
}

write_client_config_tun() {
    local server_port="$1" psk="$2" listen_ip="$3" dst_ip="$4" local_addr="$5" remote_addr="$6"
    local encap="$7" profile="$8" iface="$9" spoof_src="${10}" spoof_dst="${11}" dcpi="${12}" tun_name="${13}"
    local heartbeat_sec="${14}" idle_timeout_sec="${15}"
    [ -z "$tun_name" ] && tun_name="dagger0"
    mkdir -p "$CONFIG_DIR"
    if [ "$CONFIG_FMT" = "json" ]; then
        {
            printf '{
'
            printf '  "mode": "client",
'
            printf '  "transport": "tun",
'
            printf '  "psk": "%s",
'        "$psk"
            printf '  "log_level": "info",
'
            printf '  "paths": [
'
            printf '    {
'
            printf '      "transport": "tun",
'
            printf '      "addr": "%s:%s",\n' "$dst_ip" "$server_port"

            printf '      "retry_interval": 3,
'
            printf '      "dial_timeout": 30
'
            printf '    }
'
            printf '  ],
'
            printf '  "tun": {
'
            printf '    "encapsulation": "%s",
' "$encap"
            printf '    "name": "%s",
'           "$tun_name"
            printf '    "local_addr": "%s",
'     "$local_addr"
            printf '    "remote_addr": "%s",
'    "$remote_addr"
            printf '    "encrypt": true,
'
            printf '    "heartbeat_sec": %s,
' "$heartbeat_sec"
            printf '    "idle_timeout_sec": %s
' "$idle_timeout_sec"
            printf '  },
'
            printf '  "ipx": {
'
            printf '    "mode": "client",
'
            printf '    "profile": "%s",
'        "$profile"
            { [ "$profile" = "tcp" ] || [ "$profile" = "udp" ]; } && [ -n "$TUN_L4_PORT" ] && printf '    "l4_port": %s,
' "$TUN_L4_PORT"
            printf '    "listen_ip": "%s",
'      "$listen_ip"
            printf '    "dst_ip": "%s",
'         "$dst_ip"
            [ -n "$iface"     ] && printf '    "interface": "%s",
'   "$iface"
            [ "$dcpi" = "yes" ] && printf '    "dcpi_mode": true,
'
            [ -n "$spoof_src" ] && printf '    "spoof_src_ip": "%s",
' "$spoof_src"
            [ -n "$spoof_dst" ] && printf '    "spoof_dst_ip": "%s",
' "$spoof_dst"
            printf '    "sock_buf": %s
' 0
            printf '  },
'
            build_dc_json
            printf '}
'
        } > "$CONFIG"
    else
        {
            printf 'mode: client
'
            printf 'transport: tun
'
            printf 'psk: "%s"
'         "$psk"
            printf 'log_level: info
'
            printf 'paths:
'
            printf '  - transport: tun
'
            printf '    addr: "%s:%s"\n' "$dst_ip" "$server_port"

            printf '    retry_interval: 3
'
            printf '    dial_timeout: 30

'
            printf 'tun:
'
            printf '  encapsulation: "%s"
' "$encap"
            printf '  name: "%s"
'          "$tun_name"
            printf '  local_addr: "%s"
'    "$local_addr"
            printf '  remote_addr: "%s"
'   "$remote_addr"
            printf '  encrypt: true
'
            printf '  heartbeat_sec: %s
' "$heartbeat_sec"
            printf '  idle_timeout_sec: %s

' "$idle_timeout_sec"
            printf 'ipx:
'
            printf '  mode: client
'
            printf '  profile: "%s"
'       "$profile"
            { [ "$profile" = "tcp" ] || [ "$profile" = "udp" ]; } && [ -n "$TUN_L4_PORT" ] && printf '  l4_port: %s
' "$TUN_L4_PORT"
            printf '  listen_ip: "%s"
'     "$listen_ip"
            printf '  dst_ip: "%s"
'        "$dst_ip"
            [ -n "$iface"     ] && printf '  interface: "%s"
'   "$iface"
            [ "$dcpi" = "yes" ] && printf '  dcpi_mode: true
'
            [ -n "$spoof_src" ] && printf '  spoof_src_ip: "%s"
' "$spoof_src"
            [ -n "$spoof_dst" ] && printf '  spoof_dst_ip: "%s"
' "$spoof_dst"
            printf '  sock_buf: %s

' 0
            build_dc_yaml
        } > "$CONFIG"
    fi
}

config_write_begin() {
    CONFIG_UMASK=$(umask)
    umask 077
    rm -f "${CONFIG}.prev"
    if [ -f "$CONFIG" ]; then
        cp -p "$CONFIG" "${CONFIG}.prev"
    fi
}

config_write_end() {
    umask "$CONFIG_UMASK"
}

install_service() {
    if ! python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$CONFIG" >/dev/null 2>&1; then
        if [ -f "${CONFIG}.prev" ]; then
            mv -f "${CONFIG}.prev" "$CONFIG"
        else
            rm -f "$CONFIG"
        fi
        error "Invalid JSON configuration; service and config unchanged. Check quoted input values."
    fi
    rm -f "${CONFIG}.prev"
    local extra_env=""
    if [ -n "$SERVER_PUBLIC_IP" ]; then
        extra_env="Environment=DC_SERVER_PUBLIC_IP=${SERVER_PUBLIC_IP}"
    fi
    cat > "$SERVICE_FILE" << EOF
[Unit]
Description=DaggerConnect Tunnel (${SERVICE_NAME})
After=network-online.target
Wants=network-online.target
StartLimitIntervalSec=0

[Service]
Type=simple
Environment=DC_CHANNEL=${CHANNEL:-release}
Environment=DC_VERSION=${VERSION:-latest}
${extra_env}
ExecStart=${LAUNCHER} -c ${CONFIG}
Restart=always
RestartSec=10
RestartPreventExitStatus=78
TimeoutStopSec=20
KillSignal=SIGTERM
LimitNOFILE=1048576
StandardOutput=journal
StandardError=journal
SyslogIdentifier=DaggerConnect

[Install]
WantedBy=multi-user.target
EOF
    # Clear any stale drop-in override that pinned an older DC_VERSION so latest is always used
    local dropin_dir="${SERVICE_FILE}.d"
    if [ -d "$dropin_dir" ]; then
        local stale_dropin
        for stale_dropin in "$dropin_dir"/*.conf; do
            [ -f "$stale_dropin" ] || continue
            if grep -q 'DC_VERSION=' "$stale_dropin" 2>/dev/null; then
                mv -f "$stale_dropin" "${stale_dropin}.disabled" 2>/dev/null || rm -f "$stale_dropin"
            fi
        done
    fi
    systemctl daemon-reload
    systemctl enable "$SERVICE_NAME" > /dev/null 2>&1
    ok "Service installed: ${SERVICE_NAME}"
}

SERVICE_STARTED="false"
start_service() {
    local waited=0
    SERVICE_STARTED="false"
    systemctl restart "$SERVICE_NAME"
    while [ "$waited" -lt 8 ]; do
        sleep 1
        waited=$((waited + 1))
        systemctl is-active --quiet "$SERVICE_NAME" || break
    done
    if systemctl is-active --quiet "$SERVICE_NAME"; then
        SERVICE_STARTED="true"
        ok "Service is running."
    else
        warn "Service failed to start. Logs:"
        journalctl -u "$SERVICE_NAME" -n 20 --no-pager
    fi
}

show_install_result() {
    echo ""
    if [ "$SERVICE_STARTED" = "true" ]; then
        echo -e "${GREEN}${BOLD}  $1 installed successfully.${NC}"
    else
        echo -e "${YELLOW}${BOLD}  $1 installed, but its service is not running. It retries by itself; see the logs above.${NC}"
    fi
}

list_services() {
    local found=()
    for cfg in "${CONFIG_DIR}"/*.json "${CONFIG_DIR}"/*.yaml; do
        [ -f "$cfg" ] || continue
        local name
        name=$(basename "$cfg")
        name="${name%.*}"
        [ -f "/etc/systemd/system/${name}.service" ] && found+=("${name}.service")
    done
    [ ${#found[@]} -eq 0 ] && return 0
    printf '%s\n' "${found[@]}" | sort -u
}

ask_pair_profile_id() {
    info "Match the profile ID on both ends; use a different ID for each tunnel."
    while true; do
        ask_required PAIR_PROFILE_ID "Pairing profile ID"
        if [[ "$PAIR_PROFILE_ID" =~ ^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$ ]]; then
            break
        fi
        warn "Use 1-64 ASCII letters, digits, dots, underscores or hyphens."
    done
}

install_server() {
    hr "Install Server"
    ensure_launcher server
    tune_network
    echo ""

    ask_service_name
    ask_pair_profile_id
    echo ""

    ask_server_public_ip
    echo ""

    ask_transport
    ask_direction server
    select_transport_release server || return 1
    echo ""

    if [ "$TRANSPORT" = "tun" ]; then
        PORT="8443"
    elif [ "$TRANSPORT" = "xhttp" ] || [ "$TRANSPORT" = "xhttps" ]; then
        :
    elif [ "$DIRECTION" = "direct" ]; then
        info "Direct target : ${DIRECT_TARGET_ADDR}"
        echo ""
    else
        ask_num_range PORT "Listen port" 8443 1 65535
        echo ""
    fi

    ask_psk "PSK  (must match client)"
    echo ""

    case "$TRANSPORT" in
        dc6)
            if [ "$DIRECTION" = "direct" ]; then
                DC6_IPV6="::"
            else
                ask_dc6_address server
            fi
            ;;
        ws|wss)
            ask WS_PATH "WebSocket path" "/ws"
            echo ""
            ;;
        http|https)
            ask HTTP_DOMAIN "Fake domain  (e.g. www.google.com)" "www.google.com"
            ask HTTP_PATH   "Fake path    (e.g. /search)" "/search"
            echo ""
            ;;
        xhttp|xhttps)
            ask_xhttp server
            if [ "$TRANSPORT" = "xhttps" ]; then
                ask_xhttp_cdn server
            else
                XHTTP_CDN="false"; XHTTP_CDN_HOST=""; XHTTP_CDN_PORT="80"
                XHTTP_CDN_IPS=""; XHTTP_INSECURE="true"; XHTTP_ORIGIN_PORT="8443"
                XHTTP_PEER_IP=""; XHTTP_PUBLIC_IP=""; XHTTP_CDN_POOL="6"
            fi
            if [ "$XHTTP_CDN" = "true" ]; then
                if [ "$DIRECTION" = "direct" ]; then
                    warn "Cloudflare CDN uses reverse direction; switching direction to reverse."
                    DIRECTION="reverse"
                    DIRECT_TARGET_ADDR=""
                fi
                PORT="$XHTTP_CDN_PORT"
            elif [ "$DIRECTION" = "direct" ]; then
                info "Direct target : ${DIRECT_TARGET_ADDR}"
            else
                echo ""
                ask_num_range PORT "Listen port" 8443 1 65535
            fi
            echo ""
            ;;
        quantum)
            ask_quantum_settings
            echo ""
            ;;
        tlsx)
            if [ "${AUTOTUNNEL:-false}" != "true" ]; then
                ask TLSX_SNI "Decoy SNI hostname (no SSL cert needed)" "www.microsoft.com"
                echo ""
            fi
            ;;
        tun)
            ask_tun_encapsulation
            echo ""
            _DEFAULT_IP=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src") print $(i+1)}' | head -1)
            ask TUN_LOCAL_IP "Server real IP" "${_DEFAULT_IP}"
            ask_required TUN_PEER_IP "Client real IP"
            echo ""
            ask_required TUN_LOCAL_ADDR  "TUN local IP   (server side, any IP, e.g. 10.0.0.1)"
            ask_required TUN_REMOTE_ADDR "TUN remote IP  (client side, any IP, e.g. 10.0.0.2)"
            TUN_LOCAL_ADDR="$(echo "$TUN_LOCAL_ADDR" | cut -d/ -f1)"
            TUN_REMOTE_ADDR="$(echo "$TUN_REMOTE_ADDR" | cut -d/ -f1)"
            echo ""
            ask TUN_IFACE "Network interface  (leave empty for auto-detect)" ""
            ask_tun_liveness
            echo ""
            ask TUN_DCPI_CHOICE "Enable DCPI (auto 6in4/ESP/proto58) (y/n)" "n"
            [ "$TUN_DCPI_CHOICE" = "y" ] || [ "$TUN_DCPI_CHOICE" = "Y" ] && TUN_DCPI="yes" || TUN_DCPI="no"
            TUN_SPOOF_CHOICE="n"
            if [ "$TUN_DCPI" != "yes" ]; then
                ask TUN_SPOOF_CHOICE "Enable IP Spoof (y/n)" "n"
            fi
            if [ "$TUN_SPOOF_CHOICE" = "y" ] || [ "$TUN_SPOOF_CHOICE" = "Y" ]; then
                ask TUN_SPOOF_SRC "Spoof Source IP" ""
                ask TUN_SPOOF_DST "Spoof Dest IP  " ""
            else
                TUN_SPOOF_SRC="" TUN_SPOOF_DST=""
            fi
            echo ""
            ;;
    esac

    if [ "$DIRECTION" != "direct" ] && {
       [ "$TRANSPORT" = "wss" ] || [ "$TRANSPORT" = "https" ] ||
       { [ "$TRANSPORT" = "xhttps" ] && [ "$XHTTP_CDN" != "true" ]; }; }; then
        ask_ssl_cert
        echo ""
    fi

    ask_ports
    echo ""

    ask_socks5
    ask_virtual_ip server
    ask_multipath server "${PORT:-8443}"
    echo ""

    info "Bandwidth, buffers, windows, carrier counts : automatic (the core measures the path)"
    echo ""

    config_write_begin
    case "$TRANSPORT" in
        dc6)     write_server_config_dc6 "$PORT" "$PSK" "$DC6_IPV6" "${PORTS[@]}" ;;
        nova)    write_server_config_nova "$PORT" "$PSK" "${PORTS[@]}" || return 1 ;;
        tlsx)    write_server_config_tlsx "$PORT" "$PSK" "${PORTS[@]}" || return 1 ;;
        tcp)     write_server_config_tcp     "$PORT" "$PSK" "${PORTS[@]}" ;;
        ws)      write_server_config_ws      "$PORT" "$PSK" "$WS_PATH" "${PORTS[@]}" ;;
        wss)     write_server_config_wss     "$PORT" "$PSK" "$WS_PATH" "$CERT_FILE" "$KEY_FILE" "${PORTS[@]}" ;;
        http)    write_server_config_http    "$PORT" "$PSK" "$HTTP_DOMAIN" "$HTTP_PATH" "${PORTS[@]}" ;;
        https)   write_server_config_https   "$PORT" "$PSK" "$HTTP_DOMAIN" "$HTTP_PATH" "$CERT_FILE" "$KEY_FILE" "${PORTS[@]}" ;;
        quantum) write_server_config_quantum "$PORT" "$PSK" "$QM_MTU" "$QM_BLOCK" "${PORTS[@]}" ;;
        quantum+) write_server_config_quantumplus "$PORT" "$PSK" "${PORTS[@]}" ;;
        xhttp)   write_server_config_xhttp   "$PORT" "$PSK" "$XHTTP_PATH" "false" "" "" \
                     "$XHTTP_CDN" "$XHTTP_CDN_HOST" "$XHTTP_CDN_PORT" "$XHTTP_CDN_IPS" "$XHTTP_INSECURE" \
                     "$XHTTP_CDN_POOL" "$XHTTP_PEER_IP" "${PORTS[@]}" ;;
        xhttps)  write_server_config_xhttp   "$PORT" "$PSK" "$XHTTP_PATH" "true" "$CERT_FILE" "$KEY_FILE" \
                     "$XHTTP_CDN" "$XHTTP_CDN_HOST" "$XHTTP_CDN_PORT" "$XHTTP_CDN_IPS" "$XHTTP_INSECURE" \
                     "$XHTTP_CDN_POOL" "$XHTTP_PEER_IP" "${PORTS[@]}" ;;
        tun)     write_server_config_tun     "$PORT" "$PSK" "$TUN_LOCAL_IP" "$TUN_PEER_IP" "$TUN_LOCAL_ADDR" "$TUN_REMOTE_ADDR" "$TUN_ENCAP" "$TUN_PROFILE" "$TUN_IFACE" "$TUN_SPOOF_SRC" "$TUN_SPOOF_DST" "$TUN_DCPI" "$TUN_NAME" "$TUN_HEARTBEAT_SEC" "$TUN_IDLE_TIMEOUT_SEC" "${PORTS[@]}" ;;
    esac
    config_write_end
    apply_direction_config server
    apply_multipath_config server
    apply_virtual_ip
    chmod 0600 "$CONFIG"
    ok "Config written: ${CONFIG}"

    install_service
    start_service

    show_install_result Server
    echo ""
    echo -e "  Service   : ${BOLD}${SERVICE_NAME}${NC}"
    echo -e "  Channel   : ${BOLD}${CHANNEL}${NC}"
    echo -e "  Version   : ${BOLD}${VERSION}${NC}"
    echo -e "  Public IP : ${BOLD}${SERVER_PUBLIC_IP}${NC}"
    echo -e "  Transport : ${BOLD}${TRANSPORT}${NC}"
    echo -e "  Port      : ${BOLD}${PORT}${NC}"
    show_new_transport_summary server
    echo "  PSK       : saved in config"
    [ "$TRANSPORT" = "ws"  ] && echo -e "  WS Path   : ${BOLD}${WS_PATH}${NC}"
    if [ "$TRANSPORT" = "wss" ]; then
        echo -e "  WS Path   : ${BOLD}${WS_PATH}${NC}"
        echo -e "  SSL Mode  : ${BOLD}${SSL_MODE}${NC}"
        [ "$SSL_MODE" = "auto" ] && echo -e "  Domain    : ${BOLD}${DOMAIN}${NC}"
        echo -e "  Cert      : ${BOLD}${CERT_FILE}${NC}"
        echo -e "  Key       : ${BOLD}${KEY_FILE}${NC}"
    fi
    if [ "$TRANSPORT" = "http" ]; then
        echo -e "  Fake Domain : ${BOLD}${HTTP_DOMAIN}${NC}"
        echo -e "  Fake Path   : ${BOLD}${HTTP_PATH}${NC}"
    fi
    if [ "$TRANSPORT" = "https" ]; then
        echo -e "  Fake Domain : ${BOLD}${HTTP_DOMAIN}${NC}"
        echo -e "  Fake Path   : ${BOLD}${HTTP_PATH}${NC}"
        echo -e "  SSL Mode    : ${BOLD}${SSL_MODE}${NC}"
        [ "$SSL_MODE" = "auto" ] && echo -e "  Domain      : ${BOLD}${DOMAIN}${NC}"
        echo -e "  Cert        : ${BOLD}${CERT_FILE}${NC}"
        echo -e "  Key         : ${BOLD}${KEY_FILE}${NC}"
    fi
    if [ "$TRANSPORT" = "quantum" ]; then
        echo -e "  Interface : ${BOLD}auto-detect${NC}"
        echo -e "  Mode      : ${BOLD}${QM_MODE:-auto}${NC}"
        echo -e "  MTU       : ${BOLD}${QM_MTU}${NC}"
        echo -e "  Block     : ${BOLD}${QM_BLOCK}${NC}"
        if [ "${QM_PROFILE:-}" = gaming ]; then
            echo -e "  Profile   : ${BOLD}gaming${NC}  ${DIM}(set it on both endpoints)${NC}"
        fi
    fi
    if [ "$TRANSPORT" = "tlsx" ]; then
        echo -e "  Decoy SNI : ${BOLD}${TLSX_SNI:-www.microsoft.com}${NC}"
    fi
    if [ "${DIRECTION:-reverse}" = "direct" ]; then
        echo -e "  Direction : ${BOLD}direct${NC}  -> ${BOLD}${DIRECT_TARGET_ADDR}${NC}"
    fi
    if [ "${MP_MODE:-off}" != "off" ] && [ -n "${MP_EXTRAS:-${MP_BACKUP:-}}" ]; then
        local _mp_show="${MP_EXTRAS:-${MP_BACKUP}:${MP_PORT}}"
        echo -e "  Multi-Path: ${BOLD}${MP_MODE}${NC}  (${BOLD}${TRANSPORT}:${PORT} + ${_mp_show//,/ + }${NC})"
    fi
    show_firewall_note "$PORT"
    if [ "$TRANSPORT" = "xhttp" ] || [ "$TRANSPORT" = "xhttps" ]; then
        echo -e "  URL path  : ${BOLD}${XHTTP_PATH}${NC}  ${DIM}(the other side must use the same one)${NC}"
        if [ "$XHTTP_CDN" = "true" ]; then
            echo -e "  Cloudflare: ${BOLD}on — this side dials OUT${NC}"
            echo -e "  Domain    : ${BOLD}${XHTTP_CDN_HOST}${NC}  ${DIM}(this is what decides where traffic goes)${NC}"
            echo -e "  CF port   : ${BOLD}${XHTTP_CDN_PORT}${NC}"
            echo -e "  Edge IPs  : ${BOLD}${XHTTP_CDN_IPS}${NC}  ${DIM}(tried in this order)${NC}"
            echo -e "  ${DIM}Nothing needs opening in this firewall — this side only dials out.${NC}"
            echo -e "  ${DIM}The far side must be running and reachable through Cloudflare.${NC}"
        fi
        if [ "$TRANSPORT" = "xhttps" ] && [ "$XHTTP_CDN" != "true" ]; then
            echo -e "  SSL Mode  : ${BOLD}${SSL_MODE}${NC}"
            [ "$SSL_MODE" = "auto" ] && echo -e "  Domain    : ${BOLD}${DOMAIN}${NC}"
            echo -e "  Cert      : ${BOLD}${CERT_FILE}${NC}"
        fi
    fi
    if [ "$TRANSPORT" = "tun" ]; then
        echo -e "  Encap     : ${BOLD}${TUN_ENCAP}${NC}"
        echo -e "  Profile   : ${BOLD}${TUN_PROFILE}${NC}"
        echo -e "  TUN Local : ${BOLD}${TUN_LOCAL_ADDR}${NC}"
        echo -e "  TUN Peer  : ${BOLD}${TUN_REMOTE_ADDR}${NC}"
        echo -e "  Wire IP   : ${BOLD}${TUN_LOCAL_IP} -> ${TUN_PEER_IP}${NC}"
        echo -e "  Device    : ${BOLD}${TUN_NAME}${NC}"
    fi
    if [ "$SOCKS5_ENABLED" = "true" ]; then
        echo -e "  SOCKS5    : ${BOLD}${SOCKS5_BIND}${NC}"
        if [ -n "$SOCKS5_USERNAME" ] && [ -n "$SOCKS5_PASSWORD" ]; then
            echo -e "  SOCKS5Auth: ${BOLD}${SOCKS5_USERNAME}${NC} (password set)"
        fi
    fi
    show_virtual_ip_summary
    echo -e "  Config    : ${BOLD}${CONFIG}${NC}"
    echo ""
    echo -e "  Logs      : journalctl -u ${SERVICE_NAME} -f"
    echo ""
}

install_client() {
    SERVER_PUBLIC_IP=""
    hr "Install Client"
    ensure_launcher client
    tune_network
    echo ""

    ask_service_name
    ask_pair_profile_id
    echo ""

    ask_transport
    ask_direction client
    select_transport_release client || return 1
    echo ""

    if [ "${AUTOTUNNEL:-false}" != "true" ] && [ "$TRANSPORT" != "tun" ] && [ "$TRANSPORT" != "xhttp" ] && [ "$TRANSPORT" != "xhttps" ]; then
        ask_connection_pool
    fi

    if [ "$TRANSPORT" = "tun" ]; then
        SERVER_PORT="8443"
    elif [ "$TRANSPORT" = "xhttp" ] || [ "$TRANSPORT" = "xhttps" ]; then
        :
    elif [ "$DIRECTION" = "direct" ]; then
        ask_direct_client_endpoint
        echo ""
    else
        [ "$TRANSPORT" = "dc6" ] && info "Enter the server's LICENSED IPv4 and tunnel port here. IPv6 is requested separately."
        ask_server_endpoint
        echo ""
    fi

    ask_psk "PSK  (must match server)"
    echo ""

    case "$TRANSPORT" in
        dc6)
            if [ "$DIRECTION" = "direct" ]; then
                DC6_IPV6="::"
            else
                ask_dc6_address client
            fi
            ;;
        ws|wss)
            ask WS_PATH "WebSocket path  (must match server)" "/ws"
            echo ""
            ;;
        http|https)
            ask HTTP_DOMAIN "Fake domain  (must match server)" "www.google.com"
            ask HTTP_PATH   "Fake path    (must match server)" "/search"
            echo ""
            ;;
        xhttp|xhttps)
            ask_xhttp client
            if [ "$TRANSPORT" = "xhttps" ]; then
                ask_xhttp_cdn client
            else
                XHTTP_CDN="false"; XHTTP_CDN_HOST=""; XHTTP_CDN_PORT="80"
                XHTTP_CDN_IPS=""; XHTTP_INSECURE="true"; XHTTP_ORIGIN_PORT="8443"
                XHTTP_PEER_IP=""; XHTTP_PUBLIC_IP=""; XHTTP_CDN_POOL="6"
            fi
            if [ "$XHTTP_CDN" = "true" ]; then
                if [ "$DIRECTION" = "direct" ]; then
                    warn "Cloudflare CDN uses reverse direction; switching direction to reverse."
                    DIRECTION="reverse"
                fi
                echo ""
                while true; do
                    ask_required SERVER_IP "Server IP"
                    if ! validate_ip "$SERVER_IP"; then
                        warn "That is not an IP address."
                        continue
                    fi
                    if [ -n "$XHTTP_PUBLIC_IP" ] && [ "$SERVER_IP" = "$XHTTP_PUBLIC_IP" ]; then
                        warn "That is the same as the Client IP (${XHTTP_PUBLIC_IP})."
                        warn "These are two different servers — one of the two is wrong."
                        continue
                    fi
                    break
                done
                echo ""
                ok "Client IP : ${XHTTP_PUBLIC_IP:-not stated}"
                ok "Server IP : ${SERVER_IP}"
                SERVER_PORT="$XHTTP_ORIGIN_PORT"
                CLIENT_CONN_POOL=6

                echo ""
                echo -e "  ${BOLD}Certificate for Cloudflare to connect to${NC}"
                ask_ssl_cert
            else
                echo ""
                ask_connection_pool
                if [ "$DIRECTION" = "direct" ]; then
                    ask_direct_client_endpoint
                else
                    ask_server_endpoint
                fi
            fi
            echo ""
            ;;
        quantum)
            ask_quantum_settings
            echo ""
            ;;
        tlsx)
            if [ "${AUTOTUNNEL:-false}" != "true" ]; then
                ask TLSX_SNI "Decoy SNI hostname (must match server)" "www.microsoft.com"
                echo ""
            fi
            ;;
        tun)
            ask_tun_encapsulation
            echo ""
            _DEFAULT_IP=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src") print $(i+1)}' | head -1)
            ask TUN_LOCAL_IP "Client real IP" "${_DEFAULT_IP}"
            ask_required TUN_PEER_IP "Server real IP"
            echo ""
            ask_required TUN_LOCAL_ADDR  "TUN local IP   (client side, any IP, e.g. 10.0.0.2)"
            ask_required TUN_REMOTE_ADDR "TUN remote IP  (server side, any IP, e.g. 10.0.0.1)"
            TUN_LOCAL_ADDR="$(echo "$TUN_LOCAL_ADDR" | cut -d/ -f1)"
            TUN_REMOTE_ADDR="$(echo "$TUN_REMOTE_ADDR" | cut -d/ -f1)"
            echo ""
            ask TUN_IFACE "Network interface  (leave empty for auto-detect)" ""
            ask_tun_liveness
            echo ""
            ask TUN_DCPI_CHOICE "Enable DCPI (auto 6in4/ESP/proto58) (y/n)" "n"
            [ "$TUN_DCPI_CHOICE" = "y" ] || [ "$TUN_DCPI_CHOICE" = "Y" ] && TUN_DCPI="yes" || TUN_DCPI="no"
            TUN_SPOOF_CHOICE="n"
            if [ "$TUN_DCPI" != "yes" ]; then
                ask TUN_SPOOF_CHOICE "Enable IP Spoof (y/n)" "n"
            fi
            if [ "$TUN_SPOOF_CHOICE" = "y" ] || [ "$TUN_SPOOF_CHOICE" = "Y" ]; then
                ask TUN_SPOOF_SRC "Spoof Source IP" ""
                ask TUN_SPOOF_DST "Spoof Dest IP  " ""
            else
                TUN_SPOOF_SRC="" TUN_SPOOF_DST=""
            fi
            echo ""
            ;;
    esac

    if [ "$DIRECTION" = "direct" ] && {
       [ "$TRANSPORT" = "wss" ] || [ "$TRANSPORT" = "https" ] ||
       { [ "$TRANSPORT" = "xhttps" ] && [ "$XHTTP_CDN" != "true" ]; }; }; then
        ask_ssl_cert
        echo ""
    elif [ "$TRANSPORT" = "wss" ] || [ "$TRANSPORT" = "https" ]; then
        echo ""
    fi

    ask_virtual_ip client
    ask_multipath client "${SERVER_PORT:-8443}"
    echo ""

    info "Bandwidth, buffers, windows, carrier counts : automatic (the core measures the path)"
    echo ""

    config_write_begin
    case "$TRANSPORT" in
        dc6)     write_client_config_dc6 "$SERVER_IP" "$SERVER_PORT" "$PSK" "$DC6_IPV6" ;;
        nova)    write_client_config_nova "$SERVER_IP" "$SERVER_PORT" "$PSK" || return 1 ;;
        tlsx)    write_client_config_tlsx "$SERVER_IP" "$SERVER_PORT" "$PSK" || return 1 ;;
        tcp)     write_client_config_tcp     "$SERVER_IP" "$SERVER_PORT" "$PSK" ;;
        ws)      write_client_config_ws      "$SERVER_IP" "$SERVER_PORT" "$PSK" "$WS_PATH" ;;
        wss)     write_client_config_wss     "$SERVER_IP" "$SERVER_PORT" "$PSK" "$WS_PATH" ;;
        http)    write_client_config_http    "$SERVER_IP" "$SERVER_PORT" "$PSK" "$HTTP_DOMAIN" "$HTTP_PATH" ;;
        https)   write_client_config_https   "$SERVER_IP" "$SERVER_PORT" "$PSK" "$HTTP_DOMAIN" "$HTTP_PATH" ;;
        quantum) write_client_config_quantum "$SERVER_IP" "$SERVER_PORT" "$PSK" "$QM_MTU" "$QM_BLOCK" ;;
        quantum+) write_client_config_quantumplus "$SERVER_IP" "$SERVER_PORT" "$PSK" ;;
        xhttp)   write_client_config_xhttp   "$SERVER_IP" "$SERVER_PORT" "$PSK" "$XHTTP_PATH" "$XHTTP_MODE" "false" \
                     "$XHTTP_INSECURE" "$XHTTP_CDN" "$XHTTP_CDN_HOST" "$XHTTP_CDN_PORT" "$XHTTP_CDN_IPS" \
                     "$XHTTP_ORIGIN_PORT" "$CERT_FILE" "$KEY_FILE" "$XHTTP_PUBLIC_IP" ;;
        xhttps)  write_client_config_xhttp   "$SERVER_IP" "$SERVER_PORT" "$PSK" "$XHTTP_PATH" "$XHTTP_MODE" "true" \
                     "$XHTTP_INSECURE" "$XHTTP_CDN" "$XHTTP_CDN_HOST" "$XHTTP_CDN_PORT" "$XHTTP_CDN_IPS" \
                     "$XHTTP_ORIGIN_PORT" "$CERT_FILE" "$KEY_FILE" "$XHTTP_PUBLIC_IP" ;;
        tun)     write_client_config_tun     "$SERVER_PORT" "$PSK" "$TUN_LOCAL_IP" "$TUN_PEER_IP" "$TUN_LOCAL_ADDR" "$TUN_REMOTE_ADDR" "$TUN_ENCAP" "$TUN_PROFILE" "$TUN_IFACE" "$TUN_SPOOF_SRC" "$TUN_SPOOF_DST" "$TUN_DCPI" "$TUN_NAME" "$TUN_HEARTBEAT_SEC" "$TUN_IDLE_TIMEOUT_SEC" ;;
    esac
    config_write_end
    apply_direction_config client
    apply_multipath_config client
    apply_virtual_ip
    chmod 0600 "$CONFIG"
    ok "Config written: ${CONFIG}"

    install_service
    start_service

    show_install_result Client
    echo ""
    echo -e "  Service   : ${BOLD}${SERVICE_NAME}${NC}"
    echo -e "  Channel   : ${BOLD}${CHANNEL}${NC}"
    echo -e "  Version   : ${BOLD}${VERSION}${NC}"
    echo -e "  Transport : ${BOLD}${TRANSPORT}${NC}"
    if [ "$TRANSPORT" = "tun" ]; then
        echo -e "  Server    : ${BOLD}${TUN_PEER_IP}${NC}  ${DIM}(tun — no listen port)${NC}"
    else
        echo -e "  Server    : ${BOLD}${SERVER_IP}:${SERVER_PORT}${NC}"
    fi
    show_new_transport_summary client
    echo "  PSK       : saved in config"
    [ "$TRANSPORT" = "ws"  ] && echo -e "  WS Path   : ${BOLD}${WS_PATH}${NC}"
    if [ "$TRANSPORT" = "wss" ]; then
        echo -e "  WS Path   : ${BOLD}${WS_PATH}${NC}"
    fi
    if [ "$TRANSPORT" = "http" ]; then
        echo -e "  Fake Domain : ${BOLD}${HTTP_DOMAIN}${NC}"
        echo -e "  Fake Path   : ${BOLD}${HTTP_PATH}${NC}"
    fi
    if [ "$TRANSPORT" = "https" ]; then
        echo -e "  Fake Domain : ${BOLD}${HTTP_DOMAIN}${NC}"
        echo -e "  Fake Path   : ${BOLD}${HTTP_PATH}${NC}"
    fi
    if [ "$TRANSPORT" = "quantum" ]; then
        echo -e "  Interface : ${BOLD}auto-detect${NC}"
        echo -e "  Mode      : ${BOLD}${QM_MODE:-auto}${NC}"
        echo -e "  MTU       : ${BOLD}${QM_MTU}${NC}"
        echo -e "  Block     : ${BOLD}${QM_BLOCK}${NC}"
        if [ "${QM_PROFILE:-}" = gaming ]; then
            echo -e "  Profile   : ${BOLD}gaming${NC}  ${DIM}(set it on both endpoints)${NC}"
        fi
    fi
    if [ "$TRANSPORT" = "tlsx" ]; then
        echo -e "  Decoy SNI : ${BOLD}${TLSX_SNI:-www.microsoft.com}${NC}"
    fi
    if [ "${DIRECTION:-reverse}" = "direct" ]; then
        local _bind_show="0.0.0.0:${SERVER_PORT}"
        [ "$TRANSPORT" = "dc6" ] && _bind_show="[::]:${SERVER_PORT}"
        echo -e "  Direction : ${BOLD}direct${NC}  ${DIM}(listening on ${_bind_show} for server dials)${NC}"
    fi
    if [ "${MP_MODE:-off}" != "off" ] && [ -n "${MP_EXTRAS:-${MP_BACKUP:-}}" ]; then
        local _mp_show="${MP_EXTRAS:-${MP_BACKUP}:${MP_PORT}}"
        echo -e "  Multi-Path: ${BOLD}${MP_MODE}${NC}  (${BOLD}${TRANSPORT}:${SERVER_PORT} + ${_mp_show//,/ + }${NC})"
    fi
    if [ "$TRANSPORT" = "xhttp" ] || [ "$TRANSPORT" = "xhttps" ]; then
        echo -e "  URL path  : ${BOLD}${XHTTP_PATH}${NC}"
        echo -e "  Upload    : ${BOLD}${XHTTP_MODE}${NC}"
        if [ "$XHTTP_CDN" = "true" ]; then
            echo -e "  Route     : ${BOLD}Cloudflare — this side is the ORIGIN${NC}"
            echo -e "  Waiting on: ${BOLD}0.0.0.0:${XHTTP_ORIGIN_PORT}${NC}"
            echo ""
            warn "Point the proxied DNS record here and allow TCP ${XHTTP_ORIGIN_PORT}."
        else
            echo -e "  Route     : ${BOLD}direct to the server${NC}"
        fi
    fi
    show_virtual_ip_summary
    echo -e "  Config    : ${BOLD}${CONFIG}${NC}"
    echo ""
    echo -e "  Logs      : journalctl -u ${SERVICE_NAME} -f"
    echo ""
}

show_status() {
    hr "Service Status"
    echo ""

    mapfile -t SERVICES < <(list_services)

    if [ ${#SERVICES[@]} -eq 0 ]; then
        warn "No DaggerConnect services found."
        return
    fi

    for svc in "${SERVICES[@]}"; do
        echo -e "${BOLD}${svc}${NC}"
        systemctl status "$svc" --no-pager --lines=5 2>/dev/null || true
        echo ""
    done
}

show_logs() {
    hr "Logs"
    pick_service "Logs for" || return 0
    journalctl -u "$PICKED_SVC" -n 80 --no-pager
}

uninstall() {
    hr "Remove"
    echo ""

    mapfile -t SERVICES < <(list_services)

    if [ ${#SERVICES[@]} -eq 0 ]; then
        warn "No DaggerConnect services found."
        return
    fi

    echo "Installed services:"
    for i in "${!SERVICES[@]}"; do
        echo "  $((i+1)))  ${SERVICES[$i]}"
    done
    echo "  a)  Remove ALL"
    echo ""
    ask IDX "Select number (or a)" ""

    if [ "$IDX" = "a" ]; then
        TARGETS=("${SERVICES[@]}")
    else
        if ! [[ "$IDX" =~ ^[0-9]{1,9}$ ]] || (( 10#$IDX < 1 || 10#$IDX > ${#SERVICES[@]} )); then
            warn "Invalid selection."
            return 1
        fi
        IDX=$((10#$IDX))
        TARGETS=("${SERVICES[$((IDX-1))]}")
    fi

    echo ""
    warn "Will stop and remove: ${TARGETS[*]}"
    ask CONFIRM "Confirm? (yes/no)" "no"
    [ "$CONFIRM" != "yes" ] && { info "Cancelled."; return; }

    for svc in "${TARGETS[@]}"; do
        svc_name="${svc%.service}"
        systemctl stop    "$svc_name" 2>/dev/null || true
        systemctl disable "$svc_name" 2>/dev/null || true
        rm -f "/etc/systemd/system/${svc_name}.service"
        cfg_json="${CONFIG_DIR}/${svc_name}.json"
        cfg_yaml="${CONFIG_DIR}/${svc_name}.yaml"
        [ -f "$cfg_json" ] && rm -f "$cfg_json" && ok "Removed config: ${cfg_json}"
        [ -f "$cfg_yaml" ] && rm -f "$cfg_yaml" && ok "Removed config: ${cfg_yaml}"
        rm -f "${cfg_json}.bak" "${cfg_yaml}.bak" "${cfg_json}.prev" "${cfg_yaml}.prev"
        rm -f "/etc/daggerconnect/tls/${svc_name}.crt" "/etc/daggerconnect/tls/${svc_name}.key"
        rm -f "/etc/letsencrypt/renewal-hooks/deploy/daggerconnect-${svc_name}.sh" 2>/dev/null || true
        ok "Removed service: ${svc_name}"
    done

    systemctl daemon-reload
    [ -d "$CONFIG_DIR" ] && [ -z "$(ls -A "$CONFIG_DIR")" ] && rmdir "$CONFIG_DIR"
    rmdir /etc/daggerconnect/tls /etc/daggerconnect 2>/dev/null || true
    ok "Done."
}

PICKED_SVC=""
pick_service() {
    PICKED_SVC=""
    local prompt="${1:-Select service}"
    mapfile -t SERVICES < <(list_services)

    if [ ${#SERVICES[@]} -eq 0 ]; then
        warn "No DaggerConnect services found."
        return 1
    fi

    if [ ${#SERVICES[@]} -eq 1 ]; then
        PICKED_SVC="${SERVICES[0]}"
        return 0
    fi

    echo -e "  ${BOLD}Available services:${NC}"
    for i in "${!SERVICES[@]}"; do
        local st="stopped"
        systemctl is-active --quiet "${SERVICES[$i]}" && st="${GREEN}running${NC}" || st="${RED}stopped${NC}"
        echo -e "    $((i+1)))  ${SERVICES[$i]}   [${st}]"
    done
    echo ""
    ask_num_range IDX "$prompt" 1 1 "${#SERVICES[@]}"
    PICKED_SVC="${SERVICES[$((IDX-1))]}"
    return 0
}

show_logs_live() {
    hr "Live Logs"
    echo ""
    pick_service "Follow logs for" || return 0
    info "Following ${PICKED_SVC} — press Ctrl+C to return to the menu."
    echo ""
    trap ' ' INT
    journalctl -u "$PICKED_SVC" -n 40 -f --no-pager
    trap - INT
    echo ""
    ok "Stopped following logs."
}

service_control() {
    hr "Service Control"
    echo ""
    pick_service "Manage" || return 0
    local svc="$PICKED_SVC"

    echo ""
    local st
    systemctl is-active --quiet "$svc" && st="${GREEN}running${NC}" || st="${RED}stopped${NC}"
    echo -e "  Selected : ${BOLD}${svc}${NC}   [${st}]"
    echo ""
    echo "  1)  Restart"
    echo "  2)  Stop"
    echo "  3)  Start"
    echo "  4)  Status"
    echo "  0)  Back"
    echo ""
    ask ACT "Action" "1"

    case "$ACT" in
        1)
            step "Restarting ${svc} ..."
            systemctl restart "$svc"
            sleep 2
            if systemctl is-active --quiet "$svc"; then ok "Running."; else warn "Failed to start — see logs."; fi
            ;;
        2)
            step "Stopping ${svc} ..."
            systemctl stop "$svc" && ok "Stopped." || warn "Could not stop."
            ;;
        3)
            step "Starting ${svc} ..."
            systemctl start "$svc"
            sleep 2
            if systemctl is-active --quiet "$svc"; then ok "Running."; else warn "Failed to start — see logs."; fi
            ;;
        4)
            systemctl status "$svc" --no-pager --lines=10 2>/dev/null || true
            ;;
        0|"") return 0 ;;
        *) warn "Invalid action." ;;
    esac
}

edit_config() {
    hr "Edit Config"
    echo ""
    pick_service "Edit config for" || return 0
    local svc="${PICKED_SVC%.service}"

    local cfg
    cfg=$(sed -n 's/^ExecStart=.* -c //p' "/etc/systemd/system/${PICKED_SVC}" 2>/dev/null | head -1)
    if [ ! -f "$cfg" ]; then
        cfg=""
        [ -f "${CONFIG_DIR}/${svc}.yaml" ] && cfg="${CONFIG_DIR}/${svc}.yaml"
        [ -f "${CONFIG_DIR}/${svc}.json" ] && cfg="${CONFIG_DIR}/${svc}.json"
    fi
    if [ -z "$cfg" ]; then
        warn "No config file found for ${svc}."
        return 0
    fi

    local ed="${EDITOR:-}"
    if [ -z "$ed" ]; then
        for cand in nano vim vi; do
            command -v "$cand" >/dev/null 2>&1 && { ed="$cand"; break; }
        done
    fi
    if [ -z "$ed" ]; then
        warn "No editor found (nano/vim/vi). Install one: apt install nano"
        return 0
    fi

    cp "$cfg" "${cfg}.bak" 2>/dev/null && info "Backup saved: ${cfg}.bak"
    info "Opening ${cfg} in ${ed} ..."
    "$ed" "$cfg"

    echo ""
    ask DORESTART "Restart the service to apply changes? (y/n)" "y"
    if [ "$DORESTART" = "y" ] || [ "$DORESTART" = "Y" ]; then
        step "Restarting ${svc} ..."
        systemctl restart "${svc}"
        sleep 2
        if systemctl is-active --quiet "${svc}"; then ok "Running with new config."; else
            warn "Service failed to start — config may be invalid."
            ask REVERT "Restore backup and restart? (y/n)" "y"
            if [ "$REVERT" = "y" ] || [ "$REVERT" = "Y" ]; then
                cp "${cfg}.bak" "$cfg" && systemctl restart "${svc}" && ok "Reverted to previous config."
            fi
        fi
    fi
}

LINKTEST_PROFILE_ID="DC-TEST"
LINKTEST_TMP_CFG=""
LT_PSK=""
LT_PROFILE=""

linktest_cleanup() {
    if [ -n "$LINKTEST_TMP_CFG" ]; then
        rm -f -- "$LINKTEST_TMP_CFG"
        LINKTEST_TMP_CFG=""
    fi
}

linktest_installed_profiles() {
    python3 - "$CONFIG_DIR" <<'PY'
import glob, json, os, sys
for p in sorted(glob.glob(os.path.join(sys.argv[1], "*.json"))):
    try:
        with open(p, encoding="utf-8") as f:
            d = json.load(f)
    except (OSError, ValueError):
        continue
    if isinstance(d, dict) and d.get("psk") and d.get("mode") in ("server", "client"):
        print("%s\t%s\t%s" % (p, d["mode"], d.get("profile_id") or "default"))
PY
}

linktest_read_field() {
    python3 - "$1" "$2" <<'PY'
import json, sys
try:
    with open(sys.argv[1], encoding="utf-8") as f:
        v = json.load(f).get(sys.argv[2])
except (OSError, ValueError):
    v = None
print("" if v is None else v)
PY
}

linktest_pick_pairing() {
    LT_PSK=""; LT_PROFILE="$LINKTEST_PROFILE_ID"
    local files=() labels=() f m p c i
    while IFS=$'\t' read -r f m p; do
        [ -n "$f" ] || continue
        files+=("$f")
        labels+=("$(basename "$f" .json)  (${m})")
    done < <(linktest_installed_profiles)

    info "Use the PSK of the tunnel you plan to build, the same on both servers."
    if [ "${#files[@]}" -gt 0 ]; then
        echo ""
        for i in "${!labels[@]}"; do
            printf '    %d) Use the PSK of %s\n' "$((i + 1))" "${labels[$i]}"
        done
        printf '    %d) Enter a PSK manually\n' "$(( ${#labels[@]} + 1 ))"
        echo ""
        ask c "Choice" "1"
        if [[ "$c" =~ ^[0-9]{1,3}$ ]] && [ "$c" -ge 1 ] && [ "$c" -le "${#files[@]}" ]; then
            f="${files[$((c - 1))]}"
            LT_PSK=$(linktest_read_field "$f" psk)
            ok "Using the PSK of ${labels[$((c - 1))]}"
            return 0
        fi
    fi
    printf '%b  ?%b PSK (typing is hidden): ' "$CYAN" "$NC"
    if ! read -r -s LT_PSK; then
        printf '\n' >&2
        exit 130
    fi
    printf '\n'
    [ -n "$LT_PSK" ] || error "The PSK cannot be empty."
}

linktest_write_config() {
    local role="$1" peer="${2:-}" old_umask
    old_umask=$(umask)
    umask 077
    LINKTEST_TMP_CFG=$(mktemp --suffix=.json /var/tmp/dc-linktest.XXXXXX) || { umask "$old_umask"; error "Cannot create a temporary config."; }
    umask "$old_umask"
    if ! LT_PSK="$LT_PSK" LT_PROFILE="$LT_PROFILE" LT_PEER="$peer" python3 - "$role" "$LINKTEST_TMP_CFG" <<'PY'
import json, os, sys
role, path = sys.argv[1], sys.argv[2]
psk, profile, peer = os.environ["LT_PSK"], os.environ["LT_PROFILE"], os.environ.get("LT_PEER", "")
if role == "server":
    cfg = {"mode": "server", "psk": psk, "profile_id": profile,
           "listeners": [{"addr": "0.0.0.0:20000", "transport": "tcp", "maps": []}]}
else:
    cfg = {"mode": "client", "psk": psk, "profile_id": profile,
           "paths": [{"transport": "tcp", "addr": peer + ":20000"}]}
with open(path, "w", encoding="utf-8") as f:
    json.dump(cfg, f)
PY
    then
        linktest_cleanup
        error "Could not write the temporary test config."
    fi
    chmod 600 "$LINKTEST_TMP_CFG"
}

linktest_run_core() {
    local role="$1"; shift
    local log rc attempt
    log=$(mktemp /var/tmp/dc-linktest-log.XXXXXX) || error "Cannot create a temporary log."
    for attempt in 1 2; do
        : > "$log"
        env DC_CHANNEL="${CHANNEL:-release}" DC_VERSION="${VERSION:-latest}" \
            ${SERVER_PUBLIC_IP:+DC_SERVER_PUBLIC_IP="$SERVER_PUBLIC_IP"} \
            "$LAUNCHER" -c "$LINKTEST_TMP_CFG" "$@" 2> >(tee "$log" >&2)
        rc=$?
        sleep 0.3
        if [ "$rc" -ne 0 ] && grep -q "flag provided but not defined" "$log"; then
            echo ""
            if [ "$attempt" -eq 1 ]; then
                warn "Updating launcher to fetch the latest core..."
                CHANNEL="release"
                VERSION="latest"
                download_latest_launcher || true
                continue
            fi
            warn "The core version the launcher fetched does not include Link Test."
        fi
        break
    done
    rm -f -- "$log"
    return "$rc"
}

# linktest_firewall_hint names the firewall that is active here, so the operator knows
# where to allow the test ports. Nothing is changed.
linktest_firewall_hint() {
    if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -q "Status: active"; then
        warn "ufw is active here: allow the listed ports, e.g. ufw allow <port>/tcp and ufw allow <port>/udp"
    elif command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
        warn "firewalld is active here: allow the listed ports, e.g. firewall-cmd --add-port=<port>/tcp --add-port=<port>/udp"
    elif command -v iptables >/dev/null 2>&1 && iptables -S INPUT 2>/dev/null | grep -qE '^-P INPUT (DROP|REJECT)|-j (DROP|REJECT)'; then
        warn "iptables here drops or rejects some incoming traffic: allow the listed ports (TCP and UDP)."
    fi
}

linktest_run() {
    local role="$1" peer="${2:-}" quick="${3:-}" rc args=()
    CHANNEL="${DC_CHANNEL:-release}"; VERSION="${DC_VERSION:-latest}"
    ensure_launcher "$role"
    echo ""
    linktest_pick_pairing
    SERVER_PUBLIC_IP=""
    if [ "$role" = "server" ]; then
        ask_server_public_ip
        echo ""
        info "Wait until this side shows \"LINK TEST waiting for the Client\" (after its licence check),"
        info "then on the other server choose Tester > Client and enter this IP: ${SERVER_PUBLIC_IP}"
        info "Allow the ports it lists (TCP and UDP) in this server's firewall while testing."
        linktest_firewall_hint
    else
        info "If the Server side is still starting, this side waits up to 90 seconds for it."
    fi
    trap linktest_cleanup EXIT
    trap 'linktest_cleanup; exit 130' INT TERM
    linktest_write_config "$role" "$peer"
    echo ""
    if [ "$role" = "server" ]; then
        args=(-linktest listen)
    else
        args=(-linktest probe -lt-peer "$peer")
        [ "$quick" = "quick" ] && args+=(-lt-quick)
    fi
    rc=0
    linktest_run_core "$role" "${args[@]}" || rc=$?
    linktest_cleanup
    return "$rc"
}

linktest_listen() {
    hr "Tester: Server side (waiting for the Client)"
    linktest_run server
}

linktest_probe() {
    local peer="$1" quick="${2:-}"
    hr "Tester: Client side (testing the path to ${peer})"
    linktest_run client "$peer" "$quick"
    local rc=$?
    if [ "$rc" -eq 0 ]; then
        echo ""
        info "Pick the transport that matches your use case on BOTH servers."
    fi
    return "$rc"
}

linktest_menu() {
    hr "Tester"
    info "Find the best transport and direction between two of YOUR servers."
    info "Run Server first, then Client on the other server (same PSK and Profile ID)."
    echo ""
    echo "    1) Server   (waits for test)"
    echo "    2) Client   (runs test against Server)"
    echo "    3) Last report"
    echo "    0) Back"
    echo ""
    local c peer mode
    ask c "Choice" ""
    case "$c" in
        1) linktest_listen ;;
        2)
            while true; do
                ask_required peer "Server public IPv4 (the server running the Server side)"
                validate_ip "$peer" && break
                warn "Enter an IPv4 address such as 203.0.113.10."
            done
            echo ""
            echo "    1) Quick test  (~1 min)"
            echo "    2) Full test   (~2-3 min, more accurate)"
            echo ""
            ask mode "Choice" "2"
            if [ "$mode" = "1" ]; then linktest_probe "$peer" quick; else linktest_probe "$peer"; fi ;;
        3)
            if [ -f /var/tmp/dc-beta432-linktest-last.txt ]; then
                echo ""
                cat /var/tmp/dc-beta432-linktest-last.txt
            else
                warn "No previous LinkTest report found on this server yet."
            fi ;;
        0|"") return 0 ;;
        *) warn "Invalid choice: ${c}" ;;
    esac
}

show_banner() {
    echo ""
    echo -e "  ${CYAN}${BOLD}DaggerConnect Installer v5.2${NC}  -  @DaggerConnect"
    echo ""
}

show_menu() {
    echo -e "${BOLD}  Select an option:${NC}"
    echo ""
    echo -e "  ${BOLD}Install${NC}"
    echo "    1)  Install Server"
    echo "    2)  Install Client"
    echo ""
    echo -e "  ${BOLD}Manage${NC}"
    echo "    3)  Service Status"
    echo "    4)  Service Control"
    echo "    5)  Edit Config"
    echo ""
    echo -e "  ${BOLD}Logs${NC}"
    echo "    6)  Recent Logs"
    echo "    7)  Live Logs"
    echo ""
    echo -e "  ${BOLD}Diagnose${NC}"
    echo "   11)  Tester (which tunnel works best between two servers)"
    echo ""
    echo -e "  ${BOLD}Other${NC}"
    echo "    8)  Remove"
    echo "    9)  Core Version"
    echo "   10)  Update Launcher"
    echo "    0)  Exit"
    echo ""
    ask CHOICE "Choice" ""
}

run_action() {
    ( "$@" )
    return 0
}

pause() {
    echo ""
    printf '  Press Enter to return: '
    read -r _ || exit 130
}

if [ "${BASH_SOURCE[0]}" != "${0}" ]; then
    return 0 2>/dev/null || true
fi

[ "$EUID" -ne 0 ] && { echo -e "${RED}[ERR ]${NC}  Run as root: sudo bash setup.sh"; exit 1; }
ensure_runtime_dependencies

while true; do
    clear 2>/dev/null || true
    show_banner
    show_menu

    case "$CHOICE" in
        1) run_action install_server ;;
        2) run_action install_client ;;
        3) run_action show_status     ;;
        4) run_action service_control ;;
        5) run_action edit_config     ;;
        6) run_action show_logs       ;;
        7) run_action show_logs_live  ;;
        8) run_action uninstall       ;;
        9) run_action switch_channel  ;;
        10) run_action update_launcher ;;
        11) run_action linktest_menu ;;
        0) echo -e "\n  ${CYAN}Bye.${NC}\n"; exit 0 ;;
        *) warn "Invalid choice: ${CHOICE}" ;;
    esac

    pause
done
