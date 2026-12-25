#!/usr/bin/env bash
set -euo pipefail

exec podman exec -it ai-linux /usr/bin/zsh
