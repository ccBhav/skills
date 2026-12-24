# <KEY>: <title>

- **Ticket:** <url>
- **PRs:** <repo#number, state, target branch>
- **Updated:** YYYY-MM-DD

## Before the deploy

In the order to do them.

| # | Type | Task | Why it's needed | Owner | Proof needed | dev | stage | prod |
|---|---|---|---|---|---|---|---|---|
| 1 | devops | Create the queue stack | The secret in 2 is its output | <name> | Stack shows CREATE_COMPLETE | todo | todo | todo |
| 2 | secret | Add `EXAMPLE_QUEUE_URL` to `<env>/backend` (value: stack output) | Exports fail without it | <name> | `check-secret-keys.sh` prints OK | todo | todo | todo |

## After the deploy

| # | Type | Task | Owner | Proof needed | dev | stage | prod |
|---|---|---|---|---|---|---|---|

## Follow-up tickets

| Ticket | What | When | Status |
|---|---|---|---|
| <KEY or "not created"> | <one line> | before release / after release | open |

## Checked, nothing needed

- <category>: none; <what was checked>

## Rollback

- <how to undo it, and what stays behind>

## Open questions

- <question, who can answer it>

## Proof log

- YYYY-MM-DD, <env>, task <#>: <what was seen> (<path to the walkthrough, if any>)
