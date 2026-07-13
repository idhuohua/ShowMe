---
name: show-me
description: Draw a short-lived visual beacon on the user's macOS screen from an AI coding or computer-use agent. Use when the user says "show me", asks where to click, asks for visual guidance in an app or browser, or when an agent has identified a UI element and should point it out without clicking it.
---

# Show Me

Use this skill to guide the user visually instead of describing a screen location in words.

## Workflow

1. Locate the target with the tools already available to the agent, such as a screenshot, browser inspection, accessibility tree, or UI coordinates.
2. Prefer a rectangle for concrete controls: buttons, input fields, menu items, tabs, and icons.
3. Use a point only when the target is a loose visual area.
4. Draw the beacon and stop. Do not click, drag, type, or move the user's pointer unless the user explicitly asks for that separate action.

## Command

From this repository, call:

```bash
./skills/show-me/scripts/showme --rect 760,420,128,44 --message "Click this button"
./skills/show-me/scripts/showme --x 820 --y 440 --message "Look here"
./skills/show-me/scripts/showme --cursor --message "Your pointer is here"
```

If this skill folder is copied outside the repository, set `SHOWME_BIN` to the absolute path of the ShowMe runner:

```bash
SHOWME_BIN=/Users/xr.wuye/Documents/ShowMe/scripts/showme ./scripts/showme --demo
```

## Coordinate Contract

- Coordinates are screen points on the selected display.
- The default origin is the top-left corner, matching screenshot coordinates used by most AI tools.
- Percentages are accepted for resilient calls, such as `--x 62% --y 38%`.
- Use `--origin bottom-left` only when coordinates come from AppKit or another bottom-left coordinate system.
- Use `--screen main` unless the target is known to be on another display.

## Message Guidance

Use short, concrete labels from the user's point of view:

- Good: `Click Share`, `Use this search field`, `This is the export menu`
- Avoid: `The target element is located here`, `Coordinate 820 by 440`

## Validation

Before drawing, run `--dry-run` when coordinates were transformed or computed:

```bash
./skills/show-me/scripts/showme --rect 760,420,128,44 --message "Click Share" --dry-run
```
