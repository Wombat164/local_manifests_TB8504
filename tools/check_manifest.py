"""Check that tb8504.xml is well-formed and that every project and revision exists on GitHub."""

import sys
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET


def main(path: str = "tb8504.xml") -> int:
    root = ET.parse(path).getroot()
    bad = 0
    for project in root.iter("project"):
        name, rev = project.get("name"), project.get("revision")
        url = f"https://api.github.com/repos/{name}/branches/{rev}"
        request = urllib.request.Request(url, headers={"User-Agent": "manifest-check"})
        try:
            with urllib.request.urlopen(request, timeout=30):
                print("ok  ", name, rev)
        except urllib.error.URLError as error:
            print("FAIL", name, rev, error)
            bad += 1
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
