#!/usr/bin/env bash
set -euo pipefail

exec podman exec -it ai-sandbox /usr/bin/zsh
