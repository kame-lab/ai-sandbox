#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

IMAGE="localhost/ai-sandbox:0.1"
CONTAINER="ai-sandbox"

mkdir -p exchange/{inbox,outbox}

if [[ "${1:-}" == "--recreate" ]]; then
    if podman container exists "$CONTAINER"; then
        if [[ "$(podman inspect \
            --format '{{.State.Running}}' \
            "$CONTAINER")" == "true" ]]; then
            podman stop "$CONTAINER"
        fi

        podman rm "$CONTAINER"
    fi
fi

if podman container exists "$CONTAINER"; then
    podman start "$CONTAINER"
    exit 0
fi

podman run -dit \
    --init \
    --name "$CONTAINER" \
    --hostname ai-sandbox \
    --userns=keep-id:uid=10001,gid=10001 \
    --user ai-sandbox \
    --cap-drop=ALL \
    --security-opt=no-new-privileges \
    --http-proxy=false \
    --secret=ai-sandbox-github-token,type=mount,uid=10001,gid=10001,mode=0400 \
    -v ai-sandbox-workspace:/workspace:U \
    -v ai-sandbox-home:/var/lib/ai-sandbox:U \
    -v "$PWD/exchange/inbox:/exchange/inbox:ro" \
    -v "$PWD/exchange/outbox:/exchange/outbox:rw" \
    "$IMAGE" \
    sleep infinity
