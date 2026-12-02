#!/bin/sh

analog=alsa_output.pci-0000_0c_00.3.analog-stereo
state_file=${XDG_STATE_HOME:-$HOME/.local/state}/wireplumber/default-nodes

# Respect the saved choice if the user selected another output.
grep -sFqx "default.configured.audio.sink=$analog" "$state_file" || exit 0
[ "$(timeout 3 pactl get-default-sink 2>/dev/null)" != "$analog" ] || exit 0

# The greeter's user manager can keep running briefly after login.
for attempt in $(seq 1 30); do
    users=$(loginctl list-users --no-legend --no-pager) || exit 1
    if ! printf '%s\n' "$users" | awk '$2 == "sddm" { found = 1 } END { exit !found }'; then
        break
    fi
    [ "$attempt" -lt 30 ] || exit 0
    sleep 1
done

# Let PipeWire finish enumerating devices after the greeter exits.
for attempt in $(seq 1 5); do
    if sinks=$(timeout 3 pactl list short sinks 2>/dev/null) &&
        printf '%s\n' "$sinks" | awk -v sink="$analog" '$2 == sink { found = 1 } END { exit !found }'
    then
        exit 0
    fi
    [ "$attempt" -eq 5 ] || sleep 1
done

grep -sFqx "default.configured.audio.sink=$analog" "$state_file" || exit 0
logger -t restore-analog-audio 'Saved analog output missing after login; restarting PipeWire and WirePlumber once'
exec systemctl --user restart pipewire.service pipewire-pulse.service wireplumber.service
