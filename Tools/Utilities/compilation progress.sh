#!/bin/bash
# compilation progress.sh

##################################################################
#                                                                #
#                     Kernel Compile Watcher                     #
#             Developed by Sergio Melas 2021-2027                #
#                                                                #
#                  Email: sergiomelas@gmail.com                  #
#                      Released under GPL V2.0                   #
#                                                                #
##################################################################
#
# DESCRIPTION
#   Real-time Linux kernel compilation monitor with zero-I/O 1s
#   telemetry, single-pass object-tree scanning, and an optional
#   active Thermal PI Controller with Positive-Feedback Anti-Windup
#   (External Reset Feedback / AWU).
#
# USAGE
#   ./"compilation progress.sh" [--pid <SP_C>] [--no-pid] [--once]
#     --pid <65..95>  Set thermal PI Setpoint SP in °C (default: 80)
#     --no-pid        Skip sudo prompt and run in read-only monitor mode
#     --once          Print a single telemetry snapshot and exit
#
# THERMAL PI CONTROLLER (POSITIVE-FEEDBACK AWU / EXTERNAL RESET)
#   Classical non-proprietary industrial control-theory formulation
#   (Automatic Reset / External Reset Feedback Anti-Windup):
#     - K. J. Astrom & T. Hagglund, "PID Controllers: Theory, Design,
#       and Tuning", ISA (Positive-Feedback Automatic Reset AWU)
#     - IEEE Control Systems Society standard literature on External
#       Reset Feedback (ERF) anti-windup and ZOH lag discretization
#
#   Block diagram (pure PI, no derivative, bumpless transfer):
#
#                               +---------------+
#                       +------<| 1 / (Ti*s + 1)|<--------------+
#                       | ERF   +---------------+               |
#                       v+                                      |
#     SP (+)            (+)                                     |
#     ---->O---> [ K ] --->O---- OUTNL ----> [SAT 0..100%] -----+---> MV
#         -^
#     PV --+
#
#   Laplace-domain derivation (unsaturated linear regime, MV = OUTNL):
#     TFI(s)   = 1 / (Ti*s + 1)
#     ERF(s)   = TFI(s) * MV(s)
#     OUTNL(s) = K * (SP(s) - PV(s)) + ERF(s)
#     => MV(s) * (1 - 1/(Ti*s + 1)) = K * E(s)
#     => MV(s) / E(s) = K * (1 + 1 / (Ti*s))     [Standard ISA PI]
#
#   Anti-Windup (AWU) mechanism:
#     When OUTNL exceeds [0, 100]%, the saturated output MV feeds back
#     into the first-order lag TFI(s) = 1/(Ti*s + 1). Because TFI(s) has
#     DC gain 1 and finite time constant Ti, ERF tracks MV_sat smoothly
#     and can never wind up beyond the actuator bounds.
#
#   Discrete-time implementation (exact Zero-Order Hold / ZOH lag):
#     a      = exp(-Ts / Ti)
#     ERF(k) = ERF(k-1) * a + MV(k-1) * (1 - a)
#     OUTNL  = K * (SP - PV(k)) + ERF(k)
#     MV(k)  = clamp(OUTNL, 0..100%)
#
#   Bumpless Transfer, Actuation & Safety:
#     - Pure PI (Td = 0) avoids derivative kick/noise on 1°C-quantized
#       CPU thermal sensors (k10temp/coretemp).
#     - Bumpless engagement: pre-transition CPU frequency and PV(0) are
#       sampled BEFORE switching to 'performance' + boost=1; MV(0) is
#       mapped onto [PID_MIN_KHZ .. CPU_MAX_KHZ] and ERF(0) is initialized
#       to clamp(MV(0) - K*(SP - PV(0)), 0..100) so OUTNL(0) == MV(0).
#     - On sudo auth, saves current power profile / boost / scaling_max_freq,
#       switches to 'performance' + boost=1 for full cooling and clock range,
#       and maps MV (0..100%) linearly onto scaling_max_freq.
#     - On exit (q / Ctrl+C / build completion), restores all original
#       power/frequency settings automatically via trap.
#
##################################################################

# --- CONFIGURABLE UPDATE PERIODS (seconds), FAN SCALE & THERMAL PID ---
INTERVAL=1          # Fast 1s telemetry & UI refresh (CPU/RAM/Temp/Fan/Clock — zero disk scan)
SCAN_INTERVAL=30    # Single-pass object-tree scan cadence (90%+ less I/O than 3x find)
FAN_MAX_RPM=5500
ONCE=0
PID_ENABLED=1       # Active thermal PI controller (asks sudo after splash; disable with --no-pid)
PID_SP=80           # Thermal PI Setpoint (SP) in °C (override with --pid <65..95>)
PID_K=1.5           # Proportional gain K (% MV per °C)
PID_TI=10.0         # Integral time Ti (seconds) — exact ZOH lag exp(-Ts/Ti)
PID_TS=1            # Controller scan time Ts (seconds)

while [ $# -gt 0 ]; do
  case "$1" in
    --once)   ONCE=1; PID_ENABLED=0 ;;
    --no-pid) PID_ENABLED=0 ;;
    --pid)
      PID_ENABLED=1
      if [[ "${2:-}" =~ ^[0-9]+$ ]]; then
        PID_SP="$2"
        shift
      fi
      ;;
  esac
  shift
done
[ "$PID_SP" -lt 65 ] && PID_SP=65
[ "$PID_SP" -gt 95 ] && PID_SP=95

# Isolate tracking files per directory to support concurrent builds
DIR_HASH=$(printf '%s' "$PWD" | md5sum | cut -d' ' -f1)
T_START_FILE="/tmp/compile_start_${DIR_HASH}.dat"
CACHE_DIR="${HOME}/.cache"
CACHE_TARGET_FILE="${CACHE_DIR}/kernel_compile_target.dat"

mkdir -p "$CACHE_DIR"

PID_ACTIVE=0
PID_MV="0.0"
PID_MV_INT=0
PID_AWU=0
PID_ERF="0.0"
ORIG_PPD=""
ORIG_PROFILE=""
ORIG_BOOST=""
ORIG_MAX_FREQ=""
PID_LAST_APPLIED_KHZ=0
PID_LAST_TICK=0
PID_LAST_SUDO_KEEPALIVE=0
ORIG_STTY=""

restore_thermal_state() {
  [ "$PID_ACTIVE" -eq 1 ] || return 0
  PID_ACTIVE=0
  if [ -n "$ORIG_PPD" ] && command -v powerprofilesctl >/dev/null 2>&1; then
    powerprofilesctl set "$ORIG_PPD" 2>/dev/null || true
  fi
  sudo -n sh -c '
    if [ -n "$1" ] && [ -w /sys/firmware/acpi/platform_profile ]; then
      printf "%s" "$1" > /sys/firmware/acpi/platform_profile 2>/dev/null || true
    fi
    if [ -n "$2" ]; then
      for b in /sys/devices/system/cpu/cpufreq/boost /sys/devices/system/cpu/cpu*/cpufreq/boost; do
        [ -w "$b" ] && printf "%s" "$2" > "$b" 2>/dev/null || true
      done
    fi
    if [ -n "$3" ]; then
      for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
        [ -w "$f" ] && printf "%s" "$3" > "$f" 2>/dev/null || true
      done
    fi
  ' _ "$ORIG_PROFILE" "$ORIG_BOOST" "$ORIG_MAX_FREQ" 2>/dev/null || true
}

cleanup() {
  restore_thermal_state
  [ -n "$ORIG_STTY" ] && stty "$ORIG_STTY" 2>/dev/null || stty echo 2>/dev/null || true
  rm -f "$T_START_FILE"
  tput cnorm 2>/dev/null || true
}
on_signal() {
  cleanup
  exit 130
}
trap cleanup EXIT
trap on_signal INT TERM

# Colors
NC=$'\033[0m'
BOLD=$'\033[1m'
DIM=$'\033[2m'
RED=$'\033[1;31m'
YELLOW=$'\033[1;33m'
GREEN=$'\033[1;32m'
CYAN=$'\033[1;36m'
BLUE=$'\033[1;34m'
MAGENTA=$'\033[1;35m'
WHITE=$'\033[1;37m'

show_splash() {
  local sp_disp
  sp_disp=$(awk -v sp="$PID_SP" 'BEGIN { printf "%4.1f", sp }')
  tput clear 2>/dev/null || clear
  printf "%s========================================================================================%s\n" "$CYAN" "$NC"
  printf "  %sYOGAFAN%s • %sLINUX KERNEL COMPILATION MONITOR & PID CTRL%s   %s(c) Sergio Melas 2021-2027%s\n" "$CYAN" "$NC" "$WHITE" "$NC" "$DIM" "$NC"
  printf "%s========================================================================================%s\n" "$CYAN" "$NC"
  printf '%s\n' "              ${DIM}. :.:.:.:.              . :${BLUE}.-:-.${DIM}:.${BLUE}:.-:${CYAN}=-=${BLUE}:-::${DIM}.:.${BLUE}::-:: ${DIM}.      ${NC}"
  printf '%s\n' "           ${DIM}:.-:=--:. : ::---.        :.${BLUE}-${CYAN}-${BLUE}=:${DIM}:${BLUE}:=${CYAN}=+==${BLUE}-=:-:--${CYAN}==+=+${BLUE}--${DIM}.${BLUE}--=:${DIM}:.${BLUE}.   ${NC}"
  printf '%s\n' "         ${DIM}.: -:${WHITE}##*${CYAN}=${DIM}-::-..-${WHITE}+%+${BLUE}=${DIM}.    ${BLUE}. ${DIM}:${BLUE}.${CYAN}=${BLUE}:${DIM}: ${BLUE}-${CYAN}=+-${BLUE}: ${DIM}. ${BLUE}:.-.:     ${DIM}.${BLUE}.${CYAN}==+${BLUE}:${DIM}..${BLUE}-${CYAN}-${BLUE}:${DIM}..  ${NC}"
  printf '%s\n' "        ${DIM}.-:::${BLUE}=${WHITE}#${CYAN}+${DIM}=-::   .:=-${BLUE}=${DIM}:-   ..${BLUE}--${CYAN}=${DIM}..${BLUE}-${CYAN}*=${BLUE}-   ${CYAN}+*#*#**=${BLUE}=     ${DIM}:. ${BLUE}.${CYAN}++${BLUE}= ${DIM}:${CYAN}-${BLUE}=.${DIM}: ${NC}"
  printf '%s\n' "       ${DIM}.-:.   . ..${BLUE}. ${DIM}. .   . ${BLUE}.   ${DIM}..${BLUE}:${CYAN}:- ${BLUE}:${CYAN}=+${BLUE}.      -${CYAN}+#+*++-${BLUE}:    ${CYAN}+#=${BLUE}: .${CYAN}=+${BLUE}. :${CYAN}-${BLUE}.${DIM}.${NC}"
  printf '%s\n' "       ${DIM}-    .${WHITE}*+**@%* ${DIM}. :${WHITE}#@*#${DIM}-  ..${BLUE}-${CYAN}-${BLUE}= =${CYAN}+${BLUE}=       .${DIM}.${BLUE}:-${CYAN}#*#*+${BLUE}-${DIM}:.:${BLUE}.${CYAN}#*#*+  ${BLUE}-${CYAN}*${BLUE}- -${CYAN}=${BLUE}:${NC}"
  printf '%s\n' "          ${DIM}. ${WHITE}%%%+${DIM}--${WHITE}*#+  +*${DIM}-=${WHITE}*@${DIM}.  ${BLUE}::${CYAN}= ${BLUE}-${CYAN}+${BLUE}: :${CYAN}==${BLUE}:-::.:.-${CYAN}-*+*==${BLUE}.-.=${CYAN}**+*=+  ${BLUE}.${CYAN}*${BLUE}: ${CYAN}:${BLUE}-${NC}"
  printf '%s\n' "       ${DIM}- : +${WHITE}%@%@ ${DIM}:=${WHITE}%*  #${BLUE}- ${DIM}=${WHITE}@%${DIM}= :${BLUE}:${CYAN}+ ${BLUE}-${CYAN}+${BLUE}= -${CYAN}+#+*+*++=${BLUE}-${DIM}.${BLUE}-${DIM}-+-=${BLUE}:${DIM}:${CYAN}-+*#**=${BLUE}=:   :${CYAN}*${BLUE}:${DIM}.${CYAN}-${NC}"
  printf '%s\n' "      ${DIM}..${BLUE}.  ${DIM}:${WHITE}@%@%*${DIM}:${WHITE}*=${DIM}+${YELLOW}=*=${DIM}=:${WHITE}*#@${DIM}:  ${CYAN}=${BLUE}: ${CYAN}=+ ${BLUE}.${CYAN}+*+*+*+*+=${DIM}:${WHITE}+${YELLOW}*#*#*#=${DIM}-${CYAN}-*+*-${BLUE}-      ${CYAN}=+ ${BLUE}-${NC}"
  printf '%s\n' "      ${DIM}.: .  ${WHITE}*@%#${DIM}:+${YELLOW}+##%#%##${DIM}-+${WHITE}# ${DIM}.:${CYAN}=${DIM}:${BLUE}.${CYAN}*${BLUE}: -${CYAN}*=+${BLUE}-=${CYAN}=++${BLUE}=${DIM}-${YELLOW}%#%*#*##%*${DIM}-${NC}${WHITE}┌─────────────┐${NC}"
  printf '%s\n' "      ${DIM}. . . .${WHITE}+@#+${DIM}:--=${YELLOW}-+${DIM}--:${WHITE}*#${DIM}: : ${BLUE}- -${CYAN}+${BLUE}:     ${DIM}..${BLUE}:.: ${YELLOW}%*#*#*#*#**+${NC}${WHITE}│${CYAN}  PID  LOOP  ${WHITE}│${NC}"
  printf '%s\n' "    ${DIM}.: . . : =${WHITE}%@%@**${DIM}=+=+${WHITE}+@%@${DIM}. . . ${BLUE}:${CYAN}*${BLUE}.    ${DIM}:${BLUE}:-${CYAN}-+=${DIM}:${YELLOW}#%*#*#*#*#**${NC}${WHITE}├─────────────┤${NC}"
  printf '%s\n' "   ${DIM}.. . . . :${WHITE}#@%@%@%@#%%@%@%# ${DIM}. . ${BLUE}:${CYAN}+${BLUE}-   ::${CYAN}++*+#${BLUE}:${DIM}-${YELLOW}*#*#*#*#+*${DIM}.${NC}${WHITE}│${GREEN}   ${sp_disp} °C   ${WHITE}│${NC}"
  printf '%s\n' "  ${DIM}:: . .   :${WHITE}#@%@%@%@%@%@%@%@%#     ${CYAN}+=  +=**#*#=+${DIM}.-=${YELLOW}*+#**=${RED}=${DIM}:${BLUE}:${NC}${WHITE}│             │${NC}"
  printf '%s\n' " ${DIM}.. .      ${WHITE}*@%@%@%@%@%@%@%@%@%${DIM}-    ${BLUE}.${CYAN}*${BLUE}: .${CYAN}*+*+*${BLUE}:-.-${CYAN}-=${BLUE}-${DIM}-:::${BLUE}-${CYAN}-*=${NC}${WHITE}│${YELLOW} SP   ${sp_disp}°C ${WHITE}│${NC}"
  printf '%s\n' "${DIM}.: .      -${WHITE}@%@%@%@%@%@%@%@%@%@+     ${BLUE}-${CYAN}*${BLUE}: :${CYAN}#*#${BLUE}.${DIM}:.${BLUE}:${CYAN}-**#+=${BLUE}.=${CYAN}+#*#${NC}${WHITE}│${GREEN} PV   ${sp_disp}°C ${WHITE}│${NC}"
  printf '%s\n' "        ${DIM}. ${WHITE}*%@%@%@%@%@%@%@%@%@%*   ${DIM}.  ${BLUE}:${CYAN}*${BLUE}: .${CYAN}+${BLUE}:   .${CYAN}=+*+#${BLUE}:- -${CYAN}-++${NC}${WHITE}│${BLUE} MV   45.0%  ${WHITE}│${NC}"
  printf '%s\n' "          ${WHITE}+@%@%@%@%@%@%@%@%@%@${DIM}-  ${BLUE}::${CYAN}=${BLUE}-${DIM}.${BLUE}.${CYAN}*=${DIM}:     ${BLUE}-${CYAN}-*+***${BLUE}.${DIM}: ${BLUE}:-${CYAN}+${NC}${WHITE}│             │${NC}"
  printf '%s\n' "          ${DIM}:${WHITE}%@%@%@%@%@%@%@%@%@=    ${DIM}.${BLUE}.-${CYAN}-${DIM}: ${BLUE}-${CYAN}==${BLUE}.   .${CYAN}==*+***    ${BLUE}.${NC}${WHITE}│${GREEN} AUTO  ${YELLOW}[AWU] ${WHITE}│${NC}"
  printf '%s\n' "           ${DIM}=${WHITE}%@%@%@%@%@%@%@%%${BLUE}-      ${DIM}:.${BLUE}-${CYAN}-${BLUE}=${DIM}.:${BLUE}:${CYAN}+==${BLUE}:${DIM}. ${BLUE}:.--=${CYAN}=${BLUE}:    ${NC}${WHITE}├─────────────┤${NC}"
  printf '%s\n' "      ${DIM}.:-.. .${BLUE}-${WHITE}**%#%#%##+*${CYAN}=${DIM}=:${RED}=${YELLOW}+*${DIM}-=   . :${BLUE}.-::${DIM}.${BLUE}::${CYAN}=-=-${BLUE}-::.::--${CYAN}=-${NC}${WHITE}│${DIM} [●] [●] ${YELLOW}◄ ► ${WHITE}│${NC}"
  printf '%s\n' "     ${DIM}+${YELLOW}***%**=${DIM}-:-.:.:..:=${RED}-${YELLOW}++%#%#${WHITE}*${DIM}==     :.${BLUE}-:=:-${DIM}.:${BLUE}.-:=${CYAN}-=-=${BLUE}--::${NC}${WHITE}└─────────────┘${NC}"
  printf "%s----------------------------------------------------------------------------------------%s\n" "$BLUE" "$NC"
  printf "  %s>>> Scanning kernel build tree & calibrating telemetry... please wait <<<%s\n" "$YELLOW" "$NC"
  printf "%s========================================================================================%s\n" "$CYAN" "$NC"
}

# --- DETECT REAL BUILD START REFERENCE ---
NOW_INIT=$(date +%s)
printf '%s\n' "$NOW_INIT" > "$T_START_FILE"

# If include/config/auto.conf was refreshed within the last 6 hours, use it as
# the exact build-start timestamp (works for both clean builds and rebuilds,
# even if this monitor is launched mid-build).
BUILD_REF="$T_START_FILE"
T_START="$NOW_INIT"
if [ -f "include/config/auto.conf" ]; then
  AUTO_MTIME=$(stat -c '%Y' "include/config/auto.conf" 2>/dev/null || echo 0)
  if [ "$AUTO_MTIME" -gt 0 ] && [ $(( NOW_INIT - AUTO_MTIME )) -lt 21600 ]; then
    BUILD_REF="include/config/auto.conf"
    T_START="$AUTO_MTIME"
  fi
fi

count_all_objects() {
  find . \
    -path ./debian -prune -o \
    -path ./Documentation -prune -o \
    -path ./tools -prune -o \
    -path ./scripts -prune -o \
    -path ./samples -prune -o \
    -type f -name "*.o" -print 2>/dev/null | wc -l
}

# Single-pass tree scan: computes DONE_O, RECENT_1M, and active LAST_DIR in ONE find
scan_build_objects() {
  local now=$1
  local res
  res=$(find . \
    -path ./debian -prune -o \
    -path ./Documentation -prune -o \
    -path ./tools -prune -o \
    -path ./scripts -prune -o \
    -path ./samples -prune -o \
    -type f -name "*.o" -newer "$BUILD_REF" -printf '%T@ %h\n' 2>/dev/null \
    | awk -v now="$now" '
      {
        t = int($1); d = $2; total++
        if (now - t <= 60) recent++
        if (now - t <= 120) {
          c[d]++
          if (c[d] > best_c) { best_c = c[d]; best_d = d }
        }
      }
      END {
        if (best_d == "") best_d = "."
        printf "%d %d %s\n", total+0, recent+0, best_d
      }')
  read -r DONE_O RECENT_1M LAST_DIR <<< "$res"
  [ -z "$DONE_O" ] && DONE_O=0
  [ -z "$RECENT_1M" ] && RECENT_1M=0
  [ -z "$LAST_DIR" ] && LAST_DIR="."
}

estimate_target() {
  local total_existing=$1 cfg_enabled est saved=0
  if [ -f "$CACHE_TARGET_FILE" ]; then
    saved=$(cat "$CACHE_TARGET_FILE" 2>/dev/null || echo 0)
    [[ ! "$saved" =~ ^[0-9]+$ ]] && saved=0
  fi
  if [ -f .config ]; then
    cfg_enabled=$(grep -cE '=(y|m)$' .config 2>/dev/null || echo 0)
    # Empirically ~3.15 object files per enabled =y/=m option on x86_64
    est=$(( cfg_enabled * 315 / 100 ))
    [ "$est" -lt 2000 ] && est=2000
  else
    est=10000
  fi

  # Prefer saved ground-truth target if it matches this .config scale (within 0.65x..1.40x)
  if [ "$saved" -ge $(( est * 65 / 100 )) ] && [ "$saved" -le $(( est * 140 / 100 )) ]; then
    echo "$saved"
  # Only trust total_existing as a full-tree rebuild target if it is near/above .config estimate
  elif [ "$total_existing" -ge $(( est * 85 / 100 )) ]; then
    echo "$total_existing"
  else
    echo "$est"
  fi
}

read_cpu_max_khz() {
  local max_f=0 f val
  # Prefer cpuinfo_max_freq (reflects live boost=0/1 ceiling: e.g. 1.90 GHz vs 4.51 GHz)
  for f in /sys/devices/system/cpu/cpu*/cpufreq/cpuinfo_max_freq; do
    [ -r "$f" ] || continue
    val=$(cat "$f" 2>/dev/null)
    if [[ "$val" =~ ^[0-9]+$ ]] && [ "$val" -gt "$max_f" ]; then
      max_f=$val
    fi
  done
  if [ "$max_f" -eq 0 ]; then
    for f in /sys/devices/system/cpu/cpu*/cpufreq/amd_pstate_max_freq \
             /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
      [ -r "$f" ] || continue
      val=$(cat "$f" 2>/dev/null)
      if [[ "$val" =~ ^[0-9]+$ ]] && [ "$val" -gt "$max_f" ]; then
        max_f=$val
      fi
    done
  fi
  echo "$max_f"
}

read_cpu_freq_khz() {
  local freqs
  freqs=$(cat /sys/devices/system/cpu/cpu*/cpufreq/scaling_cur_freq 2>/dev/null)
  if [ -n "$freqs" ]; then
    printf '%s\n' "$freqs" | awk '{sum+=$1; n++} END {if (n>0) printf "%d", sum/n; else print 0}'
  else
    echo 0
  fi
}

read_power_profile() {
  local prof=""
  if [ -r /sys/firmware/acpi/platform_profile ]; then
    prof=$(cat /sys/firmware/acpi/platform_profile 2>/dev/null)
  elif [ -r /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference ]; then
    prof=$(cat /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference 2>/dev/null)
  elif command -v powerprofilesctl >/dev/null 2>&1; then
    prof=$(powerprofilesctl get 2>/dev/null)
  fi
  [ -n "$prof" ] && echo "$prof" || echo "N/A"
}

read_cpu_min_khz() {
  local val=0
  if [ -r /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_min_freq ]; then
    val=$(cat /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_min_freq 2>/dev/null || echo 0)
  fi
  [[ ! "$val" =~ ^[0-9]+$ ]] && val=0
  [ "$val" -lt 1200000 ] && val=1200000
  echo "$val"
}

apply_cpu_max_khz() {
  local target_khz=$1
  sudo -n sh -c '
    for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
      [ -w "$f" ] && printf "%s" "$1" > "$f" 2>/dev/null || true
    done
  ' _ "$target_khz" 2>/dev/null || true
}

init_thermal_pid() {
  [ "$PID_ENABLED" -eq 1 ] || return 0
  [ "$CPU_MAX_KHZ" -gt 0 ] || return 0

  tput cnorm 2>/dev/null || true
  printf "\n  %s[Thermal PID]%s SP: %s%d°C%s — Authenticate to enable active PID + Performance profile (or Ctrl+C / skip for read-only):\n" \
    "$CYAN" "$NC" "$WHITE" "$PID_SP" "$NC"
  if sudo -v; then
    if command -v powerprofilesctl >/dev/null 2>&1; then
      ORIG_PPD=$(powerprofilesctl get 2>/dev/null || true)
    fi
    ORIG_PROFILE=$(cat /sys/firmware/acpi/platform_profile 2>/dev/null || true)
    if [ -r /sys/devices/system/cpu/cpufreq/boost ]; then
      ORIG_BOOST=$(cat /sys/devices/system/cpu/cpufreq/boost 2>/dev/null || true)
    elif [ -r /sys/devices/system/cpu/cpu0/cpufreq/boost ]; then
      ORIG_BOOST=$(cat /sys/devices/system/cpu/cpu0/cpufreq/boost 2>/dev/null || true)
    fi
    ORIG_MAX_FREQ=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq 2>/dev/null || true)

    PID_MIN_KHZ=$(read_cpu_min_khz)
    PID_MAX_KHZ=$CPU_MAX_KHZ
    [ "$PID_MIN_KHZ" -gt "$PID_MAX_KHZ" ] && PID_MIN_KHZ=$PID_MAX_KHZ

    # Sample pre-transition CPU frequency & PV BEFORE unlocking performance/boost
    # so engagement is truly bumpless (no 4.5 GHz spike on startup)
    local cur_khz pv0
    cur_khz=$(read_cpu_freq_khz)
    pv0=$(read_cpu_temp_f)
    if [ "$PID_MAX_KHZ" -gt "$PID_MIN_KHZ" ] && [ "$cur_khz" -gt "$PID_MIN_KHZ" ]; then
      PID_MV=$(awk -v c="$cur_khz" -v lo="$PID_MIN_KHZ" -v hi="$PID_MAX_KHZ" '
        BEGIN {
          mv = (c - lo) * 100.0 / (hi - lo)
          if (mv < 0.0) mv = 0.0
          if (mv > 100.0) mv = 100.0
          printf "%.4f", mv
        }')
    else
      PID_MV="20.0000"
    fi
    PID_MV_INT=$(awk -v mv="$PID_MV" 'BEGIN { printf "%d", int(mv + 0.5) }')
    # Exact mathematical bumpless transfer: OUTNL(0) = K*(SP - PV(0)) + ERF(0) == MV(0)
    PID_ERF=$(awk -v mv0="$PID_MV" -v k="$PID_K" -v sp="$PID_SP" -v pv0="$pv0" '
      BEGIN {
        erf0 = mv0 - k * (sp - pv0)
        if (erf0 < 0.0) erf0 = 0.0
        if (erf0 > 100.0) erf0 = 100.0
        printf "%.4f", erf0
      }')
    PID_AWU=0
    PID_CUR_LIMIT_KHZ=$(awk -v lo="$PID_MIN_KHZ" -v hi="$PID_MAX_KHZ" -v mv="$PID_MV" \
      'BEGIN { printf "%d", int(lo + (hi - lo) * mv / 100.0 + 0.5) }')

    # Switch to performance profile + boost=1 for max fan cooling & full clock envelope,
    # then re-read live cpuinfo_max_freq (now unlocked to full boost max) and clamp immediately
    if command -v powerprofilesctl >/dev/null 2>&1; then
      powerprofilesctl set performance 2>/dev/null || true
    fi
    sudo -n sh -c '
      if [ -w /sys/firmware/acpi/platform_profile ]; then
        printf "performance" > /sys/firmware/acpi/platform_profile 2>/dev/null || true
      fi
      for b in /sys/devices/system/cpu/cpufreq/boost /sys/devices/system/cpu/cpu*/cpufreq/boost; do
        [ -w "$b" ] && printf "1" > "$b" 2>/dev/null || true
      done
      for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_max_freq; do
        [ -w "$f" ] && printf "%s" "$1" > "$f" 2>/dev/null || true
      done
    ' _ "$cur_khz" 2>/dev/null || true
    sleep 0.15
    CPU_MAX_KHZ=$(read_cpu_max_khz)
    CPU_MAX_GHZ=$(awk -v k="$CPU_MAX_KHZ" 'BEGIN { if (k > 0) printf "%.2f", k/1000000; else print "N/A" }')
    PID_MAX_KHZ=$CPU_MAX_KHZ
    [ "$PID_MIN_KHZ" -gt "$PID_MAX_KHZ" ] && PID_MIN_KHZ=$PID_MAX_KHZ
    if [ "$PID_MAX_KHZ" -gt "$PID_MIN_KHZ" ] && [ "$cur_khz" -gt "$PID_MIN_KHZ" ]; then
      PID_MV=$(awk -v c="$cur_khz" -v lo="$PID_MIN_KHZ" -v hi="$PID_MAX_KHZ" '
        BEGIN {
          mv = (c - lo) * 100.0 / (hi - lo)
          if (mv < 0.0) mv = 0.0
          if (mv > 100.0) mv = 100.0
          printf "%.4f", mv
        }')
    else
      PID_MV="20.0000"
    fi
    PID_MV_INT=$(awk -v mv="$PID_MV" 'BEGIN { printf "%d", int(mv + 0.5) }')
    PID_ERF=$(awk -v mv0="$PID_MV" -v k="$PID_K" -v sp="$PID_SP" -v pv0="$pv0" '
      BEGIN {
        erf0 = mv0 - k * (sp - pv0)
        if (erf0 < 0.0) erf0 = 0.0
        if (erf0 > 100.0) erf0 = 100.0
        printf "%.4f", erf0
      }')
    PID_CUR_LIMIT_KHZ=$(awk -v lo="$PID_MIN_KHZ" -v hi="$PID_MAX_KHZ" -v mv="$PID_MV" \
      'BEGIN { printf "%d", int(lo + (hi - lo) * mv / 100.0 + 0.5) }')
    apply_cpu_max_khz "$PID_CUR_LIMIT_KHZ"

    PID_LAST_APPLIED_KHZ=$PID_CUR_LIMIT_KHZ
    PID_LAST_TICK=$(date +%s)
    PID_LAST_SUDO_KEEPALIVE=$PID_LAST_TICK
    PID_ACTIVE=1
  else
    printf "  %s[Thermal PID]%s Skipped — running in read-only monitor mode.\n" "$YELLOW" "$NC"
    sleep 1
  fi
  tput civis 2>/dev/null || true
}

step_thermal_pid() {
  local now=$1 pv=$2 res new_mv new_mv_int new_erf new_awu new_khz diff
  [ "$PID_ACTIVE" -eq 1 ] || return 0
  awk -v p="$pv" 'BEGIN { exit !(p > 0.0) }' || return 0

  # Keep sudo credential fresh during long builds so cleanup() always restores cleanly
  if [ $(( now - PID_LAST_SUDO_KEEPALIVE )) -ge 60 ]; then
    sudo -n -v 2>/dev/null || true
    PID_LAST_SUDO_KEEPALIVE=$now
  fi

  [ $(( now - PID_LAST_TICK )) -ge "$PID_TS" ] || return 0
  PID_LAST_TICK=$now

  # Positive-feedback AWU PI controller (External Reset Feedback, pure PI, no derivative):
  #   Exact ZOH lag: ERF = ERF * exp(-Ts/Ti) + MV_prev * (1 - exp(-Ts/Ti))
  #   OUTNL = K * (SP - PV) + ERF
  #   MV    = saturation(OUTNL, 0..100%)
  res=$(awk -v sp="$PID_SP" -v pv="$pv" \
            -v k="$PID_K" -v ti="$PID_TI" -v ts="$PID_TS" \
            -v mv_prev="$PID_MV" -v erf_prev="$PID_ERF" '
    BEGIN {
      if (ti > 0) {
        a = exp(-ts / ti)
        erf = erf_prev * a + mv_prev * (1.0 - a)
      } else {
        erf = mv_prev
      }

      outnl = k * (sp - pv) + erf

      awu = 0
      if (outnl > 100.0) {
        mv = 100.0; awu = 1
      } else if (outnl < 0.0) {
        mv = 0.0; awu = 1
      } else {
        mv = outnl
      }
      printf "%.4f %d %.4f %d\n", mv, int(mv + 0.5), erf, awu
    }')
  read -r new_mv new_mv_int new_erf new_awu <<< "$res"
  PID_MV=$new_mv
  PID_MV_INT=$new_mv_int
  PID_ERF=$new_erf
  PID_AWU=$new_awu

  new_khz=$(awk -v lo="$PID_MIN_KHZ" -v hi="$PID_MAX_KHZ" -v mv="$PID_MV" \
    'BEGIN { printf "%d", int(lo + (hi - lo) * mv / 100.0 + 0.5) }')
  [ "$new_khz" -lt "$PID_MIN_KHZ" ] && new_khz=$PID_MIN_KHZ
  [ "$new_khz" -gt "$PID_MAX_KHZ" ] && new_khz=$PID_MAX_KHZ
  PID_CUR_LIMIT_KHZ=$new_khz

  diff=$(( PID_CUR_LIMIT_KHZ - PID_LAST_APPLIED_KHZ ))
  [ "$diff" -lt 0 ] && diff=$(( -diff ))
  if [ "$diff" -ge 25000 ] || [ "$PID_CUR_LIMIT_KHZ" -eq "$PID_MIN_KHZ" ] || [ "$PID_CUR_LIMIT_KHZ" -eq "$PID_MAX_KHZ" ]; then
    apply_cpu_max_khz "$PID_CUR_LIMIT_KHZ"
    PID_LAST_APPLIED_KHZ=$PID_CUR_LIMIT_KHZ
  fi
}

read_cpu_temp_milli() {
  local hw name t
  for hw in /sys/class/hwmon/hwmon*; do
    [ -r "$hw/name" ] || continue
    name=$(cat "$hw/name" 2>/dev/null)
    case "$name" in
      k10temp|zenpower|coretemp)
        if [ -r "$hw/temp1_input" ]; then
          t=$(cat "$hw/temp1_input" 2>/dev/null)
          if [[ "$t" =~ ^[0-9]+$ ]] && [ "$t" -gt 0 ]; then
            echo "$t"
            return
          fi
        fi
        ;;
    esac
  done
  if [ -r /sys/class/thermal/thermal_zone0/temp ]; then
    t=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null)
    if [[ "$t" =~ ^[0-9]+$ ]] && [ "$t" -gt 0 ]; then
      echo "$t"
      return
    fi
  fi
  echo 0
}

read_cpu_temp_f() {
  local m
  m=$(read_cpu_temp_milli)
  awk -v m="$m" 'BEGIN { printf "%.1f", m / 1000.0 }'
}

# Read fan speeds: prefers yogafan hwmon, falls back to any hwmon fan*_input
# Populates FAN_SOURCE and arrays FAN_RPMS=()
read_fans() {
  local hw name f val chosen_hw="" chosen_name=""
  FAN_SOURCE=""
  FAN_RPMS=()

  # 1. Prefer yogafan (king of the show!)
  for hw in /sys/class/hwmon/hwmon*; do
    [ -r "$hw/name" ] || continue
    name=$(cat "$hw/name" 2>/dev/null)
    if [ "$name" = "yogafan" ]; then
      chosen_hw="$hw"
      chosen_name="yogafan"
      break
    fi
  done

  # 2. Fallback to any other hwmon exposing fan*_input
  if [ -z "$chosen_hw" ]; then
    for hw in /sys/class/hwmon/hwmon*; do
      for f in "$hw"/fan*_input; do
        if [ -r "$f" ]; then
          chosen_hw="$hw"
          chosen_name=$(cat "$hw/name" 2>/dev/null || basename "$hw")
          break 2
        fi
      done
    done
  fi

  [ -z "$chosen_hw" ] && return

  FAN_SOURCE="$chosen_name"
  for f in "$chosen_hw"/fan*_input; do
    [ -r "$f" ] || continue
    val=$(cat "$f" 2>/dev/null)
    [[ "$val" =~ ^[0-9]+$ ]] && FAN_RPMS+=("$val")
  done
}

gen_bar() {
  local p=$1 width=$2 filled empty bf="" be="" i
  [ "$p" -lt 0 ] && p=0
  [ "$p" -gt 100 ] && p=100
  filled=$(( p * width / 100 ))
  empty=$(( width - filled ))
  for ((i = 0; i < filled; i++)); do bf+="■"; done
  for ((i = 0; i < empty; i++)); do be+="-"; done
  printf '%s%s' "$bf" "$be"
}

tput civis 2>/dev/null || true

# Show Tux + Yogafan ASCII splash immediately while scanning the build tree
if [ "$ONCE" -eq 0 ]; then
  show_splash
fi

read_kernel_info() {
  local v="" p="" s="" e="" lv="" rust="OFF" cc="N/A" lto=""
  if [ -r Makefile ]; then
    v=$(awk -F'=' '/^VERSION[[:space:]]*=/ {gsub(/[[:space:]]/, "", $2); print $2; exit}' Makefile)
    p=$(awk -F'=' '/^PATCHLEVEL[[:space:]]*=/ {gsub(/[[:space:]]/, "", $2); print $2; exit}' Makefile)
    s=$(awk -F'=' '/^SUBLEVEL[[:space:]]*=/ {gsub(/[[:space:]]/, "", $2); print $2; exit}' Makefile)
    e=$(awk -F'=' '/^EXTRAVERSION[[:space:]]*=/ {gsub(/[[:space:]]/, "", $2); print $2; exit}' Makefile)
  fi
  if [ -r .config ]; then
    lv=$(awk -F'=' '/^CONFIG_LOCALVERSION=/ {gsub(/"/, "", $2); print $2; exit}' .config)
    grep -q '^CONFIG_RUST=y$' .config 2>/dev/null && rust="ON"
    if grep -q '^CONFIG_CC_IS_CLANG=y$' .config 2>/dev/null; then
      cc="Clang"
    elif grep -q '^CONFIG_CC_IS_GCC=y$' .config 2>/dev/null; then
      cc="GCC"
    fi
    if grep -q '^CONFIG_LTO_CLANG_THIN=y$' .config 2>/dev/null; then
      lto="ThinLTO"
    elif grep -q '^CONFIG_LTO_CLANG_FULL=y$' .config 2>/dev/null; then
      lto="FullLTO"
    fi
  fi
  if [ -n "$v" ] && [ -n "$p" ]; then
    if [ -n "$s" ] && [ "$s" != "0" ]; then
      KERNEL_VER="${v}.${p}.${s}${e}${lv}"
    else
      KERNEL_VER="${v}.${p}.0${e}${lv}"
    fi
  else
    KERNEL_VER="unknown"
  fi
  KERNEL_CC="${cc}${lto:+ (${lto})}"
  KERNEL_RUST="$rust"
}

TOTAL_EXISTING=$(count_all_objects)
BASE_TARGET=$(estimate_target "$TOTAL_EXISTING")
read_kernel_info
DONE_O=0
RECENT_1M=0
LAST_DIR="."
IS_PACKAGING=0
NEW_DEBS=""
PEAK_TEMP_MILLI=0
PEAK_TEMP=0
PEAK_TEMP_F="0.0"
LAST_PKG_DU_TIME=0
PKG_SIZE="compressing..."
scan_build_objects "$NOW_INIT"
LAST_DONE=$DONE_O
LAST_TIME=$NOW_INIT
LAST_SCAN_TIME=$NOW_INIT
SMOOTHED_SPEED=$RECENT_1M
CORE_COUNT=$(nproc 2>/dev/null || echo 1)
[ "$CORE_COUNT" -le 0 ] && CORE_COUNT=1
CPU_MAX_KHZ=$(read_cpu_max_khz)
CPU_MAX_GHZ=$(awk -v k="$CPU_MAX_KHZ" 'BEGIN { if (k > 0) printf "%.2f", k/1000000; else print "N/A" }')
PID_MIN_GHZ=$(awk -v k="$(read_cpu_min_khz)" 'BEGIN { if (k > 0) printf "%.2f", k/1000000; else print "N/A" }')

if [ "$ONCE" -eq 0 ] && [ "$PID_ENABLED" -eq 1 ]; then
  init_thermal_pid
fi

if [ "$ONCE" -eq 0 ] && [ -t 0 ]; then
  ORIG_STTY=$(stty -g 2>/dev/null || true)
  stty -echo 2>/dev/null || true
fi

[ "$ONCE" -eq 0 ] && { tput clear 2>/dev/null || clear; }

while true; do
  NOW=$(date +%s)

  # Run disk checks only every SCAN_INTERVAL seconds (or on --once) so the 1s loop is zero-I/O
  if [ $(( NOW - LAST_SCAN_TIME )) -ge "$SCAN_INTERVAL" ] || [ "$ONCE" -eq 1 ]; then
    scan_build_objects "$NOW"
    NEW_DEBS=$(find .. -maxdepth 1 -type f -name "linux-image-*.deb" -newer "$BUILD_REF" 2>/dev/null)
    IS_PACKAGING=0
    if [ -d "debian" ] && [ -n "$(find debian -maxdepth 2 -newer "$BUILD_REF" \( -name 'linux-image-*' -o -name 'tmp' \) -print -quit 2>/dev/null)" ]; then
      IS_PACKAGING=1
    fi
    LAST_SCAN_TIME=$NOW
  fi

  # 1. CHECK FOR NEW .DEB COMPLETION (strictly newer than BUILD_REF)
  if [ -n "$NEW_DEBS" ]; then
    FINAL_TOTAL=$(count_all_objects)
    if [ "$FINAL_TOTAL" -ge 1000 ]; then
      printf '%s\n' "$FINAL_TOTAL" > "$CACHE_TARGET_FILE"
    fi
    ELAPSED=$(( NOW - T_START ))
    ELAPSED_STR=$(printf '%dh %dm %ds' $((ELAPSED / 3600)) $(((ELAPSED % 3600) / 60)) $((ELAPSED % 60)))
    if [ "$ONCE" -eq 0 ]; then
      printf '\a'
      if command -v notify-send >/dev/null 2>&1; then
        notify-send -i utilities-terminal "Kernel Build Complete" \
          "${KERNEL_VER} finished in ${ELAPSED_STR}" 2>/dev/null || true
      fi
    fi
    clear
    echo "========================================================================================"
    echo "                            LINUX KERNEL COMPILATION MONITOR                            "
    echo "                               (c) Sergio Melas 2021-2027                               "
    echo "========================================================================================"
    printf "%s--- ALL DEB PACKAGES CREATED! ---%s\n" "$GREEN" "$NC"
    printf "Kernel Target: %s | CC: %s | Rust: %s\n" "$KERNEL_VER" "$KERNEL_CC" "$KERNEL_RUST"
    printf "Compiled Objects: %d (Tree total: %d) | Total Time: %s | Peak Temp: %s°C\n" \
      "$DONE_O" "$FINAL_TOTAL" "$ELAPSED_STR" "$PEAK_TEMP_F"
    echo "Files:"
    find .. -maxdepth 1 -type f -name "*.deb" -newer "$BUILD_REF" -exec du -h {} + 2>/dev/null \
      | sort -k2 \
      | awk '{f=$2; sub(/^.*\//, "", f); printf "  - %-55s (%s)\n", f, $1}'
    echo "========================================================================================"
    exit 0
  fi

  # 2. TELEMETRY & SYSTEM STATS
  LOAD_AVG=$(awk '{print $1}' /proc/loadavg)
  CPU_LOAD_PCT=$(awk -v l="$LOAD_AVG" -v c="$CORE_COUNT" 'BEGIN { pct = int((l / c) * 100); if (pct > 100) pct = 100; if (pct < 0) pct = 0; print pct }')
  LIVE_MAX_KHZ=$(read_cpu_max_khz)
  if [ "$LIVE_MAX_KHZ" -gt 0 ] && [ "$LIVE_MAX_KHZ" -ne "$CPU_MAX_KHZ" ]; then
    CPU_MAX_KHZ=$LIVE_MAX_KHZ
    CPU_MAX_GHZ=$(awk -v k="$CPU_MAX_KHZ" 'BEGIN { printf "%.2f", k/1000000 }')
    PID_MAX_KHZ=$CPU_MAX_KHZ
    [ "$PID_MIN_KHZ" -gt "$PID_MAX_KHZ" ] && PID_MIN_KHZ=$PID_MAX_KHZ
  fi
  CPU_CUR_KHZ=$(read_cpu_freq_khz)
  CPU_CUR_GHZ=$(awk -v k="$CPU_CUR_KHZ" 'BEGIN { if (k > 0) printf "%.2f", k/1000000; else print "N/A" }')
  if [ "$CPU_MAX_KHZ" -gt 0 ] && [ "$CPU_CUR_KHZ" -gt 0 ]; then
    CPU_FREQ_PCT=$(( CPU_CUR_KHZ * 100 / CPU_MAX_KHZ ))
    [ "$CPU_FREQ_PCT" -gt 100 ] && CPU_FREQ_PCT=100
  else
    CPU_FREQ_PCT=0
  fi
  POWER_PROFILE=$(read_power_profile)

  read -r RAM_TOTAL RAM_USED <<< "$(free -m | awk '/Mem:/ {print $2, $3}')"
  [ -z "$RAM_TOTAL" ] || [ "$RAM_TOTAL" -eq 0 ] && RAM_TOTAL=1
  [ -z "$RAM_USED" ] && RAM_USED=0
  RAM_PCT=$(( RAM_USED * 100 / RAM_TOTAL ))

  CPU_TEMP_MILLI=$(read_cpu_temp_milli)
  CPU_TEMP=$(( (CPU_TEMP_MILLI + 500) / 1000 ))
  CPU_TEMP_F=$(awk -v m="$CPU_TEMP_MILLI" 'BEGIN { printf "%.1f", m / 1000.0 }')
  if [ "$CPU_TEMP_MILLI" -gt "$PEAK_TEMP_MILLI" ]; then
    PEAK_TEMP_MILLI=$CPU_TEMP_MILLI
    PEAK_TEMP=$CPU_TEMP
    PEAK_TEMP_F=$CPU_TEMP_F
  fi
  step_thermal_pid "$NOW" "$CPU_TEMP_F"
  TEMP_PCT=$CPU_TEMP
  [ "$TEMP_PCT" -gt 100 ] && TEMP_PCT=100

  read_fans

  if [ "$CPU_TEMP" -ge 85 ]; then TEMP_COLOR="$RED"
  elif [ "$CPU_TEMP" -ge 75 ]; then TEMP_COLOR="$YELLOW"
  else TEMP_COLOR="$GREEN"; fi

  if [ "$PEAK_TEMP" -ge 95 ]; then PEAK_COLOR="$RED"
  elif [ "$PEAK_TEMP" -ge 85 ]; then PEAK_COLOR="$YELLOW"
  else PEAK_COLOR="$DIM"; fi

  case "$POWER_PROFILE" in
    performance) PROF_COLOR="$RED" ;;
    balanced|balance_performance|balance_power) PROF_COLOR="$CYAN" ;;
    low-power|power-saver|power|quiet) PROF_COLOR="$GREEN" ;;
    *) PROF_COLOR="$DIM" ;;
  esac

  if [ "$RAM_PCT" -ge 90 ]; then RAM_COLOR="$RED"
  elif [ "$RAM_PCT" -ge 80 ]; then RAM_COLOR="$YELLOW"
  else RAM_COLOR="$GREEN"; fi

  if [ "$CPU_FREQ_PCT" -ge 85 ]; then FREQ_COLOR="$RED"
  elif [ "$CPU_FREQ_PCT" -ge 60 ]; then FREQ_COLOR="$YELLOW"
  else FREQ_COLOR="$GREEN"; fi

  if [ "$CPU_LOAD_PCT" -ge 90 ]; then LOAD_COLOR="$RED"
  elif [ "$CPU_LOAD_PCT" -ge 75 ]; then LOAD_COLOR="$YELLOW"
  else LOAD_COLOR="$GREEN"; fi

  # 3. REAL VELOCITY (updates on each object scan)
  ELAPSED_INT=$(( NOW - LAST_TIME ))
  if [ "$LAST_SCAN_TIME" -eq "$NOW" ] && [ "$ELAPSED_INT" -ge 5 ]; then
    FILES_DIFF=$(( DONE_O - LAST_DONE ))
    [ "$FILES_DIFF" -lt 0 ] && FILES_DIFF=0
    RAW_SPEED=$(( (FILES_DIFF * 60) / ELAPSED_INT ))
    [ "$RAW_SPEED" -eq 0 ] && [ "$RECENT_1M" -gt 0 ] && RAW_SPEED=$RECENT_1M
    if [ "$SMOOTHED_SPEED" -eq 0 ]; then
      SMOOTHED_SPEED=$RAW_SPEED
    else
      SMOOTHED_SPEED=$(( (RAW_SPEED * 3 + SMOOTHED_SPEED * 7) / 10 ))
    fi
    LAST_DONE=$DONE_O
    LAST_TIME=$NOW
  elif [ "$SMOOTHED_SPEED" -eq 0 ] && [ "$RECENT_1M" -gt 0 ]; then
    SMOOTHED_SPEED=$RECENT_1M
  fi

  # 4. PROGRESS & TARGET
  TARGET=$BASE_TARGET
  OVER_ESTIMATE=0
  if [ "$DONE_O" -ge "$TARGET" ]; then
    TARGET=$(( DONE_O * 105 / 100 ))
    OVER_ESTIMATE=1
  fi

  PERCENT=$(( DONE_O * 100 / TARGET ))
  [ "$PERCENT" -gt 98 ] && PERCENT=98
  [ "$IS_PACKAGING" -eq 1 ] && PERCENT=99

  # 5. ELAPSED & ETA (blended cumulative + recent velocity for rock-solid ETA)
  ELAPSED_SEC=$(( NOW - T_START ))
  [ "$ELAPSED_SEC" -lt 0 ] && ELAPSED_SEC=0
  ELAPSED_HR=$(( ELAPSED_SEC / 3600 ))
  ELAPSED_MIN_REM=$(( (ELAPSED_SEC % 3600) / 60 ))
  ELAPSED_SEC_REM=$(( ELAPSED_SEC % 60 ))

  ETA_SPEED=$SMOOTHED_SPEED
  if [ "$ELAPSED_SEC" -ge 60 ] && [ "$DONE_O" -ge 100 ]; then
    AVG_SPEED=$(( (DONE_O * 60) / ELAPSED_SEC ))
    if [ "$SMOOTHED_SPEED" -gt 0 ]; then
      ETA_SPEED=$(( (AVG_SPEED * 7 + SMOOTHED_SPEED * 3) / 10 ))
    else
      ETA_SPEED=$AVG_SPEED
    fi
  fi

  SPEED_DISPLAY="${ETA_SPEED} obj/min"
  if [ "$IS_PACKAGING" -eq 1 ]; then
    ETA_DISPLAY="Packaging..."
  elif [ "$OVER_ESTIMATE" -eq 1 ]; then
    ETA_DISPLAY="Finishing..."
  else
    REMAINING=$(( TARGET - DONE_O ))
    if [ "$ETA_SPEED" -gt 0 ] && [ "$REMAINING" -gt 0 ]; then
      ETA_M=$(( REMAINING / ETA_SPEED ))
      [ "$ETA_M" -eq 0 ] && ETA_M=1
      if [ "$ETA_M" -ge 60 ]; then
        ETA_DISPLAY="$(( ETA_M / 60 ))h $(( ETA_M % 60 ))m"
      else
        ETA_DISPLAY="${ETA_M} min"
      fi
    elif pgrep -x 'ld\.lld|ld\.bfd|ld' >/dev/null 2>&1; then
      ETA_DISPLAY="Linking..."
    else
      ETA_DISPLAY="Calibrating..."
    fi
  fi

  # 6. ACTIVE PHASE DETECTION (process-aware + cached LAST_DIR from single-pass scan)
  CLEAN_DIR="${LAST_DIR#./}"
  if [ "$IS_PACKAGING" -eq 1 ] || pgrep -x 'dpkg-deb' >/dev/null 2>&1; then
    if [ $(( NOW - LAST_PKG_DU_TIME )) -ge 5 ] || [ "$ONCE" -eq 1 ]; then
      PKG_SIZE=$(du -sh debian/linux-image-* debian/tmp 2>/dev/null | tail -n1 | cut -f1)
      [ -z "$PKG_SIZE" ] && PKG_SIZE="compressing..."
      LAST_PKG_DU_TIME=$NOW
    fi
    STATUS_LINE="PACKAGING .DEB (Current size: ${PKG_SIZE})"
  elif pgrep -x 'ld\.lld|ld\.bfd|ld' >/dev/null 2>&1 && ! pgrep -x 'clang|cc1|rustc' >/dev/null 2>&1; then
    STATUS_LINE="FINAL LINKING (vmlinux / LTO / modules)..."
  elif pgrep -x 'rustc|bindgen' >/dev/null 2>&1; then
    STATUS_LINE="RUSTC / BINDGEN PHASE [${CLEAN_DIR}]"
  else
    STATUS_LINE="COMPILING PHASE [${CLEAN_DIR}]"
  fi

  # 7. RENDER UI (cursor-home + clear-to-EOL for flicker-free 1s refresh)
  BAR_MAIN=$(gen_bar "$PERCENT" 30)
  CPU_BAR=$(gen_bar "$CPU_LOAD_PCT" 20)
  FREQ_BAR=$(gen_bar "$CPU_FREQ_PCT" 20)
  RAM_BAR=$(gen_bar "$RAM_PCT" 20)
  TEMP_BAR=$(gen_bar "$TEMP_PCT" 20)
  EL=$'\033[K'

  if [ "$ONCE" -eq 0 ]; then
    tput cup 0 0 2>/dev/null || clear
  fi
  printf "========================================================================================%s\n" "$EL"
  if [ "$PID_ACTIVE" -eq 1 ]; then
    printf "                   LINUX KERNEL COMPILATION MONITOR & PID Temp. CTRL                    %s\n" "$EL"
  else
    printf "                            LINUX KERNEL COMPILATION MONITOR                            %s\n" "$EL"
  fi
  printf "                               (c) Sergio Melas 2021-2027                               %s\n" "$EL"
  printf "========================================================================================%s\n" "$EL"
  printf "Kernel Target:    %s%s%s | CC: %s%s%s | Rust: %s%s%s%s\n" \
    "$WHITE" "$KERNEL_VER" "$NC" \
    "$CYAN" "$KERNEL_CC" "$NC" \
    "$([ "$KERNEL_RUST" = "ON" ] && printf '%s' "$GREEN" || printf '%s' "$YELLOW")" "$KERNEL_RUST" "$NC" "$EL"
  printf "Status:           %s%s\n" "$STATUS_LINE" "$EL"
  printf "Build Progress:   [%s%s%s] %d%% (%d / %d objects)%s\n" "$CYAN" "$BAR_MAIN" "$NC" "$PERCENT" "$DONE_O" "$TARGET" "$EL"
  printf "Elapsed Time:     %dh %dm %ds | Speed: %s | ETA: %s%s\n" "$ELAPSED_HR" "$ELAPSED_MIN_REM" "$ELAPSED_SEC_REM" "$SPEED_DISPLAY" "$ETA_DISPLAY" "$EL"
  printf -- "----------------------------------------------------------------------------------------%s\n" "$EL"
  printf "CPU Load Bar:     [%s%s%s] %s%d%%%s (Load: %s / Cores: %s)%s\n" "$LOAD_COLOR" "$CPU_BAR" "$NC" "$LOAD_COLOR" "$CPU_LOAD_PCT" "$NC" "$LOAD_AVG" "$CORE_COUNT" "$EL"
  printf "CPU Freq Bar:     [%s%s%s] %s%d%%%s (%s / %s GHz | %s%s%s)%s\n" \
    "$FREQ_COLOR" "$FREQ_BAR" "$NC" "$FREQ_COLOR" "$CPU_FREQ_PCT" "$NC" "$CPU_CUR_GHZ" "$CPU_MAX_GHZ" "$PROF_COLOR" "$POWER_PROFILE" "$NC" "$EL"
  printf "RAM Usage Bar:    [%s%s%s] %s%d%%%s (%s/%s MB)%s\n" "$RAM_COLOR" "$RAM_BAR" "$NC" "$RAM_COLOR" "$RAM_PCT" "$NC" "$RAM_USED" "$RAM_TOTAL" "$EL"
  if [ "$PID_ACTIVE" -eq 0 ]; then
    printf "CPU Temp Bar:     [%s%s%s] %s%s°C%s (%sPeak: %s°C%s)%s\n" "$TEMP_COLOR" "$TEMP_BAR" "$NC" "$TEMP_COLOR" "$CPU_TEMP_F" "$NC" "$PEAK_COLOR" "$PEAK_TEMP_F" "$NC" "$EL"
  fi
  if [ "${#FAN_RPMS[@]}" -gt 0 ]; then
    FAN_IDX=1
    for RPM in "${FAN_RPMS[@]}"; do
      FAN_PCT=$(( RPM * 100 / FAN_MAX_RPM ))
      [ "$FAN_PCT" -gt 100 ] && FAN_PCT=100
      if [ "$FAN_PCT" -ge 80 ]; then FAN_COLOR="$RED"
      elif [ "$FAN_PCT" -ge 60 ]; then FAN_COLOR="$YELLOW"
      else FAN_COLOR="$GREEN"; fi
      FAN_BAR=$(gen_bar "$FAN_PCT" 20)
      printf "Fan %d Speed Bar:  [%s%s%s] %s%d%%%s (%d RPM | %s)%s\n" \
        "$FAN_IDX" "$FAN_COLOR" "$FAN_BAR" "$NC" "$FAN_COLOR" "$FAN_PCT" "$NC" "$RPM" "$FAN_SOURCE" "$EL"
      FAN_IDX=$((FAN_IDX + 1))
    done
  else
    printf "Fan Speed Bar:    [--------------------] N/A (no hwmon fan sensor)%s\n" "$EL"
  fi
  SP_PCT=$PID_SP
  [ "$SP_PCT" -gt 100 ] && SP_PCT=100
  SP_BAR=$(gen_bar "$SP_PCT" 20)
  PID_SP_F=$(awk -v sp="$PID_SP" 'BEGIN { printf "%5.1f", sp }')
  PID_PV_F=$(awk -v pv="$CPU_TEMP_F" 'BEGIN { printf "%5.1f", pv }')
  PID_ERR_STR=$(awk -v sp="$PID_SP" -v pv="$CPU_TEMP_F" 'BEGIN { printf "%+.1f°C", sp - pv }')
  if [ "$PID_ACTIVE" -eq 1 ]; then
    printf "========================================================================================%s\n" "$EL"
    printf "%s[CPU Temperature PI controller with AWU]%s  %sK=%s Ti=%ss%s%s\n" \
      "$CYAN" "$NC" "$WHITE" "$PID_K" "$PID_TI" "$NC" "$EL"
    PID_BAR=$(gen_bar "$PID_MV_INT" 20)
    PID_MV_F=$(awk -v mv="$PID_MV" 'BEGIN { printf "%5.1f", mv }')
    PID_CAP_GHZ=$(awk -v k="$PID_LAST_APPLIED_KHZ" 'BEGIN { printf "%.2f", k/1000000 }')
    if [ "$CPU_TEMP" -gt $(( PID_SP + 2 )) ]; then PID_COLOR="$RED"
    elif [ "$CPU_TEMP" -lt $(( PID_SP - 2 )) ]; then PID_COLOR="$CYAN"
    else PID_COLOR="$GREEN"; fi
    AWU_TAG=""
    [ "$PID_AWU" -eq 1 ] && AWU_TAG=" ${YELLOW}[AWU]${NC}"
    printf "PID SP (Target):  [%s%s%s] %s%s°C%s | Mode: %sAUTO%s%s %s(←/→ 65..95°C)%s%s\n" \
      "$YELLOW" "$SP_BAR" "$NC" "$YELLOW" "$PID_SP_F" "$NC" "$GREEN" "$NC" "$AWU_TAG" "$DIM" "$NC" "$EL"
    printf "PID PV (Actual):  [%s%s%s] %s%s°C%s | Err: %s%s%s (%sPeak: %s°C%s)%s\n" \
      "$GREEN" "$TEMP_BAR" "$NC" "$GREEN" "$PID_PV_F" "$NC" "$PID_COLOR" "$PID_ERR_STR" "$NC" "$PEAK_COLOR" "$PEAK_TEMP_F" "$NC" "$EL"
    printf "PID MV (Output):  [%s%s%s] %s%s%%%s  | [0..100%%] ↔ [%s..%s GHz]%s\n" \
      "$BLUE" "$PID_BAR" "$NC" "$BLUE" "$PID_MV_F" "$NC" "$PID_MIN_GHZ" "$CPU_MAX_GHZ" "$EL"
    printf "========================================================================================%s\n" "$EL"
  else
    printf -- "----------------------------------------------------------------------------------------%s\n" "$EL"
    printf "PID SP (Target):  [%s%s%s] %s%s°C%s | Mode: %sMAN%s%s\n" \
      "$YELLOW" "$SP_BAR" "$NC" "$YELLOW" "$PID_SP_F" "$NC" "$YELLOW" "$NC" "$EL"
    printf "PID PV (Actual):  [%s%s%s] %s%s°C%s | Err: %s%s%s%s\n" \
      "$GREEN" "$TEMP_BAR" "$NC" "$GREEN" "$PID_PV_F" "$NC" "$DIM" "$PID_ERR_STR" "$NC" "$EL"
    printf "PID MV (Output):  [%s--------------------%s] %s  MAN%s   | [0..100%%] ↔ [%s..%s GHz]%s\n" \
      "$BLUE" "$NC" "$YELLOW" "$NC" "$PID_MIN_GHZ" "$CPU_MAX_GHZ" "$EL"
    printf "========================================================================================%s\n" "$EL"
  fi
  printf "(Press 'q' or Ctrl+C to exit)%s\n" "$EL"
  [ "$ONCE" -eq 0 ] && tput ed 2>/dev/null || true

  [ "$ONCE" -eq 1 ] && break
  if [ -t 0 ]; then
    if IFS= read -r -s -n 1 -t "$INTERVAL" KEY 2>/dev/null; then
      if [ "$KEY" = $'\033' ]; then
        IFS= read -r -s -n 2 -t 0.05 SEQ 2>/dev/null || true
        case "$SEQ" in
          "[C") [ "$PID_SP" -lt 95 ] && PID_SP=$(( PID_SP + 1 )) ;;
          "[D") [ "$PID_SP" -gt 65 ] && PID_SP=$(( PID_SP - 1 )) ;;
        esac
      elif [ "$KEY" = "+" ] || [ "$KEY" = "=" ]; then
        [ "$PID_SP" -lt 95 ] && PID_SP=$(( PID_SP + 1 ))
      elif [ "$KEY" = "-" ]; then
        [ "$PID_SP" -gt 65 ] && PID_SP=$(( PID_SP - 1 ))
      elif [ "$KEY" = "q" ] || [ "$KEY" = "Q" ]; then
        break
      fi
    fi
  else
    sleep "$INTERVAL" &
    wait $! 2>/dev/null || break
  fi
done
