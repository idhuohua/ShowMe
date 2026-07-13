# Vibe-coding handoff presets

Use these presets when a user has finished building a tool and needs a visual handoff. Select only the preset that matches the current goal; do not force a full tour.

## Understand the project

1. Inspect the project tree and README to identify the actual entry point, runtime, and primary user flow.
2. Guide through 3–5 verified landmarks: documentation, entry file, configuration, and the main runtime surface.
3. Use `point` for orientation, `click` or `double-click` for files and controls, and `scroll` for content below the fold.

## Start locally

1. Inspect package manifests, task files, and README instructions. Never assume `npm run dev` or another command exists.
2. If the user asks only how to start it, guide to the verified command or IDE task without running it.
3. If the user authorizes startup, run the verified command, wait for readiness, then guide to the local URL or app window.
4. End with the first meaningful action in the running tool, not merely the terminal.

Suggested sequence: open terminal (`click`) → enter verified command (`type`) → open local URL (`click`) → point out the primary action (`point` or `click`).

## Deploy

1. Identify the real deployment path from configuration and documentation: provider, script, CI workflow, or hosting UI.
2. Distinguish visual guidance from deployment authorization. Do not publish, create infrastructure, change DNS, or send external data unless the user explicitly asks.
3. Guide only through controls visible in the user's current authenticated state.
4. Use a separate confirmation step before any irreversible or externally visible action.

Suggested sequence: deployment config (`point`) → provider/project control (`click`) → options below the fold (`scroll`) → final publish control (`point`, not an automatic click).

## Tour the product

1. Launch or inspect the real runtime and identify 3–7 core user-facing capabilities.
2. Order steps by the user's workflow: navigation → primary input → result → secondary feature → settings/export.
3. Use one instruction per step and the exact required interaction.
4. Skip decorative UI and implementation details unless the user asks for a developer tour.

## Completion check

- Keep coordinates tied to the current screen state; recapture after navigation or layout changes.
- Keep each walkthrough focused on one outcome.
- Stop when the user can continue independently, then offer the next preset only if useful.
- Never hardcode coordinates from these presets; derive every target from current evidence.
