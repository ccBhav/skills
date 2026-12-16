---
name: deploy-devops-to-prod
description: Prod deploy for roofbundle/cc-devops (CloudFormation): list what ships from `staging` for sign-off, open or update the `staging` → `master` PR titled `Prod Deploy <version>` with a ticket table, create a CloudFormation change set for every production stack the release touches and show what each would change, then after the human merges and executes, check the stacks, draft the GitHub release and the Slack messages. Use when asked to deploy devops to prod, release cc-devops, merge devops staging into master, or create the prod change sets. For constructionclock-backend use prod-deploy instead.
---

# DevOps prod deploy: `staging` → `master`

cc-devops is Infrastructure-as-Code: CloudFormation templates under `Infrastructure/`, deployed by hand. Work flows `dev` → `staging` → `master` through merge PRs. A prod deploy is one PR from `staging` into `master`, plus a change set on every production stack whose template changed.

**Claude never changes production.** It creates change sets (which change nothing until executed) and reads stack state. The human merges the PR and runs `execute-change-set`. This holds when the user says "ship it": that approves the list, not an execution.

Work in the user's cc-devops checkout (find it with `git remote -v` showing `roofbundle/cc-devops`; usually `~/workspaces/devops/cc-devops`). Don't switch its branch: read `origin/staging` and `origin/master` with `git show` and `git diff`, and write templates you need on disk to the session scratchpad.

## Steps

1. **Sync.** `git fetch origin master staging dev`. Note the `origin/staging` head SHA: every later step reads that commit, and step 4 re-checks it. Look for an open deploy PR with `gh pr list --base master --head staging --state open` and update it rather than opening a second (`Staging -> master` PRs from before this skill count).

2. **List what ships.** From the repo root run [`list-release.sh`](list-release.sh). It prints one row per feature PR on `staging` not yet on `master` (the `dev` → `staging` promotion PRs are skipped), then any commit pushed straight to `staging`. Build the **release table**, one row per ticket:
   - **Ticket**: `CCA-xxxx`, or `—` for PRs with no ticket.
   - **Description**: the Jira summary when the Atlassian connector answers; otherwise a plain-English line from the PR title and body.
   - **PRs**: every PR for that ticket as a link `[#31](https://github.com/roofbundle/cc-devops/pull/31)`, oldest first, with each author.
   - Call out reverts and re-applies (CCA-9011: #29, reverted by #30, re-done in #31). Drop a ticket whose PRs net to zero.

   Then build the **template table** from `git diff --stat origin/master origin/staging -- Infrastructure/`: each changed template with the tickets that touched it, and its target:
   - `Infrastructure/[1-4]-*.yaml|yml` and `Infrastructure/4-builds/*`: **production stack**, change set in step 5.
   - `Infrastructure/engineering/*`: **staging only**, nothing to do in production.
   - `Infrastructure/extra/*`: **ask the user** whether a production stack runs it.
   - `4-PACKAGES.yaml`: **account-global**, one stack for every environment; a change set there touches all of them, say so.
   - `2-ROLES.yaml`: **do not update by CloudFormation** (its own description). Mark it; step 5 treats it specially.

   Also list every runbook in `documents/` that the range changed: their production sections hold manual steps (secret keys, restarts) that step 7 repeats.

   Print both tables, then ask: "Does everything look good to ship?" Stop and wait. If the user wants to hold something back, stop the deploy: don't revert, offer to, or explain how. They fix `staging` by hand and restart the skill.

3. **Version.** cc-devops has no `package.json`; the version is the release tag. Read the latest with `gh release list --limit 1` (or `git tag --sort=-v:refname | head -1`). Propose a **minor** bump and ask with AskUserQuestion: "Release as `<version>`?" with options **Yes** (minor, `1.2.0` → `1.3.0`), **Major bump** and **Patch bump**, real numbers filled in. With no tag yet, propose `1.0.0`. Stop and wait.

4. **Deploy PR.** Re-fetch; if `origin/staging` moved since step 1, say what landed and redo step 2. Then `gh pr create --base master --head staging --title "Prod Deploy <version>"` with the body below, or `gh pr edit <n> --title … --body-file …` for an open one:

   ```markdown
   Prod deploy <version>: merges `staging` into `master` (`<staging sha>`).

   ## Shipping
   | Ticket | Description | PRs |
   |---|---|---|
   | CCA-9871 | Job documents S3 bucket, KMS key and backend access | [#28](…) @ccBhav |

   ## Production stacks
   | Template | Stack | Change set | Adds | Modifies | Removes | Replaces |
   |---|---|---|---|---|---|---|

   ## Manual steps after executing
   - (from the runbooks; "none" when there are none)
   ```

   Fill the stacks table after step 5 and edit the body again.

5. **Change sets.** Ask the user for an AWS profile that can use CloudFormation (the `default` profile is `constructionclock-s3-manager`, which can't), and check it with `aws sts get-caller-identity --profile <p>`. Region is always `ca-central-1`. Then for each template in the template table bound for production:

   a. **Find its stack.** Look in [`stacks.md`](stacks.md) first. If the template isn't there, list the stacks (`aws cloudformation describe-stacks --query "Stacks[].{n:StackName,p:Parameters}"`) and pick those with `Environment=production` whose `get-template --template-stage Original` body matches `git show origin/master:<path>` (or, failing an exact match, whose `Description` matches). Confirm the match with the user and add the row to `stacks.md`. No production stack yet means a **new** stack: ask the user whether to create it now, and use `--change-set-type CREATE` with every parameter supplied by them.

   b. **Parameters.** Every parameter the stack already has: `ParameterKey=<k>,UsePreviousValue=true`. A new parameter with no `Default`: ask the user. A removed one: leave it out.

   c. **Create** from the staging head, never `--use-previous-template` (templates with the `AWS::LanguageExtensions` transform freeze old values into it):

      ```bash
      git show <staging sha>:<path> > "$SCRATCH/<file>"
      aws cloudformation create-change-set --region ca-central-1 --profile <p> \
        --stack-name <stack> --change-set-name prod-deploy-<version with dots as dashes> \
        --template-body "file://$SCRATCH/<file>" \
        --parameters <…> --capabilities CAPABILITY_NAMED_IAM CAPABILITY_AUTO_EXPAND \
        --description "Prod Deploy <version> (<staging sha>)"
      aws cloudformation wait change-set-create-complete --region ca-central-1 --profile <p> \
        --stack-name <stack> --change-set-name <name>
      ```

      A template over 51,200 bytes needs `--template-url`: ask the user which S3 bucket to upload it to. A change set that fails with "didn't contain changes" means production already runs this template: record it as **no changes** and delete the change set.

   d. **Read it.** `aws cloudformation describe-change-set …` and list every change: action (Add, Modify, Remove, Dynamic), logical id, resource type, `Replacement` (True, Conditional, False) and the properties that changed. Flag at the top, per stack: any **Remove**, any **Replacement True or Conditional** (the resource is recreated; for a `Retain` resource the old one is orphaned and the new one starts empty), any change to an IAM role, policy, KMS key policy or bucket policy, and anything that touches networking (`1-VPC.yaml`).

   e. **`2-ROLES.yaml`.** Create its change set like the others so the user sees it. If it holds only **Add** changes, say it is safe only with their explicit yes. If it holds any **Modify** or **Remove**, recommend not executing it and doing the role change by hand instead.

   Show the result as one table per stack, the flags first, and update the PR body's stacks table.

6. **Hand over.** Give the deploy PR link, version, both tables and the change-set summary, then say what the human does, in this order:
   1. Merge the deploy PR.
   2. Execute the change sets in the order of the template's number prefix (`1-` before `2-` before `3-` before `4-`, `4-builds/` last), each with `aws cloudformation execute-change-set --region ca-central-1 --stack-name <stack> --change-set-name <name>`, waiting for each to finish. Give them the exact commands.
   3. Do the manual steps from the runbooks.

   Then copy the "getting ready" Slack message (step 9) and ask the user to say when the change sets have run. Stop and wait.

7. **Check the stacks.** For each stack with a change set: `describe-stacks` must show `UPDATE_COMPLETE` (or `CREATE_COMPLETE`), and `describe-change-set` must show `ExecutionStatus: EXECUTE_COMPLETE`. Print the stack's events since the execution started (`describe-stack-events`, newest first, until the first event of this update) and pull out any `*_FAILED` reason. `UPDATE_ROLLBACK_COMPLETE` or a change set still `AVAILABLE` is a failure or a skipped stack: report it plainly and stop before the release. Repeat each manual step from the runbooks and ask the user whether it is done.

8. **Release (after the merge and a clean step 7).** Confirm with `gh pr view <n> --json state,mergeCommit`; if not merged, stop. Create a **draft** release on the merge commit; the user publishes it:

   ```bash
   gh release create <version> --target master --draft \
     --title "DevOps Prod Release v<version>" --notes-file <notes.md>
   ```

   ```markdown
   ## What's Changed
   * [CCA-9871](https://roofbundle.atlassian.net/browse/CCA-9871) - Job documents S3 bucket, KMS key and backend access by @ccBhav in https://github.com/roofbundle/cc-devops/pull/28
   * Prod Deploy <version> by @<deployer> in https://github.com/roofbundle/cc-devops/pull/<n>

   ## Production stacks
   * `cc-production-job-documents`: 4-JOB-DOCUMENTS.yaml (created)

   **Full Changelog**: https://github.com/roofbundle/cc-devops/compare/<previous>...<version>
   ```

   Tag is the bare version, title carries the `v`. One line per shipping ticket in release-table order; leave out reverts of code that didn't ship; a ticketless PR drops the `[CCA-x](…) - ` prefix. Drop the Full Changelog line on the first release. Report the draft URL and tell the user to publish it.

9. **Slack.** Pick the **emoji pair** for the version (table below). The "getting ready" message goes on the clipboard in step 6:

   ```bash
   printf '%s' ':construction: Getting ready for **DevOps Prod Release** v1.3.0 :construction:' | pbcopy
   ```

   After step 8, write the "done" message as a small HTML page in the session scratchpad (`slack-devops-done-<version>.html`) and `open` it. Tell the user: click the page, Cmd+A, Cmd+C, paste into Slack (Slack keeps labelled links only from a browser copy). The page has `<p>:rocket: <b>DevOps Prod Release</b> v1.3.0 Done :rocket:</p>`, `<p>What's Changed</p>`, then one `<li>` per shipping ticket from step 8 (ticket linked to Jira, `by` the author linked to GitHub, `in` each PR linked as `#28`), then `<p>Stacks updated</p>` and one `<li>` per stack. Claude never posts to Slack.

## Emoji pairs

Pick by version so both messages agree across sessions:

```bash
echo $(( $(printf '%s' <version> | cksum | cut -d' ' -f1) % 6 + 1 ))
```

| # | Ready | Done |
|---|---|---|
| 1 | `:construction:` | `:rocket:` |
| 2 | `:bricks:` | `:house:` |
| 3 | `:seedling:` | `:deciduous_tree:` |
| 4 | `:rock:` | `:gem:` |
| 5 | `:egg:` | `:hatched_chick:` |
| 6 | `:hourglass_flowing_sand:` | `:white_check_mark:` |

When adding or removing a pair, change the `% 6` to match the row count.

## Gotchas

- `engineering/engineering-APPSandBUILDS.yaml` is what **staging** runs; a change there has no production stack. The reverse also bites: a change to `3-APPS.yaml` or `4-builds/*` that was only tested on staging was tested through the engineering template, so say whether that template got the same change.
- The README still describes the old flat layout (`APPS.yaml`, `BUILDS.yml`, `BUILDS-prod.yaml`). The numbered layout under `Infrastructure/` on `staging` is current.
- `4-JOB-DOCUMENTS.yaml` in production refuses to deploy unless `EnableStrictPrincipalDeny=true` and `DenyAdminsKeyUse=true`, and the deploying identity must be in `AdministratorArns`. Ask for both when creating the stack.
- Stack outputs often go by hand into the `production/backend` Secrets Manager secret (`EXPORT_QUEUE_URL`, `S3_BUCKET_JOB_DOCUMENTS`, `KMS_KEY_JOB_DOCUMENTS`), and the backend must restart to read them. The deploy goes green either way: the runbook step is what makes it work.
- Change sets expire only when deleted. If `staging` moves after step 5, delete the old ones (`delete-change-set`) and create them again from the new head; never leave the user two change sets for one stack.
