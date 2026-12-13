# Modulix cross-agent handoff

This file helps Codex, Gemini, Antigravity, and other coding agents resume work.
Read `AGENTS.md`, `docs/WORKING_CONTEXT.md`, the feature index and
`docs/FEATURE_VERIFICATION.md` before feature work. Inspect the current code,
`git status --short`, and `git worktree list`: this note can become stale.

## Coordination

- See `docs/AGENT_LIVE_STATUS.md` for an automatically refreshed Git status.
  It records file names and the latest commit, not the purpose of edits or test
  results. Agents still need to update this handoff with those details.

- Update this file after each meaningful change and before stopping or handing off.
  Keep it concise; link to the verification ledger and checkpoints for detail.
- Preserve all existing uncommitted and untracked files. Do not reset, clean, stage,
  or commit another agent's work without coordinating ownership.
- For simultaneous edits, use separate worktrees with clearly assigned tasks.
  Worktrees start from a commit; uncommitted changes need an explicit safe handoff.
  Integrate completed work deliberately and resolve conflicts with current code.
- Assign one owner at a time for the connected phone, Flutter debug session,
  backend and shared deployment operations. Check actual process and device state;
  do not rely on old session IDs or assume an agent is still running.
- Do not put credentials, personal data, or private backup contents in this file.

## Latest handoff

- **Updated:** 2026-12-13; created as a coordination starting point.
- **Project:** `/home/safi/Downloads/modulix main project`, branch `main` at
  the time of writing. Check the current commit and worktree before editing.
- **In progress:** another Codex chat was working on Focus session review and
  timer transitions, including device and local verification. Check with its
  owner or its latest handoff before touching overlapping files or the phone.
- **Working tree:** contains extensive uncommitted Focus and other changes plus
  untracked files. Preserve them; see `git status --short` for the live list.
- **Context:** `docs/WORKING_CONTEXT.md` describes the app and its invariants;
  `docs/FEATURE_VERIFICATION.md` records checks and outstanding evidence.
- **Next:** the active agent should replace this section with its actual status,
  changed files, verification results, blockers, shared resources and next steps.

## Copy this prompt into another agent

> Work on Modulix at `/home/safi/Downloads/modulix main project`. First read
> `AGENTS.md`, `docs/AGENT_HANDOFF.md`, `docs/WORKING_CONTEXT.md`, and
> `docs/FEATURE_VERIFICATION.md`. Check Git status and existing worktrees.
> Preserve existing changes, coordinate shared resources, and update the handoff
> after meaningful work. My task is: [describe the task].
