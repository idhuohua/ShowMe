# ShowMe

ShowMe is a lightweight macOS visual guide for AI agents. When a user says "Show me", an agent can locate the target and display a pointer with an instruction card. The guide stays visible until the user confirms it.

The repository has two publishable parts: `skills/show-me` is the self-contained agent skill and macOS runtime, while `web` is the static landing page.

## Quick Start

```bash
./scripts/showme --build
./scripts/showme --demo
```

The demo is a three-step interactive tour. Its primary action advances through **Next** states and changes to **Done** only on the final step.

Point at a screenshot coordinate:

```bash
./scripts/showme --x 820 --y 440 --message "Look here"
```

Highlight a UI control:

```bash
./scripts/showme --rect 760,420,128,44 --action click --message "Click this button"
./scripts/showme --rect 80,326,120,20 --action double-click --message "Open this folder"
./scripts/showme --x 92% --y 78% --action scroll --direction down --message "Scroll for more"
./scripts/showme --rect 420,260,540,44 --action shortcut --shortcut "cmd+shift+p" --message "Open the command palette"
```

Create a multi-step walkthrough:

```bash
./scripts/showme --steps '[
  {"rect":"760,420,128,44","action":"click","message":"Click Share"},
  {"x":"92%","y":"78%","action":"scroll","direction":"down","message":"Scroll for advanced options"}
]'
```

The card shows **Next** between steps and **Done** on the final step. Its close button also lets the user end the guide at any time. `--duration` is available only as an optional safety timeout; without it, ShowMe never disappears on its own.

Supported actions are `point`, `click`, `double-click`, `scroll`, `drag`, `type`, `shortcut`, and `hover`. Scroll and drag steps accept `--direction up|down|left|right`; shortcut steps require `--shortcut`, using either names such as `cmd+shift+p` or symbols such as `⌘⇧P`. ShowMe demonstrates these gestures but never performs them.

The bundled skill also includes handoff presets for tools created through vibe coding: project orientation, verified local startup, deployment guidance, and a focused product feature tour.

## Agent Skill

The reusable agent instructions live in `skills/show-me/SKILL.md`. Agents can call the wrapper inside that folder:

```bash
./skills/show-me/scripts/showme --rect 760,420,128,44 --action click --message "Click Share"
```

The skill folder is self-contained and includes its Swift runtime. You can copy `skills/show-me` into another tool and build it there:

```bash
cd skills/show-me
./scripts/showme --build
./scripts/showme --demo
```

## Design Demo

Open `web/index.html` in a browser, or serve the folder locally:

```bash
python3 -m http.server 4173 --directory web
```

The page explains the user mental model and generates ShowMe commands.

## Coordinate Model

ShowMe defaults to top-left screenshot coordinates on the main display. Use `--rect` to identify the center and footprint of buttons, fields, tabs, and menu items; use `--x --y` for loose visual areas; use `--cursor` to guide at the current pointer position. Targets are represented by the pointer rather than rectangle or circle outlines.
