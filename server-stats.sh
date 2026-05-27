#!/bin/bash

# ─────────────────────────────────────────────
#  server-stats.sh — Server Performance Stats
#  Compatible with Linux & macOS (Darwin)
# ─────────────────────────────────────────────

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

OS_TYPE=$(uname -s)

divider() { echo -e "${CYAN}──────────────────────────────────────────────────${RESET}"; }
header()  { echo -e "\n${BOLD}${YELLOW}$1${RESET}"; divider; }

progress_bar() {
  local PCT=$1
  local INT=${PCT%.*}
  local COLOR="${GREEN}"
  [ "$INT" -gt 60 ] && COLOR="${YELLOW}"
  [ "$INT" -gt 85 ] && COLOR="${RED}"
  local FILLED=$(( INT / 5 ))
  local EMPTY=$(( 20 - FILLED ))
  local BAR="${COLOR}["
  for ((i=0; i<FILLED; i++)); do BAR+="█"; done
  for ((i=0; i<EMPTY;  i++)); do BAR+="░"; done
  BAR+="]${RESET}"
  echo -e "$COLOR${PCT}%${RESET}  $BAR"
}

# ─── BANNER ───────────────────────────────────
echo -e "${BOLD}${CYAN}"
echo "  ███████╗███████╗██████╗ ██╗   ██╗███████╗██████╗ "
echo "  ██╔════╝██╔════╝██╔══██╗██║   ██║██╔════╝██╔══██╗"
echo "  ███████╗█████╗  ██████╔╝██║   ██║█████╗  ██████╔╝"
echo "  ╚════██║██╔══╝  ██╔══██╗╚██╗ ██╔╝██╔══╝  ██╔══██╗"
echo "  ███████║███████╗██║  ██║ ╚████╔╝ ███████╗██║  ██║"
echo "  ╚══════╝╚══════╝╚═╝  ╚═╝  ╚═══╝  ╚══════╝╚═╝  ╚═╝"
echo -e "           ${RESET}${BOLD}Server Performance Stats${RESET}"
divider
echo -e "  ${CYAN}Hostname:${RESET} $(hostname)   ${CYAN}Date:${RESET} $(date '+%Y-%m-%d %H:%M:%S')"
divider

# ─── SYSTEM INFO ──────────────────────────────
header "🖥️  System Info"

if [ "$OS_TYPE" = "Darwin" ]; then
  OS_NAME=$(sw_vers -productName)" "$(sw_vers -productVersion)
  KERNEL=$(uname -r)" ($(uname -m))"
  UPTIME=$(uptime | awk -F'up ' '{print $2}' | awk -F',' '{print $1","$2}' | xargs)
  LOAD=$(sysctl -n vm.loadavg | tr -d '{}' | xargs)
  CPU_CORES=$(sysctl -n hw.logicalcpu)
else
  OS_NAME=$(grep PRETTY_NAME /etc/os-release 2>/dev/null | cut -d= -f2 | tr -d '"' || uname -s)
  KERNEL=$(uname -r)" ($(uname -m))"
  UPTIME=$(uptime -p 2>/dev/null || uptime)
  LOAD=$(uptime | awk -F'load average:' '{print $2}' | xargs)
  CPU_CORES=$(nproc 2>/dev/null || grep -c ^processor /proc/cpuinfo)
fi

LOGGED_USERS=$(who | wc -l | xargs)

echo -e "  ${CYAN}OS:${RESET}           $OS_NAME"
echo -e "  ${CYAN}Kernel:${RESET}       $KERNEL"
echo -e "  ${CYAN}Uptime:${RESET}       $UPTIME"
echo -e "  ${CYAN}Load Average:${RESET} $LOAD  (1m / 5m / 15m)"
echo -e "  ${CYAN}Logged Users:${RESET} $LOGGED_USERS"

# ─── CPU USAGE ────────────────────────────────
header "🔥  CPU Usage"

if [ "$OS_TYPE" = "Darwin" ]; then
  CPU_IDLE=$(top -l 2 -s 1 -n 0 | grep "CPU usage" | tail -1 | awk '{print $7}' | tr -d '%')
  CPU_USED=$(awk "BEGIN {printf \"%.1f\", 100 - $CPU_IDLE}")
else
  CPU_IDLE=$(top -bn1 | grep "Cpu(s)" | awk '{for(i=1;i<=NF;i++) if($i~/id/) print $(i-1)}' | tr -d '%,')
  CPU_USED=$(awk "BEGIN {printf \"%.1f\", 100 - ${CPU_IDLE:-0}}")
fi

echo -e "  ${CYAN}Cores:${RESET}  $CPU_CORES"
echo -e "  ${CYAN}Used:${RESET}   $(progress_bar $CPU_USED)"

# ─── MEMORY USAGE ─────────────────────────────
header "🧠  Memory Usage"

if [ "$OS_TYPE" = "Darwin" ]; then
  MEM_TOTAL_BYTES=$(sysctl -n hw.memsize)
  MEM_TOTAL=$(( MEM_TOTAL_BYTES / 1024 / 1024 ))

  # parse vm_stat for used/free
  PAGE_SIZE=$(vm_stat | grep "page size" | awk '{print $8}')
  PAGES_FREE=$(vm_stat | awk '/Pages free/{gsub(/\./,"",$3); print $3}')
  PAGES_INACTIVE=$(vm_stat | awk '/Pages inactive/{gsub(/\./,"",$3); print $3}')
  PAGES_SPECUL=$(vm_stat | awk '/Pages speculative/{gsub(/\./,"",$3); print $3}')
  PAGES_WIRED=$(vm_stat | awk '/Pages wired down/{gsub(/\./,"",$4); print $4}')
  PAGES_ACTIVE=$(vm_stat | awk '/Pages active/{gsub(/\./,"",$3); print $3}')
  PAGES_COMPRESSED=$(vm_stat | awk '/Pages occupied by compressor/{gsub(/\./,"",$5); print $5}')

  MEM_FREE=$(( (PAGES_FREE + PAGES_SPECUL + PAGES_INACTIVE) * PAGE_SIZE / 1024 / 1024 ))
  MEM_USED=$(( (PAGES_ACTIVE + PAGES_WIRED + PAGES_COMPRESSED) * PAGE_SIZE / 1024 / 1024 ))
  MEM_AVAILABLE=$MEM_FREE
  MEM_PCT=$(awk "BEGIN {printf \"%.1f\", ($MEM_USED/$MEM_TOTAL)*100}")

  # swap
  SWAP_INFO=$(sysctl vm.swapusage 2>/dev/null | awk '{print $4, $7, $10}')
  SWAP_TOTAL=$(echo $SWAP_INFO | awk '{print $1}')
  SWAP_USED=$(echo $SWAP_INFO  | awk '{print $2}')
  SWAP_FREE=$(echo $SWAP_INFO  | awk '{print $3}')
else
  MEM_TOTAL=$(free -m | awk '/^Mem:/{print $2}')
  MEM_USED=$(free -m  | awk '/^Mem:/{print $3}')
  MEM_FREE=$(free -m  | awk '/^Mem:/{print $4}')
  MEM_AVAILABLE=$(free -m | awk '/^Mem:/{print $7}')
  MEM_PCT=$(awk "BEGIN {printf \"%.1f\", ($MEM_USED/$MEM_TOTAL)*100}")
  SWAP_TOTAL=$(free -m | awk '/^Swap:/{print $2}')
  SWAP_USED=$(free -m  | awk '/^Swap:/{print $3}')
  SWAP_FREE=$(free -m  | awk '/^Swap:/{print $4}')
fi

echo -e "  ${CYAN}Total:${RESET}      ${MEM_TOTAL} MB"
echo -e "  ${CYAN}Used:${RESET}       $(progress_bar $MEM_PCT) — ${MEM_USED} MB"
echo -e "  ${CYAN}Free:${RESET}       ${MEM_FREE} MB"
echo -e "  ${CYAN}Available:${RESET}  ${MEM_AVAILABLE} MB"
echo -e "  ${CYAN}Swap:${RESET}       Used ${SWAP_USED} / Total ${SWAP_TOTAL}  (Free: ${SWAP_FREE})"

# ─── DISK USAGE ───────────────────────────────
header "💾  Disk Usage"

echo -e "  ${CYAN}$(printf '%-25s %-8s %-8s %-8s %-6s' 'Filesystem' 'Total' 'Used' 'Free' 'Use%')${RESET}"
divider

if [ "$OS_TYPE" = "Darwin" ]; then
  df -h | grep -v tmpfs | grep -v devfs | grep -v map | grep "^/" | while read -r line; do
    FS=$(echo "$line"    | awk '{print $1}')
    SIZE=$(echo "$line"  | awk '{print $2}')
    USED=$(echo "$line"  | awk '{print $3}')
    FREE=$(echo "$line"  | awk '{print $4}')
    PCENT=$(echo "$line" | awk '{print $5}')
    PCT_INT=$(echo "$PCENT" | tr -d '%')
    COLOR="${GREEN}"
    [ "$PCT_INT" -gt 60 ] 2>/dev/null && COLOR="${YELLOW}"
    [ "$PCT_INT" -gt 85 ] 2>/dev/null && COLOR="${RED}"
    echo -e "  $(printf '%-25s %-8s %-8s %-8s' "$FS" "$SIZE" "$USED" "$FREE") ${COLOR}${PCENT}${RESET}"
  done
else
  df -h | grep -v tmpfs | grep -v udev | grep "^/" | while read -r line; do
    FS=$(echo "$line"    | awk '{print $1}')
    SIZE=$(echo "$line"  | awk '{print $2}')
    USED=$(echo "$line"  | awk '{print $3}')
    FREE=$(echo "$line"  | awk '{print $4}')
    PCENT=$(echo "$line" | awk '{print $5}')
    PCT_INT=$(echo "$PCENT" | tr -d '%')
    COLOR="${GREEN}"
    [ "$PCT_INT" -gt 60 ] 2>/dev/null && COLOR="${YELLOW}"
    [ "$PCT_INT" -gt 85 ] 2>/dev/null && COLOR="${RED}"
    echo -e "  $(printf '%-25s %-8s %-8s %-8s' "$FS" "$SIZE" "$USED" "$FREE") ${COLOR}${PCENT}${RESET}"
  done
fi

# ─── TOP 5 BY CPU ─────────────────────────────
header "⚡  Top 5 Processes by CPU Usage"

echo -e "  ${CYAN}$(printf '%-8s %-8s %-8s %s' 'PID' 'CPU%' 'MEM%' 'COMMAND')${RESET}"
divider

if [ "$OS_TYPE" = "Darwin" ]; then
  ps -Ao pid,pcpu,pmem,comm -r | awk 'NR>1 && NR<=6 {printf "  %-8s %-8s %-8s %s\n", $1, $2, $3, $4}'
else
  ps aux --sort=-%cpu | awk 'NR>1 && NR<=6 {printf "  %-8s %-8s %-8s %s\n", $2, $3, $4, $11}'
fi

# ─── TOP 5 BY MEMORY ──────────────────────────
header "🧩  Top 5 Processes by Memory Usage"

echo -e "  ${CYAN}$(printf '%-8s %-8s %-8s %s' 'PID' 'MEM%' 'CPU%' 'COMMAND')${RESET}"
divider

if [ "$OS_TYPE" = "Darwin" ]; then
  ps -Ao pid,pmem,pcpu,comm -m | awk 'NR>1 && NR<=6 {printf "  %-8s %-8s %-8s %s\n", $1, $2, $3, $4}'
else
  ps aux --sort=-%mem | awk 'NR>1 && NR<=6 {printf "  %-8s %-8s %-8s %s\n", $2, $4, $3, $11}'
fi

# ─── FAILED LOGIN ATTEMPTS ────────────────────
header "🔐  Security — Failed Login Attempts"

if [ "$OS_TYPE" = "Darwin" ]; then
  FAILED=$(log show --predicate 'eventMessage contains "Failed password"' \
    --style syslog --last 24h 2>/dev/null | grep -c "Failed password" || echo "0")
  echo -e "  ${CYAN}SSH Failed Logins (last 24h):${RESET} ${RED}${FAILED}${RESET}"
elif command -v journalctl &>/dev/null; then
  FAILED=$(journalctl _SYSTEMD_UNIT=sshd.service 2>/dev/null | grep -c "Failed password" || echo "0")
  echo -e "  ${CYAN}SSH Failed Logins:${RESET} ${RED}${FAILED}${RESET}"
elif [ -f /var/log/auth.log ]; then
  FAILED=$(grep -c "Failed password" /var/log/auth.log 2>/dev/null || echo "0")
  echo -e "  ${CYAN}SSH Failed Logins:${RESET} ${RED}${FAILED}${RESET}"
else
  echo -e "  ${YELLOW}Log not accessible (try running with sudo).${RESET}"
fi

# ─── NETWORK STATS ────────────────────────────
header "🌐  Network Stats"

if [ "$OS_TYPE" = "Darwin" ]; then
  TOTAL_CONN=$(netstat -an 2>/dev/null | wc -l | xargs)
  TCP_ESTAB=$(netstat -an 2>/dev/null | grep -c ESTABLISHED || echo "0")
  echo -e "  ${CYAN}Total Connections:${RESET}   $TOTAL_CONN"
  echo -e "  ${CYAN}TCP Established:${RESET}     $TCP_ESTAB"
elif command -v ss &>/dev/null; then
  TOTAL_CONN=$(ss -s | awk '/Total:/{print $2}')
  TCP_ESTAB=$(ss -s  | awk '/TCP:/{print $4}' | tr -d ',')
  echo -e "  ${CYAN}Total Connections:${RESET}   $TOTAL_CONN"
  echo -e "  ${CYAN}TCP Established:${RESET}     $TCP_ESTAB"
fi

echo ""
divider
echo -e "  ${GREEN}${BOLD}✔  Stats collected successfully${RESET}"
divider
echo ""
