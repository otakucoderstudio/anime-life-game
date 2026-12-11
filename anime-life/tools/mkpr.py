#!/usr/bin/env python3
"""Open a pull request on the Anime Life repo.

Lives in the repo rather than in /tmp, because a scratch script is a script you lose on the day you need it.

    python3 tools/mkpr.py <head-branch> <title> <body-file> [base-branch]

The token comes from the origin remote URL, so this works with no environment setup. Prints the PR number and URL.
"""
import json, re, subprocess, sys, urllib.error, urllib.request


def main():
    if len(sys.argv) < 4:
        print(__doc__)
        return 1
    head, title, body_file = sys.argv[1], sys.argv[2], sys.argv[3]
    base = sys.argv[4] if len(sys.argv) > 4 else "release/apk-m5"
    url = subprocess.run(["git", "remote", "get-url", "origin"], capture_output=True, text=True).stdout.strip()
    m = re.search(r"x-access-token:([^@]+)@", url)
    if not m:
        print("no token in the origin remote URL")
        return 1
    repo = re.search(r"github\.com[:/](.+?)(?:\.git)?$", url).group(1)
    body = open(body_file).read()
    req = urllib.request.Request(
        f"https://api.github.com/repos/{repo}/pulls",
        data=json.dumps({"title": title, "head": head, "base": base, "body": body}).encode(),
        headers={"Authorization": "token " + m.group(1), "Accept": "application/vnd.github+json",
                 "Content-Type": "application/json"},
        method="POST")
    try:
        with urllib.request.urlopen(req) as r:
            d = json.load(r)
        print(f"PR {d['number']} {d['html_url']} base={d['base']['ref']} head={d['head']['ref']}")
    except urllib.error.HTTPError as e:
        print("failed:", e.code, e.read().decode()[:400])
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
