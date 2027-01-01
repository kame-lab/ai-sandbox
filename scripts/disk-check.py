"""Advisory pre-commit check. Git runs this from the worktree root."""

import re
import stat
import subprocess
import sys
from decimal import Decimal
from pathlib import Path

GB = 1024**3
TITLE = "ai-sandbox Disk Warning"
GUIDANCE = """Please report this warning to the user.
Investigate disk usage before continuing disk-intensive operations.
Do not delete files without user approval."""


def warn(message):
    print(f"ai-sandbox: {message}", file=sys.stderr)


def measure(path):
    try:
        info = Path(path).stat()
    except FileNotFoundError:
        return None
    except OSError as error:
        warn(f"{path}: {error.strerror}")
        return None
    if not stat.S_ISDIR(info.st_mode):
        warn(f"{path}: not a directory")
        return None
    try:
        # Follow the specified directory link only. Discard partial totals.
        output = subprocess.check_output(["du", "-sB1", "-H", "--", path])
        return int(output.split(b"\t", 1)[0])
    except (OSError, ValueError, subprocess.CalledProcessError):
        warn(f"{path}: could not measure disk usage")
        return None


def check(lines):
    alerts = []
    usage = {}
    for number, line in enumerate(lines, 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        match = re.fullmatch(r"(/\S*)\s+([0-9]+(?:\.[0-9]+)?)", line)
        if not match or "\0" in line or Decimal(match[2]) <= 0:
            warn(f"disk-check.conf:{number}: expected /absolute/path and positive GB limit")
            continue
        path, limit = match.groups()
        if path not in usage:
            usage[path] = measure(path)
        size = usage[path]
        if size is not None and size > Decimal(limit) * GB:
            alerts.append(f"{path}\n  {size / GB:.1f} GB / {limit} GB")
    return alerts


def notify(body):
    config = Path.home() / ".config/ai-sandbox/notify.env"
    try:
        lines = config.read_text().splitlines()
    except FileNotFoundError:
        return
    except (OSError, UnicodeError):
        warn("cannot read notify.env")
        return
    url = next((line.removeprefix("NTFY_URL=").strip() for line in lines
                if line.startswith("NTFY_URL=")), "")
    if not url:
        return
    if not re.fullmatch(r'https?://[^\s"\\\x00-\x1f]+', url):
        warn("invalid NTFY_URL")
        return
    # Keep the topic out of process arguments and curl diagnostics.
    try:
        subprocess.run(
            ["curl", "-q", "-fs", "--globoff", "--max-time", "3", "--config", "-",
             "-H", f"Title: {TITLE}", "--data-binary", body],
            input=f'url = "{url}"\n', text=True, check=True,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
    except (OSError, subprocess.CalledProcessError):
        warn("ntfy delivery failed")


if __name__ == "__main__":
    try:
        with open(sys.argv[1], encoding="utf-8", errors="surrogateescape") as config:
            alerts = check(config)
    except OSError as error:
        warn(f"disk-check.conf: {error.strerror}")
    else:
        if alerts:
            body = "\n\n".join([f"Project: {Path.cwd().name}", *alerts])
            print(f"{TITLE}\n{body}\n\n{GUIDANCE}", file=sys.stderr)
            notify(body)
