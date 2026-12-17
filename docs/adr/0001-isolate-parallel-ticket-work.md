# 0001. Give independent, concurrent changes separate worktrees

Accepted on 2026-12-16 for the workflow design.

## Context

Two development tickets in one repository can involve edits to the same files. The user may read code and make a small correction while an agent works on a larger change. The agent can be in a browser or a terminal.

## Decision

Use Rex according to how long the work needs to live.

| Situation | Where to work | What stays when attention moves elsewhere |
| --- | --- | --- |
| Quick code lookup or a CLI command such as assuming an AWS profile | Use the usual Rex window, choose the directory or shell, and open the editor if needed. | No ticket or new worktree is required. A directory alone says nothing about which credentials are active. |
| Independent tickets in parallel | Give each ticket a separate worktree and a named Rex session. Open tabs for an editor, shell, and optionally OpenCode as needed. | Return to a ticket with its files and terminals together. Use the same checkout when the agent is in a browser. |
| Long-running local services | Keep Leet Boosted and Backend Boosted separate from ticket sessions. | Keep services running while switching away or quitting the Rex client with the server still running. Manual startup after a Mac reboot is acceptable. |

Open only the tools needed for the current step. Working in an agent's web interface does not require opening a second agent in the terminal.

## Alternatives

- Separate tabs or terminal sessions in a shared checkout keep output apart. Both tickets would still read and write the same files.
- Switching branches in one checkout changes the files underneath any running tools. It also interrupts work on one ticket to make room for the other.
- A checkout per conversation would separate two conversations about the same change even when they should see each other's edits.
- Creating a ticket for every lookup adds setup to the most common short visit. Tying a long-running service to a ticket makes finishing that ticket hazardous.

## Consequences

An edit to a path on ticket A must leave the copy on ticket B unchanged. Switching back to A must show A's changes, including changes made by its agent. Worktrees do not prevent conflicts at merge time or isolate ports, credentials, or external services.

## Migration boundary

A ticket can span several tabs in one session. Use the [current keybindings](../../KEYBINDINGS.md) to switch between them. A [terminal tab switch](0003-navigation-and-editor-scope.md) stays within that session. Naming, creation, and cleanup automation remain open. Closing a terminal running a service and restarting the Rex server are separate from leaving the client.
