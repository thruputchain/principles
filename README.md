# principles

What [Milo](https://github.com/groundhogchain/milothemarmot) reviews pull requests against.
Everything is in [`review.yaml`](review.yaml). For a repository listed under `repos`, Milo
reads that file from `main` at every review and uses it in place of the instructions on its
dashboard. A merged change applies to the next review; Milo needs no redeploy. Each review's
footer links the commit of `review.yaml` it used.

## How Milo uses it

1. **Passes.** Milo looks at the PR once per pass, with that pass's `focus`, principles and
   `model` (the file's `model` if it names none), and collects candidate comments. One pass on the
   model most passes use starts first; the rest start as soon as it begins answering, when the PR
   is in the prompt cache for that model.
2. **Check and rank.** One more call, with the file's `model`, sees every candidate with the principles it cites. It drops
   a candidate whose claim isn't true of the code, that a principle's `except` covers, or that
   would break the code if followed. It merges duplicates and keeps at most the repository's
   comment limit (set on Milo's dashboard), most important first. It also writes the summary.

`model` and `conduct` go to every call; a pass may name its own `model`. The model takes the place of the one on Milo's
dashboard; the conduct covers tone, formatting and the summary.

## A principle

```yaml
- id: coroutines-suspend          # unique; lowercase words joined by hyphens
  languages: [cpp]                # optional: names under `languages`; omitted means every file
  rule: >-                        # what to flag, and what to do instead
    No coroutines that never suspend: ...
  except: >-                      # optional: when not to flag it
    A wrapper whose awaitable refers to its own locals or parameters: ...
  example: >-                     # optional: a real case, with the PR it came from
    thruputchain/hogd#5182: try_invoke_sender ...
```

A principle applies to a PR that changes a file in one of its languages. When a linter
enforces a principle in some language (clippy, clang-tidy and the like), leave that language
out, so Milo doesn't repeat what CI already says.

When Milo misses something you had to point out, add a principle, or an `example` to an
existing one, with the PR it came from. When Milo makes a wrong suggestion, add an `except`.

## Checking a change

```bash
npm ci && npm run check
```

CI runs the same check. Milo validates the file with the same rules
(`src/principles.ts` in milothemarmot), so a change to the format changes both: Milo's first,
then `check.ts` in a pull request of its own. A pull request's `review.yaml` must also pass
`main`'s `check.ts`, and one that changes both files fails, so a field Milo doesn't read can't
come in with a checker that accepts it. Milo's CI also checks, daily, that `check.ts` agrees with
Milo's rules and that Milo reads `review.yaml` on `main`.

## Proposals from comments

Once a day, when people have left new comments on pull requests in the repositories listed
here, Milo reads the past week's: not bots, not agents' replies (which carry the Claude Code
footer), and not bare commands. A pattern across several comments can count. If any teach
something lasting, it opens a pull request on this repository that adds an `except` or an
`example`, or a new principle, and links the comments. Merge, edit or close it.
