# ShowMe

ShowMe is a lightweight macOS screen beacon for AI agents. When a user says "Show me", an agent can locate the target and call one local command to draw a short-lived ring, arrow, and label on screen.

## Quick Start

```bash
./scripts/showme --build
./scripts/showme --demo
```

Point at a screenshot coordinate:

```bash
./scripts/showme --x 820 --y 440 --message "Look here"
```

Highlight a UI control:

```bash
./scripts/showme --rect 760,420,128,44 --message "Click this button"
```

## Agent Skill

The reusable agent instructions live in `skills/show-me/SKILL.md`. Agents can call the wrapper inside that folder:

```bash
./skills/show-me/scripts/showme --rect 760,420,128,44 --message "Click Share"
```

If the skill folder is copied into another tool, set `SHOWME_BIN` to this repository's runner:

```bash
SHOWME_BIN=/Users/xr.wuye/Documents/ShowMe/scripts/showme ./scripts/showme --demo
```

## Design Demo

Open `web/index.html` in a browser, or serve the folder locally:

```bash
python3 -m http.server 4173 --directory web
```

The page explains the user mental model and generates ShowMe commands.

## Coordinate Model

ShowMe defaults to top-left screenshot coordinates on the main display. Use `--rect` for buttons, fields, tabs, and menu items; use `--x --y` for loose visual areas; use `--cursor` to mark the current pointer.
