#!/usr/bin/env bash
# sd-check.sh — diagnose (and optionally fix) speech-dispatcher zombie processes
# Usage:
#   ./sd-check.sh          # read-only check
#   ./sd-check.sh --fix    # interactive fixes (asks before each change)
set -u
FIX=0; [[ "${1:-}" == "--fix" ]] && FIX=1
c_red=$'\e[31m'; c_grn=$'\e[32m'; c_yel=$'\e[33m'; c_bld=$'\e[1m'; c_off=$'\e[0m'
ok()   { echo "  ${c_grn}[OK]${c_off}   $*"; }
warn() { echo "  ${c_yel}[WARN]${c_off} $*"; }
bad()  { echo "  ${c_red}[BAD]${c_off}  $*"; }
hdr()  { echo; echo "${c_bld}== $* ==${c_off}"; }
ask()  { (( FIX )) || return 1; read -r -p "  -> $* [y/N] " a; [[ "$a" =~ ^[Yy]$ ]]; }
# ---------------------------------------------------------------- 1. install
hdr "1. speech-dispatcher installation"
if command -v speech-dispatcher >/dev/null 2>&1; then
  ok "Installed: $(speech-dispatcher -v 2>/dev/null | head -n1)"
else
  ok "speech-dispatcher binary not found (nothing to fix unless a flatpak/snap bundles it)"
fi
MODDIR=$(ls -d /usr/lib*/speech-dispatcher-modules /usr/lib/*/speech-dispatcher-modules 2>/dev/null | head -n1)
[[ -n "$MODDIR" ]] && echo "  Output modules in $MODDIR: $(ls "$MODDIR" | tr '\n' ' ')"
# ---------------------------------------------------------------- 2. processes
hdr "2. Running processes"
PROCS=$(ps -eo pid,ppid,user,stat,etime,comm,args --no-headers | grep -E 'speech-dispatch|sd_[a-z]' | grep -v grep)
if [[ -z "$PROCS" ]]; then
  ok "No speech-dispatcher or sd_* module processes running"
else
  echo "  PID     PPID    USER     STAT ELAPSED     COMMAND"
  echo "$PROCS" | awk '{printf "  %-7s %-7s %-8s %-4s %-11s %s\n",$1,$2,$3,$4,$5,$6}'
fi
# ---------------------------------------------------------------- 3. zombies
hdr "3. Zombie (defunct) processes"
ZOMBIES=$(ps -eo pid,ppid,stat,comm --no-headers | awk '$3 ~ /^Z/')
SDZ=$(echo "$ZOMBIES" | grep -E 'speech|sd_' || true)
if [[ -z "$ZOMBIES" ]]; then
  ok "No zombie processes on the system"
else
  echo "  All zombies: $(echo "$ZOMBIES" | grep -c .)"
  if [[ -z "$SDZ" ]]; then
    ok "None of them belong to speech-dispatcher"
  else
    bad "speech-dispatcher related zombies: $(echo "$SDZ" | grep -c .)"
    declare -A PARENTS=()
    while read -r zpid zppid zstat zcomm; do
      pcomm=$(ps -o comm= -p "$zppid" 2>/dev/null)
      echo "     zombie $zpid ($zcomm)  <- parent $zppid ($pcomm)"
      PARENTS[$zppid]=$pcomm
    done <<< "$SDZ"
    echo "  Zombies cannot be killed directly; their parent must reap them or exit."
    for p in "${!PARENTS[@]}"; do
      name=${PARENTS[$p]}
      if [[ "$name" == speech-dispatch* ]]; then
        if ask "Restart parent speech-dispatcher (PID $p)? It is respawned on demand."; then
          kill -TERM "$p" && ok "Sent SIGTERM to $p"
        fi
      else
        warn "Parent $p is '$name' (often firefox/chrome). Restarting that app clears these zombies."
      fi
    done
  fi
fi
# ---------------------------------------------------------------- 4. systemd
hdr "4. systemd units"
if command -v systemctl >/dev/null 2>&1; then
  for u in speech-dispatcher.socket speech-dispatcher.service; do
    st=$(systemctl --user is-enabled "$u" 2>/dev/null || true)
    ac=$(systemctl --user is-active  "$u" 2>/dev/null || true)
    [[ -n "$st" ]] && echo "  user   $u: enabled=$st active=$ac"
  done
  sst=$(systemctl is-enabled speech-dispatcher.service 2>/dev/null || true)
  [[ -n "$sst" && "$sst" != "not-found" ]] && warn "System-wide speech-dispatcher.service: $sst (usually unnecessary on desktops)"
else
  echo "  systemctl not available"
fi
# ---------------------------------------------------------------- 5. config
hdr "5. speech-dispatcher configuration"
UCONF="$HOME/.config/speech-dispatcher/speechd.conf"
SCONF="/etc/speech-dispatcher/speechd.conf"
for f in "$UCONF" "$SCONF"; do
  [[ -f "$f" ]] || continue
  echo "  $f"
  t=$(grep -E '^[[:space:]]*Timeout' "$f" | tail -n1)
  a=$(grep -E '^[[:space:]]*AudioOutputMethod' "$f" | tail -n1)
  d=$(grep -E '^[[:space:]]*DefaultModule' "$f" | tail -n1)
  m=$(grep -cE '^[[:space:]]*AddModule' "$f")
  echo "     ${t:-Timeout (default)}  |  ${a:-AudioOutputMethod (default)}  |  ${d:-DefaultModule (default)}  |  explicit AddModule lines: $m"
done
[[ -f "$UCONF" ]] || echo "  No per-user config ($UCONF) — system defaults apply"
# ---------------------------------------------------------------- 6. firefox
hdr "6. Firefox / Gecko browsers (Web Speech synthesis)"
PROFROOTS=(
  "$HOME/.mozilla/firefox"
  "$HOME/snap/firefox/common/.mozilla/firefox"
  "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox"
  "$HOME/.librewolf" "$HOME/.var/app/io.gitlab.librewolf-community/.librewolf"
  "$HOME/.waterfox" "$HOME/.floorp" "$HOME/.zen"
)
found=0
for root in "${PROFROOTS[@]}"; do
  [[ -d "$root" ]] || continue
  for prof in "$root"/*/; do
    [[ -f "$prof/prefs.js" ]] || continue
    found=1
    val=$(grep -h 'media.webspeech.synth.enabled' "$prof/user.js" "$prof/prefs.js" 2>/dev/null | tail -n1)
    if [[ "$val" == *false* ]]; then
      ok "${prof#$HOME/}: speech synthesis disabled"
    else
      warn "${prof#$HOME/}: media.webspeech.synth.enabled is ON (default) — Firefox will start speech-dispatcher"
      if ask "Disable it via user.js in this profile? (takes effect after restart)"; then
        echo 'user_pref("media.webspeech.synth.enabled", false);' >> "$prof/user.js" \
          && ok "Written to ${prof}user.js"
      fi
    fi
  done
done
(( found )) || echo "  No Firefox-family profiles found"
# ---------------------------------------------------------------- 7. chromium
hdr "7. Chromium-family browsers"
for b in chromium chromium-browser google-chrome brave-browser microsoft-edge vivaldi; do
  pgrep -x "$b" >/dev/null 2>&1 || pgrep -f "/$b" >/dev/null 2>&1 || continue
  if pgrep -af "$b" | grep -q -- '--disable-speech'; then
    ok "$b is running with a speech-disabling flag"
  else
    warn "$b running without --disable-speech-api; it may spawn speech-dispatcher on speechSynthesis use"
  fi
done
for f in "$HOME/.config/chromium-flags.conf" "$HOME/.config/chrome-flags.conf" "$HOME/.config/brave-flags.conf"; do
  [[ -f "$f" ]] && echo "  $f: $(tr '\n' ' ' < "$f")"
done
# ---------------------------------------------------------------- 8. a11y
hdr "8. Accessibility dependency check"
if pgrep -x orca >/dev/null 2>&1; then
  warn "Orca screen reader is running — do NOT disable speech-dispatcher; use the Timeout/module fixes instead"
else
  ok "No screen reader running"
fi
echo
(( FIX )) || echo "Read-only run. Re-run with --fix to apply browser/process fixes interactively."
