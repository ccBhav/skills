---
name: review-for-me
description: "Review one GitHub PR, or a stack of them, with five independent reviewers (Matt runs Matt Pocock's two-axis code-review, Gitty a github-pr-review inline pass, Jack a plain code review, Stan a check against the ticket, Hawk a security review), each proposing a fix for every problem it finds; verify and merge their findings and fixes, then publish them as a private web artifact that opens with what the ticket asked and what was built, with GitHub comments on request."
disable-model-invocation: true
---

You are the **orchestrator**. Five reviewers, Matt, Gitty, Jack, Stan and Hawk, work in parallel with no shared context; you pin the inputs, collect their reports, verify every finding against the diff yourself, and hand Bhavek one ranked list. The findings always go out as a private web artifact, which only Bhavek can see until it's shared; nothing reaches GitHub or Jira without Bhavek's yes in chat.

Reviewers never post anything. They read files and may run read-only commands; only you write outward: the private artifact on your own, anything else only after a yes.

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

**Spec** → `$S/spec.md`. Look in order: ticket keys in titles, branches, descriptions and commits (fetch description and acceptance criteria); a spec path or link Bhavek gave; a matching file under `docs/plans/`, `docs/` or `instructions/`; otherwise ask. Under a **Requirements** heading, list every requirement as a numbered line `R1`, `R2`, … quoting the ticket: each acceptance criterion, each "done when", each behaviour the description commits to, and each out-of-scope line (marked *out of scope*). Record any deliberate scoping the PR descriptions state, so reviewers don't report it as missing. No spec at all → write "no spec available".

**Standards** → `$S/standards.md`. Copy every file that says how code should be written: `CLAUDE.md`, `AGENTS.md`, `CODING_STANDARDS.md`, `CONTRIBUTING.md`, README conventions, `instructions/`, `.claude/`, the ESLint and Prettier configs, and the run steps of `.github/workflows/*.yml` (to show what tooling already enforces).

Done when both files exist and every ticket key found has been fetched or reported unreachable.

## 3. Launch the five reviewers

Read [`reviewers.md`](reviewers.md) and spawn all five in **one message** (Agent tool, `general-purpose`, `model: "sonnet"`, with `name` and `description` set to the reviewer's name), each with its prompt filled in. Call them by name in everything you write: findings ids carry their initial (`M`, `G`, `J`, `S`, `H`). Each writes its report to its file in `$S` and returns the same report. Every finding in a report carries a proposed fix.

| Reviewer | Skill it follows | Report |
|---|---|---|
| Matt | `code-review` (Matt Pocock, two axes: Standards and Spec) | `$S/review-matt.md` |
| Gitty | `github-pr-review` (inline comments with suggestions), draft only | `$S/review-gitty.md` |
| Jack | none: a senior engineer's own review | `$S/review-jack.md` |
| Stan | none: checks the change against every ticket requirement in `spec.md` | `$S/review-stan.md` |
| Hawk | none: a security review (auth, tenant isolation, injection, secrets, personal data) | `$S/review-hawk.md` |

Done when all five report files exist.

## 4. Verify and merge

Work through every finding from Matt, Gitty, Jack, Stan and Hawk against the diff and, where needed, the whole file in the checkout:

- **Verdict** for each: *confirmed* (the code is there and the claim holds), *plausible* (holds under a condition you can name) or *false positive* (say why). Run a unit test when it settles a claim cheaply.
- **Check the fix** of each confirmed or plausible finding: does it solve the problem without breaking callers, tests or the spec? Mark it *sound*, *needs change* (give the corrected fix) or *wrong* (write your own). A finding that came back without a fix gets one from you, or a note on what decision it needs.
- **Group** findings that describe the same problem across reviewers (`M3 ↔ G1 ↔ J2 ↔ H1`); keep the strongest wording, and pick the best of their fixes (say whose, or that you merged them).
- **Keep Matt's axes:** label each of Matt's findings Standards or Spec.
- **Check Stan's ticket table:** confirm or correct the status of every requirement against the code and tests, and write the corrected table into `findings.md` with a two- or three-sentence summary of what the ticket asked and another of what the PRs built. Every requirement not *met* or *deferred* carries a checked **How to meet it** (Stan's, corrected, or your own when you changed its status): the change and the test that would make it *met*. A requirement Matt also reported on the Spec axis is one group.
- **Check Hawk's attack paths:** a security finding is *confirmed* only when you can follow Hawk's path from the entry point to the sink in the code; one that depends on a caller, middleware or config you can't see is *plausible*, naming what would have to be true. Keep Hawk's severity *critical* or *high* as must-fix once confirmed.
- **Blind spots:** add anything clearly wrong that no reviewer caught, only when you are confident.
- **Rank** within each PR: must-fix (confirmed and blocking: a bug, a security or personal-data issue, a failing test, or an unmet spec "done when"), then should-fix, then nice-to-have. Drop false positives from the ranking.
- **Verdict per PR:** APPROVE, COMMENT or REQUEST_CHANGES.

Write it to `$S/findings.md`. Done when every reviewer finding has a verdict, every confirmed or plausible finding has a checked fix, every requirement has a checked status (and every unmet one a checked way to meet it), and every PR has an event type.

## 5. Publish the findings as a web artifact

Publish without asking: the page starts private to Bhavek.

1. Call the claude-artifacts `guide` tool with intent `other`, then read its `pages` and `design` topics.
2. Build one self-contained HTML page from `$S/findings.md`, written to `$S/review.html`:
   - **Header:** the PR or stack name, the date, and the totals: findings from Matt, Gitty, Jack, Stan and Hawk, how many were shared, how many confirmed, how many must-fix, and how many requirements are met.
   - **Ticket vs implementation**, before any findings: the ticket linked to Jira, **What the ticket asked** (the summary) beside **What was built** (the summary), then the requirements table: each `R` with its quoted requirement, its status (*met*, *partial*, *missing*, *contradicted*, *deferred*) as a coloured badge, and its evidence linked (the implementing `file:line` and the test). Under each *partial*, *missing* or *contradicted* row, its **How to meet it**: the steps or code, and the test to add. Under it, **Beyond the ticket** (scope creep) and **Ticket drift** (where the PR departs from the ticket on purpose), each a short list, or "none". With no spec, say so in this section.
   - **One section per PR:** number and title linked to the PR, base ← head, the ticket linked to Jira, checks, the latest commit SHA, and the verdict (APPROVE, COMMENT or REQUEST_CHANGES) as a badge.
   - **Findings** under must-fix, should-fix and nice-to-have. Each finding shows its `file:line` linked to the line in the PR (`https://github.com/<owner>/<repo>/pull/<N>/files`), which reviewers raised it by name (`Matt M3 · Gitty G1 · Jack J2 · Stan S1 · Hawk H1`), the requirement it touches (`R4`), Matt's axis (Standards or Spec) where it applies, the verdict (confirmed or plausible, with the condition), the quoted code, and the **proposed fix** as a code block, or as steps when it spans files.
   - **Ruled out:** the false positives, each with its reason, collapsed by default.
3. Publish with `publish_version` (title `Review: <PR or stack name>`, icon `review`) and save the returned slug and version to `$S/artifact.json`. On a re-run for the same PRs, republish to that slug with the saved version as `base_version` instead of creating a second page.
4. If the artifacts server isn't connected, keep `$S/review.html` and give its full path instead.

Done when the page is published (or written) and every confirmed or plausible finding appears on it with its fix.

## 6. Report and offer GitHub comments

In chat, give the artifact link, then one line per PR (number, title, verdict, and must-fix count), the totals line, and one line on the ticket: how many requirements are met, and which are missing or contradicted, each with its how-to-meet-it in a few words. Don't repeat the full findings: they're on the page.

Then ask with AskUserQuestion whether to also comment on GitHub: **Comment on GitHub** (a pending review per PR with inline comments, then submitted) or **Artifact only**. For a PR authored by `ccBhav`, recommend Artifact only (or fixing the must-fixes) over commenting on your own PR.

**Comment on GitHub** (per PR, after showing exactly what will post):
1. Build comments from the confirmed and plausible findings only. Each has `path`, `line` (and `start_line`), `side`, the body, and the checked fix: a ```suggestion block when it replaces lines in the commented range, otherwise the change described in the body. Only lines inside that PR's diff.
2. Show every file:line, comment body, the event type and the overall message, and get an explicit yes through AskUserQuestion.
3. Create a **pending** review: `gh api repos/<owner>/<repo>/pulls/<N>/reviews` with `commit_id` = the latest SHA, `-f` for strings, `-F` for line numbers, quoted `'comments[][…]'` params. Then submit it through `…/reviews/<REVIEW_ID>/events` with the event type, and link the submitted review from the chat reply.

Done when Bhavek has the artifact link and, if chosen, the submitted reviews.

## 7. Offer the description rewrite

In one line, offer to rewrite each PR's description in the `pr-description` format (`~/.claude/skills/pr-description/SKILL.md`), carrying the verdict into its Code Review Notes and keeping anything the current description holds that the rewrite would lose (deploy notes, stack lines, screenshots). Replace a description only after a yes, with `gh pr edit <N> --body-file`.
