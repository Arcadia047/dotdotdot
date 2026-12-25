# dotdotdot

A hand-owned Apple Silicon macOS development environment: AeroSpace → Rex → Neovim. Stability and discoverability lead; Rex owns terminal emulation and persistent multiplexing, Neovim owns source-code work, and VS Code remains the rich-notebook exception. Keep local preferences and credentials outside Git.

[Keybindings](KEYBINDINGS.md) · [Language tools](LANGUAGE_TOOLS.md) · [Design and historical acceptance](DEVELOPMENT_ENVIRONMENT_PLAN.md) · [Language research](LANGUAGE_TOOLING_RESEARCH.md)

日常用法（中文） · [zsh 补全和目录跳转](docs/zsh-inventory.md) · [Neovim 与 Rex 工作流](docs/neovim-inventory.md)

## Install and check

Install Rex.app and its CLI separately. Make sure `rex version` works.
Bootstrap configures Rex and the final check expects the app and CLI.
`--install` opens Rex.app in the background if needed to apply the font and
both themes. On an existing Mac, apply just the client settings after a pull
with `./scripts/configure-rex-client --launch`. If Rex refuses the actions,
check Remote Control in Rex.app and rerun the command. Verify saved settings
even when the app is closed with `./scripts/configure-rex-client --check`.

In this checkout on either Mac, preview the changes and then install.

```sh
./bootstrap.sh --dry-run --install
./bootstrap.sh --install
```

Open a **new login shell** in the same checkout before the checks. You can
use `exec /bin/zsh -l` in the setup tab. This loads Homebrew, libpq and
the Mason executables into PATH, including `psql`, `shfmt` and `stylua`.

```sh
./scripts/check
./bootstrap.sh --check
```

For a migrated Mac, start with `./bootstrap.sh --audit` and
`./scripts/worktree-report --sizes`. The [setup and ticket guide](docs/development-setup.md)
explains the optional cloud, containers, documents and media profiles,
machine-only tools and the checks before retiring a checkout.
Use `./bootstrap.sh --profile documents --check` to check one workflow.

When migrating a Mac, use the [tool ownership and upgrade guide](LANGUAGE_TOOLS.md#updates-and-migration).
A Git update and a Neovim restart alone can leave new language tools missing
and old Mason executables ahead of Homebrew.

`--install` prepares the [selected language tools](LANGUAGE_TOOLS.md) and syntax parsers up front. Opening a file only uses installed tools. [Saving and formatting](LANGUAGE_TOOLS.md#saving-and-formatting) are separate in unconfigured projects. Use `Space cf` to format and `Space co` to organize imports. Run `python3 tests/first_use.py --installed` to check server startup, diagnostics and formatting in temporary projects.

Bootstrap backs up conflicting paths before linking. It links `~/.config/rex/init.lua` individually (leaving machine-local Rex files like `ssh_config` and `terminfo-hosts` outside Git) and runs `rex terminfo setup` and `rex skill setup` when `rex` is installed. Running bootstrap twice leaves links unchanged.

`./scripts/check` runs syntax/style checks and disposable-home regression tests for Rex `init.lua` bindings (`rex config check`), Neovim OSC 7577 resume signing, Ghostty palette parity, Java selection, shell theme refresh, and bootstrap idempotence. It needs Python, Neovim, ShellCheck, StyLua, and shfmt (Brewfile plus Mason). It does not run project code or affect live sessions.

`./bootstrap.sh --check` inspects this machine's commands, package declarations, links, [terminal fonts and settings](#terminal-typography), Rex config/terminfo/skills, Java selection and each required editor tool. The interactive tests below exercise the running tools.

## Daily workflow

- **Quick lookup or CLI work** — use an ordinary Rex tab. From the checkout
  run `v`, then `Space Space` for a filename or `Space /` for literal text.
  Each file appears once with its occurrence count. `Ctrl-G` filters paths,
  `Ctrl-O` lists the selected file's matching lines and Enter opens the first
  occurrence from the file list. [Examples and timing](docs/interaction-latency.md#first-useful-search-result)
- **Two independent tickets** — give each a [worktree and named Rex session](docs/adr/0001-isolate-parallel-ticket-work.md).
  Point the agent at the same checkout. Use `Ctrl-a s` to pick a Rex session,
  `Shift-Left/Right` for its tabs and `Ctrl-h/l` for files in Neovim.
- **Long-running services** — put them in a separate session. Leave the
  process and Rex Server running when closing the client. Start services
  again after a reboot.
- **Run or test** — `Space t` tests the current Go, Maven Java or Python
  context. After editing the implementation, `Space T` repeats that test in
  this checkout. `Space rr` still runs the current program or task.
  [Testing and output](KEYBINDINGS.md#running-and-testing)
- **Jump to a directory** — `cd path` follows a path. `up payments` jumps to
  an ancestor called `payments`. `up` lists all parents. Use `z payments`
  to jump across projects.

## Rex terminal and multiplexing

Rex replaces both WezTerm and tmux with a native macOS client (`libghostty` renderer) backed by the persistent Rex Server:

- **Keyboard** — `Shift-Left/Right` changes Rex tabs even inside a picker.
  `Ctrl-h/l` cycles files in Neovim. `Ctrl-j/k` goes to the foreground program.
  `Ctrl-a` keeps the split, focus, resize, copy and new-tab commands alongside
  the native macOS shortcuts. See [keybindings](KEYBINDINGS.md).
- **Resuming work** — reconnecting to a live Rex Server keeps the running
  processes. If Neovim exited, run `v` in the same directory or use `Space sl`
  to restore a saved editor layout. When Rex restarts its server it can also
  [replay the last reported Neovim session](docs/adr/0003-navigation-and-editor-scope.md#recovery-checks).
  Use swap recovery for unsaved text and relaunch services after reboot.
- **Client appearance** — [Rex settings](rex/client-settings.json) follow macOS
  with Rosé Pine Dawn in light mode and Main in dark mode. The font is
  `Maple Mono NL NFM` at 16 pt with `LXGW WenKai` fallback and ligatures off. Run
  `./scripts/configure-rex-client --launch` to reapply these choices.
- **Terminfo & agent integration:** `rex terminfo setup` installs `xterm-rex` and an SSH downgrade guard (`TERM=xterm-256color` for hosts without `xterm-rex`). `rex skill setup` maintains `~/.agents/skills/rex` and `~/.claude/skills/rex` so coding agents (including Antigravity, Claude Code, and Codex) can control Rex via `$REX_BLOCK`.

Apply changes to `rex/init.lua` with `rex config reload` (or `Ctrl-a R`).

## System-wide dictation (Handy)

On first launch, grant Microphone and Accessibility permissions. For English,
Mandarin and mixed dictation, download **Cohere Transcribe 2** (Q8_0, about
2.35 GB). Set Preferred Languages to English and Chinese, leave transcription
on Auto with translation off and use GPU acceleration on Apple Silicon.
This model transcribes after recording stops. For English-only streaming,
choose Parakeet Unified English 0.6B. See the [Handy model recommendations](https://models.handy.computer/recommendations/).

Hold `Option-Space` for at least 300 ms to dictate, or tap to start and tap
again to stop. The local **Apple Intelligence** cleanup prompt asks for light
edits while preserving language switches, negations and technical text.
`Option-Shift-Space` skips that extra step. Check commands before running
them. `Esc` cancels. Handy pastes with `Cmd-V` and restores the clipboard.

When Handy is installed, bootstrap runs [configure-handy](scripts/configure-handy)
to merge the [shared shortcuts and cleanup prompt](handy/settings.json).
Speech model selection, downloads, language choices, microphone, custom words and
API keys stay local to each Mac. Restart Handy after changing its settings
file. If Apple Intelligence is unavailable, Handy can paste the raw transcript.

### Optional Gemma 4 E4B trial on Apple Silicon

The [E4B MLX profile](handy/gemma-e4b-mlx.json) pairs a separate English and
Chinese cleanup prompt with Handy's **Custom** provider. It only receives
transcribed text. Normal bootstrap uses Apple Intelligence and installs
neither LM Studio nor Gemma.

After setting up Handy, install LM Studio with `brew install --cask lm-studio`
and open it once. Download the [MLX 4-bit model](https://huggingface.co/lmstudio-community/gemma-4-E4B-it-MLX-4bit)
(6.86 GB) once, then load it and start the loopback server. These commands
use the [LM Studio CLI](https://lmstudio.ai/docs/cli/local-models/load).

```sh
~/.lmstudio/bin/lms get --mlx https://huggingface.co/lmstudio-community/gemma-4-E4B-it-MLX-4bit
~/.lmstudio/bin/lms load gemma-4-e4b-it-mlx --context-length 4096 --identifier gemma-4-e4b-it-mlx --ttl 360
~/.lmstudio/bin/lms server start --bind 127.0.0.1 --port 1234
curl -fsS http://127.0.0.1:1234/v1/models
```

Confirm the list includes `gemma-4-e4b-it-mlx`. This replaces the Custom URL
and model on this Mac. Save any previous Custom settings. If Custom has a key
for another server, save and clear it in Handy before changing the URL.
Quit Handy, run these commands from the repository, then reopen Handy.

```sh
./scripts/configure-handy --settings handy/gemma-e4b-mlx.json
./scripts/configure-handy --settings handy/gemma-e4b-mlx.json --check
```

Compare `Option-Space` with raw `Option-Shift-Space`. Try “嗯，把超时改成五秒，
啊不对，改成十五秒，先别改代码。” Check that only fifteen seconds and the
instruction to leave the code alone remain. The model unloads after six
idle minutes. A cold request can take longer.

To switch back, quit Handy, run `./scripts/configure-handy` and reopen it.
This reapplies the shared settings and selects Apple Intelligence. The
Gemma prompt stays available. If nothing else uses this LM Studio server,
stop it with `~/.lmstudio/bin/lms server stop` and unload the model with
`~/.lmstudio/bin/lms unload gemma-4-e4b-it-mlx` if still loaded.

## Terminal copying

Neovim keeps ordinary `y`, `d`, `c`, `x`, and `p` in its local registers.
`Space y{motion}` / `Space yy` and Visual `Space y` explicitly copy to the system
clipboard; `Space p` pastes it. Deleting or changing text leaves that clipboard
copy intact, while `di(` followed by `p` can move function arguments locally.
Visual `p` / `P` and `Space p` preserve their source for repeated replacement.
Native explicit register commands such as `"+dd` and `"add` remain available. See
[keybindings](KEYBINDINGS.md#mouse-selection-and-clipboard) for the full behavior.
`tests/registers.lua` checks real editor commands with an in-memory clipboard
provider, preserving the real macOS clipboard.

In Rex, select text with the mouse and press `Cmd-C`, or enter native keyboard
copy mode with `Ctrl-a [` (`Shift-Cmd-C`), press `v` to select, and press `y` to
yank and exit.

## Editor recovery and reversible removal

Neovim's persistent undo preserves saved edit history across restarts.
`Space uu` opens the [bundled undo tree](https://neovim.io/doc/user/plugins/#package-undotree).
Moving with `j` or `k` changes the edit state immediately. Close with `q`.
Use `:FzfLua undotree` to preview changes before choosing a state.
Native swap files separately protect unsaved
edits after a crash. They live under Neovim's private state directory instead of
beside source files. Follow the native recovery prompt or run `nvim -r path`,
inspect the recovered buffer, and save it deliberately. Recovery is periodic,
so very recent keystrokes may not have been flushed before a crash.

On Neovim 0.13, press `-` or `Space e` to see the current file in its
[directory](https://neovim.io/doc/user/plugins/#dir-mappings). Enter a folder
in place, use `../` or `-` to go up, and press `Space e` again to return to
the file. Directory listings stay out of the file bar. In a listing, `d` asks
to move the highlighted item to macOS
Trash. Cancel is the default. `U` opens Trash in Finder for restoration.
Older Neovim versions use `:Explore` with its own keys. In the shell, use
`trash path...` for reversible removal.

## Shell workflow

Native zsh owns paths, editing, completion semantics, and history. fzf/fzf-tab
provide search menus; zsh-autosuggestions offers advisory history hints.

- **Tab** completes the current word. Multiple candidates open a fuzzy menu;
  Enter inserts the selected candidate, and a second Enter runs the command.
  Tab behaves the same whether a grey hint is visible or still arriving.
- **Right** at the end accepts the grey history hint. **Ctrl-F** moves forward
  inside a command and accepts a hint at the end. Hints never execute commands.
- **cd** follows paths and completes prefixes with Tab. Bare names run commands.
  **up** offers the parents of the current directory. `up name` accepts an exact
  ancestor name and offers a choice for duplicates. Tab completes ancestor names.
  **z** jumps to a learned directory and **zi** opens its picker.
- **Up/Down** recalls this shell's history, searching by the prefix already typed.
  **Ctrl-R** searches the shared history, including commands from other open
  panes. A read-only native zsh history view supplies the same local file to fzf
  without importing other panes' commands into arrow navigation. Nothing syncs
  remotely.
- **Ctrl-T** inserts selected file paths with quoting; **Alt-C** picks a directory
  while retaining a pending command. Esc cancels a picker.

In repositories with more than 10,000 Git index entries, [Powerlevel10k](.p10k.zsh)
keeps the branch and upstream indicators while skipping the working-tree scan.
`…` means changes were not fully checked. `*…` indicates known staged changes.
Use `git status` or `lg` for the full picture. See [prompt timings and the temporary override](docs/interaction-latency.md#compare-git-status-in-the-prompt).

Completion initialization validates its native cache when each shell starts,
so newly installed completion files appear without manual intervention.
`comp-rebuild` remains a recovery command after changing completion definitions.
npm script candidates come from `npm completion` through a native zsh adapter.
This avoids npm choosing its Bash integration after another completer loads
Bash compatibility functions; no project script parser is maintained here.

fnm remains the Node version authority, including recursive `.node-version`,
`.nvmrc`, and supported `package.json` engines. Installed requirements activate
on entry and before the prompt. Navigation never downloads a runtime or asks an
installation question. If activation fails, the shell reports the error and the
prompt retains **Node requirement unmet (active …)**. The previous runtime can
still run; it does not satisfy the project requirement. Set up the project
explicitly with `fnm install && fnm use`; the warning clears when activation
succeeds. direnv continues to own trusted project environment variables.

Run `python3 tests/shell_completion.py` and `python3 tests/shell_workflow.py`
for real-key acceptance with installed plugins and disposable state. The repository
checks also cover completion-cache freshness and offline fnm activation.
After updating, run `source ~/.zshrc` in existing shells or open a new Rex tab.
Reload restores native `cd`, resets Tab/Ctrl-F, and replaces the old interactive
Node hook. No installed package needs to be removed.

## Java policy

One resolver (`nvim/lua/config/java.lua`) serves Neovim and bootstrap. It reads executable JDK homes and their `release` metadata, preserves custom/unversioned paths, and rejects missing explicit choices.

Copy `zsh/machine.example.zsh` to `${XDG_CONFIG_HOME:-~/.config}/dotdotdot/machine.zsh` to customize:

- `DOTDOTDOT_JAVA_VERSION`: optional Neovim project/standalone default. Otherwise use `JAVA_HOME`, then the newest installed JDK. Project Maven/Gradle toolchains remain authoritative.
- `JAVA_HOME`: optional shell-wide runtime, including custom paths. The shared shell configuration does not invent this setting.
- `DOTDOTDOT_JDTLS_JAVA_VERSION`: optional independent language-server runtime. Otherwise use the newest installed JDK; Java 21+ is required by the installed jdtls launcher.

For a Java 17 project with jdtls on Java 25, install both JDKs and export the two version preferences as 17 and 25 respectively. A nonexistent requested JDK is an error, never a silent fallback. Machine-only JDK packages can live in `Brewfile.local` alongside the machine profile.

## Terminal typography

Rex uses `Maple Mono NL NFM` at 16 pt with native character spacing, a −5%
line-height adjustment and ligatures disabled. `LXGW WenKai` (霞鹜文楷)
supplies missing CJK glyphs. Shell tools and terminal Neovim share this grid.

`./bootstrap.sh --install` installs [WenKai](https://formulae.brew.sh/cask/font-lxgw-wenkai)
with Homebrew. [The font installer](scripts/terminal-fonts) downloads
`MapleMonoNL-NFMono-unhinted.zip` from [v8.0-beta.3](https://github.com/subframe7536/maple-font/releases/tag/v8.0-beta.3)
(font version 8.003), checks its SHA-256 and adds missing faces to
`~/Library/Fonts`. It leaves existing files alone. The older
`font-maple-mono-nl-nf` cask has a different family and wider symbols.
Both installation and `./bootstrap.sh --check` verify the enabled family
and face names in macOS. Resolve disabled fonts or filename conflicts in
Font Book before retrying.

After installing Orca or VS Code, run `./scripts/configure-terminal-settings`
or rerun bootstrap. Both merge [only the terminal keys](terminal/settings.json)
for installed apps or existing settings files. They preserve JSONC comments,
editor preferences and unrelated settings. Use `--dry-run` to preview and
`--check` to detect drift. Save any pending settings edits first.

- **VS Code** uses `~/Library/Application Support/Code/User/settings.json`.
  The documents profile also applies these settings when it installs VS Code.
- **Orca** uses [portable settings](https://github.com/stablyai/orca/blob/main/docs/site/content/docs/settings.mdx#settings-file)
  in `~/.orca/settings.json` for the default profile. The check verifies this
  file. **If Settings → General has no settings.json entry**, as in 1.4.310
  on the baseline Mac, use **Settings → Terminal** once per Mac. Set **Font
  family** to `Maple Mono NL NFM, LXGW WenKai`, **Font size** to `16`,
  **Font weight** to `500`, **Bold font weight** to `700`, **Line height** to
  `1` and **Font ligatures** to **Off**. The picker may show “No matching
  fonts” for the list. Reopen Settings to confirm the saved value.

In a terminal at least 55 columns wide, run `cat terminal/grid.txt` in Rex,
Orca and VS Code. Open the [same sample](terminal/grid.txt) in terminal
Neovim with room for the gutter. All five rows should end at column 55
with the separators aligned. Check WenKai strokes in `繁體漢字`, one cell
per icon, and separate characters in `-> => != ===`.

## Theme state

Appearance follows macOS light/dark mode automatically across Rex,
Powerlevel10k, shell highlighting/suggestions, fzf, and Neovim (including its
buffer tabs). The official [Rosé Pine roles](https://rosepinetheme.com/palette/)
are stored in `theme/palette.tsv`. Main is the dark column and Dawn is the light
column.

- **Rex:** `scripts/generate-rex-themes` generates Ghostty-format themes
  (`rex/themes/dotdotdot-rose-pine-main` and `dotdotdot-rose-pine-dawn`) from
  `theme/palette.tsv`, verified by `tests/test_palette.py`. `rex/client-settings.json`
  and `scripts/configure-rex-client` import and select both themes and keep Rex
  Color Scheme set to `auto`. Terminal palette remapping stays off so that
  Neovim can use its RGB colors directly.
- **zsh / Powerlevel10k / fzf:** `zsh/theme.zsh` queries macOS appearance and
  refreshes shell colors and Powerlevel10k on `precmd` (between commands).
- **Neovim:** `nvim/lua/config/theme.lua` queries macOS appearance on startup,
  `FocusGained`, and debounced `CursorHold` (no state files or polling timers).
  ANSI indexes 0–7 map to overlay, love, foam, gold, pine, iris, rose, and text;
  8–15 repeat those roles with subtle for bright black.

## Verify changes and updates

1. Run `./scripts/check`, then `./bootstrap.sh --check`.
2. Check `rex version`, `rex config check`, `rex keymap`, and `rex terminfo status` after a Rex update.
3. Run `python3 tests/theme_palette.py` for Rex Ghostty theme parity and installed Neovim plugin palette checks. Run `python3 tests/shell_completion.py` and `python3 tests/shell_workflow.py` for real-key shell completion, `precmd` theme transitions, and history checks.
4. Run `python3 tests/neovim_workflow.py` after editor workflow changes. It uses a private PTY and real installed plugins/LSPs with temporary fixtures/state. Automatic completion suggests open project names; `Ctrl-Space` requests broader LSP results and `Ctrl-x Ctrl-s` requests snippets. `Space rr` and `Space t` save pending edits in the current project. `Space T` repeats the test even after a normal run. See [keybindings](KEYBINDINGS.md#neovim-completion-and-running).
5. Run `python3 tests/first_use.py --installed` after changing language tools. In a Java project check the jdtls client’s `cmd_env.JAVA_HOME`, project runtime and completion.

Use `./scripts/benchmark-startup` for repeated shell/editor startup measurements. It redirects transient state to a temporary directory and preserves installed plugin data. Caches are warmed in the temporary directory. The shell measurement excludes machine-local interactive overrides; the report names that boundary. Compare medians on the same machine before considering performance changes.

Plugin commits are recorded in `nvim/lazy-lock.json`. Homebrew and Mason tool versions are not fully locked; installation consistency is not a promise of byte-for-byte reproducibility. Review upgrades intentionally and record the actual build plus acceptance results. Dated results in the design document describe earlier versions.

---

## Historical checks

The entries below describe previous configurations, including tmux,
Telescope, Neo-tree and debugging plugins. Use the [current shortcuts](KEYBINDINGS.md)
and the [current plugin inventory](docs/neovim-inventory.md) for this checkout.

## Palette consistency repair — 2026-10-08

- Powerlevel10k's wizard had replaced role colors with fixed indexes. Restored
  semantic prompt colors while keeping the selected prompt layout, and removed
  the extra wizard-added prompt load. Completion labels and shell syntax accents
  now use explicit role colors.
- Added one shared palette, explicit WezTerm text/selection/UI colors, tmux
  menu/popup/copy/prompt styles, and Neovim panel/bufferline/ANSI mappings.
- A real Neovim focus-triggered transition exposed suppressed nested ColorScheme
  hooks. The focus handler now permits those hooks, so plugin and terminal-default
  colors repaint together. Existing terminal jobs keep their native color snapshot.
- See the commands above for repeatable checks. CLI/config, private tmux, shell
  PTY, and installed Neovim checks do not establish screenshot or OS-toggle
  acceptance for an already-running OMP harness.

## Automatic appearance verification — 2026-10-03

- The plain-WezTerm argument regression was stale Dawn foregrounds on main's
  dark background: `tmux a -t learn` rendered `a` and `learn` with only 1.86:1
  contrast. Arguments now inherit the terminal foreground, and a ZLE redraw
  refreshes the prompt, syntax highlighting, suggestions, and fzf palette.
  Real-key tests passed both pending-command transitions after a configuration
  reload with the actual Powerlevel10k config, preserving input and cursor.
  Both transitions also preserve and repaint the visible autosuggestion.
  A disposable native WezTerm tab rendered those arguments at 13.39:1 contrast.
  Existing shells must run `source ~/.zshrc` once to install the new hook.
- A live tmux session still carried light variables while its status used main.
  A private-server regression reproduced stale shell variables overriding the
  session on creation. Tmux now resolves its global environment with the palette
  and removes legacy theme imports from `update-environment`, preserving other
  entries. Seven acceptance checks cover manual/automatic palettes and creating
  or attaching from a stale client. The test isolates Continuum's process-list
  probe so other running servers do not intentionally suppress its save hook.
  The live sessions were synchronized and
  read back with matching dark variables; the running editor also matched main.
- Follow-up checks passed both real OMP palettes, private tmux light → dark →
  light with filled window blocks, and installed Neovim plugin highlights plus
  automatic dark → light → dark changes without focus events. This checks OMP's
  actual startup rendering; an OS-triggered transition in an already-running
  harness was not exercised in this follow-up.
- Repository checks passed: 13 disposable-home integration tests, 13 Lua
  configuration checks, and five tooling checks. Automatic transitions cover
  light/dark and high-contrast appearance values, manual overrides, and a GUI
  helper with Homebrew absent from PATH. All 10 shell completion checks and four
  pending-command/suggestion theme transition checks passed.
- A real WezTerm config event published the current macOS dark appearance and
  refreshed tmux from Dawn to main. WezTerm reported main's `#191724` background;
  a new shell exported matching `DOTFILES_THEME=dark` and `COLORFGBG=15;0`.
  The macOS appearance setting itself was unchanged during these checks.
- The installed Neovim theme passed automatic dark → light → dark repaints
  without focus events. The running editor was refreshed with buffers and its
  cursor preserved. The machine doctor passed with the existing dirty tmux
  submodule warning. This machine is now set to `theme auto`.

## Rosé Pine verification — 2026-09-30

- Repository checks passed: 12 disposable-home integration tests, 11 Lua
  configuration checks, and five tooling checks. All 10 real-key shell
  completion checks passed. The machine doctor passed with only the existing
  modified-submodule warning.
- Actual WezTerm and tmux OSC 11 replies both reported Dawn's `#faf4ed` base.
  The live tmux status uses Dawn and retains its Continuum save hook. Existing
  session environments now agree with the shared light mode.
- A private tmux server and the real Neovim theme plugin passed light → dark →
  light checks. Full Neovim startup loaded Rose Pine and its buffer tabs. The
  running editor was refreshed in place; buffer modification state and cursor
  position were preserved.
- The follow-up audit restored filled tmux window blocks and verified them in
  both modes. A disposable shell PTY confirmed that Tab completion renders
  Dawn's actual background/text RGB values while its selection behavior still
  passes all 10 completion checks. Neovim's Mason, Dadbod syntax, debugger,
  Overseer, completion, and buffer-tab highlights passed light → dark → light
  checks using the installed plugins. Both running editors use light Rosé Pine.
- OMP 18.4.1 parsed and rendered both theme slots in disposable PTY sessions;
  no model prompts were sent. Native CLI readback confirmed both persisted
  slots. The prior OMP config is backed up under
  `~/.dotfiles-backups/20260930-rose-pine/omp-config.yml` on this machine.
  The doctor now checks the custom theme link whenever OMP is installed.
- Existing shells still need `source ~/.zshrc`; new shells pick up prompt,
  suggestions, syntax highlighting, and fzf automatically. Existing OMP
  sessions may need `/settings` or a fresh launch to adopt the new slot names.

## Verification record — 2026-09-09

- Installed Homebrew `wezterm@nightly`, build `20260909-081506-9fa147c9`; parsed the actual nightly key table.
- `./scripts/check`: 9 integration tests and 14 Lua behavior checks passed, including failed-download protection and failed-install rollback for the nightly migration helper.
- Machine doctor passed with a warning for the two pre-existing modified tmux submodules; their changes were preserved.
- A disposable nightly GUI exercised the real Pane callbacks: bare-shell tab navigation, direct Neovim key delivery, and WezTerm → isolated tmux → Neovim key delivery passed. Shell `Ctrl-T` resolves to `fzf-file-widget`.
- Atomic light/dark state replacement triggered WezTerm hot reload. A private tmux server refreshed both palettes from outside tmux, and configured Neovim refreshed both palettes on focus.
- Live jdtls attached on this machine's selected launcher (Java 26), returned 44 completion candidates, and discovered the fixture's main class. The project default remains Java 25. Full debugger execution was not rerun in this change.
- Seven warm starts: zsh median 98 ms (97–100 ms), Neovim median 68 ms (66–72 ms), using the benchmark boundaries above. These are a local baseline, not GUI latency measurements.


## Earlier pane-navigation acceptance — 2026-09-10

This historical pane model is superseded by the buffer/task model in [KEYBINDINGS.md](KEYBINDINGS.md).

- `python3 tests/navigation.py`: **49 actual-key integration checks passed** against the repository configuration. Coverage includes both directions between Neo-tree, editor splits, and tmux; all four tmux boundaries; narrow-pane buffer ordinals; buffer cycling and picking from Neo-tree; insert mode; embedded terminals; Overseer; copy mode; task switching; resize-mode exits; and both ordinary and explicit navigation while zoomed.
- The baseline reproduced Shift-Right staying inside Neovim. Expanded checks also caught Bufferline's visible-only numbering and tmux's zoom-dependent edge flags; the final behavior uses full-list buffer ordinals and explicitly unzooms for prefix focus.
- `./scripts/check`: 9 configuration tests and 10 Lua checks passed. The actual installed WezTerm nightly parsed the final host key whitelist.
- AeroSpace configuration validation and reload succeeded. Its live resize-mode entry and both Escape/Enter exits passed through `trigger-binding`; no window geometry was changed by that check.
- Live tmux key tables were verified after reload. All 5 sessions, 9 window links, 9 pane/process identities, and active window selections were preserved while migrating existing windows to one-based numbering.
- Machine doctor passed with the same pre-existing modified-submodule warning. New Neovim instances load the complete mappings; already-running editors were not restarted. Hardware/macOS event delivery and remote SSH configuration are outside the automated PTY test.


The first-open installation policy in this historical check was superseded by
[setup-time installation](LANGUAGE_TOOLS.md). Neo-tree no longer captures
Space, so Which-key's `Space b` menu shows **Close Current Buffer** (`Space b d`).


## Buffer/task navigation acceptance — 2026-09-10

- `Ctrl-h/l` cycles Neovim buffers; `Ctrl-k/j` cycles tmux windows. Split focus is available through explicit prefixes. The unused Neovim tmux-navigator plugin has been removed from the configuration.
- `python3 tests/navigation.py`: **44 actual-key integration checks passed**, starting with three file buffers and one editor view. Coverage includes insert mode, unsaved edits, buffer closing, Neo-tree preservation, Which-key, Telescope, Overseer, embedded terminals, copy mode, and numbered/alternate task selection.
- The same test against the earlier pane configuration reproduced Ctrl-l doing nothing with a single editor view. The new configuration switches to the next buffer.
- `./scripts/check` passed: 10 Python configuration tests, 10 Lua configuration checks, and 5 tooling behavior checks. PTY acceptance covers terminal key dispatch; macOS hardware events and remote configurations remain outside this test.
