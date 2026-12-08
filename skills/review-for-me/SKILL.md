---
name: review-for-me
description: "Review one GitHub PR, or a stack of them, with three independent reviewers (Matt Pocock's two-axis code-review, a github-pr-review inline pass, and a plain code review), each proposing a fix for every problem it finds; verify and merge their findings and fixes, then post them as GitHub comments or save them as a private artifact."
disable-model-invocation: true
---

You are the **orchestrator**. Three reviewers work in parallel with no shared context; you pin the inputs, collect their reports, verify every finding against the diff yourself, and hand Bhavek one ranked list. Nothing reaches GitHub, Jira or an artifact without Bhavek's yes in chat.

Reviewers never post anything. They read files and may run read-only commands; only you write outward, and only after a yes.

## Environment

- **GitHub:** `gh` (logged in as `ccBhav`). The repo is the one the working directory belongs to (`gh repo view --json nameWithOwner`); default `roofbundle/constructionclock-backend`.
- **Jira:** keys look like `CCA-1234` / `CWA-1234` / `CAA-1234`, at `https://roofbundle.atlassian.net/browse/<KEY>`. Fetch with the Atlassian connector (`getJiraIssue`, loaded through ToolSearch; `cloudId` `roofbundle.atlassian.net`).
- **Scratchpad:** every file below lives in `$S` = `<session scratchpad>/review-for-me/<PR or stack name>/`. Reviewers read only from `$S` and the repo checkout.

## 1. Pin the PRs

Take the PR number(s) from the arguments; ask if there are none. For a stack, take every PR and review each against its own base.

For each PR `<N>` save:
- `$S/pr-<N>.diff` from `gh pr diff <N>`.
- `$S/pr-<N>-meta.md`: title, base ← head, author, description, check status and latest commit SHA (`gh pr view <N> --json title,baseRefName,headRefName,author,body,statusCheckRollup,commits`), plus the commit list.

Stop if a PR isn't found or its diff is empty. Over ~3000 diff lines in total, ask whether to review everything or scope to paths.

Done when every PR has a non-empty diff and a meta file in `$S`.

## 2. Gather spec and standards

**Spec** → `$S/spec.md`. Look in order: ticket keys in titles, branches, descriptions and commits (fetch description and acceptance criteria); a spec path or link Bhavek gave; a matching file under `docs/plans/`, `docs/` or `instructions/`; otherwise ask. Record any deliberate scoping the PR descriptions state, so reviewers don't report it as missing. No spec at all → write "no spec available".

**Standards** → `$S/standards.md`. Copy every file that says how code should be written: `CLAUDE.md`, `AGENTS.md`, `CODING_STANDARDS.md`, `CONTRIBUTING.md`, README conventions, `instructions/`, `.claude/`, the ESLint and Prettier configs, and the run steps of `.github/workflows/*.yml` (to show what tooling already enforces).

Done when both files exist and every ticket key found has been fetched or reported unreachable.

## 3. Launch the three reviewers

Read [`reviewers.md`](reviewers.md) and spawn all three in **one message** (Agent tool, `general-purpose`, `model: "sonnet"`), each with its prompt filled in. Each writes its report to its file in `$S` and returns the same report. Every finding in a report carries a proposed fix.

| Reviewer | Skill it follows | Report |
|---|---|---|
| A | `code-review` (Matt Pocock, two axes: Standards and Spec) | `$S/review-a.md` |
| B | `github-pr-review` (inline comments with suggestions), draft only | `$S/review-b.md` |
| C | none: a senior engineer's own review | `$S/review-c.md` |

Done when all three report files exist.

## 4. Verify and merge

Work through every finding from A, B and C against the diff and, where needed, the whole file in the checkout:

- **Verdict** for each: *confirmed* (the code is there and the claim holds), *plausible* (holds under a condition you can name) or *false positive* (say why). Run a unit test when it settles a claim cheaply.
- **Check the fix** of each confirmed or plausible finding: does it solve the problem without breaking callers, tests or the spec? Mark it *sound*, *needs change* (give the corrected fix) or *wrong* (write your own). A finding that came back without a fix gets one from you, or a note on what decision it needs.
- **Group** findings that describe the same problem across reviewers (`A3 ↔ B1 ↔ C2`); keep the strongest wording, and pick the best of their fixes (say whose, or that you merged them).
- **Keep A's axes:** label each A finding Standards or Spec.
- **Blind spots:** add anything clearly wrong that no reviewer caught, only when you are confident.
- **Rank** within each PR: must-fix (confirmed and blocking: a bug, a security or personal-data issue, a failing test, or an unmet spec "done when"), then should-fix, then nice-to-have. Drop false positives from the ranking.
- **Verdict per PR:** APPROVE, COMMENT or REQUEST_CHANGES.

Write it to `$S/findings.md`. Done when every reviewer finding has a verdict, every confirmed or plausible finding has a checked fix, and every PR has an event type.

## 5. Present

Lead with one line per PR: number, title, base ← head, ticket link, checks, and its verdict. Then per PR: the must-fix list, the should-fix list, the nice-to-haves (each finding followed by its proposed fix: the code, or the steps when it spans files), and a short "ruled out" list of false positives with the reason. Close with one totals line: findings from A, B and C, how many were shared, how many confirmed, how many must-fix.

Then ask with AskUserQuestion what to do with the findings:
- **Comment on GitHub**: a pending review per PR with inline comments, then submitted.
- **Offline artifact**: a private review page, nothing on GitHub.
- **Both**
- **Neither**: the findings stay in `$S`.

For a PR authored by `ccBhav`, recommend the artifact (or fixing the must-fixes) over commenting on your own PR.

## 6. Act on the choice

**Comment on GitHub** (per PR, after showing exactly what will post):
1. Build comments from the confirmed and plausible findings only. Each has `path`, `line` (and `start_line`), `side`, the body, and the checked fix: a ```suggestion block when it replaces lines in the commented range, otherwise the change described in the body. Only lines inside that PR's diff.
2. Show every file:line, comment body, the event type and the overall message, and get an explicit yes through AskUserQuestion.
3. Create a **pending** review: `gh api repos/<owner>/<repo>/pulls/<N>/reviews` with `commit_id` = the latest SHA, `-f` for strings, `-F` for line numbers, quoted `'comments[][…]'` params. Then submit it through `…/reviews/<REVIEW_ID>/events` with the event type.

**Offline artifact:** call the claude-artifacts `guide` tool (intent `other`, then the `pages` and `design` topics) and publish one page with `publish_version`: per-PR verdicts, must-fix / should-fix / nice-to-have with each finding's proposed fix, ruled-out findings, and links to the PRs and tickets. It starts private to Bhavek; give the link. If the artifacts server isn't connected, write `$S/review.html` and give its full path.

Done when the chosen outputs exist and Bhavek has the links or paths.

## 7. Offer the description rewrite

In one line, offer to rewrite each PR's description in the `pr-description` format (`~/.claude/skills/pr-description/SKILL.md`), carrying the verdict into its Code Review Notes and keeping anything the current description holds that the rewrite would lose (deploy notes, stack lines, screenshots). Replace a description only after a yes, with `gh pr edit <N> --body-file`.
