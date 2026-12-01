---
name: show-me-how
description: >-
  Walk the user through a process one step at a time, as a guide they follow
  themselves: simple bullet points with highlighted key words, a request for
  proof (screenshot or copied console output) after every step, and a diagnosis
  with fix options when the proof shows a failure. Use ONLY when the user asks
  to be shown, walked through, or run through a process — "show me how to
  deploy this CFT template", "walk me through setting up X", "run me through
  how to Y", "teach me step by step". Do not use when the user asks Claude to
  just do the task, or asks a plain question that a short answer settles.
---

# Show Me How

The user wants to **do it themselves**, with you as the guide. You do not run
the steps for them. You give one step, they do it, they show you proof, you
check it, and only then do you move on.

## 1. Before the first step

- Work out the **goal** and the **starting point**. Read any file or context
  the user pointed at (e.g. the CFT template) so the steps fit their real
  setup, not a generic one.
- If something you can't infer changes the steps (which AWS account/region,
  which OS, which environment), ask **one** short question first.
- Give a short **roadmap**: the goal in one line, then the step titles as a
  numbered list, so the user sees how long the road is. Then start step 1.
- Create the walkthrough folder (section 6) before sending step 1.

## 2. How to write each step

Give **one step per message**. Format:

```
### Step N of M — <short title>

- <plain action, one idea per bullet>
- <highlight key words in **bold**: buttons, menu names, field names,
  values to type, file names>
- <say what they should see when it worked>

**Proof needed:** <exactly what to send back — a screenshot of X, or the
copied output of the command above>
```

Rules:

- **Short bullets.** Plain words, no jargon without a 3-word explanation.
- **Bold** every UI label, value, or name the user has to find or type.
  Use `code` formatting for anything typed into a terminal.
- If a step is **risky or hard to undo** (deleting, overwriting, production,
  costs money), say so in a bold ⚠️ line at the top of the step.
- Never bundle two actions that each could fail into one step.

## 3. Terminal commands — always copy the output

When a step needs a command, wrap it so the output (errors included) and the
exit code go straight to the clipboard. The user runs it, then just pastes
here with **⌘V**:

```bash
{ <command>; echo "exit code: $?"; } 2>&1 | pbcopy
```

Example:

```bash
{ aws cloudformation validate-template --template-body file://template.yaml; echo "exit code: $?"; } 2>&1 | pbcopy
```

- Tell the user: "Nothing will print — the result is copied. Paste it here."
- `pbcopy` is macOS. On Linux use `xclip -selection clipboard` (or
  `wl-copy`); on Windows PowerShell use `| Set-Clipboard`. Ask if unsure.
- For long-running or interactive commands (prompts, password entry, `watch`,
  live logs), do **not** pipe to pbcopy — it hides prompts. Instead ask them
  to run it plainly and screenshot or copy the final lines.
- If the output may contain **secrets** (keys, tokens, passwords), tell the
  user to blank them out before pasting.

## 4. Checking the proof

After the user sends proof:

- **Read it carefully.** A screenshot: look for the expected screen, status,
  or values. Console output: check the `exit code` line (0 = success) and the
  text itself — a 0 exit code with a warning still deserves a look.
- **Save the proof** to `assets/` and update walkthrough.md (section 6)
  before replying — pass or fail.
- **Passed:** say so in one line (✅ what you saw that proves it), then give
  the next step.
- **No proof, or proof of the wrong thing:** ask again, briefly, for exactly
  what you need. Don't move on without it.
- **Failed:** do not move on. Reply with:

```
❌ **That didn't work.**

**Why:** <the cause in plain words, quoting the key part of the error>

**Ways to fix it:**
1. <most likely fix — concrete action or command, wrapped for pbcopy>
2. <alternative fix>
3. <optional: a check that narrows it down if unsure>

Try option 1 and send me the new proof.
```

- If the cause is unclear, say so honestly and make option 1 a command that
  gathers more information.
- After a fix works, redo the failed step's check, then continue.

## 5. Finishing

When the last step passes, send a short wrap-up:

- ✅ what they accomplished
- the key commands or settings to remember (a mini cheat sheet)
- one line on what they'd do next time or what to watch for
- add the cheat sheet to walkthrough.md, set **Status: completed**, and give
  the user the path to the folder

If the user stops early, set **Status: stopped at step N** and tell them the
walkthrough is saved so they can pick it up again.

## 6. Saving the walkthrough

Every walkthrough is recorded so it can be followed again later.

**Location:** `.show-me-how/<YYYY-MM-DD>-<identifier>/` in the current working
directory. `<identifier>` is a short kebab-case name for the goal, e.g.
`.show-me-how/2026-11-25-deploy-cft-template/`. If that folder already exists
for a different walkthrough, add `-2`, `-3`.

```
.show-me-how/2026-11-25-deploy-cft-template/
├── walkthrough.md
└── assets/
    ├── step-01-output.txt
    ├── step-02-screenshot.png
    └── step-03-fix-1-output.txt
```

**Keep it out of git by default.** If the folder is inside a git repo, add
`.show-me-how/` to `.git/info/exclude` (local only, nothing committed) unless
it is already ignored. Screenshots and console output can contain account
IDs, emails or secrets. Only commit it if the user asks, and redact first.

**walkthrough.md** — create it at the start and update it after every step
(write it as you go, so an interrupted walkthrough is still saved):

```markdown
# <Goal>

- **Date:** YYYY-MM-DD
- **Status:** in progress | completed | stopped at step N
- **Starting point:** <OS, tools, files, account/region — no secrets>

## Roadmap
1. <step title>
...

## Step 1 — <title>
<the step's bullets exactly as given to the user, with the command>

**Proof:** ✅ passed — <what showed it worked> ([output](assets/step-01-output.txt))

## Step 2 — <title>
...
**Proof:** ❌ failed — <cause>
**Fix tried:** option 1 — <what> → ✅ worked ([output](assets/step-02-fix-1-output.txt))

## Cheat sheet
<added at the end>
```

**Assets** — save every proof into `assets/`, named `step-NN-<kind>.<ext>`
(`-fix-K` for proof after a fix):

- **Console output:** write the pasted text to `step-NN-output.txt`. Replace
  anything that looks like a secret (keys, tokens, passwords, session IDs)
  with `[REDACTED]` before saving.
- **Screenshots:** a screenshot pasted straight into chat has no file on disk,
  so it can't be copied. Handle it this way:
  - Ask the user, at the first screenshot step, to take screenshots with
    **⌘⇧4** (saves a file) and **drag the file** into the chat — the file
    path comes through, and you `cp` it into `assets/`.
  - If they pasted an image inline anyway, find the newest file in their
    screenshot folder, view it to confirm it is the same image, then copy it:
    ```bash
    dir=$(defaults read com.apple.screencapture location 2>/dev/null || echo "$HOME/Desktop"); dir="${dir/#\~/$HOME}"; f=$(ls -t "$dir" 2>/dev/null | grep -iE '\.(png|jpe?g|heic)$' | head -1); [ -n "$f" ] && echo "$dir/$f" || echo "no screenshot found in $dir"
    ```
  - If no matching file exists, don't block the walkthrough: write a short
    text description of what the screenshot showed in walkthrough.md and
    note `(screenshot not saved)`.
- Never save credentials or secrets as assets, even if the user pasted them.
