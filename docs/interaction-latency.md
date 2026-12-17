# Investigating slow prompts and code lookup

Initial local observations from 2026-12-16 at `375b0df` with local changes. The worktree search comparison was updated on 2026-12-17. The long delays were reported on a different Mac in a large work repository. The checks below make no persistent configuration changes.

## Enter in zsh

Use a fresh Rex tab in the affected directory. Run `print ready` to see whether the wait precedes the output or the next prompt. Run `/bin/zsh -f`, press Enter a few times, then `exit`. This keeps Rex and the directory constant while skipping the usual interactive setup.

### Compare Git status in the prompt

The [shared prompt](../.p10k.zsh) limits the working-tree check to repositories with at most 10,000 Git index entries. Above that, [gitstatus](https://github.com/romkatv/gitstatus/blob/master/gitstatus.plugin.zsh) reports unstaged changes, untracked files and conflicts as unknown. The prompt appends `…` to distinguish this from a clean checkout. A known staged change can still show `*…`. For complete information use `git status` or `lg`.

In a disposable tab, compare empty Enters before and after temporarily re-enabling the full check.

```zsh
typeset -g POWERLEVEL9K_VCS_MAX_INDEX_SIZE_DIRTY=-1 && p10k reload
```

Use `source ~/.p10k.zsh` to restore the shared default. A value of `0` skips this work even in small nonempty repositories. See [Powerlevel10k's index-size setting](https://github.com/romkatv/powerlevel10k/blob/master/config/p10k-lean.zsh).

In a clean synthetic checkout with 30,000 source files, the same interactive zsh process alternated the following settings. Each value is the median of 17 warm empty Enters, timed to the terminal's next bracketed-paste enable sequence. The branch stayed visible in each trial.

| Index threshold | Original (-1) | 10,000 | Original (-1) | 0 | Original (-1) |
| --- | --- | --- | --- | --- | --- |
| Time in milliseconds | 57.1 | 32.7 | 59.0 | 32.7 | 55.3 |

Retesting the shared prompt after the change gave 31.7 ms at 10,000, 54.4 ms at -1 and 31.6 ms after reloading the default. The small checkout retained its original indicators for staged, unstaged and untracked changes. This identifies one source of overhead even with asynchronous Git status. It does not explain a one-to-two-second pause on its own. If the setting makes little difference on the work Mac, check the prompt hooks below.

### Profile other hooks

If the clean shell feels faster, try this in the normal shell in the same tab.

1. Run `zmodload zsh/zprof && zprof -c`.
2. Press Enter on an empty line three times.
3. Run `zprof | head -12`. Compare the time per call in milliseconds with the same steps outside the repository. Close the test tab when finished.

Look for a function that gets much slower in that directory. The shared [shell setup](../.zshrc) runs direnv, [Node version detection](../zsh/node.zsh), and [appearance detection](../zsh/theme.zsh) before prompts. Machine-local hooks may also run. [Powerlevel10k](../.p10k.zsh) is configured for asynchronous Git status. If the profile is fast despite a visible pause, compare the same shell in another terminal. The profiler measures shell functions, not all input and rendering time.

On this Mac an isolated interactive shell with the shared setup took 44–46 ms median from empty Enter to the next prompt's bracketed-paste enable sequence. Skipping the three checks together in a disposable shell brought it to about 15 ms. Each sample used 15 warm repetitions, with no machine-local overrides or Rex rendering. A test hook sleeping for 1.1 seconds appeared at 1,106 ms per call in the profiler.

### One possible improvement to the shared shell

The [shell inventory](zsh-inventory.md) separates Tab completion from history suggestions. By default, zsh-autosuggestions rebinds line editor widgets before each prompt. A second experiment changed only that behavior in a temporary shell. Each run used 17 warm empty Enters in a small Git checkout with isolated state.

| Run | Median time to the next prompt marker |
| --- | --- |
| Current setup | 42.1 ms |
| Set `ZSH_AUTOSUGGEST_MANUAL_REBIND=1` before loading the plugin | 33.1 ms |
| Current setup again | 41.8 ms |

Both [completion and theme](../tests/shell_completion.py) and [shell workflow](../tests/shell_workflow.py) tests passed with and without this setting, including reloads. [The plugin's documentation](https://github.com/zsh-users/zsh-autosuggestions#disabling-automatic-widget-re-binding) explains when later changes to widgets require explicit rebinding. Check machine-specific widgets on both Macs before adopting it. This is a candidate for a small saving. It does not establish the cause of the work repository delay.

The installed zoxide hook runs on directory changes. Compare pressing Enter without moving with running `cd` to a different directory. Check the cost of working-directory-dependent hooks before removing completions or changing terminals.

## First useful search result

[`Space /`](../nvim/lua/config/search.lua) streams one row per file from `rg --count-matches`. Each count includes repeated occurrences on a single line. Only the selected file gets a context preview. Type one or two characters and the search waits 90 ms to avoid scanning common prefixes during fast typing. Longer queries start immediately. `Ctrl-G` filters the incoming paths without restarting ripgrep.

### File counts compared with the previous line list

Local medians of six queries per case, rounded to milliseconds. The previous mapping is from `39cbfaf`. The picker was already open in a 160 × 45 pseudo-terminal. Time starts when sending the full literal `repeatedProbe` and ends at the first visible filename or the final expected row count. Polling the Neovim terminal buffer adds timing noise. These measurements exclude editor startup and Rex rendering.

| Synthetic checkout | Result rows before → after | First file before → after | Full list before → after |
| --- | ---: | ---: | ---: |
| 8 GiB of logical input plus a large README | 101,025 → 1,025 | 148 → 170 ms | 586 → 463 ms |
| 12,000 small files plus the same README | 148,001 → 12,001 | 159 → 188 ms | 338 → 447 ms |

The first checkout uses 1,024 hard links to the same warm 8 MiB text file, with one hit per path. It cannot predict disk latency on the work Mac. Each small file in the second checkout has four matching lines. Both include a README with 100,001 matching lines and 100,002 occurrences.

Grouping keeps the README to one row. The first visible file took slightly longer in both samples. Exact counting can cost more on many small files even when fewer results reach fzf. A separate ripgrep-only comparison on the small files took 119 ms for matching lines, 209 ms for line-buffered counts and 207 ms for block-buffered counts. Keep line buffering so sparse results can arrive promptly.

### Check the affected checkout locally

To compare on the affected Mac, open Neovim from the worktree root. Check `:echo exepath('rg')` and run `command -v rg` in a shell at the same root. Use a distinctive identifier made of letters and digits that is known to occur in the checkout. Compare a fresh search with a repeat. The probe uses the same fixed-string matching, streams the results and prints only counts and timings in milliseconds.

```sh
python3 -c '
import subprocess as sp, time
q = input("Identifier to look up locally: ")
if not q.isalnum():
    raise SystemExit("Use a nonempty alphanumeric identifier for this comparison.")
cmd = ["rg", "--no-config", "--color=never", "--no-heading", "--with-filename",
       "--count-matches", "--line-buffered", "--smart-case", "--fixed-strings",
       "-e", q, "."]
for _ in range(3):
    start = time.perf_counter()
    p = sp.Popen(cmd, stdin=sp.DEVNULL, stdout=sp.PIPE, stderr=sp.DEVNULL)
    first = p.stdout.readline()
    delay = round(1000 * (time.perf_counter() - start)) if first else None
    count = int(bool(first)) + sum(1 for _ in p.stdout)
    status = p.wait()
    print("first_ms", delay, "total_ms", round(1000 * (time.perf_counter() - start)),
          "matching_files", count, "status", status)
'
```

Status 0 means matches, 1 means none, and 2 indicates an error. Keep the identifier, file paths, output, and any work-specific details on the work Mac.

- If the first line already takes seconds here, investigate what is being scanned and filesystem latency before changing pickers.
- If the first line is quick but the picker stays blank, compare the same query pasted at once and typed incrementally. Use `:FzfLua live_grep` from the same root to compare with the ordinary picker for an alphanumeric query.
- If results appear promptly but the count keeps changing, measure responsiveness while refining the query separately from the time to finish.

### Previous fzf-lua line list

With the previous native live grep picker open in a 160 × 45 pseudo-terminal, two runs on 30,000 synthetic files took 166 and 193 ms from sending the full query to seeing a neighboring line in the preview for 240,001 hits. For 24 hits they took 256 and 319 ms. Switching to the path filter 80 ms into the large search returned all nine matching lines in one target file. These timings exclude editor startup and Rex rendering.

### Baseline with the original Telescope mapping

On this Mac, Neovim 0.13.0 with the locked Telescope and Homebrew ripgrep 16.0.0 searched 12,000 synthetic text files. A single match took about 0.1 s to finish. With 96,000 matching lines, ripgrep finished in about 0.1 s, while Telescope took about 1.7 s to finish processing them. The first matching row reached its results buffer in about 6 ms. These are headless measurements, not a measurement of the first visible result on the work Mac.

### Separate the result list from the preview

When the left list already contains matches, press `↓` or `Ctrl-N` to move the selection. Both triggered the preview during a running search. If the **list** stays blank, compare the first ripgrep line with the list using the probe above. Early selection only helps after a match arrives.

A follow-up test used real `Space /` input in a 160 × 42 pseudo-terminal, the installed plugins and 30,000 synthetic source files. Each hit had separate text on a neighboring line, so the first result row and the first code preview could be timed independently. The measurements cover Neovim's terminal output, excluding Rex rendering.

| Query | First list row | First automatic preview | First preview with early selection |
| --- | --- | --- | --- |
| Distinctive name, 24 matches | 28–47 ms | 311–313 ms | 38–45 ms |
| Common prefix, 240,001 matches | 26–27 ms | 3.83–3.87 s | 42–43 ms |

The [previously locked Telescope version](https://github.com/nvim-telescope/telescope.nvim/blob/40aedd8a68c78a656a10a8d62d80c54af59420fb/lua/telescope/pickers.lua#L1450-L1471) normally selects a row in its completion callback. The isolated trial selected the first row as soon as it arrived. All 240,001 matches were still processed in about 3.8 s. Disabling preview alone left total processing time near 3.9 s. The shared configuration now uses [fzf-lua for all of these pickers](adr/0003-navigation-and-editor-scope.md).

### Does upgrading Telescope change preview latency?

Two runs in opposite order used the same 30,000-file fixture, terminal dimensions and neighboring-line marker. Each picker was open before the full query was sent. Timings measure the first code preview, excluding startup and the time to finish processing every match. Telescope used the repository's picker options and fzf-native extension. The [fzf-lua](https://github.com/ibhagwan/fzf-lua/tree/eabc3960f3b6748f4d799ab7d5774538b5150f4c) comparisons ran in a temporary Neovim with empty-query execution disabled.

| Picker | 24 matching lines | 240,001 matching lines |
| --- | --- | --- |
| Telescope v0.2.2 | 317–344 ms | 3.82 s |
| Telescope locked at `40aedd8` | 301–316 ms | 3.84–3.87 s |
| Telescope master at `1e1bab7` | 308–317 ms | 3.85–3.91 s |
| fzf-lua `live_grep` | 307–343 ms | 227–256 ms |
| fzf-lua `live_grep_native` | 260–267 ms | 190–193 ms |

The [single upstream change since the lock](https://github.com/nvim-telescope/telescope.nvim/commit/1e1bab730218eaf97fce743be3f56e51075928ac) fixes file-name handling in the MIME check. The [live grep picker](https://github.com/nvim-telescope/telescope.nvim/blob/1e1bab730218eaf97fce743be3f56e51075928ac/lua/telescope/builtin/__files.lua#L177-L193) uses a highlight-only sorter, so installing a faster fuzzy sorter does not change when preview starts. The [native fzf-lua variant](https://github.com/ibhagwan/fzf-lua/blob/eabc3960f3b6748f4d799ab7d5774538b5150f4c/lua/fzf-lua/providers/grep.lua#L183-L208) disables path shortening and glob parsing. [The selected configuration](adr/0002-look-up-code-across-the-worktree.md) wraps long paths and keeps regular live grep available for globs.
