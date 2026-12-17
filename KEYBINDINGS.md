# Keybindings

Use `Ctrl-h/l` for open files in Neovim, `Shift-Left/Right` for Rex tabs
and `Ctrl-a s` to change Rex sessions. AeroSpace owns desktop focus with
`Alt-h/j/k/l`. For [parallel tickets](docs/adr/0001-isolate-parallel-ticket-work.md),
each worktree can have its own session with several tabs.

Rex passes `Ctrl-j/k` to the foreground program. Use `rex config reload` or
`Ctrl-a R` after syncing the [bindings](rex/init.lua).

A space between keys means a sequence: `Ctrl-a l` means press Ctrl-a, release,
then press l. Neovim's leader is Space. Leader bindings start in normal mode
unless a Visual mapping is listed.

## Focus and switching

| Intent | AeroSpace | Rex | Neovim |
| --- | --- | --- | --- |
| Desktop focus | `Alt-h/j/k/l` | — | — |
| Previous/next file | — | Keys pass to the application | `Ctrl-h/l` (also `[b` / `]b`) in Bufferline order |
| Previous/next terminal tab | — | `Shift-Left/Right` (also `Shift-Cmd-[` / `]`) | Same keys switch **Rex tabs**, in every editor mode |
| Select numbered item | `Alt-1…9/0` workspace | `Ctrl-a 1…9` or `Cmd-1…9` tab | `Space 1…9` buffer ordinal |
| Back to previous item | `Alt-Tab` workspace | `Ctrl-a Tab` previous pane/tab | `Space Tab` alternate buffer |
| Pick item | macOS app switcher | `Ctrl-a w` Go to Anything, `Ctrl-a s` sessions | `Space fb` buffers; `Space Space` files |

File and tab cycling wraps. In insert mode, Ctrl-h/l switches files and returns
to normal mode. Unsaved edits remain in their buffers. Switching Rex tabs with
Shift-Left/Right preserves the editor's mode and any open picker or sidebar.
With only one buffer or Rex tab, cycling that list naturally stays put.

Buffer shortcuts in a task panel first focus an editing window. In a directory
listing they switch files in place. Bufferline displays stable ordinals from its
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
| zsh inside Rex | `Ctrl-j/k` reaches zsh. `Ctrl-k` kills to the end of the line | `Ctrl-a Ctrl-k` and `Ctrl-a Ctrl-l` still send the literal keys |
| `Ctrl-a` shell start-of-line | Rex prefix sequence | `Ctrl-a Ctrl-a` sends literal `Ctrl-a` |
| Neovim completion `Ctrl-k` | Toggle Blink signature help | Normal-mode `gK` requests it |
| Overseer `Ctrl-j/k` | Scroll output down/up | `Ctrl-u/d` scroll output up/down. `Ctrl-n/p` select tasks |
| fzf-lua search | `Ctrl-h` deletes a character and `Ctrl-l` redraws the search | `Ctrl-n/p` selects and `Ctrl-u/d` scrolls the built-in preview. Press `Esc` before cycling files |
| Other floating editor inputs | Keep insert-mode text input | Dismiss with Esc for file cycling. `Shift-Left/Right` still switches tabs |
| Rex copy mode | `Ctrl-a [` or `Shift-Cmd-C` enters copy mode | `Esc`/`q` exits copy mode; `v` selects; `y` copies and exits |
| Shell fzf | Keys go to the picker | `Ctrl-n/p` selects; `Ctrl-T` opens file picker; `Esc`/`Ctrl-c` dismisses |
| SSH | `Ctrl-j/k` and `Ctrl-h/l` reach the remote program | `rex terminfo setup` downgrades `TERM` automatically for hosts without `xterm-rex` |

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

### Running and testing

| Goal | Current control |
| --- | --- |
| Test the current method or file, or the package/module from source | `Space t` |
| Repeat the last test selected in this checkout, even after another run | `Space T` |
| Run the current context or choose a project task | `Space rr` or `Space rt` |
| Restart the most recently finished task in this checkout | `Space rl` |
| Inspect output or manually restart a task | `Space ro`, select the task, then press Enter and choose `restart` |

`Space t` and `Space T` save pending project edits and share Overseer output
with ordinary runs. See [test selection by language](LANGUAGE_TOOLS.md#focused-tests).
The last test is remembered per worktree for this Neovim process.

`Space rr` runs a Python file or invokes `go run .` from the selected Go root.
For Java test classes ending in `Test` or `Tests` it can run the class.
SQL shows an offline notice and leaves the draft unsaved.

The project boundary is the closest Git or supported build/package marker;
loose files share their containing directory. Nested packages/modules form
separate contexts. Run leaves edits in unrelated projects unsaved. A write
failure stops execution; use `:write` and an explicit terminal command when
you intentionally want to run only the currently saved files.

## System-wide dictation (Handy)

One global layer works identically wherever a text cursor accepts input (zsh prompt, Neovim Insert mode, browsers, chat apps, Obsidian):

| Key | Behavior |
| --- | --- |
| `Option-Space` (hold ≥ 300ms) | Speak and release to paste text cleaned by Apple Intelligence or the [optional Gemma profile](README.md#optional-gemma-4-e4b-trial-on-apple-silicon). |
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
`u`, `Ctrl-r`, counts, and `.` retain their normal editing behavior.

## Recovery, undo, and Trash

- Reopen `v` in the same directory, press `Space sl` to restore, or `Space ss`
  to choose a layout. `Space sd` stops saving for this editor instance.
  [Rex session replay](docs/adr/0003-navigation-and-editor-scope.md#recovery-checks)
  also restores saved files, positions and splits after a server restart.
- `u` / `Ctrl-r` undoes/redoes retained edits. Persistent undo keeps saved
  history across restarts; it is bounded by `undolevels`, not an unlimited archive.
- `Space uu` or `:UndotreeToggle` opens the built-in undo tree. Moving with
  `j/k` immediately selects a state. Press `q` or `Space uu` to close it.
  To preview diffs first, run `:FzfLua undotree` and cancel with Esc.
- Unsaved source buffers use native swap recovery in Neovim's private state
  directory. After a crash, use the native recovery prompt or `nvim -r path`.
  Inspect recovered text before saving. Swap updates are periodic, so the last
  few keystrokes may not have reached disk.
- In a Neovim 0.13 directory, `-` goes up, Enter opens the selected item,
  `a` / `o` split vertically / horizontally and `R` refreshes the list.
  `d` asks before moving the selected entry to macOS Trash and defaults to
  Cancel. `U` opens Trash in Finder. Older versions fall back to `:Explore`
  with different controls.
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

`cd` uses native paths and options. `up payments` goes to the matching parent.
Tab completes ancestor names and `up` lists all parents. Select a full path
for duplicates or press Esc to cancel. `z` jumps across projects and `zi`
opens its picker. Use `cd -` to go back or `..`, `...`, `....` to go up one,
two or three levels. Bare names run commands. [Examples](docs/zsh-inventory.md)

Missing Node requirements return the prompt
with a visible warning; use `fnm install && fnm use` for explicit setup.

Already-open shells need `source ~/.zshrc` after a shell configuration change.
New Rex tabs load it automatically.

## Neovim workflow shortcuts

| Key | Action |
| --- | --- |
| `Space e` / `-` | Show the current file in its directory. Enter opens a folder in place. Select `../` or press `-` to go up and `Space e` to return to the file |
| `Space Space` / `Space fb` | Find files (including hidden files) / open buffers |
| `Space fg` / `Space fr` | Find Git-tracked files / recent files |
| `Space fc` / `Space fh` / `Space fk` | Search commands / help tags / key mappings |
| `Space /` | Search literal text across the worktree. Each file shows once with the number of occurrences, including repeats on one line |
| `Ctrl-g` in that search | Switch between editing the text and filtering paths. Try `billing` or `.java$` |
| `Enter` / `Ctrl-o` in the file list | Open the first occurrence and navigate with `n` and `N` / choose a matching line within that file |
| `Ctrl-u` / `Ctrl-d` in the file list | Scroll the match preview up / down |
| `Ctrl-x` / `Ctrl-v` / `Ctrl-t` in file or buffer results | Open in a horizontal split / vertical split / tab |
| `Ctrl-q` in file results | Send all matching files to quickfix |
| `gr` / `gI` / `gy` | References excluding the declaration / implementations / type definitions |
| `Space cs` / `Space cS` | Search document symbols / query workspace symbols as you type |
| `Space bp` / `Space bc` | Pin buffer / close other buffers |
| `Space cd` / `Space xx` | Diagnostic float / diagnostic list |
| `[d` / `]d` and `[q` / `]q` | Previous / next diagnostic or quickfix result. Counts work, e.g. `2]d` |
| `gcc` / visual `gc` | Comment or uncomment the line / selection with native syntax-aware comments |
| `Space ca` / `Space cf` | Preview a code action at the cursor or for a visual selection / [format explicitly](LANGUAGE_TOOLS.md#saving-and-formatting) |
| `Space co` / `Space cA` | Organize imports / request the language server's fix-all action |
| `Space gg` | LazyGit in a temporary editor tab; use its own quit key to return |
| `Space rr` / `Space ro` | Run current context / task output |
| `Space sl` / `Space ss` / `Space sd` | Restore / select an editor session / stop saving this session |
| `Space cjo` / `Space cjv` / `Space cjm` | Java only. Organize imports / extract variable / extract method from a selection |
| `Space uu` | Toggle the undo tree |
| `Space vt` / `Space vr` | Toggle Hardtime training / view the habit report |

Hardtime blocks the fourth consecutive `h`, `j`, `k` or `l` in normal or visual
mode when the gaps stay within one second. Use the relative line numbers with `8j` or `8k`, or scroll
half a screen with `Ctrl-d` or `Ctrl-u`. Arrow keys, the mouse, directory
listings and the undo tree remain available without restrictions.

Which-key displays the leader groups, including `Space w` for editor windows.
`Space b` shows **Close Current Buffer** on `d`.

For regular expressions or file globs, run `:FzfLua live_grep` in the directory
to search and type `Cache -- *.java`. Add `path_shorten=1` to the command for
abbreviated directories. [Examples](docs/neovim-inventory.md#从一个名字找到代码)

## Verification

`./scripts/check` runs Lua/Python/shell syntax checks, `rex config check`, Rex
hybrid keybinding assertions, Neovim OSC 7577 resume signing checks, Ghostty
palette parity, local registers, and project save boundaries.

`python3 tests/shell_completion.py` checks real Tab input with installed zsh
plugins and disposable history: hint acceptance, native editing, command-aware
completion, quoted paths, reloads, and `precmd` theme transitions.
`python3 tests/shell_workflow.py` checks cross-pane global search with local
Up/Down recall, multiline commands and the `up` picker after a cache rebuild. It does not touch live shells.
