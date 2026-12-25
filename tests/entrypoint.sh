#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home"
defaults="$tmp/defaults"
mkdir -p "$defaults/.codex"
cp config/.zshrc config/.tmux.conf scripts/entrypoint.sh "$defaults/"
cp config/codex.toml "$defaults/.codex/config.toml"

start() {
    sh "$defaults/entrypoint.sh" "$@"
}

start true
for file in .zshrc .tmux.conf .codex/config.toml; do
    cmp "$defaults/$file" "$HOME/$file"
    test "$(stat -c %a "$HOME/$file")" = 600
done

control="$HOME/.codex/app-server-control/app-server-control.sock"
updater="$HOME/.codex/app-server-daemon/daemon-updater.sock"
mkdir -p "$(dirname "$control")" "$(dirname "$updater")"
echo custom > "$HOME/.zshrc"
runtime="/tmp/codex-daemon-$(id -u)"
missing="$runtime/unused-${tmp##*/}"
ln -s "$missing" "$control"
ln -s "$missing" "$updater"
ln -s "$missing-old" "$control.stale"
start true
for socket in "$control" "$updater"; do
    test ! -L "$socket"
    test "$(readlink "$socket.stale")" = "$missing"
done
test "$(readlink "$control.stale.~1~")" = "$missing-old"
grep -qx custom "$HOME/.zshrc"

# A regular file or an unrelated link at the same path belongs to the user.
echo keep > "$control"
ln -s "$tmp/missing" "$updater"
start true
grep -qx keep "$control"
test "$(readlink "$updater")" = "$tmp/missing"
ln -sfn "$control" "$updater"
start true
test -L "$updater"
grep -qx keep "$updater"

if start sh -c 'exit 42'; then
    exit 1
else
    test "$?" = 42
fi
echo "entrypoint tests passed"
