"""Make API keys for callers.

    python -m frontdoor.keys KEYS_FILE alice:20000 bob:600 loadtest:1000000:6000
                                       user:daily_tokens[:requests_per_minute]

Writes each person's real key to KEYS_FILE (readable only by you; give each key to its owner
once), and prints API_KEYS_JSON: only the SHA-256 hashes, which is what the front door stores.
"""

from __future__ import annotations

import json
import os
import secrets
import sys
from pathlib import Path

from .config import key_hash


def make(specs: list[str]) -> tuple[dict[str, str], dict[str, dict]]:
    keys, table = {}, {}
    for spec in specs:
        user, budget, rate = ([*spec.split(":"), "", ""])[:3]
        if not user.isidentifier():
            raise ValueError(f"bad user name {user!r}")
        key = "zk_" + secrets.token_urlsafe(24)
        keys[user] = key
        table[key_hash(key)] = {"user": user, "daily_tokens": int(budget or 20000)}
        if rate:
            table[key_hash(key)]["rate_per_minute"] = int(rate)
    return keys, table


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 2
    keys, table = make(argv[1:])
    path = Path(argv[0])
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        f.writelines(f"{user} {key}\n" for user, key in keys.items())
    print(json.dumps(table, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
