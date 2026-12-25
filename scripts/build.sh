#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

podman build -t ai-linux:0.1 .
