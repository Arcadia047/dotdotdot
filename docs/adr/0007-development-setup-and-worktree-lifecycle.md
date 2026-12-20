# 0007. Keep development setup portable and checkout retirement explicit

Accepted 2026-12-19. Extends [ticket isolation](0001-isolate-parallel-ticket-work.md)
and [language tooling](0005-language-tooling.md).

## Context

A machine migration should preserve working paths and make future rebuilds
predictable. A package being installed today is weak evidence that every
machine should install it. A merged branch can still have unique local files,
a workspace note or a live process.

## Decision

Use purpose for long-lived project locations and lifetime for ticket checkouts.
A tool that someone runs belongs in software. Course material belongs in learning.
Machine configuration and systems operations belong in systems. Experiments have
an open question. Archive a whole retired tree when its historical context
matters. If moving a project would break a consumer, leave one physical copy
and use a relative shortcut in the appropriate category. Register the physical
checkout with tools that persist its path.

For parallel tickets, give each ticket one worktree and one named Rex session.
Keep services in a separate session on the primary checkout. Let Orca and
Codex own the locations they create. Put manually created worktrees under
`~/worktrees/<repository>/<ticket>`, outside the repository. Run the
[worktree report](../../scripts/worktree-report) at the end of a ticket or
before migration. It only gathers evidence. Retire a checkout in its owning
tool once integration, local files, notes and processes have been reviewed.
Keep branches until their removal is independently warranted.

Use the shared Brewfile for the everyday shell, editor, version control and
established language workflows. Add a profile when a repeatable workflow can
be independently enabled, checked and omitted. A one-off tool can stay in the
local restore inventory. Machine requirements belong in local overrides.
Project package versions, compiler pins and application services belong with
the consuming repository. Keep private configuration and credentials out of Git.

## Consequences

The audit can flag changes without prescribing deletion. A clean install
requires choosing the optional workflows. Homebrew resolves the current
dependency graph. Reproducing every historical version requires separate
project locks. The [operating guide](../development-setup.md) describes the
checks and their limits.
