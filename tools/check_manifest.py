"""Check that tb8504.xml is well-formed and that every project and revision exists on GitHub.

Uses git ls-remote rather than the GitHub API, which rate-limits anonymous CI runners.
"""

import subprocess
import sys
import xml.etree.ElementTree as ET


def main(path: str = "tb8504.xml") -> int:
    root = ET.parse(path).getroot()
    bad = 0
    for project in root.iter("project"):
        name, rev = project.get("name"), project.get("revision")
        url = f"https://github.com/{name}"
        result = subprocess.run(
            ["git", "ls-remote", "--exit-code", url, f"refs/heads/{rev}"],
            capture_output=True, text=True, timeout=60, check=False,
        )
        if result.returncode == 0:
            print("ok  ", name, rev)
        else:
            print("FAIL", name, rev, result.stderr.strip() or f"no branch {rev}")
            bad += 1
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
