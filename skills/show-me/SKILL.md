---
name: show-me
description: Place interactive mouse, keyboard, and gesture instructions on a user's macOS screen, including point, click, double-click, scroll, drag, type, shortcut, hover, and multi-step walkthroughs. Use when the user says “show me,” asks where or how to interact, needs visual guidance in an app/browser/IDE, or has just vibe-coded/built a tool and needs help understanding, starting, deploying, or touring its features without the agent taking control.
---

# Show Me

Guide the user on their actual screen instead of describing locations in prose. ShowMe never performs the demonstrated click, scroll, drag, or typing action.

## Workflow

1. Identify the user's immediate goal and the interaction each step requires.
2. Inspect the real screen and, when relevant, the repository, runtime, or deployment configuration. Never invent a command, provider, control, or coordinate.
3. Locate targets using a current screenshot, accessibility tree, DOM, or other trustworthy UI evidence.
4. Use one step for a single target. Use 2–7 ordered steps for a task or product tour.
5. Prefer `--rect` for concrete controls and `--x --y` for loose areas. A rectangle improves placement but is not drawn on screen.
6. Run `--dry-run` when coordinates were transformed or computed, then display the guide and let the user advance or close it.

Do not click, scroll, drag, type, deploy, or move the user's real pointer unless the user separately authorizes that action.

## Interaction selection

| User action | `action` | Extra parameter |
|---|---|---|
| Notice an area | `point` | None |
| Click once | `click` | None |
| Open by double-clicking | `double-click` | None |
| Scroll content | `scroll` | `direction`: up, down, left, or right |
| Drag something | `drag` | `direction`: up, down, left, or right |
| Enter text | `type` | None |
| Press a keyboard shortcut | `shortcut` | `shortcut`: `cmd+shift+p` or `⌘⇧P` |
| Reveal hover UI | `hover` | None |

Use the exact interaction the user must perform. Do not label a double-click as a generic click or use `point` when action is required.

## Commands

Resolve bundled paths relative to this `SKILL.md`. The examples below assume the current directory is the skill directory.

```bash
./scripts/showme --rect 760,420,128,44 --action click --message "Click Share"
./scripts/showme --rect 80,326,120,20 --action double-click --message "Double-click the feature folder"
./scripts/showme --x 92% --y 78% --action scroll --direction down --message "Scroll to see more settings"
./scripts/showme --rect 420,260,540,44 --action shortcut --shortcut "cmd+shift+p" --message "Open the command palette"
```

For a walkthrough, pass an ordered JSON array. Each step accepts `x`/`y`, `rect`, or `cursor: true`, plus `message`, `action`, optional `direction`, and `shortcut` for shortcut actions:

```bash
./scripts/showme --steps '[{"rect":"760,420,128,44","action":"click","message":"Open Share"},{"x":"92%","y":"78%","action":"scroll","direction":"down","message":"Scroll for advanced options"}]'
```

ShowMe remains visible until the user clicks **Next**, **Done**, or close. The user can select or copy the message and drag the card out of the way without moving the target. Do not pass `--duration` unless the caller specifically needs a safety timeout.

The skill is self-contained. On first use, the wrapper builds the bundled Swift runtime; run `./scripts/showme --build` to build it explicitly.

## Vibe-coding handoff

When the user has just built a tool or asks how to understand, start, deploy, or explore it, read [references/vibe-coding-handoff.md](references/vibe-coding-handoff.md) and select the smallest relevant preset. Base every step on verified project and screen evidence.

## Coordinate contract

- Treat coordinates as screen points on the selected display.
- Default to the top-left origin used by screenshots.
- Accept percentages for resilient loose targets, such as `--x 62% --y 38%`.
- Use `--origin bottom-left` only for AppKit-style coordinates.
- Use `--screen main` unless another display is known.

## Message guidance

Write a short instruction from the user's point of view. Pair the verb with the declared action.

- Good: `Double-click the feature folder`, `Scroll down for deployment settings`
- Avoid: `The target element is located here`, `Coordinate 820 by 440`

Before drawing computed coordinates, validate them:

```bash
./scripts/showme --rect 760,420,128,44 --action click --message "Click Share" --dry-run
```
