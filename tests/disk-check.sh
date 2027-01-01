#!/usr/bin/env bash
set -euo pipefail
# podman run --rm -i --network none localhost/ai-sandbox:0.1 bash -s < tests/disk-check.sh
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" PATH="$tmp/bin:$PATH"
test -r /usr/local/share/ai-sandbox/disk-check.conf.example
git config --system --get hook.ai-sandbox-disk.event | grep -qx pre-commit
mkdir -p "$tmp/bin" "$HOME/.config/ai-sandbox" "$tmp"/{small,equal,large,larger,denied}
notify="$HOME/.config/ai-sandbox/notify.env"
echo 'NTFY_URL=https://example.invalid/private-topic' > "$notify"

cat > "$tmp/bin/du" <<'MOCK'
#!/bin/bash
echo "${!#}" >> "$HOME/scans"
case "${!#}" in
    */small) size=1024 ;;
    */equal) size=1073741824 ;;
    */large) size=1073741825 ;;
    */larger) size=2684354560 ;;
    */denied) echo 0; exit 1 ;;
    *) exit 2 ;;
esac
printf '%s\t%s\n' "$size" "${!#}"
MOCK
cat > "$tmp/bin/curl" <<'MOCK'
#!/bin/bash
echo called >> "$HOME/calls"
cat > "$HOME/request"
echo "$*" >> "$HOME/request"
echo private-topic >&2
exit "${CURL_STATUS:-0}"
MOCK
chmod +x "$tmp/bin/"*
init_repo() {
    git init -q "$tmp/$1"
    cd "$tmp/$1"
    git config user.name test
    git config user.email test@example.invalid
}
init_repo project
conf=.git/disk-check.conf
commit() {
    : > "$HOME/calls"
    : > "$HOME/scans"
    git commit -qm test --allow-empty 2>"$tmp/log" || { cat "$tmp/log"; exit 1; }
    test "$(wc -l < "$HOME/calls")" = "$1"
    if grep -q private-topic "$tmp/log"; then exit 1; fi
}
quiet() {
    commit 0
    test ! -s "$tmp/log"
}
quiet
touch "$conf"
quiet
printf '  # comment\n\n%s 1\n%s 1\n%s 1\n' "$tmp/small" "$tmp/equal" "$tmp/missing" > "$conf"
quiet
test "$(wc -l < "$HOME/scans")" = 2
echo "$tmp/large 1" >> "$conf"
commit 1
grep -q "$tmp/large" "$tmp/log"
grep -q 'Project: project' "$HOME/request"
grep -q 'Title: ai-sandbox Disk Warning' "$HOME/request"
grep -q 'https://example.invalid/private-topic' "$HOME/request"
grep -q -- '--max-time 3' "$HOME/request"
echo "$tmp/larger 2" >> "$conf"
commit 1
grep -q "$tmp/large$" "$HOME/request"
grep -q '2.5 GB / 2 GB' "$HOME/request"
for instruction in \
    'Please report this warning to the user.' \
    'Investigate disk usage before continuing disk-intensive operations.' \
    'Do not delete files without user approval.'; do
    test "$(grep -Fxc "$instruction" "$tmp/log")" = 1
    if grep -Fq "$instruction" "$HOME/request"; then exit 1; fi
done

cat > "$conf" <<LINES
relative 2
/tmp invalid
/tmp -1
/tmp 1 2
\$(touch unexpected)
$tmp/denied 1
$tmp/large 2
$tmp/large 1
LINES
commit 1
test ! -e unexpected
test "$(grep -c 'disk-check.conf:' "$tmp/log")" = 5
grep -q "denied: could not measure" "$tmp/log"
test "$(wc -l < "$HOME/scans")" = 2
echo "$tmp/large 1" > "$conf"
CURL_STATUS=22 commit 1
grep -q 'delivery failed' "$tmp/log"
CURL_STATUS=28 commit 1
grep -q 'delivery failed' "$tmp/log"
echo 'NTFY_URL=' > "$notify"
commit 0
grep -q 'Disk Warning' "$tmp/log"
echo 'NTFY_URL=file:///private-topic' > "$notify"
commit 0
grep -q 'invalid NTFY_URL' "$tmp/log"
mv "$notify" "$notify.off"
commit 0
grep -Fxq 'Please report this warning to the user.' "$tmp/log"
grep -q 'Disk Warning' "$tmp/log"
test -z "$(git status --porcelain)"
mkdir "$tmp/no-access"
chmod 000 "$tmp/no-access"
echo "$tmp/no-access/data 1" > "$conf"
echo "$tmp/large 1" >> "$conf"
commit 0
grep -q 'Permission denied' "$tmp/log"
grep -q 'Disk Warning' "$tmp/log"
chmod 700 "$tmp/no-access"

git worktree add -q --detach "$tmp/linked tree"
(
    cd "$tmp/linked tree"
    commit 0
    grep -q 'Project: linked tree' "$tmp/log"
)

# Both the default hook directory and Tsumiki's core.hooksPath must still work.
for hooks in .git/hooks .githooks; do
    mkdir -p "$hooks"
    if [[ $hooks = .githooks ]]; then git config core.hooksPath "$hooks"; fi
    cat > "$hooks/pre-commit" <<'HOOK'
#!/bin/sh
echo "existing $0" >&2
exit "${HOOK_STATUS:-0}"
HOOK
    chmod +x "$hooks/pre-commit"
    commit 0
    grep -q "existing $hooks/pre-commit" "$tmp/log"
    grep -q 'Disk Warning' "$tmp/log"
    if HOOK_STATUS=42 git hook run pre-commit 2>"$tmp/log"; then exit 1; else test "$?" = 42; fi
    if HOOK_STATUS=42 git commit -qm rejected --allow-empty 2>"$tmp/log"; then exit 1; fi
    grep -q "existing $hooks/pre-commit" "$tmp/log"
done
init_repo other
echo "$tmp/large 2" > "$conf"
quiet
echo "disk-check tests passed"
