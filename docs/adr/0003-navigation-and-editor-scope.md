# 0003. Keep desktop, terminal, and file navigation distinct

Accepted on 2026-12-16. Implemented on 2026-12-17. See [keybindings](../../KEYBINDINGS.md) for the current controls.

## Context

The user is happy with AeroSpace for side-by-side windows, stable workspaces, and switching between apps. In the editor, the most frequent work is reading code, checking an agent's explanation, and making a small edit. Learning portable Vim movements matters. So do a comfortable appearance and tools that save real effort.

An empty editor on this Mac registered 73 normal-mode Space combinations, including 15 for debugging. WhichKey can expose them, but learning all those choices would get in the way of daily work.

## Decision

| Intent | Where it belongs |
| --- | --- |
| Arrange apps, move between workspaces | Keep AeroSpace and its current controls. |
| Switch terminals in one Rex session | Use Shift–Left and Shift–Right across applications. Release Ctrl–J and Ctrl–K to the foreground program. |
| Switch open files | Keep a visible file strip and Ctrl–H and Ctrl–L in Neovim. A file on that strip is a buffer. |
| Read, navigate, and edit | Prefer native Vim motions, jumps, and text operations. Block rapid repeated movements to encourage using counts and jumps. |
| Find and understand code | Prioritize direct filename search and [content search](0002-look-up-code-across-the-worktree.md), definitions, references, and diagnostics. |
| Make and check small changes | Keep code actions, completion, formatting, and [focused tests](0004-test-the-current-context.md). |
| Pick up interrupted work | Preserve the active file, position, and open views for each checkout. |

Keep the editor visually comfortable. A compact set of common shortcuts should fit the way the user works even when the discovery menu is closed.

## What earns a place in the default editor

Keep Bufferline for visible files and Gitsigns for change markers. Use the shell's [`lg` alias](../../.zshrc) for the full LazyGit interface. Keep WhichKey for discovery. Hardtime blocks rapid repeats starting with the fourth press and suggests alternatives. Keep directory and undo-tree browsing unrestricted. Use `Space vt` to pause or resume training.

Keep Persistence for recovery, Render Markdown for reading and Trouble for a persistent list of diagnostics. Use Neovim's [bundled undo tree](https://neovim.io/doc/user/plugins/#package-undotree) behind `Space uu` and `:UndotreeToggle`. Moving through the tree selects an edit state. Use `:FzfLua undotree` for a diff preview before choosing a change.

Keep bracket and quote pairing, syntax-aware function and class text objects, completion, and previews of code fixes. For example, `vif` extends Vim's ordinary selection grammar to a function body. Use native `gc` with Treesitter queries for mixed-language comments and load tag completion on relevant filetypes.

Leave Neo-tree, interactive breakpoint debugging, and database connections out of the default installation. Filename search fits the user's navigation habits. Preserve safe file operations, SQL editing, diagnostics, and running tests. These remain useful independently of a tree view, a live database connection, or a debugger.

## Migration checks

The [plugin inventory](../neovim-inventory.md) starts with 40 entries at `375b0df`. The picker migration brought that to 38. The dependency review removed 13 more without changing the remaining 25 revisions. Blank startup now loads 11 plugins and has 57 global normal-mode Space mappings. The [directory controls](../../nvim/lua/config/autocmds.lua) use macOS Trash with cancellation as the default. Move and rename files in Finder or a shell.

[Java refactoring](../../nvim/lua/plugins/lsp.lua) runs independently of the debugger and optional Scala launcher. [SQL completion](../../nvim/lua/config/completion.lua) works offline. [Mason package discovery](../../nvim/lua/config/tools.lua) reads the registry directly. Keep the [batch installer](../../nvim/lua/config/toolchain.lua) for setup, including the Kotlin version check. Verify the installation with empty Mason and parser directories and exercise the editor with the [PTY tests](../../tests/neovim_workflow.py).

## Selected stack

Use the same workflow examples to evaluate future changes.

| Area | Start with | What would justify a different choice |
| --- | --- | --- |
| Search | Use [fzf-lua](https://github.com/ibhagwan/fzf-lua) for files, buffers, commands, help, keymaps and [LSP navigation](../../nvim/lua/plugins/lsp.lua). Show [one result per file](0002-look-up-code-across-the-worktree.md) when searching for text across the worktree. | Recheck [preview latency](../interaction-latency.md), file selection and code-action previews before changing pickers. |
| Reading and editing | Keep Rosé Pine, file icons, Treesitter, its text objects, mini.pairs, Blink, fzf-lua code-action previews and Conform. | Compare a native alternative when it can preserve the same useful completion, review, and formatting behavior with less configuration. |
| Running tests | Use Overseer for output, with [separate target selection](../../nvim/lua/config/testing.lua). | Compare the alternatives in the [test decision](0004-test-the-current-context.md) if the correct test cannot be targeted reliably. |
| Tooling | Keep lazy.nvim and shared libraries that retained plugins actually require. Check language packages against the [selected languages](0005-language-tooling.md). | Avoid maintaining two installation paths that disagree about required tools. |

## Alternatives and consequences

- Reusing the same arrows for both layers makes the target depend on which application has focus. Separate shortcuts let the user switch terminals without leaving an editor prompt.
- [One picker](../../nvim/lua/plugins/editor.lua) replaces Telescope, its compiled sorter and actions-preview. Keep Ctrl–X as a horizontal split in both file and buffer results. Each code-action preview belongs to its original selection. Disabling resume for that picker lets Neovim restore its normal selection UI on cancel or acceptance.
- Retaining global Ctrl–J and Ctrl–K duplicates tab navigation and intercepts application controls. Check [Rex bindings](../../rex/init.lua), [search prompts](../../nvim/lua/plugins/editor.lua), [completion](../../nvim/lua/plugins/completion.lua), and any remaining task panels together. A local no-op still swallows a key.
- A custom shortcut for each command duplicates native controls and creates prefix delays. For example, the current `gr` mapping overlaps [Neovim's default LSP mappings](https://neovim.io/doc/user/lsp/#lsp-defaults) such as `grr` and `grn`. With the language mappings active, a timed input test took 301–310 ms to dispatch `gr` before any server work. Removing competing mappings in a disposable editor reduced it to 0–1 ms. Prefer the native sequences when choosing the final keys.

## Current shortcuts and possible trials

1. Use `Space /` to look up a name and `Space Space` for a filename. A direct `Space f` would require moving the existing `Space f…` group to avoid a prefix delay.
2. Follow a definition with `gd`, list references with `gr`, and jump back with `Ctrl–O`. `Space ca` previews a code action. The native `grr` and `gra` sequences remain candidates for a future trial.
3. Use `Space t` to test here and `Space T` to repeat the last test in this checkout.

## Recovery checks

Returning to a live Rex server can preserve the original process. Recreating an editor after it exits also requires editor state. [Rex documents the difference between client and server restarts](https://www.superlogical.com/rex/docs/features/session-restore). Keep crash recovery for unsaved text independent of layout restoration.

At `375b0df`, reopening Neovim from two separate temporary directories restored both splits and the correct positions in identically named files, at lines 58 and 24. Two separate gaps appeared in the [resume integration](../../nvim/lua/config/rex_resume.lua) on Neovim 0.13.0.

1. With a disposable resume token, saving from `FocusLost` and `BufWritePost` produced no `SessionWritePost` event. Direct saving did. Enabling nested events in an isolated copy produced one event per save and a resume report.
2. Replaying `nvim -S` with the stored path containing percent signs raised `E499`. Starting in the same directory masked the failure because ordinary editor restoration also ran. Starting elsewhere exposed the empty editor. Escaping the percent signs in the isolated replay restored the target.

The save hooks now allow nested events. Escaping a path in the reported argument worked for Neovim alone but Rex rejected it when matching the file on disk. The integration now reports a stable link in the same session directory for names containing special characters. The [existing Rex trust rule](https://www.superlogical.com/rex/docs/customize/resume-rules) stays in place. An explicit `-S` also takes precedence over ordinary startup restoration.

The [replay check](../../tests/test_rex_resume.py) verifies signed reports from both save events, launches from another directory and checks both splits and the cursor. A separate Rex 1.0.1 server restart replayed a real session containing spaces and percent signs, restoring the active file at line 46 and both splits. The daily server stayed running.
