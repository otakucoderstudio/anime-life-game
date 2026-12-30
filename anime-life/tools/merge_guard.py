#!/usr/bin/env python3
"""The two checks a merge here needs, because git's own safety does not apply.

`commit-tree` takes the branch's tree whole. A branch forked before main moved therefore does not conflict with
what landed since - it replaces it, silently, with no error and no missing file. On 28 Dec that cost the
BUILD-NOTES entry from PR #671: main kept the file and lost its newest section.

  pre   a branch may only be merged when it is built on the CURRENT origin/main
  post  a merge may not lose more lines than it adds, except the paths passed with --allow

Both checks are what the path comparison of 27 Dec could not see: a path that still exists can still have lost
its content.

  python3 tools/merge_guard.py pre <branch>
  python3 tools/merge_guard.py post <old-main> <new-ref> [--allow path]...
  python3 tools/merge_guard.py self-test
"""
import subprocess
import sys


def git(*args):
    return subprocess.run(["git", *args], capture_output=True, text=True, check=False)


def pre(branch):
    main = git("rev-parse", "origin/main").stdout.strip()
    base = git("merge-base", "origin/main", branch).stdout.strip()
    if not main or not base:
        print("MERGE GUARD pre: cannot resolve origin/main or %s" % branch)
        return 1
    if base != main:
        print("MERGE GUARD pre: REFUSED - %s is built on %s, and origin/main is %s" % (branch, base[:9], main[:9]))
        print("  commit-tree replaces rather than merges, so anything that landed on main since %s would be" % base[:9])
        print("  dropped without a conflict. Rebuild the branch on the current origin/main first.")
        return 1
    print("MERGE GUARD pre: ok - %s is built on origin/main %s" % (branch, main[:9]))
    return 0


def post(old, new, allow):
    # THE RULE IS THE NET, NOT THE DELETION. The incident this guard was written for lost 36 lines and added none,
    # so a file's net is what catches it. Counting every deleted line refused replacements too: a file that swaps
    # four lines for four different ones lost nothing, and it cost an --allow on three separate PRs in one night.
    # A path that still exists can still have lost its content - but only if it lost more than it gained.
    out = git("diff", "--numstat", old, new).stdout.strip().split("\n")
    bad = []
    for line in out:
        if not line.strip():
            continue
        added, deleted, path = line.split("\t", 2)
        if added == "-" or deleted == "-":
            continue                     # binary: no line count to compare, so it is not this check's business
        net = int(added) - int(deleted)
        if net < 0 and path not in allow:
            bad.append((net, int(added), int(deleted), path))
    if bad:
        print("MERGE GUARD post: REFUSED - %d file(s) lose more lines than they add and were not passed with --allow:" % len(bad))
        for net, a, d, path in sorted(bad):
            print("  %+5d net (%d added, %d deleted)  %s" % (net, a, d, path))
        print("  A path that still exists can still have lost its content. Rebase the branch and merge again, or,")
        print("  if the loss is intended, pass each path with --allow. This check does not read the merge message:")
        print("  --allow is the only thing that accounts for a net loss.")
        return 1
    print("MERGE GUARD post: ok - no file loses more lines than it adds between %s and %s" % (old[:9], new[:9]))
    return 0


def self_test():
    """The guard is tested on the incident it was written for, not on a case it was designed to pass."""
    fails = 0
    # 28 Dec: the merge of #672 took a branch forked at 73e4986 and main was fb8304e. It deleted 36 lines.
    rc = post("fb8304e", "0e2c8b6", set())
    if rc == 0:
        print("SELF-TEST FAIL: the guard passed the merge that lost the #671 entry")
        fails += 1
    else:
        print("SELF-TEST ok: the guard refuses the merge that lost the #671 entry")
    # and it must not refuse a clean one: #671 itself added 42 lines and deleted none.
    if post("73e4986", "fb8304e", set()) != 0:
        print("SELF-TEST FAIL: the guard refuses a merge that only added")
        fails += 1
    else:
        print("SELF-TEST ok: the guard passes a merge that only added")
    return 1 if fails else 0


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    if argv[1] == "pre":
        return pre(argv[2])
    if argv[1] == "post":
        allow = set()
        rest = argv[2:]
        if "--allow" in rest:
            i = rest.index("--allow")
            allow = set(rest[i + 1:])
            rest = rest[:i]
        return post(rest[0], rest[1], allow)
    if argv[1] == "self-test":
        return self_test()
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
