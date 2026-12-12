"""Select stable DBeaver releases for the published plugin installation check."""

import json
from pathlib import Path
import re
import sys


def version_key(tag):
    return tuple(map(int, tag.split(".")))


def discover(pages, pinned):
    minimum = min(map(version_key, pinned))
    releases = {}
    for page in pages:
        for release in page:
            if release["draft"] or release["prerelease"]:
                continue
            tag = release["tag_name"]
            if not re.fullmatch(r"[0-9]+(?:\.[0-9]+){2,3}", tag):
                raise ValueError(f"Unexpected stable release tag: {tag!r}")
            if version_key(tag) >= minimum:
                releases[tag] = release["assets"]

    latest = max(releases, key=version_key)
    additions = releases.keys() - pinned.keys()
    checks = []
    for tag in sorted(additions | {latest}, key=version_key):
        name = f"dbeaver-ce-{tag}-linux-x86_64.tar.gz"
        digest = next((a.get("digest") for a in releases[tag] if a["name"] == name), None)
        if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest or ""):
            raise ValueError(f"Missing release archive or SHA-256 digest for {name}")
        checksum = digest.removeprefix("sha256:")
        if tag in pinned and pinned[tag] != checksum:
            raise ValueError(f"Upstream SHA-256 changed for {name}")
        checks.append({"version": tag, "sha256": checksum})
    return checks, [row for row in checks if row["version"] in additions]


if __name__ == "__main__":
    lines = Path(__file__).with_name("dbeaver-versions.txt").read_text().splitlines()
    checks, additions = discover(json.load(sys.stdin), dict(line.split() for line in lines))
    print("checks=" + json.dumps(checks))
    print("additions=" + json.dumps(additions))
