"""Shared plumbing: reading a JSONL transcript and the empty-report signal."""

import json


class NoTurns(Exception):
    """Raised when a session holds no turn that was actually billed."""

    def __init__(self, source, path):
        super().__init__(f"no completed turns in {path.name} ({source})")
        self.source = source
        self.path = path


def read_jsonl(path):
    out = []
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if not line:
                continue
            try:
                out.append(json.loads(line))
            except json.JSONDecodeError:
                continue
    return out
