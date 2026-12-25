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

exec "$@"
