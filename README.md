# skills

My personal [Claude Code](https://claude.com/claude-code) skills.

## Skills

| Skill | What it does |
|-------|--------------|
| [`bulletproof`](skills/bulletproof/SKILL.md) | Applies and enforces the Bulletproof six-layer domain architecture (entities, storage, gateway, useCase, transport, setup) with SOLID boundaries. |
| [`cc-pr-review`](skills/cc-pr-review/SKILL.md) | Reviews a `constructionclock-backend` PR with two independent reviewers plus a comparer, then rewrites the PR description in the team format. |
| [`deploy-devops-to-prod`](skills/deploy-devops-to-prod/SKILL.md) | Runs a `cc-devops` prod deploy: lists what ships from `staging` for sign-off, opens the `staging` → `master` PR, creates and explains a CloudFormation change set for every production stack the release touches (never executes one), then checks the stacks and drafts the release and Slack messages. |
| [`lore`](skills/lore/SKILL.md) | Tells the "lore" of a function: its last 5 changes, what it does, and a diagram of its callers. |
| [`move-dev-to-stage`](skills/move-dev-to-stage/SKILL.md) | Backports a merged `dev` PR and every other `dev` commit for its Jira ticket to `stage`: cherry-picks them one by one onto `stage-<ticket>`, resolves conflicts for stage, verifies, and opens a PR whose body lists the commits and each conflict resolution. |
| [`pr-description`](skills/pr-description/SKILL.md) | Writes a PR description in the team format, commits with it, and opens a PR into `stage`. |
| [`pre-release-plan`](skills/pre-release-plan/SKILL.md) | Tracks everything a ticket needs outside the code before dev, stage and prod (secrets, devops, data, third parties, follow-up tickets) in one ledger with a status per environment, then guides you through the open tasks with `show-me-how`, asking for proof of each. |
| [`prod-deploy`](skills/prod-deploy/SKILL.md) | Runs a `constructionclock-backend` prod deploy: lists what ships for sign-off (never reverts), bumps the version, opens the `stage` → `main` PR, and drafts the release notes and Slack messages. |
| [`review-for-me`](skills/review-for-me/SKILL.md) | Reviews one GitHub PR or a stack with five named reviewers (Matt: two-axis code-review, Gitty: inline github-pr-review pass, Jack: plain senior review, Stan: checks every ticket requirement, Hawk: security review), each proposing a fix for every finding; verifies and ranks the findings and fixes, and publishes them as a private web artifact that opens with what the ticket asked and what was built. Posts GitHub comments on request. |
| [`sdk-design-patterns`](skills/sdk-design-patterns/SKILL.md) | Designs or reviews TypeScript/JavaScript/Go client SDKs: ergonomics, typed errors, versioning and deprecation, OpenAPI code generation, testing, and a faker-backed mock package for consumers. |
| [`show-me-how`](skills/show-me-how/SKILL.md) | Walks you through a process one step at a time for you to do yourself: short bolded steps, proof (screenshot or copied output) after each, a diagnosis with fix options on failure, and a saved walkthrough you can follow again. |
| [`summerize-app`](skills/summerize-app/SKILL.md) | Writes a `SUMMARY.md` outlining what an app does, its endpoints, and how its components interact. |
| [`tasty-code`](skills/tasty-code/SKILL.md) | Writes, reworks or judges code for taste: the least code that fully solves the problem, readable top to bottom, with every changed line tracing to the request. |
| [`walk-me-through`](skills/walk-me-through/SKILL.md) | Walks you through a GitHub PR as a picture book: the problem it solves, its entry points, the code in the order it runs and why each change is made, one picture per page, published as a private artifact. |

## Install

### With the `skills` CLI

Install everything:

```bash
npx skills add ccBhav/skills
```

Install one skill:

```bash
npx skills add ccBhav/skills --skill lore
```

### As a Claude Code plugin

```
/plugin marketplace add ccBhav/skills
/plugin install ccbhav-skills@ccbhav-skills
```

### Manually

Copy a skill folder into `~/.claude/skills/` (all projects) or `.claude/skills/` (one project):

```bash
git clone https://github.com/ccBhav/skills.git
cp -R skills/skills/lore ~/.claude/skills/
```

## Adding a skill

1. Create `skills/<name>/SKILL.md` with `name` and `description` frontmatter.
2. Add `./skills/<name>` to the `skills` list in [`.claude-plugin/marketplace.json`](.claude-plugin/marketplace.json).
3. Add a row to the table above.
