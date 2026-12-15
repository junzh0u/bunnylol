set fallback := true

# Run the server (default port 8080, config from $BUNNYLOL_CONFIG or ~/.config/bunnylol)
run *args:
    BUNNYLOL_CONFIG="${BUNNYLOL_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/bunnylol/config.json}" go run main.go {{args}}

# Run all tests
test *args:
    go test -v {{args}}

# Lint and vet (non-destructive)
check:
    go vet ./...
    @echo "All checks passed."

# Auto-fix (go fmt)
fix:
    go fmt ./...

# Build the binary
build:
    go build -o bunnylol

# Build, then load the macOS launch agent serving this build on localhost from login
install port="8484":
    #!/bin/sh
    set -eu
    config="${BUNNYLOL_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/bunnylol/config.json}"
    [ -f "$config" ] || { echo "no config at $config" >&2; exit 1; }
    go build -o bunnylol
    label=io.github.junzh0u.bunnylol
    plist="$HOME/Library/LaunchAgents/$label.plist"
    sed -e "s|@DIR@|{{ justfile_directory() }}|g" -e "s|@HOME@|$HOME|g" \
        -e "s|@PORT@|{{ port }}|g" -e "s|@CONFIG@|$config|g" launchd.plist > "$plist"
    plutil -lint -s "$plist"
    launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "$plist"
    tries=0
    until curl -fs --noproxy '*' -o /dev/null "http://127.0.0.1:{{ port }}/"; do
        tries=$((tries + 1))
        [ "$tries" -lt 20 ] || { echo "$label is not answering; see ~/Library/Logs/bunnylol.log" >&2; exit 1; }
        sleep 0.25
    done
    echo "loaded $label: http://localhost:{{ port }}/?q=%s with $config"

# Stop and remove the macOS launch agent
uninstall:
    #!/bin/sh
    label=io.github.junzh0u.bunnylol
    launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/$label.plist"
