#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

podman build -t ai-sandbox:0.1 .
