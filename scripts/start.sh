#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

IMAGE="localhost/ai-linux:0.1"
CONTAINER="ai-linux"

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
    --name "$CONTAINER" \
    --hostname ai-linux \
    --userns=keep-id:uid=10001,gid=10001 \
    --user aiworker \
    --cap-drop=ALL \
    --security-opt=no-new-privileges \
    --http-proxy=false \
    --secret=github_token,type=mount,uid=10001,gid=10001,mode=0400 \
    -v ai-workspace:/workspace:U \
    -v ai-home:/var/lib/aiworker:U \
    -v "$PWD/exchange/inbox:/exchange/inbox:ro" \
    -v "$PWD/exchange/outbox:/exchange/outbox:rw" \
    "$IMAGE" \
    sleep infinity
