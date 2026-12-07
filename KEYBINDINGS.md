# Keybindings

The everyday model is **files inside tasks**: Neovim buffers hold files, and
native **Rex** tabs hold tasks. **Ctrl-h/l moves horizontally through files;
Ctrl-k/j moves backward/forward through tasks.** Neither requires a split.
AeroSpace owns desktop focus with Alt-h/j/k/l. Rex owns persistent sessions,
tabs, panes, and terminal emulation.

A space between keys means a sequence: `Ctrl-a l` means press Ctrl-a, release,
then press l. Neovim's leader is Space. Leader bindings start in normal mode
unless a Visual mapping is listed.

## Focus and switching

| Intent | AeroSpace | Rex | Neovim |
| --- | --- | --- | --- |
| Desktop focus | `Alt-h/j/k/l` | — | — |
| Previous/next file | — | Keys pass to the application | `Ctrl-h/l` (also `[b` / `]b`) in Bufferline order |
| Previous/next task | — | `Ctrl-k/j` (also `Shift-Left/Right`, `Shift-Cmd-[` / `]`) | Same keys switch **Rex tabs**, in every editor mode |
| Select numbered item | `Alt-1…9/0` workspace | `Ctrl-a 1…9` or `Cmd-1…9` tab | `Space 1…9` buffer ordinal |
| Back to previous item | `Alt-Tab` workspace | `Ctrl-a Tab` previous pane/tab | `Space Tab` alternate buffer |
| Pick item | macOS app switcher | `Ctrl-a w` Go to Anything, `Ctrl-a s` sessions | `Space fb` buffers; `Space Space` files |

File and task cycling wraps. In insert mode, Ctrl-h/l switches files and returns
to normal mode; unsaved edits remain in their buffers. Ctrl-j/k is handled by
Rex before reaching Neovim, so task switching preserves the editor's mode and
open picker or sidebar. It also works from shells and embedded terminals.
With only one buffer or Rex tab, cycling that list naturally stays put.

Buffer selection, cycling, alternate-buffer, and buffer-picker shortcuts invoked
from Neo-tree or a task panel first focus the previous/available editing window.
They do not replace the sidebar. Bufferline displays stable ordinals from its
complete ordered buffer list, including entries hidden by a narrow terminal.

## Optional splits, movement, and resize

| Intent | AeroSpace | Rex | Neovim |
| --- | --- | --- | --- |
| Focus existing pane/split | `Alt-h/j/k/l` | `Ctrl-a h/j/k/l` (non-wrapping) or `Alt-Cmd-Arrow` | `Space w h/j/k/l` (also native `Ctrl-w h/j/k/l`) |
| Split right / below | — | `Ctrl-a \|` / `Ctrl-a -` or `Cmd-D` / `Shift-Cmd-D` | `Space w \|` / `Space w -` |
| Move pane/split | `Alt-Shift-h/j/k/l` moves desktop window | `Ctrl-a H/J/K/L` or `Alt-Shift-Cmd-Arrow` | `Space w H/J/K/L` moves split to that edge |
| Enter resize mode | `Alt-r` | `Ctrl-a r` | `Space w r` |
| Resize in mode | `h/l` width −/+; `k/j` height −/+ | same | same |
| Exit resize mode | `Esc` or `Enter` (also `Alt-r`) | `Esc`, `Enter`, or `Ctrl-c` | `Esc` or `Enter` |
| Zoom | — | `Ctrl-a z` | Rex zoom contains all editor splits |
| Reload configuration | CLI `aerospace reload-config` | `Ctrl-a R` (or `rex config reload`) | reopen Neovim to load the complete configuration |

`Ctrl-a c` runs the custom `new_task` Lua action in `rex/init.lua`, opening a new
Rex tab in the current foreground process's directory. `Cmd-T` also opens a new
tab. The tenth AeroSpace workspace remains 0; use `Ctrl-a w` (`pane.go_to`) to
jump across tabs, panes, and sessions beyond 9.

## Close the intended scope

| Key | Target |
| --- | --- |
| `Space bd` | Close Current Buffer, with an unsaved-change prompt |
| `Space w x` | Close the current editor view, retaining native unsaved-change protection |
| `Ctrl-a x` | Close the focused Rex pane |
| `Ctrl-a &` | Close the current Rex tab |
| `Cmd-W` | Contextually close focused pane → tab → window (`Cmd-Z` / Undo Close restores) |
| `Cmd-Shift-W` | Close the current Rex OS window |

`Cmd-Shift-P` opens Rex's command palette. `Cmd-Shift-N` opens another Rex OS window.

## Key ownership and exceptions

| Context / conflict | Owner and behavior | Lower-priority operation / recovery |
| --- | --- | --- |
| Rex native `Cmd` shortcuts | Enabled alongside `Ctrl-a` sequences (hybrid model) | No host-vs-tmux conflict anymore |
| `Ctrl-h/l` | Unbound in Rex; passes directly to Neovim or zsh | Buffer cycling in Neovim; backspace/clear in zsh |
| zsh inside Rex | `Ctrl-j/k` switches tabs; `Ctrl-h/l` retains shell backspace/clear | `Ctrl-a Ctrl-k` sends literal kill-line; `Ctrl-a Ctrl-l` sends literal clear |
| `Ctrl-a` shell start-of-line | Rex prefix sequence | `Ctrl-a Ctrl-a` sends literal `Ctrl-a` |
| Neovim completion `Ctrl-k` | Rex task switching | Signature help opens automatically; normal-mode `gK` requests it |
| Overseer `Ctrl-j/k` output scroll | Rex task switching | `Ctrl-u/d` scroll output; `Ctrl-n/p` select tasks |
| Telescope floating prompt | `Ctrl-j/k` switches Rex tabs; `Ctrl-h` remains backspace | `Ctrl-n/p` selects; `Ctrl-u/d` scrolls preview; `Esc` closes before file cycling |
| Other floating editor inputs | Keep insert-mode text input | Dismiss with Esc for file cycling; `Ctrl-j/k` still switches tabs |
| Rex copy mode | `Ctrl-a [` or `Shift-Cmd-C` enters copy mode | `Esc`/`q` exits copy mode; `v` selects; `y` copies and exits |
| Shell fzf | Rex owns `Ctrl-j/k` | `Ctrl-n/p` selects; `Ctrl-T` opens file picker; `Esc`/`Ctrl-c` dismisses |
| SSH | `Ctrl-j/k` switches local Rex tabs; `Ctrl-h/l` reaches the remote editor | `rex terminfo setup` downgrades `TERM` automatically for hosts without `xterm-rex` |

Rex retains native `Cmd-C/V` clipboard, `Cmd-F` scrollback search, `Cmd-+/-/0`
font size, `Cmd-H/M` hide/minimize, and Option-Left/Right shell word motion.
`Ctrl-T` remains available for the shell fzf file picker.

## Neovim completion and running

| Key / context | Action |
| --- | --- |
| Ordinary typing | Suggest names from loaded files of the same language in the current project, including hidden buffers |
| Member access (`.`, `->`, `::`) | Show relevant LSP members; HTML tag positions also use LSP |
| `Ctrl-Space` | Explicitly request broader LSP/path completion, including auto-imports; replaces an open automatic menu |
| `Ctrl-x`, then `Ctrl-s` | Request curated snippets explicitly |
| `Tab` / `Shift-Tab` | Move through snippet placeholders first; otherwise select completion candidates |
| `Enter` | Accept a selected completion; otherwise insert a newline |
| `Ctrl-e` | Dismiss completion |
| `Space c a` | Preview a contextual code action |
| `Space c A` / `Space c o` | Apply available fix-all / organize-import actions through native LSP handling |
| `Space r r` | Save modified files in the current project, then run the current context |

Snippets do not appear automatically, and automatic completion stays closed
while editing their placeholders. Signature help remains enabled. Broad manual
LSP completion uses project words as a fallback when the LSP has no results,
rather than duplicating each semantic suggestion as a buffer word.
Accepting a name does not add parentheses automatically; type `(` when you
intend to call it. Explicit snippets retain their own punctuation and structure.

The project boundary is the closest Git or supported build/package marker;
loose files share their containing directory. Nested packages/modules form
separate contexts. Run leaves edits in unrelated projects unsaved. A write
failure stops execution; use `:write` and an explicit terminal command when
you intentionally want to run only the currently saved files.

## System-wide dictation (Handy)

One global layer works identically wherever a text cursor accepts input (zsh prompt, Neovim Insert mode, browsers, chat apps, Obsidian):

| Key | Behavior |
| --- | --- |
| `Option-Space` (hold ≥ 300ms) | Push-to-talk with Wispr Flow–style cleanup (Apple Intelligence): speak, release, cleaned text drops at the cursor |
| `Option-Space` (quick tap) | Toggle hands-free recording with cleanup; tap again to stop |
| `Option-Shift-Space` | Raw verbatim transcription (skips LLM cleanup for exact literals/code) |
| `Esc` (while recording) | Cancel the current dictation without pasting |

Settings live declaratively in `handy/settings.json` and are merged into Handy's `settings_store.json` by `scripts/configure-handy` (preserving local model downloads, mic selection, and any API keys). Handy pastes with `Cmd-V` and restores the previous clipboard (`clipboard_handling = dont_modify`), and falls back to the raw local transcript if Apple Intelligence is unavailable or refuses a phrase.

## Mouse selection and clipboard

In terminal output, drag to select text and press **Cmd-C** to copy (or use
keyboard copy mode via `Ctrl-a [` / `Shift-Cmd-C`, `v` to start selecting, `y`
to yank and exit, and `Esc` to cancel). **Cmd-V** pastes from the system
clipboard.

In Neovim source buffers, ordinary commands use local registers. System clipboard
access has explicit leader bindings:

| Command | Behavior |
| --- | --- |
| `y{motion}` / `yy` / Visual `y` | Yank locally; leave the system clipboard alone |
| `d`, `c`, `x` and their variants | Save removed text locally; leave the system clipboard alone |
| Normal `p` / `P` | Paste the local register after / before the cursor |
| Visual `p` / `P` | Replace with the local register, preserving the source |
| `Space y{motion}` / `Space yy` / Visual `Space y` | Copy to the system clipboard |
| `Space p` (Normal / Visual) | Paste the system clipboard; Visual replacement preserves it |

For example, `di(` saves function arguments locally, then `p` inserts them inside
another empty pair of parentheses. A `Space y` copy survives subsequent edits
and can be pasted with `Space p` or `Cmd-V`. `"0p` pastes the last local yank after
a deletion. `Space y` is an operator: add a motion or press `y` again for a line.
Rex's `Cmd-C/V` remains terminal selection/paste; use Neovim's Visual
`Space y` to copy editor text. Rex's copy-mode `y` copies terminal scrollback
to the system clipboard. Outside copy mode, Rex passes the Space bindings to
Neovim.

Native explicit registers also work: `"+dd` (line to clipboard), `"+d{motion}`, or `"ad{motion}`
(to named register `a`); counts work before or after the register prefix.
`u`, `Ctrl-r`, counts, and `.` retain their normal editing behavior. Neo-tree's
buffer-local `d` / `D` still handles file Trash/deletion.

## Recovery, undo, and Trash

- `u` / `Ctrl-r` undoes/redoes retained edits. Persistent undo keeps saved
  history across restarts; it is bounded by `undolevels`, not an unlimited archive.
- `Space uu` opens the undo-tree panel, including alternate edit branches.
  Press `?` there for its controls; `Space uu` closes it again.
- Unsaved source buffers use native swap recovery in Neovim's private state
  directory. After a crash, use the native recovery prompt or `nvim -r path`.
  Inspect recovered text before saving. Swap updates are periodic, so the last
  few keystrokes may not have reached disk.
- In Neo-tree, `d` moves to macOS Trash after confirmation. `D` permanently
  deletes after confirmation. `U` opens Trash in Finder for restoration;
  Neo-tree's `u` restore action is unavailable on macOS.
- In zsh, use `trash path...` for reversible removal. `rm` retains its normal
  permanent-deletion behavior.

## Shell suggestions and completion

| Key / context | Action |
| --- | --- |
| `Tab` | Complete the current word; open the fuzzy menu for multiple matches, regardless of grey hints |
| Right arrow at the end of the line | Accept the grey history hint |
| `Ctrl-F` | Move forward inside the line; accept a history hint at the end |
| `Ctrl-n/p`, then Enter in a picker | Select and insert; Enter at the shell prompt runs the command |
| `Esc` in a picker | Cancel the picker |
| `Ctrl-T` / `Ctrl-R` | Insert file paths / search shared history, including other panes |
| `Alt-C` | Pick a directory and retain a pending command |
| Up/Down | Recall this shell's history; typed text narrows the search by prefix |

`cd` uses native paths and options; Tab completes prefixes. `z` jumps to a learned
directory and `zi` opens its picker. Missing Node requirements return the prompt
with a visible warning; use `fnm install && fnm use` for explicit setup.

Already-open shells need `source ~/.zshrc` after a shell configuration change.
New Rex tabs load it automatically.

## Neovim workflow shortcuts

| Key | Action |
| --- | --- |
| `Space e` / `-` | Toggle file tree / reveal current file in tree |
| `Space Space` / `Space /` / `Space fb` | Find files / live grep / buffers |
| `Space bp` / `Space bc` | Pin buffer / close other buffers |
| `Space cd` / `Space xx` | Diagnostic float / diagnostic list |
| `Space ca` / `Space cf` | Preview code action / format |
| `Space gg` | LazyGit in a temporary editor tab; use its own quit key to return |
| `Space rr` / `Space ro` | Run current context / task output |
| `Space sl` / `Space ss` | Restore / select editor session |
| `Space D` | Debugger commands |

Which-key displays the leader groups, including `Space w` for editor windows.
`Space b` shows **Close Current Buffer** on `d`. Neo-tree leaves Space available
to the leader menu; Enter still opens files and toggles folders.

## Verification

`./scripts/check` runs Lua/Python/shell syntax checks, `rex config check`, Rex
hybrid keybinding assertions, Neovim OSC 7577 resume signing checks, Ghostty
palette parity, local registers, and project save boundaries.

`python3 tests/shell_completion.py` checks real Tab input with installed zsh
plugins and disposable history: hint acceptance, native editing, command-aware
completion, quoted paths, reloads, and `precmd` theme transitions.
`python3 tests/shell_workflow.py` checks cross-pane global search with local
Up/Down recall, including multiline commands. It does not touch live shells.
