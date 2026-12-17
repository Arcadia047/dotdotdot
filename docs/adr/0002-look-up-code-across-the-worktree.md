# 0002. Start code lookup from a name across the current worktree

Accepted on 2026-12-16. Revised on 2026-12-17 after use in a large monorepo.

## Context

The user often starts in a desktop app or an agent's web interface. A method name or a distinctive configuration key is enough to start investigating. The user usually wants to check an explanation, follow the code, and occasionally make a small edit. Agents usually handle larger edits.

## Decision

Start from the relevant checkout and search its contents from the worktree root. A filename, an open source buffer, and an initialized language server are all optional for this first step.

- Treat the query as literal text by default, including punctuation, quotes, and spaces. Keep regular expressions available explicitly.
- Show one row per file with its occurrence count. Keep the filename and count visible while searching long paths.
- Allow a second input to narrow by a path fragment without changing the text query. Preview the selected file's matching lines and offer direct access to each occurrence.

## Alternatives

- Opening a file tree first assumes some knowledge of the directory structure. Occasional orientation alone did not justify including a tree in the [default editor](0003-navigation-and-editor-scope.md).
- Symbol lookup is useful for a known language symbol, but it can miss configuration keys, strings, and other uses. Use it to follow a symbol once the code is open.
- Limiting the search to the nearest package can improve speed but hides sibling packages and repository-level configuration.
- Listing every matching line let one large README fill the screen. The file preview still distinguishes imports, calls and assignments.

## Example

Search for `cache.ttl = "a[b]"`. Forty lines match in `reporting.txt`. In `billing`, one line of `settings.txt` matches once and another matches twice. Expect two rows with counts of 40 and 3. The unrelated `cacheXttl = "ab"` must be absent. Filtering paths for `billing` leaves only `settings.txt`, even when the other file contains the word in its text. A parallel ticket's checkout belongs to a separate search.

## Implementation

The old Telescope live grep treated the example as a regular expression and returned only the unrelated line. A [fixed-string](https://github.com/BurntSushi/ripgrep/blob/master/GUIDE.md#common-options) trial corrected that, but Telescope's refinement matched the whole row and only filtered the results already received.

[`Space /`](../../nvim/lua/config/search.lua) uses fzf-lua's `fzf_live` to stream `rg --count-matches` with fixed strings and smart case. Resolve the worktree from the current file, then the working directory, falling back to that directory outside Git. Respect ignore files and skip hidden files by default. For regular expressions, abbreviated paths or inline globs use [ordinary live grep](../neovim-inventory.md#从一个名字找到代码).

`Ctrl-G` switches to fuzzy path filtering on the running stream. It saves the literal in a temporary file so previews and file actions still use it. Returning to the text query or closing the picker removes the file. Press Enter to open the first match, then use `n` and `N`. The preview shows up to 200 matching lines with context. `Ctrl-O` lists every matching line in the selected file. The [workflow test](../../tests/neovim_workflow.py) covers the example above with a long path containing spaces.

## Verification still needed

Measure time from typing the distinctive part of a name to the first useful visible hit on the affected Mac and repository. See [interaction latency checks](../interaction-latency.md). Total scan time alone cannot establish responsiveness.
