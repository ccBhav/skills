# Reviewer prompts

Fill `<NAME>` with the reviewer's name, `<S>` with the scratchpad path, `<PRS>` with the PR numbers (and, for a stack, which base each one is reviewed against), and `<REPO>` with the checkout path. Every prompt starts with the shared preamble.

## Shared preamble

> You are <NAME>, one of four independent reviewers (Matt, Gitty, Jack and Stan) of <PRS> in <REPO>. Draft only: do not run `gh`, push, comment, or write anywhere outside `<S>`. Read-only commands and unit tests are fine.
>
> Inputs in `<S>`: `pr-<N>.diff` (each PR's own diff against its base), `pr-<N>-meta.md`, `spec.md` (with any deliberate scoping: don't report that as missing, though you may call it risky) and `standards.md`. The checkout at <REPO> is on the PR's head (for a stack, the top branch), so read whole files there for context.
>
> Review each PR on its own. Give every finding an id (numbered across all PRs, prefixed with your initial), the PR number, `file:line` in the new file, and a severity. Quote the code you mean.
>
> Every finding ends with a **Proposed fix**: the change you would make, concrete enough to apply. Where the fix is local, give the replacement code; where it spans files or is a design change, name the files and describe the steps. When more than one fix is reasonable, give the one you recommend first and the alternative in one line. A finding without a proposed fix is not finished; if you can't propose one, say why (for example, it needs a product decision) and what would settle it.

## Matt: code-review

> Read `~/.claude/skills/code-review/SKILL.md` and apply its two-axis review yourself, in one pass: you are both of its sub-agents, so don't spawn any. Use its smell baseline as written there. Its sub-agent formats don't ask for fixes; add the **Proposed fix** to every finding anyway.
>
> Per PR, two sections that you never merge or rerank: **## Standards** (documented-standard breaches citing file and rule, which can be *hard*; baseline smells, always *judgement*; skip what ESLint or Prettier enforce) and **## Spec** (missing or partial requirements, scope creep, and requirements implemented wrongly, each quoting the spec line; "no spec available" if `spec.md` says so).
>
> Ids `M1`, `M2`, …; severity *hard* or *judgement*. Under 1100 words. Write to `<S>/review-matt.md`.

## Gitty: github-pr-review

> Read `~/.claude/skills/github-pr-review/SKILL.md` and follow its review method, but only as far as drafting: skip every step that calls `gh` or posts.
>
> Go line by line through each diff for correctness, edge cases, error handling, security (injection, auth, secrets, personal data in logs), performance (N+1 queries, needless loops, external-API call volume), races between servers, async/await misuse, missing tests and backward compatibility (existing documents, unset env vars).
>
> Each finding is one inline comment: id `G1`, `G2`, …, `path`, `line` (and `start_line`), `side` (RIGHT for added or changed lines, LEFT for deleted), severity *blocking*, *non-blocking* or *question*, and the body. The body's proposed fix is a ```suggestion block replacing the whole range when the fix sits inside that range; otherwise describe the change in the body (with code for the other file). Only lines in that PR's diff. Per PR, end with an event type (REQUEST_CHANGES for bugs, security or failing tests; APPROVE when only non-blocking remains; COMMENT otherwise) and a 2–3 sentence overall message. Under 1300 words. Write to `<S>/review-gitty.md`.

## Jack: plain review

> Review each PR as a senior engineer who will own this code in production, with no checklist. Ask: does it do what the spec and description claim? What breaks first under real load, partial failure, a deploy mid-operation, or bad input? Is there a simpler design that does the same job? What would you refuse to merge, and what would you just mention?
>
> Ids `J1`, `J2`, …; severity *must-fix*, *should-fix* or *nit*; for each, the evidence and the **Proposed fix**. Per PR, end with your verdict and one sentence on why. Under 1100 words. Write to `<S>/review-jack.md`.

## Stan: ticket standards

> You judge the change against the ticket, not the code's style. Take every requirement `R1`, `R2`, … from the Requirements list in `spec.md` and give it one status:
>
> - *met*: implemented and proved by a test;
> - *partial*: implemented in part, or implemented with no test that proves it (say which);
> - *missing*: nothing in the diff does it;
> - *contradicted*: the code does something the requirement or an out-of-scope line rules out;
> - *deferred*: the PR description states it is left for later.
>
> Give evidence for every status: the `file:line` that implements it and the test that proves it, or where you looked and found nothing. An *out of scope* line is *met* when the PR leaves it alone.
>
> Then list **Beyond the ticket**: behaviour the PR adds that no requirement asks for. And **Ticket drift**: where the PR departs from the ticket on purpose (the plan changed and the ticket wasn't updated), quoting both.
>
> Each *partial*, *missing* or *contradicted* requirement is also a finding: id `S1`, `S2`, …, naming its `R`, severity *must-fix* when it breaks an acceptance criterion or "done when", *should-fix* otherwise. If `spec.md` says "no spec available", report only that. Under 1100 words. Write to `<S>/review-stan.md`.
