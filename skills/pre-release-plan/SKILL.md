---
name: pre-release-plan
description: "Pre-release plan for a ticket: track everything that must be done outside the code before it reaches dev, stage or prod (secrets, devops, data, third-party setup, follow-up tickets), then guide the user through it with proof. Use when asked for a pre-release plan or release checklist, when told to remember something for a release (\"prod needs X before this ships\"), or when asked whether a ticket is ready for dev, stage or prod."
---

# Pre-release plan

One **ledger** per ticket holds every task a release needs that merging the code won't do, with a separate status for each environment. A task done on stage is still open on prod.

The user does the tasks; you find them, track them and check the **proof**. Merging and deploying belong to `move-dev-to-stage`, `prod-deploy` and `deploy-devops-to-prod`.

## Environments

| Env | Backend branch | cc-devops branch | Secret |
|---|---|---|---|
| dev | `dev` | `dev` | `dev/backend` |
| stage | `stage` | `staging` | `staging/backend` |
| prod | `main` | `master` | `production/backend` |

Region is `ca-central-1`. For any other repo, read its branches and secret names from its own docs and config, and confirm them with the user.

## The ledger

`~/.release-plans/<KEY>.md`: one place, because the same repo has many checkouts. No ticket: use a short kebab-case name. Create it from [`ledger.md`](ledger.md); when it exists, update it and keep every status and proof already recorded.

- **Status**, per environment: `todo`, `done` (with proof and date), `n/a` (with the reason).
- **Proof** is something you saw: the output or screenshot the user sent, or a read-only check you ran. "I did it" leaves the task `todo`.
- Write key names and where a value comes from. Secret values never go in the ledger, the chat or a ticket.

Pick the branch that fits the request:

- **Plan** a ticket, or no ledger exists yet → step 1.
- **Remember** a task → add the row to the ledger, ask which environments need it only if that's unclear, show the row, stop.
- **Ready for `<env>`?** → step 1 to refresh the ledger, then step 3.
- **Guide me** through `<env>` → step 2.

## 1. Find the work

Collect the ticket's whole change: its Jira ticket (description, comments, links), every PR naming the key in the backend, cc-devops and any other repo it touches, and their diffs. Open PRs count. `git fetch` first, and read refs with `git show` / `git diff` so the user's checkout stays on its branch.

Pick `<base>` and `<head>` for the ticket's own change: the PR's merge base and head, or the target and source branches when the whole branch ships.

Go through every category. Each one ends as tasks or as a "none" line saying what you checked:

1. **Secrets and config.** Run [`scan-config-keys.sh`](scan-config-keys.sh) `<base> <head>` in each code repo: it lists config key names in head that base lacks. `KEY` rows are read from the environment. `MAYBE` rows are names in quotes; read the code to decide. The script can't see keys destructured from the environment, renamed keys, or keys whose value must change: look for those in the diff. For each real key, record where its value comes from (stack output, vendor dashboard, generated) and what breaks without it.
2. **DevOps.** cc-devops changes, and anything the code assumes exists: bucket, queue, KMS key, IAM grant, Lambda, schedule, alarm, domain. Read the matching runbook in cc-devops `documents/`. Stage runs `Infrastructure/engineering/engineering-APPSandBUILDS.yaml`, so check that a change to the prod templates has its stage twin. No PR for something the code needs is itself a task.
3. **Data.** New files in `db/seeds/` run on their own when the backend boots, so the task is a MongoDB Atlas snapshot **before** the deploy and a check of the data after. Include new indexes on large collections, and backfills run by hand.
4. **Third parties.** Webhook URLs, OAuth redirect URIs, API scopes, price ids, templates, allow-lists: sandbox and live accounts are set up separately.
5. **Order and flags.** Other tickets, repos or app releases that must ship first, lambdas or packages to publish, feature flags and who gets them.
6. **Follow-up tickets.** Work left out on purpose: TODOs added in the diff, unresolved PR comments, temporary flags and code to remove, items "for later" in the ticket. Mark each **before release** or **after release**. Search Jira for an existing ticket first; then show the user the title and one-line description of each missing one, and create them only after they say yes.
7. **After the deploy.** What to check in the environment to know it works, and how to undo it, including what a rollback leaves behind.

Then set the order: a task that produces a value comes before the one that uses it (stack → its output → secret key → deploy, or restart if the code is already out).

Show the user the ledger's tasks as one table with a column per environment, the open questions, and the path. Ask what's missing: they know about manual changes no diff shows.

Done when all seven categories have tasks or a "none" line, and every task names its environments, owner and proof.

## 2. Guide

Call the Skill tool for `show-me-how` and follow it, with the ledger's open tasks for that one environment as the steps, in order. Tasks for after the deploy come after a step where the user deploys.

- Name the environment in every step title: `Step 2 of 6: add secrets to SM (stage)`. Production steps carry its ⚠️ line.
- A step's **Proof needed** is the task's proof from the ledger.
- When a proof passes, set that environment to `done` in the ledger with the date and what you saw, before giving the next step.
- For a cc-devops production stack, the step is to run `deploy-devops-to-prod`; its finished stack check is the proof.

### The secrets step

Tell the user to open **Secrets Manager** → `<env>/backend` → **Retrieve secret value** → **Edit**, add each **key** in the **Key/value** tab, and **Save**. Then ask for this as proof, with the full path to [`check-secret-keys.sh`](check-secret-keys.sh) and a profile that can read the secret filled in:

```bash
{ AWS_PROFILE=<profile> <skill dir>/check-secret-keys.sh staging/backend KEY_ONE KEY_TWO; echo "exit code: $?"; } 2>&1 | pbcopy
```

It prints each key as `OK`, `MISSING`, `EMPTY` or `UNREADABLE`, never a value. A screenshot of the secret page shows every value: ask for this output instead.

- `UNREADABLE` says nothing about the key: the profile, region, secret name or connection failed. If it can't be fixed, the fallback proof is the key names typed out by the user plus a fresh `LastChangedDate` from `aws secretsmanager describe-secret --region ca-central-1 --secret-id <env>/backend --query LastChangedDate`. Record it as the weaker proof it is.
- `OK` proves the key exists, not that the value is right. Ask the user to confirm it is this environment's value and not one copied from another.
- Values must be text. The backend trims every value at boot, so a bare number or `true` typed in the **Plaintext** tab stops it from starting; the **Key/value** tab always saves text.
- The backend reads secrets only at boot. A key added after the deploy needs a restart, which is its own step.
- A missing key often still deploys green and fails later, so a healthy deploy is not proof.

## 3. Ready or not

For one ticket, use its ledger. For a whole prod release, list the shipping tickets with `prod-deploy`'s `list-release.sh` and read every ledger; a ticket with no ledger counts as **not checked**, never as ready.

Answer first, then the reasons:

- **Ready**: every task due before the deploy is `done` with proof or `n/a` for that environment, and every **before release** follow-up is closed.
- **Not ready**: list each open task, its owner and what it blocks.

Follow with what is still due after the deploy. When not ready, offer to start the guide (step 2) at the first open task.
