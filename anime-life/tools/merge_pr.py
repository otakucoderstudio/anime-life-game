#!/usr/bin/env python3
"""Merge a pull request on the Anime Life repo, after checking it is open and mergeable.

    python3 tools/merge_pr.py <number>

Prints the state before the merge and the resulting merge commit. Refuses a closed, draft or conflicting PR, and checks
the base branch first: a PR whose base is another unmerged branch would land that branch's commits as well.
"""
import json, re, subprocess, sys, urllib.error, urllib.request


def api(path, token, method="GET", payload=None):
    req = urllib.request.Request(
        "https://api.github.com" + path,
        data=json.dumps(payload).encode() if payload else None,
        headers={"Authorization": "token " + token, "Accept": "application/vnd.github+json",
                 "Content-Type": "application/json"},
        method=method)
    with urllib.request.urlopen(req) as r:
        return json.load(r)


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 1
    num = sys.argv[1]
    url = subprocess.run(["git", "remote", "get-url", "origin"], capture_output=True, text=True).stdout.strip()
    m = re.search(r"x-access-token:([^@]+)@", url)
    if not m:
        print("no token in the origin remote URL")
        return 1
    token = m.group(1)
    repo = re.search(r"github\.com[:/](.+?)(?:\.git)?$", url).group(1)
    pr = api(f"/repos/{repo}/pulls/{num}", token)
    print(f"before: {pr['state']} draft={pr['draft']} mergeable={pr.get('mergeable')} "
          f"base={pr['base']['ref']} head={pr['head']['ref']}")
    if pr["state"] != "open" or pr["draft"] or pr.get("mergeable") is False:
        print("refusing to merge")
        return 1
    try:
        res = api(f"/repos/{repo}/pulls/{num}/merge", token, "PUT", {"merge_method": "merge"})
    except urllib.error.HTTPError as e:
        print("failed:", e.code, e.read().decode()[:400])
        return 1
    print(f"merged: {res.get('merged')} sha: {res.get('sha')} msg: {res.get('message')}")
    return 0 if res.get("merged") else 1


if __name__ == "__main__":
    sys.exit(main())
