# The picture book

A **picture book** is a short run of pages, each one idea: a big picture on top, a few plain sentences under it. Bhavek turns the pages in order and understands the PR by the end. The words take about ten minutes to read; the pictures carry the structure.

## Before writing

Call the claude-artifacts `guide` tool with intent `other`, then read its `pages`, `design` and `diagrams` topics. They set the rules the page must meet; follow them over anything here that conflicts.

## Pages

In this order. One page per stop is the default; merge small neighbouring stops so the book stays between about 6 and 20 pages (chapters per entry point for a big PR).

1. **Cover:** the PR title, `#N`, author, base ← head, links to the PR and the ticket, and the story in one sentence.
2. **The problem:** a picture of the world before (the user, system or data that was hurting) and the sentences from `story.md`, with their sources.
3. **The big picture:** every entry point and the changed modules as boxes, arrows for the call paths, changed parts highlighted. This is the map the later pages zoom into; each later page repeats a small version of it with its own stop lit.
4. **Entry points:** one page per entry point: what triggers it (drawn as the actor: a person, a timer, a queue) and where it lands in the code.
5. **Walkthrough:** one page per stop, in run order. The picture is a small diagram of what happens at that stop (data going in and out, a decision branch, a before → after); under it the what, the why with its *stated* or *inferred* label, and the excerpt as a collapsed code block with its `file:line` linked to the PR's Files tab (`https://github.com/<owner>/<repo>/pull/<N>/files`).
6. **Outside the path:** data model, config and env vars, each as its own page when it matters.
7. **How we know it works:** the tests, each as one line saying what it proves.
8. **Watch out for:** the risks, open questions and anything that looked wrong.
9. **The end:** the story again in three sentences, and a page index.

## Pictures

- Draw each picture as inline SVG: simple shapes, rounded boxes, arrows, a stick figure or an icon for actors, two or three colours, and generous whitespace. One idea per picture; label every box with the real name from the code.
- Keep the same colour for the same thing on every page (one entry point, one module, one data store), and one highlight colour for "changed in this PR".
- Every picture has a one-line caption.

## Reading

- One page on screen at a time, with Previous and Next buttons, the left and right arrow keys, a page counter, and dots to jump. It reads well on a phone.
- Large type and short sentences: at most about 60 words of prose on a page, plain words, the jargon defined the first time it appears.

## Publish

Write the page to `$S/book.html`, then publish it with `publish_version` (title `Walkthrough: #<N> <short title>`, icon `book`) and save the slug and version to `$S/artifact.json`. On a second run for the same PR, republish to that slug with the saved version as `base_version`. It starts private to Bhavek. If the artifacts server isn't connected, keep `$S/book.html` and give its full path.
