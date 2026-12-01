---
name: prod-deploy
description: Prod deploy PR for constructionclock-backend — merging `stage` into `main`. Use when asked to "make a PR merging stage into main", "prod deploy", "prod release", or to bump the release version.
---

# Prod deploy: `stage` → `main`

A prod deploy is one PR from `stage` into `main`, titled `Prod Deploy <version>`. The user picks which features ship; a feature they hold back is reverted on `stage` by its own PR before the deploy PR merges.

## Steps

1. **Sync.** `git fetch origin main stage`; local `stage` must match `origin/stage` (`git rev-list --left-right --count stage...origin/stage` is `0 0`). Check for an already-open deploy PR with `gh pr list --base main --head stage --state open` and update it rather than opening a second.

2. **List what ships.** Run [`list-release.sh`](list-release.sh) from the repo root. It prints one row per PR on `stage` not yet on `main`, sorted by ticket. Build the **release table**, one row per ticket:
   - **Ticket**: `CCA-xxxx`, or `—` for PRs with no ticket.
   - **Description**: the Jira ticket summary when the Atlassian connector answers; otherwise a plain-English line from the PR titles/bodies (titles like `stage-CCA-9727` say nothing; read the PR).
   - **PRs**: every PR for that ticket, each as a link `[#5535](https://github.com/roofbundle/constructionclock-backend/pull/5535)`, oldest first. A ticket often spans several PRs (squash series, `stage-` merges, reverts, revert-of-reverts): list them all.
   - A revert-of-revert row only re-applies older code: follow its title back to the original PR(s) and the revert, and list the whole chain (e.g. CCA-8998: #5581 original, #5586 revert, #5590 re-apply).
   - Drop tickets whose PRs net to zero (added then reverted in the same range). Leave `direct` version-bump commits out of the table.

   Print the table in the console, call out any revert or revert-of-revert, then **ask the user**: "Ship all, or remove any (e.g. `remove CCA-1234`)?" Stop and wait. Done when the user has answered.

3. **Revert held-back tickets.** Skip if the user said ship all. For each removed ticket, one revert PR into `stage` (precedent: #5586):
   - `git checkout -b revert-<ticket-lowercase> origin/stage`
   - Revert that ticket's PRs newest first: `git revert --no-edit -m 1 <sha>` for `merge` rows, `git revert --no-edit <sha>` for `squash` rows. Resolve conflicts, or stop and tell the user if they are not mechanical.
   - Squash into one commit: `Revert <TICKET> (<description>) before the production deploy`.
   - The guard hook blocks pushes: ask the user to run `! git push -u origin revert-<ticket-lowercase>`.
   - `gh pr create --base stage --title "Revert <TICKET> (<description>) before the production deploy"`, body listing the original PRs.
   - Tell the user the revert PRs must merge into `stage` before the deploy PR; once merged, the deploy PR picks them up.

4. **Version.** Compare `version` in `package.json` on `origin/main` and `origin/stage`. If equal, propose a **minor** bump (`7.9.0` → `7.10.0`) and ask: "Bump to `<minor>`. Is this correct?" Stop and wait.
   - Yes: use the minor version.
   - No: use a **major** bump instead (`7.9.0` → `8.0.0`).
   - The user names a specific version: use that.

   Edit only the `package.json` `"version"` line (`package-lock.json` is stale at 7.1.x; leave it), commit on `stage` as `bump version to <version>` (team convention: straight onto `stage`, no PR), and ask the user to run `! git push origin stage`.

5. **Deploy PR.** `gh pr create --base main --head stage --title "Prod Deploy <version>"`, or `gh pr edit <n>` for an open one. Body:

   ```markdown
   Prod deploy <version>: merges `stage` into `main`.

   ## Shipping
   | Ticket | Description | PRs |
   |---|---|---|
   | CCA-9730 | Manager and payroll admin emails | [#5535](…), [#5536](…), [#5537](…), [#5538](…) |

   ## Not shipping
   | Ticket | Description | Original PR | Revert PR |
   |---|---|---|---|
   | CCA-1234 | … | [#5501](…) | [#5599](…) |
   ```

   Include **Not shipping** only when the user removed something. Original PR lists every PR the revert undid.

6. **Report.** The deploy PR link, version, the shipping table, any revert PRs still waiting to merge, and which ones a human now needs to merge (revert PRs first, then the deploy PR). Show the release-notes draft from step 7 so the user can check it before merging.

7. **Release notes (after a human merges the deploy PR).** Confirm the merge with `gh pr view <n> --json state,mergedAt`; if not merged, stop. Then create a **draft** release; the user publishes it:

   ```bash
   gh release create <version> --target main --draft \
     --title "Prod Release v<version>" --notes-file <notes.md>
   ```

   Tag is the bare version (`7.10.0`, matching past tags so compare links work); the title carries the `v`. Notes, one line per shipping ticket in the release-table order, deploy PR last:

   ```markdown
   ## What's Changed
   * [CCA-8998](https://roofbundle.atlassian.net/browse/CCA-8998) - MYOB integration by @ccBhav in https://github.com/roofbundle/constructionclock-backend/pull/5581, https://github.com/roofbundle/constructionclock-backend/pull/5590
   * Prod Deploy 7.10.0 by @ccBhav in https://github.com/roofbundle/constructionclock-backend/pull/5596


   **Full Changelog**: https://github.com/roofbundle/constructionclock-backend/compare/<previous>...<version>
   ```

   - `by @<login>`: the PR author. A ticketless PR drops the `[CCA-x](…) - ` prefix.
   - Link the PRs that put the code on `stage` (original and any re-apply); leave out reverts of shipped code and every PR of a held-back ticket.
   - `<previous>` is the latest release tag (`gh release list --limit 1`).
   - Report the draft release URL and tell the user to publish it.

8. **Announce and release.** Pick the release's **emoji pair** (see below), then copy the Slack announcement to the clipboard (macOS), with the pair's *before* emoji on both sides:

   ```bash
   printf '%s' ':egg: Getting ready for **Prod Release** v7.10.0 :egg:' | pbcopy
   ```

   Show the message and tell the user it is on their clipboard to paste into Slack. Then tell them to release the changes themselves in the production CodePipeline, `BackendServer-production` (AWS console → CodePipeline, region ca-central-1). Claude does not post to Slack or touch the pipeline. Ask the user to say when the pipeline has finished, then stop and wait.

9. **Announce done.** Once the user says the pipeline finished and the GitHub release is published, write the done message as a small HTML page in the session scratchpad (`slack-done-<version>.html`) and `open` it in the browser. Tell the user: click the page, Cmd+A, Cmd+C, paste into Slack. Tickets, owners and PRs then paste as short links, the team's layout:

   ```html
   <!doctype html><meta charset="utf-8"><title>Slack done message 7.10.0</title>
   <body style="font-family:-apple-system,sans-serif;max-width:900px;margin:40px auto">
   <p>:hatched_chick: <b>Prod Release</b> v7.10.0 Done :hatched_chick:</p>
   <p>What's Changed</p>
   <ul><li><a href="https://roofbundle.atlassian.net/browse/CCA-8998">CCA-8998</a> - MYOB integration by <a href="https://github.com/ccBhav">@ccBhav</a> in <a href="https://github.com/roofbundle/constructionclock-backend/pull/5581">#5581</a>, <a href="https://github.com/roofbundle/constructionclock-backend/pull/5590">#5590</a></li></ul>
   </body>
   ```

   - Headline uses the same pair's *after* emoji on both sides, `Prod Release` in `<b>`.
   - One `<li>` per shipping ticket from step 7, same order and wording; ticketless PRs drop the Jira link. Leave out the deploy-PR line and the Full Changelog.

   Why a browser page: Slack keeps labelled links only from a browser copy (confirmed 2026-12-01). A plain-text clipboard can't hold them, and HTML/RTF clipboards built with AppKit pasted as plain text. Without a page, the fallback is `pbcopy` plain text with bare URLs (`**text**` is bold there; `*text*` renders italic).

10. **Monitor.** Point the user to CloudWatch Logs Insights (production error + out logs, last hour, newest first) and ask them to watch it for errors after the release:

    AWS console → CloudWatch → Logs Insights, region ca-central-1, with this query:

    ```text
    SOURCE "constructionclock-backend-production-error-log" START=-1h END=0s | SOURCE "constructionclock-backend-production-out-log" |
    fields @timestamp, @message
    | sort @timestamp desc
    | limit 1000
    ```

    The query reads log groups `constructionclock-backend-production-error-log` and `constructionclock-backend-production-out-log`. The user watches the logs; if they paste errors, help triage them against what shipped.

## Emoji pairs

Each release gets one pair: something before it evolves (the "getting ready" message) and after (the "done" message). Pick by version so both messages agree even across sessions:

```bash
echo $(( $(printf '%s' <version> | cksum | cut -d' ' -f1) % 12 + 1 ))
```

| # | Ready | Done | Story |
|---|---|---|---|
| 1 | `:egg:` | `:hatched_chick:` | egg hatches |
| 2 | `:egg:` | `:t-rex:` | dino egg hatches |
| 3 | `:seedling:` | `:deciduous_tree:` | seed grows into a tree |
| 4 | `:bug:` | `:butterfly:` | caterpillar to butterfly |
| 5 | `:new_moon:` | `:full_moon:` | moon waxes full |
| 6 | `:corn:` | `:popcorn:` | kernel pops |
| 7 | `:potato:` | `:fries:` | potato to fries |
| 8 | `:grapes:` | `:wine_glass:` | grapes age into wine |
| 9 | `:rock:` | `:gem:` | rock cut into a gem |
| 10 | `:bricks:` | `:house:` | bricks become a house |
| 11 | `:construction:` | `:rocket:` | rocket on the pad, then lift-off |
| 12 | `:hourglass_flowing_sand:` | `:white_check_mark:` | plain Ready / Done |

When adding or removing a pair, change the `% 12` to match the row count.

## Merging

A human merges every PR in this flow: revert PRs and the deploy PR. Your job ends at an open, described PR. This holds even when the user says "ship it": that means ship all features, then hand the PR back for them to merge.

## Gotchas

- Past titles drifted (`Prod Release v7.8.x`); `Prod Deploy <version>`, no `v`, is the current form (set 2026-12-01).
- A revert on `stage` before a deploy (e.g. #5586 pulling CCA-8998 MYOB before 7.9.0) can be re-applied later (#5590) and ship in the next deploy. Always name it when listing.
