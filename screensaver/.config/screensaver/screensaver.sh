#!/bin/bash
# Terminal screensaver — a fullscreen kitty running terminaltexteffects (tte)
# over BBS/Commodore-style ASCII art. Compositor-agnostic; driven by the idle
# daemon of whichever session is running:
#   sway:     ~/.config/sway/idle.sh    -> start @5min, stop on resume
#   Hyprland: ~/.config/hypr/hypridle.conf -> start @5min, NO on-resume (see below)
#
# Install the animation engine once:
#   sudo apt install pipx && pipx install terminaltexteffects
#
# Drop more art into ~/.config/screensaver/:
#   art/*.txt               all year round (plain text, tte colours it)
#   seasons/<season>/*.txt  only in that season (see `season` for the dates)
#   gloaming/*.ansi         The Gloaming BBS, UTF-8 + SGR colour, colours kept
#
# Preview another time of year:
#   SCREENSAVER_DATE='2026-10-31 20:00' screensaver.sh start

base_dir="$HOME/.config/screensaver"
art_dir="$base_dir/art"
taglines="$HOME/Dev/gloaming/internal/bbs/taglines.txt"   # the board's own, read live
export PATH="$HOME/.local/bin:$PATH"

# CLOSING ON INPUT is the `loop` case's own job under Hyprland, NOT hypridle's.
# Mapping this fullscreen window makes Hyprland re-evaluate the pointer (internal
# simulateMouseMovement), which the idle protocol reports as activity ~1s later,
# every cycle. hypridle emits exactly one `resume` per idle period and that
# phantom eats it — so if hypridle's on-resume killed the screensaver it would
# die ~1s after every launch, and if it ignored the phantom the screensaver
# could never be killed by a later real resume (no second event). Omarchy hit
# the same wall ("screensaver resets idle timer" — its hypridle.conf). Fix:
# hypridle's 300s listener has NO on-resume; the loop below polls stdin itself
# (Omarchy's pattern — tte backgrounded, `read -t1` in 1s slices) and exits on
# any key OR mouse motion (?1003h/?1006h reporting, re-armed each frame). A 3s
# grace at launch swallows the phantom motion event kitty delivers when the
# window maps. An external `stop`/pkill still works via the signal trap.
# History: memory/idle-screensaver.md.
# swayidle (sway session) is unaffected — it still calls `stop` on resume.

# tte 0.15 effects that suit sparse BBS/Commodore art (verified names)
effects="beams binarypath blackhole burn decrypt errorcorrect expand \
laseretch matrix middleout orbittingvolley pour print rain randomsequence \
scattered slice slide swarm synthgrid unstable vhstape wipe"

hold=4   # seconds a finished piece stays up before the next one

now() { date -d "${SCREENSAVER_DATE:-now}" "$@"; }

season() {
    local d=$((10#$(now +%m%d)))
    if   (( d >= 1227 || d <= 102 ));  then echo hogmanay
    elif (( d >= 1212 ));              then echo christmas
    elif (( d >= 1201 || d < 301 ));   then echo winter
    elif (( d < 601 ));                then echo spring
    elif (( d < 901 ));                then echo summer
    elif (( d >= 1018 && d <= 1031 )); then echo halloween
    elif (( d >= 1103 && d <= 1106 )); then echo bonfire
    else echo autumn
    fi
}

# "palette | effect args" per season. The palette becomes the final gradient.
season_fx() {
    case "$1" in
      winter) cat <<'FX'
ffffff b2e7ff 488bff | rain --rain-symbols * . + ❄ --rain-colors ffffff dff4ff b2e7ff --movement-speed 0.12-0.3 --movement-easing linear
ffffff b2e7ff 488bff | pour --starting-color ffffff
e8f8ff 7fc8ff | sweep
FX
      ;;
      christmas) cat <<'FX'
18a558 f4d35e d7263d | rain --rain-symbols * . + ❄ --rain-colors ffffff dff4ff b2e7ff --movement-speed 0.12-0.3 --movement-easing linear
18a558 f4d35e d7263d | fireworks --firework-colors d7263d 18a558 f4d35e ffffff
d7263d ffffff 18a558 | beams --beam-gradient-stops ffffff f4d35e d7263d
f4d35e ffffff | rings --ring-colors d7263d 18a558 f4d35e
FX
      ;;
      hogmanay) cat <<'FX'
ffd700 ffffff b388ff | fireworks --firework-colors ffd700 ff4d6d 4dd0ff b388ff ffffff
005eb8 ffffff | fireworks --firework-colors 005eb8 ffffff 7fc8ff
ffd700 ffffff | spray
FX
      ;;
      halloween) cat <<'FX'
8a2be2 ff7a00 ffb000 | thunderstorm --storm-time 10
ff7a00 ffb000 | burn --burn-colors ffffff ffb000 ff7a00 8a2be2
ff7a00 7cfc00 | smoke
8a2be2 ff7a00 | crumble
FX
      ;;
      bonfire) cat <<'FX'
ff3000 ff9000 ffe060 | burn
ff3000 ff9000 ffe060 | fireworks --firework-colors ff3000 ffe060 4dd0ff 7cfc00 ffffff
ff9000 ffe060 | smoke
FX
      ;;
      spring) cat <<'FX'
5fbf4a ffb7d5 fff3a0 | rain
5fbf4a ffb7d5 fff3a0 | middleout
5fbf4a ffb7d5 | sweep
FX
      ;;
      summer) cat <<'FX'
2ec4b6 ffd23f ff8c42 | waves
ff8c42 ffd23f | beams --beam-gradient-stops ffffff ffd23f ff8c42
2ec4b6 ffd23f | expand
FX
      ;;
      autumn) cat <<'FX'
8f2d14 e08e2b f2d06b | scattered
8f2d14 e08e2b f2d06b | crumble
c1440e f2d06b | pour --starting-color f2d06b
FX
      ;;
    esac
}

# A date card for the festive bits, drawn on the spot. Prints nothing (and the
# caller picks ordinary art) when there's nothing to say or toilet is missing.
card() {
    command -v toilet >/dev/null 2>&1 || return
    local d y h; d=$((10#$(now +%d))); y=$(now +%Y); h=$((10#$(now +%H)))
    case "$1" in
      christmas)
        if   (( d < 24 ));  then set -- "$((25 - d)) SLEEPS" "TO GO"
        elif (( d == 24 )); then set -- "CHRISTMAS" "EVE"
        elif (( d == 25 )); then set -- "MERRY" "CHRISTMAS"
        else set -- "BOXING" "DAY"
        fi ;;
      hogmanay)
        if   (( d < 31 && d > 2 )); then set -- "$((32 - d)) DAYS" "TO $((y + 1))"
        elif (( d == 31 && h < 22 )); then set -- "$((24 - h)) HOURS" "TO $((y + 1))"
        elif (( d == 31 )); then set -- "$(( (24 - h) * 60 - 10#$(now +%M) )) MIN" "TO $((y + 1))"
        else set -- "HAPPY" "NEW YEAR" "$y"
        fi ;;
      *) return ;;
    esac
    local l
    for l in "$@"; do toilet -w 200 -f mono12 "$l"; done |
        sed 's/[[:space:]]*$//'
}

# Dusk in Edinburgh, home of The Gloaming: sun 0-8 degrees down, evening side.
gloaming_hour() {
    awk -v n="$(now +%j)" -v h="$(now -u +%H)" -v m="$(now -u +%M)" 'BEGIN {
        r = atan2(0,-1)/180; lat = 55.95*r; dec = -23.44*cos(360/365*(n+10)*r)*r
        b = 360/365*(n-81)*r; eot = 9.87*sin(2*b) - 7.53*cos(b) - 1.5*sin(b)
        ha = ((h*60 + m + eot)/4 - 3.19 - 180)*r
        s = sin(lat)*sin(dec) + cos(lat)*cos(dec)*cos(ha); alt = atan2(s, sqrt(1-s*s))/r
        exit !(ha > 0 && alt < 0 && alt > -8) }'
}

# Choose the next piece. Writes the art to $1 and sets $kind and $fx (tte args).
pick() {
    local out=$1 s src pal line roll=$((RANDOM % 100)) bbs=15
    s=$(season); fx=(); kind=""
    gloaming_hour && bbs=50

    if (( roll < bbs )); then
        src=$(find -L "$base_dir/gloaming" -type f -name '*.ansi' 2>/dev/null | shuf -n1)
        if [ -n "$src" ]; then
            kind="gloaming/$(basename "$src")"
            cat "$src" > "$out"
            if [ -r "$taglines" ] && [[ $src != *last-orders* ]]; then
                line=$(grep -vE '^(#|$)' "$taglines" | shuf -n1)
                # centred on the 80-column art
                printf '\n%*s\033[38;2;85;85;85m... \033[38;2;170;170;170m%s\033[0m\n' \
                    $(( (76 - ${#line}) / 2 )) '' "$line" >> "$out"
            fi
            # shellcheck disable=SC2086
            fx=(--existing-color-handling always "$(printf '%s\n' $effects | shuf -n1)")
            return
        fi
    fi

    # Of the rest: half seasonal art, always in season's colours; the everyday
    # art gets the seasonal treatment half the time too.
    if (( RANDOM % 2 )); then
        if (( RANDOM % 4 == 0 )); then
            card "$s" > "$out"
            [ -s "$out" ] && kind="$s/card"
        fi
        if [ -z "$kind" ]; then
            src=$(find -L "$base_dir/seasons/$s" -type f -name '*.txt' 2>/dev/null | shuf -n1)
            [ -n "$src" ] && { kind="$s/$(basename "$src")"; cat "$src" > "$out"; }
        fi
    fi
    if [ -z "$kind" ]; then
        src=$(find -L "$art_dir" -type f -name '*.txt' | shuf -n1)   # -L: art files are stow symlinks
        [ -n "$src" ] || return 1
        kind="art/$(basename "$src")"; cat "$src" > "$out"
        # shellcheck disable=SC2086
        (( RANDOM % 2 )) && { fx=("$(printf '%s\n' $effects | shuf -n1)"); return; }
    fi
    line=$(season_fx "$s" | shuf -n1)
    pal=${line%%|*}
    set -f   # symbols include a bare *
    # shellcheck disable=SC2206
    fx=(${line#*|} --final-gradient-stops $pal --final-gradient-direction vertical)
    set +f
}

# One instance per connected output, not just the focused one — otherwise
# the monitor you're not looking at just sits there undimmed. Placement is
# done by focusing the target output before spawning kitty (new windows land
# on the currently-active workspace/monitor); each compositor has its own
# IPC for both listing outputs and focusing one.
list_outputs() {
    if [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
        hyprctl monitors -j | jq -r '.[].name'
    else
        swaymsg -t get_outputs -r | jq -r '.[] | select(.active) | .name'
    fi
}
focus_output() {
    if [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
        # No working focusmonitor under the Lua config (hl.dsp.focus takes a
        # direction table, not a monitor selector — silently no-ops on one).
        # Focus the monitor's own active workspace instead, same trick
        # startup-apps.sh uses to place per-app windows.
        ws=$(hyprctl monitors -j | jq -r --arg m "$1" '.[] | select(.name==$m) | .activeWorkspace.id')
        [ -n "$ws" ] && hyprctl dispatch "hl.dsp.focus({ workspace = $ws })" >/dev/null 2>&1
    else
        swaymsg focus output "$1" >/dev/null 2>&1
    fi
}

case "${1:-}" in
  start)
    pgrep -f 'kitty --class screensaver' >/dev/null 2>&1 && exit 0
    # Background it and return immediately. swayidle runs with -w (wait for
    # command to finish), so a foreground kitty here blocks swayidle's event
    # loop — the `resume` handler (screensaver.sh stop) can then never fire and
    # the screensaver has to be closed by hand.
    client_count() {
        if [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
            hyprctl clients -j | jq '[.[] | select(.class=="screensaver")] | length'
        else
            swaymsg -t get_tree -r | jq '[.. | objects | select(.app_id? == "screensaver")] | length'
        fi
    }
    for mon in $(list_outputs); do
        focus_output "$mon"
        before=$(client_count)
        kitty --class screensaver \
            -o background='#000000' \
            -o foreground='#33ff66' \
            -o cursor_blink_interval=0 \
            -o enable_audio_bell=no \
            -o confirm_os_window_close=0 \
            -o window_padding_width=24 \
            "$0" loop &
        # Don't move focus to the next monitor until this one's window has
        # actually mapped — kitty startup is slow enough that the next
        # focus_output can otherwise land before this window appears, and it
        # then opens on the wrong (currently-focused) monitor instead.
        for _ in $(seq 1 30); do
            [ "$(client_count)" -gt "$before" ] && break
            sleep 0.1
        done
    done
    ;;

  loop)
    tte_pid=""
    piece=$(mktemp)
    cleanup() {
        rm -f "$piece"
        [ -n "$tte_pid" ] && kill "$tte_pid" 2>/dev/null
        printf '\033[?1003l\033[?1006l\033[?25h\033[2J\033[H'   # mouse off, cursor back, clear
    }
    trap cleanup EXIT
    trap 'cleanup; exit 0' INT TERM HUP QUIT   # external stop/pkill lands here

    # Grace window: the fullscreen window's map makes Hyprland re-evaluate the
    # pointer, and with mouse reporting on (below) kitty delivers that as a
    # motion escape ~1s in — i.e. the same phantom that plagued the hypridle
    # on-resume, now on our own stdin. Swallow any input for the first 3s so
    # the phantom doesn't self-dismiss the screensaver the instant it appears.
    started=$(date +%s)
    grace=3

    while :; do
        pick "$piece" || { sleep 5; continue; }
        clear
        # (re-)hide cursor + (re-)enable mouse-motion reporting (?1003 any-event,
        # ?1006 SGR) — tte resets terminal modes when each run exits.
        printf '\033[?25l\033[?1003h\033[?1006h'
        if command -v tte >/dev/null 2>&1; then
            tte --anchor-canvas c --anchor-text c "${fx[@]}" < "$piece" 2>/dev/null &
            tte_pid=$!
            # Poll input in 1s slices WHILE tte animates (Omarchy pattern): read
            # never sits behind a foreground tte, so a keypress or mouse wiggle
            # dismisses within ~1s at any point. Any byte past the grace -> exit.
            # Then the finished piece holds for $hold seconds, still polling.
            done_at=""
            while :; do
                if ! kill -0 "$tte_pid" 2>/dev/null; then
                    # tte's exit restored the cursor and mouse modes: redo both
                    [ -n "$done_at" ] || { done_at=$(date +%s); printf '\033[?25l\033[?1003h\033[?1006h'; }
                    [ $(( $(date +%s) - done_at )) -ge "$hold" ] && break
                fi
                if read -rsn1 -t 1 _; then
                    [ $(( $(date +%s) - started )) -lt "$grace" ] && continue
                    pkill -f 'kitty --class screensaver' 2>/dev/null
                    exit 0
                fi
            done
            tte_pid=""
        else
            cat "$piece"
            if read -rsn1 -t 4 _; then
                [ $(( $(date +%s) - started )) -lt "$grace" ] && continue
                pkill -f 'kitty --class screensaver' 2>/dev/null
                exit 0
            fi
        fi
    done
    ;;

  stop)
    pkill -f 'kitty --class screensaver' >/dev/null 2>&1 || true
    ;;

  pick)   # debugging: show what the next piece would be, without drawing it
    t=$(mktemp); pick "$t"; echo "$(season): $kind :: ${fx[*]}"; rm -f "$t"
    ;;

  *)
    echo "usage: $0 {start|stop|pick}" >&2
    exit 1
    ;;
esac
