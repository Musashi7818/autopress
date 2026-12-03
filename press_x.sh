#!/usr/bin/env bash
# Presses "x" every 13 seconds (Wayland, ydotool 1.x).
# Starts ydotoold in the background. Stop with Ctrl+C.
# Use DEBUG=1 ./press_x.sh to print each command as it runs.

export YDOTOOL_SOCKET=/tmp/.ydotool_socket

# Print a message with the current time
log() {
    printf '[%(%H:%M:%S)T] %s\n' -1 "$*"
}

# Report an error and stop
die() {
    log "ERROR: $*" >&2
    exit 1
}

# Run a command; if it fails, show the command, exit code and line
run() {
    local status
    "$@" && return 0
    status=$?
    die "'$*' failed (exit code $status, line ${BASH_LINENO[0]})"
}

[[ ${DEBUG:-0} == 1 ]] && set -x

# Don't start a second daemon
log "Checking for a running ydotoold..."
if pgrep -x ydotoold >/dev/null; then
    die "ydotoold is already running. Stop it first."
fi

log "Requesting sudo access..."
run sudo -v
log "Loading the uinput module..."
run sudo modprobe uinput
log "Removing any leftover socket..."
run sudo rm -f "$YDOTOOL_SOCKET"

cleanup() {
    local status=$?
    echo
    log "Exiting with code $status. Releasing x..."
    ydotool key 45:0 || log "WARNING: could not release x"
    log "Stopping ydotoold..."
    if sudo pkill -f "^([^ ]*/)?ydotoold --socket-path=$YDOTOOL_SOCKET"; then
        log "Stop signal sent to ydotoold."
    else
        log "WARNING: ydotoold was not stopped (already closed, or sudo/pkill failed)."
    fi
}
trap cleanup EXIT                  # runs when the script exits
trap 'exit 130' INT                # Ctrl+C
trap 'exit 143' TERM               # kill
trap 'exit 129' HUP                # terminal closed

# The & runs the daemon in the background; its messages stay visible
log "Starting ydotoold in the background..."
sudo ydotoold --socket-path="$YDOTOOL_SOCKET" \
    --socket-own="$(id -u):$(id -g)" &

# Wait up to 5 seconds for the socket to appear
log "Waiting for the socket: $YDOTOOL_SOCKET"
for (( i = 0; i < 50; i++ )); do
    [[ -S $YDOTOOL_SOCKET ]] && break
    sleep 0.1
done

[[ -S $YDOTOOL_SOCKET ]] || die "ydotoold did not create the socket within about 5 seconds."
log "Socket found."

log "Starting in 3 seconds. Click the target window."
sleep 3

count=0
while true; do
    (( ++count ))
    log "Press #$count: sending x..."
    run ydotool key 45:1           # x down
    sleep 0.1                      # hold for 100 ms
    run ydotool key 45:0           # x up
    log "Press #$count: commands succeeded. Waiting 13 seconds."
    sleep 14
done
