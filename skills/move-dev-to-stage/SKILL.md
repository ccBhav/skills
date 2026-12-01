---
name: move-dev-to-stage
description: Backport a merged dev pull request to stage. Takes a dev PR (number or URL) and a Jira ticket key (e.g. CCA-8960 or a roofbundle.atlassian.net/browse/... URL), sweeps dev for any other commits mentioning the key, cherry-picks the whole set onto a new stage-<ticket> branch resolving conflicts, keeps each authored commit as its own commit (no squash), then pushes the branch and opens a PR into stage titled "stage-<KEY>" whose body is the backport report. Use when asked to backport, port, or cherry-pick a PR or ticket from dev to stage.
---

# Backport a Jira ticket from dev to stage

`dev` is ~1700 commits ahead of `stage`. A ticket's commits therefore often depend on
neighbouring work that never reached `stage`. The job is not "replay the patches" — it is
"land this ticket's *intent* on stage as working code, and say clearly where you deviated."

## 1. Collect the two inputs

This skill takes **two** inputs and needs both before touching git:

- the **dev PR** — a number (`4855`, `#4855`) or a github PR URL
- the **Jira ticket key** — `CCA-8960`, or a `roofbundle.atlassian.net/browse/...` URL to extract it from

If either is missing from the request, **ask for it**. Neither substitutes for the other: don't
go looking for the PR by grepping dev for the key, and don't infer the key from the PR title — a
mismatch between the two is exactly the thing worth catching before any commits move.

The PR is the starting point for the commit list, which step 3 then widens by sweeping dev for the
key; the ticket supplies the branch name and the PR title. If the user names several dev PRs
for one ticket, treat them as one candidate list and carry them all onto the same branch.

## 2. Take the commits from the dev PR

```bash
gh pr view <n> --json number,title,url,state,baseRefName,headRefName,mergeCommit,commits
```

Keep `url` — step 10's PR body links back to it.

Three things must hold before you pick anything:

- `state` is `MERGED` — an open or closed-unmerged PR has nothing stable to backport
- `baseRefName` is `dev` — a PR merged into some other branch is not what this skill backports
- the PR references the ticket key in its title or `headRefName`

If any fails, **stop and ask the user** rather than guessing.

Now work out what shape the PR took on dev, because that decides how it is cherry-picked:

```bash
git rev-list --parents -n 1 <mergeCommit.oid>
```

- **three shas** (commit + two parents) → a merge commit. Do not pick the merge itself — pick the
  authored commits inside it, oldest first, so each lands on stage with its own message:
  `git log --format=%h --no-merges --reverse <sha>^1..<sha>^2`. Those are reachable from dev
  (they are ancestors of the merge). `-m 1` would put a `Merge pull request #NNNN` subject on stage.
- **two shas** → a squash merge. Cherry-pick `<mergeCommit.oid>` normally.
- **no merge commit, or a rebase merge** → the PR's commits landed on dev individually. Use the
  `commits` list from `gh pr view`, oldest first, and confirm each one is actually reachable from
  dev before picking it.

Confirm the picks are on dev and not already on stage (`+` = missing from stage, `-` = already there):

```bash
git merge-base --is-ancestor <sha> origin/dev && echo on-dev || echo not-on-dev
git cherry -v origin/stage origin/dev | grep -i '<short sha or KEY>'
```

For a **squash** merge, the PR's own `commits` list is the *branch* history, not dev's. Those shas
are **not** reachable from dev — their content lives inside the squash commit. Do not pick both;
that is a guaranteed conflict with itself. (For a true merge commit the inner commits *are* on dev,
and they are what you pick, instead of the merge.)

See what each candidate actually contains before picking it:

```bash
git log --oneline <sha>^1..<sha>^2     # commits inside a merge commit
git show --stat --format='' <sha>      # files it touches
```

## 3. Sweep dev for the ticket's other commits

The named PR is the starting point, not the whole ticket. Follow-up fixes, revert-and-redo work
and a second PR under the same key are common, and shipping the first PR alone lands a known-broken
version of the ticket on stage. Always sweep:

```bash
# Everything on dev mentioning the key, oldest first
git log --oneline --grep='<KEY>' -i --reverse origin/dev

# Same, but only what stage is still missing (+ = missing, - = already there)
git cherry -v origin/stage origin/dev | grep -i '<KEY>'
```

Subtract what the named PR already covers — its merge/squash commit and the commits inside it —
and classify what is left:

- **Merge commits** (`Merge pull request #NNNN from roofbundle/<KEY>-...`) — another PR for the same
  ticket. Run it through step 2's checks, then pick the authored commits inside it, not the merge.
- **Squash commits** (`... (#NNNN)`) — pick normally.
- **Authored commits inside a merge** — these show up in the grep alongside their merge. They are
  the picks for that merge (never pick both the merge and its inner commits).
- **Feature-branch commits of a squash-merged PR** — these show up under `--all` but are *not*
  reachable from dev; their content is already inside the squash commit. Confirm before
  discarding:

```bash
git merge-base --is-ancestor <sha> origin/dev && echo on-dev || echo not-on-dev
```

- **Commits that merely *mention* the key** — a message like `bug(punches) unrelated, see CCA-8960`
  touches other work. `git show --stat` decides: if the diff is nothing to do with the ticket, leave
  it out and say so when you list the sweep results.

Revert pairs (a PR and the PR that reverted it) net to nothing — confirm with a scoped
`git diff <before-PR> <after-revert> -- <ticket files>` and drop both rather than replaying them.

Merge the survivors into the candidate list from step 2 and order the whole list by commit date —
dev's chronology is what makes the picks apply. A later fix picked before the thing it fixes will
conflict for no reason.

If the sweep turns up commits the user did not mention, **list them and what you concluded about
each** before branching. Anything already on stage per `git cherry` is dropped from the list.

## 4. Check for unmerged prerequisites BEFORE branching

This is the step that saves the most time. For every file the candidate commits touch, ask whether it
even exists on stage, and whether the symbols it uses exist there:

```bash
for f in <files from the diffstat>; do
  printf "%-45s stage=%s dev=%s\n" "$f" \
    "$(git cat-file -e stage:$f 2>/dev/null && echo Y || echo n)" \
    "$(git cat-file -e origin/dev:$f 2>/dev/null && echo Y || echo n)"
done
```

`stage=n dev=Y` on a file a candidate *modifies* (not adds) means the feature it belongs to was
never merged to stage. Find what introduced it and how big that gap is:

```bash
git log --oneline --diff-filter=A origin/dev -- <file>   # what added it
git log --oneline origin/stage..origin/dev -- <file>     # unmerged commits touching it
```

**If the ticket depends on an unmerged feature, stop and ask the user** how to proceed —
bring the prerequisite too, land the ticket inert, or reconsider the backport. Do not silently
pick one. The prerequisite is frequently *another ticket* that should be backported first.

## 5. Branch and cherry-pick

Branch name is `stage-<jira key lowercased>` — the key from step 1, never the dev PR number and
never the dev branch name (matches existing `stage-cca-9074`):

```bash
git checkout -b stage-cca-8960 stage
```

Pick in chronological order, **one at a time** — a failed pick blocks all later ones with
"cherry-picking is not possible because you have unmerged files", so batching wastes a round trip.

```bash
git cherry-pick <sha>             # authored commit (from inside a merge), or a squash commit
```

Never `-m 1`: every pick is a single-parent commit, so each one keeps its authored message.

`--continue` opens an editor; suppress it:

```bash
git add <resolved files>
git -c core.editor=true cherry-pick --continue
```

## 6. Resolving conflicts

Read `git status --short` codes: `UU` = both modified, `DU`/`UD` = modify/delete.

**Record every conflict the moment you resolve it** — file, the commit being picked, and what you
did. Reconstructing this afterwards is guesswork: the final diff shows the end state, not which
pick fought with what. Capture the file list before you `git add`:

```bash
git diff --name-only --diff-filter=U        # files still conflicted in this pick
```

These rows become the conflicts table in step 9.

- **`DU` / "deleted in HEAD and modified in <sha>"** — the file doesn't exist on stage. This is
  the unmerged-prerequisite signal from step 4, not a normal conflict. Go back to step 4.
- **`UU` from cross-branch API drift** — the common real case. dev and stage expose different
  helper APIs, so dev's literal text won't work on stage.
  **Resolve to the correct end state for stage, not to dev's characters.** Check how the rest of
  stage calls the helper (`git grep -n '<symbol>' stage --`) and match that convention. Confirm
  the export actually exists on stage before importing it.
- **Drop hunks that reference symbols stage lacks** when they're unrelated to the ticket — but
  say so in the deviation bullets under step 9's table.
- **Later commits in the same set may fix the very line you just resolved.** Check whether a
  subsequent PR in your list already corrects it, and prefer that end state. If your resolution
  pre-applies a later commit, that commit becomes empty:

```bash
git diff --cached --stat        # empty output => this pick is a no-op
git cherry-pick --skip          # skip it; report it as skipped
```

Do not use `--allow-empty` to preserve an empty commit — reviewers read it as a mistake.

## 7. Verify

Cherry-picks that apply cleanly still produce broken code. Always run these:

```bash
# 1. No leftover markers
grep -rn '^<<<<<<<\|^>>>>>>>' --include='*.js' . --exclude-dir=node_modules

# 2. Syntax of every changed file (needs no node_modules)
for f in $(git diff --name-only stage..HEAD | grep '\.js$'); do
  node --check "$f" && echo "ok $f" || echo "FAIL $f"
done

# 3. Compare against dev — the only remaining delta should be out-of-scope commits
git diff HEAD origin/dev -- <the specific ticket files> | grep '^[-+]' | grep -v '^[-+][-+]'
```

Scope that third check to the ticket's files. A bare `git diff HEAD origin/dev` is swamped by the ~1700
unrelated commits and tells you nothing.

**Also verify that referenced identifiers resolve.** A cherry-pick can wire up a constant that
doesn't exist on stage, and syntax checks won't catch it — `foo.BAR.BAZ` silently yields
`undefined`. Resolve them for real with a throwaway node script, e.g. for action-log constants:

```bash
node -e '
const c = require("./constants/actionLog"), fs = require("fs");
for (const f of ["routes/xero.js","routes/quickBooks.js"]) {
  for (const m of fs.readFileSync(f,"utf8").matchAll(/actionLogConst\.([A-Z_]+)\.([A-Z_]+)/g))
    console.log(c[m[1]]?.[m[2]] === undefined ? "UNDEFINED "+m[0] : "ok "+m[0]);
}'
```

Run the relevant unit tests if `node_modules` is present. If it isn't, **say so** rather than
implying the tests passed — `require()` smoke tests fail on a missing `mongoose`, which is
environmental, not a code defect.

## 8. Keep the commits — do not squash

The branch lands on stage as **the individual cherry-picked commits**, one per authored dev
commit, in dev's order. Do not `git reset --soft`, squash, or reword them: each commit keeps its
authored subject and message, so `git log` on stage reads like dev did.

Check the history before pushing:

```bash
git log --format='%h %s' --reverse stage..HEAD
```

- one commit per pick, authored subjects only — no `Merge pull request #NNNN` lines (that means
  a merge was picked with `-m 1`; redo it as the inner commits)
- no empty commits — a no-op pick is `--skip`ped (step 6), not kept

Picks skipped as no-ops are still listed in step 9's table, marked `(skipped, no-op)` in the
message cell.

## 9. Report

The report is a table of what moved — one row per commit, with its sha and its message — plus a
second table of any merge conflicts. No prose walk-through.

```markdown
| Commit  | Message                                            |
| ------- | -------------------------------------------------- |
| a1b2c3d | chore(xero) add export mapping table                |
| b2c3d4e | feat(xero) log export events to the action log      |
| e4f5g6h | bug(xero) use the encrypted tenant id when mapping  |
```

Use the **dev** sha and the **authored** commit message — not the merge subject, and not the new
sha the cherry-pick generated. Order it chronologically. For a merge commit
that carried several authored commits, give each one its own row.

```bash
git log --format='| %h | %s |' --reverse <sha>^1..<sha>^2   # rows from inside a merge
git log -1 --format='| %h | %s |' <sha>                     # squash/normal commit
```

Do not pad the commit table with extra columns or a prose walk-through of the picks.

Below the two tables, two more things go in as short bullets, and only when they are non-empty —
leaving them out would misreport the work, so they are not optional when they apply:

- anything you deliberately did differently from dev (an omitted hunk, a rewritten call), one line each
- anything you could not verify (tests not run, an import resolved by hand), one line each

Then, in the chat only, note the number of commits on the branch and confirm that `stage` and any
pre-existing branches were left untouched.

Write it to a file as you go — step 10 passes that file straight to `gh pr create`, so compose it
once rather than twice:

```bash
# reuse the scratchpad dir; do not litter the repo
REPORT=<scratchpad>/pr-body-<key>.md
```

The file is the whole PR body. Its shape, in full:

```markdown
Backport of [CCA-8960] from dev PR https://github.com/roofbundle/<repo>/pull/4855

| Commit  | Message                                            |
| ------- | -------------------------------------------------- |
| a1b2c3d | chore(xero) add export mapping table                |
| b2c3d4e | feat(xero) log export events to the action log      |

**Merge conflicts**

| File                  | Commit  | Resolution                                                        |
| --------------------- | ------- | ----------------------------------------------------------------- |
| `services/xero.js`    | b2c3d4e | stage's `getTenant` takes no options arg — kept stage's signature, applied dev's body |
| `constants/index.js`  | e4f5g6h | both added keys to the same block — kept both, dev's above stage's |

**Deviations from dev**
- `routes/xero.js` — dropped the `logUsage` hunk; `usageService` does not exist on stage

**Not verified**
- unit tests not run (no `node_modules` in this checkout)
```

Use the full `url` from step 2 so the link is clickable from the PR page; a bare `#4855` resolves
to *this* repo's PR numbering and can point at something unrelated.

The conflicts table is the part a backport reviewer actually reads — it is the only code in the
branch that no one has reviewed before. One row per conflicted file per pick, so a file that
conflicted twice gets two rows. The resolution cell says what you chose and why in one line, not
"resolved conflict" — a row that could describe any conflict is worth no rows at all.

**Merge conflicts** is always present. If nothing conflicted, keep the heading and put a single
line under it (`No merge conflicts.`) rather than dropping it silently — "clean cherry-pick" is
information the reviewer wants, and an absent section reads as an oversight. The other two bold
sections are dropped entirely when they have no entries; never leave an empty heading.

## 10. Push and open the PR

The report is only useful where the reviewer reads it, so it becomes the PR body. Do this only
after step 7's verification passes and step 8's history check is clean.

Push the branch and nothing else. Never `--force`, and never push `stage`:

```bash
git push -u origin stage-<key>
```

Open the PR **against `stage`** — the default base is the repo's default branch, so `--base` is
not optional here. Title is `stage-` followed by the Jira key in its uppercase Jira form
(`stage-CCA-8960`) — no summary, no brackets. Body is the step 9 report:

```bash
gh pr create \
  --base stage \
  --head stage-<key> \
  --title "stage-CCA-8960" \
  --body-file "$REPORT"
```

Use `--body-file`, not `--body`. The report contains backticks, quotes and `$` from code
snippets, and passing it as a shell argument mangles it.

The body is the step 9 file exactly as written: the dev PR link, the commit table, the conflicts
table, and the two bullet sections if they have entries. Nothing else.

Then report the PR URL that `gh` prints.

Two things to get right:

- **Do not open the PR as a draft unless asked.** A draft that nobody is asked to look at is
  how a half-verified backport sits for a week.
- **If verification was incomplete, say so in the PR body, not only in the chat.** Unrun tests
  (no `node_modules`) or hand-resolved imports belong in the body — the chat message is gone by
  the time anyone reviews. Never imply tests passed when they did not run.

`git push` and `gh pr create` are deliberately *not* in this skill's allowed permissions: they
are the first outward-facing, non-local steps, so let them prompt.

## Recovery

Nothing is committed until `--continue` succeeds, so unwinding is cheap:

```bash
git cherry-pick --abort
git checkout <previous branch> && git branch -D stage-<key>
```

A bad pick that already committed is cheap to undo before pushing — drop back past it via the reflog:

```bash
git reset --hard 'stage-<key>@{1}'
```

Once step 10 has pushed, unwinding stops being purely local — the branch and PR are visible to
CI and reviewers. Close the PR and delete the remote branch rather than force-pushing over it,
and only after saying what you are doing:

```bash
gh pr close <number> --delete-branch
```

`--delete-branch` deletes the **local** branch of that name as well as the remote one. If you are
about to re-push a rebuilt branch under the same name, note its tip sha first and recreate it
afterwards (`git branch stage-<key> <sha>`).
