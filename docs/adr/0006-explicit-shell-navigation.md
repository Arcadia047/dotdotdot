# 0006. Make directory changes explicit

Accepted on 2026-12-16. Implemented on 2026-12-17 in the [shared zsh configuration](../../zsh/navigation.zsh). See [usage](../zsh-inventory.md).

## Context

From `shop/services/payments/src/main/java`, the user remembers `payments` but has to count levels to get there. It may be the first visit to this checkout. Another [ticket](0001-isolate-parallel-ticket-work.md) may have an identically named directory. A program may also be called `payments`.

## Decision

| Intent | Input | Expected result |
| --- | --- | --- |
| Run a command | `payments` | Resolve it as a command. Disable [`AUTO_CD`](https://zsh.sourceforge.io/Doc/Release/Options.html#Changing-Directories) so an unknown command cannot change the directory. |
| Follow a path | `cd payments` | Enter the named child using native path handling. Preserve `cd -` and the explicit `..`, `...`, `....` shortcuts. |
| Go up by name | `up payments` | Search only the [ancestors](../../GLOSSARY.md) of the current directory. Jump to a unique match, show the matching paths for duplicate names, and stay put if none match. |
| Browse upward | `up` | Offer all ancestors with enough context to distinguish repeated names. Cancelling leaves the current directory unchanged. |
| Change projects | `z payments` or `zi payments` | Keep [zoxide](https://github.com/ajeetdsouza/zoxide#getting-started) for learned destinations. Use the picker when multiple checkouts are plausible. |

Keep the two familiar ways of finishing a command. Tab completes the current word. Right at the end of the line accepts the visible history suggestion. Both leave the line available for review before execution.

## Alternatives and consequences

- [Automatic directory changes](../../.zshrc) give the same input a different meaning after a program is installed or removed. Requiring `cd` adds a few characters for a known path and makes the intent visible.
- More dot aliases still require counting. A shortcut to the worktree root would skip a module such as `payments`.
- Reusing `z` for upward navigation risks entering another checkout. A valid relative path takes precedence over learned matches, and a fresh database has no record of an ancestor passed on the way to a deeper directory.
- Overloading `cd` would complicate native options, completion and error handling. One extra verb confines the new behavior to an explicit request.

## Trial and migration checks

The shared implementation uses the logical path shown by zsh and the installed fzf picker. It matches exact, case-sensitive names, nearest first. Tab only offers ancestor names. The picker shows full paths. Finding ancestors needs no directory scans or additional package.

1. With a child directory, an ancestor and a test program all named `payments`, the three explicit inputs reached their respective targets. An unknown bare directory name left the shell in place with `AUTO_CD` off.
2. `up pay` followed by Tab completed `payments` despite a local child called `paylocal`. A partial name submitted without completion produced no jump. Names with spaces, quoted brackets and a path through a symlink worked.
3. From `shop/src/api/src/app`, `up src` offered both paths. Each was selectable. Escape cancelled both the duplicate picker and the full ancestor list. After a successful jump, `cd -` returned to the starting point.
4. With two remembered `payments` directories, `zi payments` could reach the other project. `up payments` stayed on the current path.

The [shell checks](../../tests/test_shell_policy.py) cover name collisions, symlinks and reloads. The [interactive checks](../../tests/shell_workflow.py) exercise completion after `comp-rebuild`, duplicate selection and cancellation. Check `whence -a up` for local overrides on the other Mac. Keep [prompt performance](../interaction-latency.md) a separate decision.
