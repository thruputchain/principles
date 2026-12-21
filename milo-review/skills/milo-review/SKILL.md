---
name: milo-review
description: Review your own change against thruputchain/principles' review.yaml, the rules Milo the Marmot reviews pull requests with, and fix what it finds. Use before you push or open a pull request in a repository review.yaml lists (thruputchain/hogd, coordinator, thruput-protocol and others), or when asked for a Milo review or a self-review.
---

# Milo review

Milo reviews pull requests in the repositories listed in thruputchain/principles' `review.yaml`
against the principles in that file. Review your change the same way before you push, so Milo
has nothing left to say.

## 1. Read the rules

Read `review.yaml` from `main` every time; it changes often.

```bash
curl -fsSL https://raw.githubusercontent.com/thruputchain/principles/main/review.yaml
```

If that fails, use `gh api repos/thruputchain/principles/contents/review.yaml -H 'Accept: application/vnd.github.raw'`.
If this repository (`git remote get-url origin`) isn't under `repos`, say so and stop, unless
you were asked to review it anyway.

## 2. Find the change

The base is the pull request's base branch, or else origin's default branch
(`git symbolic-ref --short refs/remotes/origin/HEAD`). Fetch it, then take
`git diff $(git merge-base <base> HEAD)`: the commits and the changes to tracked files not
committed yet. New files you haven't committed don't show there: list them with
`git ls-files --others --exclude-standard`, and review each one that belongs to the change as
wholly added.

If `$(git rev-parse --absolute-git-dir)/milo-reviewed` names a commit that is an ancestor of
HEAD, everything up to it was already reviewed. Read the whole change for context, but only flag
lines that `git diff <that commit>` adds or changes.

## 3. Pick the passes

Give each changed file the language whose extensions under `languages` match it. A principle
applies when it names no `languages`, or one of a changed file's. Drop the principles that don't
apply, then the passes left with none.

## 4. Run each pass

Each pass is a separate look at the change with only its `focus` and its principles in mind. Run
them separately; one read against every principle at once misses what a focused one catches. In
Claude Code, give each pass to its own subagent, in parallel, telling it to report and not edit.
Elsewhere, run them one after another.

In each pass, find every place where a line the change adds or changes breaks one of that pass's
principles. Lines the change doesn't touch are out of scope. Leave out what a principle's
`except` covers, and use its `example` to see what it means. For each finding, note the file,
the line, the principle's `id`, what is wrong and what to do instead.

The file's `conduct` is written for Milo's posted reviews. Follow what it says about what to flag,
such as leaving formatting to the formatters; its tone and summary rules don't apply here.

## 5. Check the findings

Read the code behind each finding. Drop it if what it says isn't true of the code, if the
principle's `except` covers it, or if following it would break the code: a dangling reference,
a lifetime cut short, changed behavior. Merge findings that make the same point.

## 6. Fix them

Fix each finding that's left with the smallest edit that satisfies the principle. If a fix would
go against what the person you work for asked, ask them instead of changing it. Then run the
checks you would normally run for this change, and commit as you normally would.

## 7. Record the review

Once the fixes are committed, record that HEAD has been reviewed:

```bash
git rev-parse HEAD > "$(git rev-parse --absolute-git-dir)/milo-reviewed"
```

The milo-review Claude Code plugin won't let you run `git push` or `gh pr create` in a listed
repository until this file names a commit with the same content as HEAD. Then say in a line or
two what you fixed, by principle `id`, and anything you left and why.

If a principle looks wrong for this change, don't edit `review.yaml`. Tell the person you work
for; the fix is an `except` in thruputchain/principles.
