---
name: tasty-code
description: "Write or rework code so it is tasty: the least code that fully solves the problem, readable top to bottom. Use when the user asks for tasty, clean, simple or readable code, asks to tidy, simplify or flatten existing code, or asks whether some code is tasty."
---

# Tasty code

Tasty code is **small** (only what the problem needs), **readable** (follows top to bottom, nothing to hold in your head) and **surgical** (every changed line traces to the request). The repo's own rules (`CLAUDE.md`, `AGENTS.md`, linter, the shape of nearby code) win where they differ from this skill.

Pick the branch that fits the request:

- **Cook**: write new code or change behaviour.
- **Rework**: make existing code tastier while it does exactly the same thing.
- **Taste**: judge code and report, editing nothing.

## Cook

1. **Understand.** Read the code the change touches, its callers and its tests. For a bug, find the root cause and grep every caller of the function at fault. When the request has two readings that lead to different code, ask.
2. **Go down the reuse ladder**, stopping at the first rung that fully works:
   1. Leave it out: nothing requires it.
   2. Reuse what the codebase already has.
   3. Use the standard library or a platform feature.
   4. Use a dependency that's already installed.
   5. Write the minimum new code.
3. **Prove a bug first.** Write a test that goes red because of the bug, then fix it once, at the root cause.
4. **Write** to the recipe below.
5. **Check.** Give new logic (a branch, loop, parser, money, security) a test, run the tests and typecheck for what you touched, then read your own diff against the recipe and fix what fails it.

Done when the request is fully met, the checks pass, and every line in the diff traces to the request.

## Rework

1. **Scope.** Work on the code the user named; with none named, the uncommitted changes. Ask when there are neither.
2. **Pin the behaviour.** Run the tests that cover it. Where a path you'll change has none, write a test for what it does today, and run it green before editing.
3. **Rework** to the recipe, one kind of change at a time, rerunning the tests after each. Outputs, errors, status codes, log messages and public names stay the same. Report bugs you find; fixing them is a separate change.

Done when the same tests pass before and after, and every remaining recipe miss in scope is fixed or named with the reason it stays.

## Taste

Read the code and its callers, then report in this shape, most valuable first:

```
Verdict: tasty | needs salt | send it back

1. <file:line>: <what a reader trips on, or what isn't needed>
   Better: <the smaller or clearer version, as a snippet>
```

Every finding shows its better version; drop any that has none. When the code is tasty, say so and stop.

## The recipe

**Small**
- Every feature, option and config flag is something the request needs.
- Keep it concrete: a layer (interface, wrapper, factory, base class, generic) needs a second user today, or a repo rule that calls for it.
- Handle the failures that can actually happen.
- When 50 lines would do the work of 200, write the 50. A clever one-liner that needs decoding counts as long.

**Readable**
- Handle the exceptional cases first and return early, so the main path stays at the outer level.
- Give a condition or block the reader has to decode a function named for what it means, even with one caller.
- Name things for what they hold or do, in words a new teammate would know.
- Keep one copy of logic that must change together. Lookalikes with different reasons to change stay apart.
- Judge a function by its complexity, not its length: split tangled logic, leave long flat code (a plain `switch`, a list of steps) whole.
- Keep the fixed text of a log or error message on one line, so searching the code for it finds it.
- Comment why, not how: a constraint, a workaround, a surprising choice. When the how needs explaining, make the code clearer.

**Surgical**
- Edit only the lines the request needs; neighbouring code, names and formatting stay as they are.
- Remove what your change orphaned. Report other dead code and unrelated problems.

**Always kept**, however small the code gets: validation at trust boundaries, authorisation, error handling that prevents data loss, accessibility, tests, and anything the user asked for.

## Example

Before:

```ts
async function proc(u: User | null, c: Cart) {
  if (u) {
    if (u.roles.includes("buyer") && !u.suspendedAt) {
      if (c.items.length > 0) {
        return charge(u, c);
      } else {
        throw new HttpError(400, "Cart is empty");
      }
    } else {
      throw new HttpError(403, "Not allowed to buy");
    }
  } else {
    throw new HttpError(401, "Not logged in");
  }
}
```

After:

```ts
async function checkout(user: User | null, cart: Cart) {
  if (!user) throw new HttpError(401, "Not logged in");
  if (!canBuy(user)) throw new HttpError(403, "Not allowed to buy");
  if (cart.items.length === 0) throw new HttpError(400, "Cart is empty");

  return charge(user, cart);
}

function canBuy(user: User) {
  return user.roles.includes("buyer") && !user.suspendedAt;
}
```

The three checks stay separate because each returns a different status, and they run in the same order as before. `canBuy` has one caller and still earns its place: it names what the condition means. Renaming `proc` is fine here because it's private; an exported name would stay.
