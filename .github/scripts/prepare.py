"""Prepare versioned packages in the runner checkout. Never push source changes."""
import os
import re
import subprocess
from pathlib import Path

TOC = Path("addon/ForeverLantern.toc")
VERSION = r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:-(alpha|beta)(?:\.\d+)?)?"


def release_info(tag):
    match = re.fullmatch("v" + VERSION, tag)
    if not match:
        raise SystemExit("Expected vX.Y.Z, optionally followed by -alpha.N or -beta.N")
    return tag[1:], match[1] or "release"


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def main():
    toc = TOC.read_text()
    current = re.search(r"^## Version: (\S+)$", toc, re.M)[1]
    if "## Interface: 16001, 16002" not in toc.splitlines():
        raise SystemExit("Update the WoW Forever game version mapping before releasing.")
    tag = os.environ.get("RELEASE_TAG") or "v" + current
    version, channel = release_info(tag)
    release_info("v" + current)
    if os.environ.get("RELEASE_TAG"):
        # A release must come from the main branch's history.
        subprocess.run(["git", "merge-base", "--is-ancestor", "HEAD", "origin/main"], check=True)
        for path in (TOC, Path("panel.html"), Path("README.md")):
            text = path.read_text()
            if current not in text:
                raise SystemExit(f"Cannot find version {current} in {path}")
            path.write_text(text.replace(current, version))

    # Use annotated tag notes when supplied, otherwise list public commit subjects.
    notes = ""
    if os.environ.get("RELEASE_TAG") and git("cat-file", "-t", "refs/tags/" + tag) == "tag":
        notes = git("tag", "-l", tag, "--format=%(contents:subject)%0a%(contents:body)")
    if not notes:
        previous = ""
        if " " in git("rev-list", "--parents", "-n1", "HEAD"):
            previous = git("describe", "--tags", "--abbrev=0", "--match", "v[0-9]*",
                           "--always", "HEAD^")
        history = previous + "..HEAD" if previous.startswith("v") else "HEAD"
        notes = git("log", "--no-merges", "--format=- %s", "-30", history)
    if not notes:
        raise SystemExit("No release notes found")
    Path("dist").mkdir(exist_ok=True)
    Path("dist/notes.md").write_text(notes + "\n")
    with open(os.environ["GITHUB_OUTPUT"], "a") as out:
        print(f"version={version}\nchannel={channel}", file=out)
    print(f"Forever Lantern {version} ({channel})")


if __name__ == "__main__":
    main()
