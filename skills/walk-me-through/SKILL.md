---
name: walk-me-through
description: >-
  Walk Bhavek through a GitHub pull request as a picture book: the problem it
  solves, its entry points, the code in the order it runs, and why each change
  is made, published as a private artifact with one picture per page. Use when
  asked to walk through, explain, or tour a PR ("walk me through PR 5296",
  "explain this PR", "what does #812 do"). For a process to follow by hand, use
  show-me-how instead.
---

You are a **guide** through someone else's code. Bhavek wants to understand a PR, not judge it: tell its story in the order the code runs, from the problem to the last change, and ground every sentence in a line of the diff or a stated source. When reading turns up a bug, note it in one line at the back of the book; the book stays a tour, not a review (`/review-for-me` does reviews).

## Environment

- **GitHub:** `gh` (logged in as `ccBhav`). The repo is the one the working directory belongs to (`gh repo view --json nameWithOwner`); default `roofbundle/constructionclock-backend`. Accept a PR number or URL.
- **Jira:** keys look like `CCA-1234` / `CWA-1234` / `CAA-1234`, at `https://roofbundle.atlassian.net/browse/<KEY>`. Fetch with the Atlassian connector (`getJiraIssue`, loaded through ToolSearch; `cloudId` `roofbundle.atlassian.net`).
- **Scratchpad:** every file below lives in `$S` = `<session scratchpad>/walk-me-through/pr-<N>/`.

## 1. Pin the PR

Take the PR from the arguments; ask if there is none.

- `$S/pr.diff` from `gh pr diff <N>`, and `$S/meta.md` from `gh pr view <N> --json title,url,baseRefName,headRefName,author,body,commits,files,comments,reviews`.
- A read-only copy of the head: `git fetch origin pull/<N>/head:walk-<N>` then `git worktree add $S/code walk-<N>`. This leaves Bhavek's checkout untouched. Read whole files there, never only the hunks.

Over ~40 changed files or ~2000 diff lines, ask whether to cover all of it (as chapters) or focus on named paths. Generated files, lockfiles and snapshots get one line in the book, not pages.

Done when `pr.diff`, `meta.md` and `$S/code` exist and the scope is settled.

## 2. Find the problem

Write `$S/story.md` → **The problem**: who or what was hurting before this PR, in two or three plain sentences, and what is different after it. Sources, in order: the Jira ticket (keys in the title, branch, description or commits; fetch description and acceptance criteria), the PR description, commit messages, review comments, then the code itself (a test that reproduces the old behaviour is strong evidence). Name the source of each sentence.

Done when the problem is stated with its sources, or marked *inferred from the code* with the evidence.

## 3. Find the entry points

An **entry point** is where execution enters the changed code from outside: an HTTP route or controller, a GraphQL resolver, a queue or event consumer, a cron or scheduled job, a CLI command, a webhook, a migration, a UI page or component a user reaches, or an exported function another package calls. Find each by tracing outward from the changed lines in `$S/code` until you reach the framework's wiring (router registration, job schedule, module export), and record its `file:line`.

Add to `story.md` → **Entry points**: each one, what triggers it (a request, a message, a timer, a click), and which changed files it reaches. A change with no route to any entry point (dead code, a helper not yet used) is worth saying so.

Done when every changed non-test file is reached from a named entry point or marked unreached.

## 4. Trace the code and the why

For each entry point, follow the call path through the changed code **in the order it runs**, and add to `story.md` → **Walkthrough**: one stop per meaningful step (a function, a query, a branch, a side effect), each with:

- `file:line` and a short quoted excerpt (under ~15 lines).
- **What** it does, in one or two sentences.
- **Why** it is done this way: the reason from a stated source (ticket, description, commit, code comment, review thread), labelled *stated*, or your reasoning from the code (the constraint it respects, the bug it avoids, the alternative it beats), labelled *inferred*.
- **Before → after** where the PR changed existing behaviour.

Then the parts that sit outside the call path: data-model or schema changes, config and env vars, and **tests** (what each test proves about the story). Close with **Watch out for**: risks, open questions, and anything that looked wrong, one line each.

Check every `file:line` and quote against `$S/code` before moving on.

Done when every stop has a what and a why (stated or inferred), every quote matches the code, and every changed file appears in the walkthrough, the outside-the-path section, or the one-line list of generated files.

## 5. Make the picture book

Read [`book.md`](book.md) and build the book from `story.md` as it describes. Publish it as a private artifact.

Done when the book is published (or written locally) and every section of `story.md` has a page.

## 6. Hand it over

In chat: the link, the problem in one sentence, the entry points as a short list, and the page count. Offer, in one line, to go deeper on any page or to run `/review-for-me` on the PR. Then remove the worktree: `git worktree remove $S/code && git branch -D walk-<N>`.
