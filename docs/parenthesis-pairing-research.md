# Parenthesis pairing: research and proposal

Researched 2026-10-15. Proposal only; no configuration changes applied.

## Recommendation

Keep automatic insertion and closing-character skip-over, but restore ordinary Insert-mode Backspace for all configured pairs. This targets the reported surprise while retaining the insertion convenience. Apply the same policy to parentheses, square brackets, braces, and quotes so Backspace behaves consistently.

With `|` marking the insertion cursor:

| Action | Current | Proposed |
| --- | --- | --- |
| Type `(` | `(|)` | `(|)` |
| Backspace inside `(|)` | `|` | `|)` |
| Backspace inside `"|"` | `|` | `|"` |
| Backspace in `(text|)` | `(tex|)` | `(tex|)` |
| Type `)` immediately before `)` | Skip over it | Skip over it |

The cost is deliberate: after removing an opening delimiter, its closing delimiter remains until explicitly removed. Someone who mostly uses Backspace to cancel a freshly inserted pair may prefer the current behavior. This recommendation targets the stated complaint; it is not a claim of universal best practice.

## What other tools expose

These are established configuration strategies, not evidence that most developers choose one policy.

| Approach | First-party evidence | Relevance here |
| --- | --- | --- |
| Keep insertion; disable paired deletion | VS Code has separate `editor.autoClosingDelete` and `editor.autoClosingBrackets` settings. Deletion supports `always`, `auto`, and `never`; its default `auto` restricts paired deletion to automatically inserted closers. [VS Code setting definitions](https://github.com/microsoft/vscode/blob/main/src/vs/editor/common/config/editorOptions.ts) | `"editor.autoClosingDelete": "never"` expresses the proposed policy without disabling insertion. |
| Keep insertion; let ordinary Backspace through | nvim-autopairs exposes `map_bs = false`; its source only installs the Backspace mapping when that option is true. [README](https://github.com/windwp/nvim-autopairs#default-values), [mapping implementation](https://github.com/windwp/nvim-autopairs/blob/master/lua/nvim-autopairs.lua) | The capability already exists in the current plugin through a different option, so replacement adds no necessary benefit. |
| Disable automatic insertion too | VS Code accepts `editor.autoClosingBrackets = "never"` and separately controls quotes; mini.pairs supports global or buffer disabling. [VS Code definitions](https://github.com/microsoft/vscode/blob/main/src/vs/editor/common/config/editorOptions.ts), [mini.pairs documentation](https://nvim-mini.org/mini.nvim/doc/mini-pairs.html) | A broader fallback if insertion itself remains irritating after the deletion change. |

Public upstream discussion also shows why one default cannot satisfy everyone. In [VS Code issue 91855](https://github.com/microsoft/vscode/issues/91855), the reporter wanted Ctrl+Backspace to remove both characters of an empty pair, matching their ordinary Backspace experience. That is the opposite deletion preference. The issue demonstrates differing expectations, not their prevalence or the behavior of every current release.

## What this configuration currently does

The repository sets mini.pairs to `opts = {}` in `nvim/lua/plugins/completion.lua`, with revision `b1c5a726921b7a8c9321e9a7a208aa0571de5810` pinned in `nvim/lazy-lock.json`. Blink's `completion.accept.auto_brackets.enabled` is already `false`.

mini.pairs deletes registered adjacent pairs, including pre-existing pairs; it does not track insertion provenance or bracket balance. [Pinned implementation](https://github.com/nvim-mini/mini.pairs/blob/b1c5a726921b7a8c9321e9a7a208aa0571de5810/lua/mini/pairs.lua)

## Proposed settings change

Replace mini.pairs' empty `opts` with the following:

```lua
opts = {
  mappings = {
    ["("] = { register = { bs = false } },
    [")"] = { register = { bs = false } },
    ["["] = { register = { bs = false } },
    ["]"] = { register = { bs = false } },
    ["{"] = { register = { bs = false } },
    ["}"] = { register = { bs = false } },
    ['"'] = { register = { bs = false } },
    ["'"] = { register = { bs = false } },
    ["`"] = { register = { bs = false } },
  },
},
```

`register.bs` is documented per mapping. Set both sides because registration is stored per pair and setup order is unspecified. Defaults preserve insertion, skip-over, and Enter policy. [Pinned option and setup source](https://github.com/nvim-mini/mini.pairs/blob/b1c5a726921b7a8c9321e9a7a208aa0571de5810/lua/mini/pairs.lua), [registration source](https://github.com/nvim-mini/mini.pairs/blob/b1c5a726921b7a8c9321e9a7a208aa0571de5810/lua/mini/pairs.lua)

mini.pairs has no `map_bs` option. `mappings["<BS>"] = false` also does not prevent its automatic Backspace mapping while registered pairs remain. [Pinned mapping setup](https://github.com/nvim-mini/mini.pairs/blob/b1c5a726921b7a8c9321e9a7a208aa0571de5810/lua/mini/pairs.lua)

## Completion and snippets are separate

Blink's auto-brackets feature adds function-call brackets when accepting a completion. Its reference documents that feature independently from snippet expansion. [Blink reference](https://cmp.saghen.dev/configuration/reference#completion-accept)

Disabling Blink auto-brackets does not guarantee every completion becomes plain text: language servers can supply snippets containing parentheses or argument placeholders. Blink documents disabling snippet support and notes that some servers need server-specific options. [Blink snippets documentation](https://cmp.saghen.dev/configuration/snippets#disable-all-snippets)

Leave these settings unchanged for this proposal. If accepting a function completion still inserts unwanted arguments or parentheses, investigate that particular server's completion settings separately.

## Validation before implementation is considered complete

An isolated headless probe with installed Neovim v0.12.5 and pinned mini.pairs compared eight scenarios across three configurations: defaults, opener-only overrides, and all nine mapping overrides. Defaults reproduced paired deletion for both newly typed and pre-existing `()`. With the proposed options, Backspace left the closing `)`, `]`, or quote intact. Pair insertion and closing-character skip-over were preserved. Both configurations inserted `()word` when typing `(` before `word`, so insertion before existing text is a separate potential source of friction. Opener-only overrides happened to work with the current iteration order, but that is not a stable configuration contract.

This probe loaded mini.pairs in isolation; it did not establish full completion-stack or interactive terminal behavior. No repository configuration was edited.

Use a fresh Neovim process because setup can leave existing mappings in a running session. Check typed pairs and pre-existing empty pairs; confirm Backspace only removes the opening character and closing-character skip-over still works. Check normal text deletion, quote pairs, completion-menu fallback, and Enter behavior. Verify the active Backspace owner with `:verbose imap <BS>`; another plugin or buffer mapping can override global behavior.

No plugin update or replacement is needed for the proposed change. Native terminal key behavior and subjective comfort still need a short interactive trial after approval.
