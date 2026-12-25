#!/bin/sh
set -eu

# The persistent home volume hides files baked into HOME.
defaults=$(dirname "$0")
mkdir -p -m 700 "$HOME/.codex"
for file in .zshrc .tmux.conf .codex/config.toml; do
    target="$HOME/$file"
    if [ ! -e "$target" ] && [ ! -L "$target" ]; then
        install -m 600 "$defaults/$file" "$target"
    fi
done

# HOME survives recreation, but the daemon sockets in /tmp do not.
runtime="/tmp/codex-daemon-$(id -u)"
for socket in "$HOME/.codex/app-server-control/app-server-control.sock" \
              "$HOME/.codex/app-server-daemon/daemon-updater.sock"; do
    if [ -L "$socket" ] && [ ! -e "$socket" ]; then
        case "$(readlink "$socket")" in
            "$runtime"/*)
                mv -T --backup=numbered -- "$socket" "$socket.stale"
                printf 'Moved stale Codex link to %s.stale\n' "$socket" >&2
                ;;
        esac
    fi
done

exec "$@"
