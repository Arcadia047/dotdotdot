# Neovim language tools

## Set up a Mac

Run `./bootstrap.sh --install` from this checkout on Apple Silicon macOS.
It links the configuration, provisions runtimes, restores the locked plugins,
installs the selected tools and builds syntax parsers. Wait for it to finish.
Opening files uses what is already installed. No per-language setup is needed
in Mason. Install Rex and its CLI separately for the full terminal setup.

- [Brewfile](Brewfile) supplies Neovim, Maven, Kotlin, Go, Python 3.14,
  ShellCheck and [stable jdtls](https://formulae.brew.sh/formula/jdtls).
  The JDK comes with the Java toolchain. Bootstrap sets up Node LTS via fnm.
- [One list](nvim/lua/config/toolchain.lua) drives installation and checks
  for 30 Mason packages, including StyLua for repository checks and the
  Tree-sitter CLI for [configured parsers](nvim/lua/plugins/treesitter.lua).
  Re-running setup fills gaps and checks Kotlin LSP for updates because
  preview builds can expire. Other installed Mason packages are left in place.
- The editor reuses optional Terraform and Lua tools and an existing Metals
  launcher for Scala. Reading files leaves the tool inventory alone.
  Interactive debuggers and database connections are outside this setup.
  SQL completion, diagnostics and formatting work offline.

## Updates and migration

On a migrated Mac, start with `./bootstrap.sh --check` and
`./bootstrap.sh --audit`. Check [optional workflows](docs/development-setup.md)
separately. For a fresh setup or to repair gaps in the base environment,
preview `./bootstrap.sh --install --dry-run` and run `./bootstrap.sh --install`.
Restart Neovim and use a fresh login shell before running the checks.
Setup fills gaps. Choose upgrades separately.

| What you want to change | How |
| --- | --- |
| Homebrew jdtls and ShellCheck | `brew upgrade jdtls shellcheck` when you want newer versions. Setup uses `brew bundle --no-upgrade`. |
| Missing Mason tools | `:MasonToolsInstall` uses the 30 entries in [toolchain.lua](nvim/lua/config/toolchain.lua). Bootstrap also checks the Kotlin LSP version. |
| Versions of the selected Mason tools | `:MasonToolsUpdate` requests package updates. `:MasonUpdate` only refreshes registry metadata. Opening files triggers neither operation. |
| Syntax parsers | `:TSInstallConfigured` fills gaps. `:TSUpdateConfigured` updates installed parsers. Check `:messages` and run the [language tests](#verification). |
| Neovim plugins | Bootstrap uses `:Lazy restore` with [lazy-lock.json](nvim/lazy-lock.json). |

**On an older installation**, check both locations before removing anything.

```sh
brew list --versions jdtls shellcheck
type -a jdtls shellcheck
```

The shell and Neovim can see an old Mason executable first. Java explicitly
prefers the Homebrew launcher. In Neovim, `:echo exepath('shellcheck')`
shows the PATH lookup. Verify both Homebrew binaries are executable and
the [language tests](#verification) pass. To retire just the old duplicates,
uninstall the corresponding entries in `:Mason` or use `:MasonUninstall jdtls shellcheck`
if both are installed there. Restart Neovim, open a new shell and check again.

Avoid `:MasonToolsClean` for this migration. It removes every installed package
outside the default list, including optional language servers and debuggers.
Use bootstrap to restore a missing Homebrew binary before attempting
filetype-specific repairs.

## Tool choices

Prefer language-team tools and established ecosystem integrations. Some language
servers already provide linting or formatting. The [server settings](nvim/lua/plugins/lsp.lua)
and [format and lint rules](nvim/lua/plugins/formatting.lua) define the behavior below.

| Files | Navigation and completion | Checks and fixes | Formatting |
| --- | --- | --- | --- |
| Python | Pyright for types and hover | [Ruff](https://docs.astral.sh/ruff/editors/setup/) with explicit fixes and import sorting | `ruff format` |
| Go | [gopls](https://go.dev/gopls/settings) | Default gopls analyzers and import actions | [gofmt](https://pkg.go.dev/cmd/gofmt) from Go |
| Java / Maven | [Eclipse JDT LS](https://github.com/eclipse-jdtls/eclipse.jdt.ls) | JDT diagnostics plus [Checkstyle](https://checkstyle.org/cmdline.html) with a project ruleset | [google-java-format](https://github.com/google/google-java-format) or JDT for project settings |
| Kotlin | [JetBrains Kotlin LSP](https://kotlinlang.org/docs/kotlin-lsp.html) | [ktlint](https://github.com/ktlint/ktlint) and project-configured [detekt](https://detekt.dev/docs/introduction/configurations/) | ktlint |
| C / C++ | [clangd](https://clangd.llvm.org/config.html) | Compiler diagnostics and integrated clang-tidy | clang-format |
| SQL | [sqls](https://github.com/sqls-server/sqls) for offline keywords | [SQLFluff](https://docs.sqlfluff.com/en/stable/reference/cli.html) | SQLFluff |
| Bash / sh | [Bash language server](https://github.com/bash-lsp/bash-language-server) | ShellCheck through the server | [shfmt](https://github.com/mvdan/sh) |
| Zsh | Native editor completion and syntax | `zsh -n` with startup files disabled. [ShellCheck excludes Zsh](https://github.com/koalaman/shellcheck/wiki/SC1071) | `shfmt -ln zsh` on request |
| JS, TS, JSX, TSX | [vtsls](https://github.com/yioneko/vtsls) with the workspace TypeScript version when available | Project ESLint or Biome. Biome also checks unconfigured files on save | Prettier or project Biome |
| HTML, CSS, SCSS | HTML and CSS language servers, Emmet, [Tailwind](https://tailwindcss.com/docs/editor-setup) for Tailwind projects | Language server diagnostics | Prettier, or project Biome for supported files |
| JSON | [VS Code JSON service](https://github.com/microsoft/vscode-json-languageservice) | Syntax and schema validation with SchemaStore | [Prettier](https://prettier.io/docs/) |
| YAML | [Red Hat YAML server](https://github.com/redhat-developer/yaml-language-server) | Schema validation plus [yamllint](https://yamllint.readthedocs.io/en/stable/) with project rules | Prettier |
| TOML | [Taplo](https://taplo.tamasfe.dev/cli/usage/language-server.html) | Taplo diagnostics | Taplo |
| Markdown | [Marksman](https://github.com/artempyanykh/marksman) | [markdownlint-cli2](https://github.com/DavidAnson/markdownlint-cli2) | Prettier |

## Saving and formatting

**Saving an unconfigured file skips whole-file formatting.** With a recognized
format policy, saving can reformat the file. The editor
stops looking for that opt-in at the worktree boundary. A build manifest
alone never enables it. A matching EditorConfig can still control indentation,
trailing whitespace and final newlines.

| Files | What enables automatic formatting | Explicit `Space cf` |
| --- | --- | --- |
| Python | `[tool.ruff.format]` in `pyproject.toml` or `[format]` in the active Ruff file | Ruff formatting only. Use `Space co` to organize imports and `Space cA` for fixes |
| Go | Manual, even with `go.mod` or `go.work` | `gofmt`. Request missing or unused import changes with `Space co` |
| Java | Explicit Google Java Format step in a supported Maven or Gradle build | Google style by default. Prefer JDT when the project has Eclipse formatter preferences, indentation rules or another recognized JVM style |
| Kotlin, shell | Manual, including projects with a general `.editorconfig` | ktlint or shfmt with the file path for project discovery |
| C and C++ | `.clang-format` or `_clang-format` | Project settings, otherwise Google style |
| SQL | SQLFluff configuration | Project dialect, otherwise ANSI |
| TOML, Lua | Taplo or StyLua configuration, respectively | Tool defaults when unconfigured |
| Web, JSON, YAML, Markdown | Supported Prettier or Biome settings | See [frontend defaults](#frontend-defaults) |

### Why these defaults

- **Python.** [Pyright](https://github.com/microsoft/pyright/blob/main/docs/settings.md)
  uses `standard` checking on open files. Ruff adds import order (`I`) and
  Bugbear (`B`) to its default lint selection. The [OpenAI Python SDK](https://github.com/openai/openai-python/blob/main/pyproject.toml)
  enables both. Its 120-column choice differs from [PyTorch's 88](https://github.com/pytorch/pytorch/blob/main/pyproject.toml).
  Keep [Ruff's 88](https://docs.astral.sh/ruff/configuration/) as the fallback.
  [Project lint selection wins](https://docs.astral.sh/ruff/editors/settings/#configurationpreference).
  A lint-only subproject can override a parent that enables formatting.
- **Go.** The [gopls default](https://go.dev/gopls/settings#staticcheck-bool)
  runs a subset of Staticcheck. Forcing every analysis adds cost on large
  codebases. [Kubernetes](https://github.com/kubernetes/kubernetes/blob/master/hack/verify-gofmt.sh)
  checks gofmt output with additional simplification. Here `Space cf` uses
  plain gofmt and [gopls handles imports](https://go.dev/gopls/features/transformation#sourceorganizeimports-organize-imports).
  Neither a separate goimports executable nor the stricter [gofumpt](https://github.com/mvdan/gofumpt)
  is required for this workflow.
- **Java.** [Google Java Format](https://github.com/google/google-java-format)
  supplies the personal style, with import sorting and unused-import removal
  disabled. [Spring Framework](https://github.com/spring-projects/spring-framework/blob/main/.editorconfig)
  uses tabs at width four. Respect project indentation and Eclipse formatter
  settings via JDT. Automatic formatting recognizes direct
  [Maven](https://github.com/diffplug/spotless/blob/main/plugin-maven/README.md)
  `<googleJavaFormat/>` and [Gradle](https://github.com/diffplug/spotless/blob/main/plugin-gradle/README.md)
  `googleJavaFormat()` steps. A version property alone leaves saving manual.
  The editor does not evaluate build scripts or reproduce custom Spotless pipelines.
- **C and C++.** [Abseil](https://github.com/abseil/abseil-cpp/blob/master/.clang-format)
  uses Google as its base. [clang-format's fallback style](https://clang.llvm.org/docs/ClangFormat.html)
  provides that base for personal code while keeping project overrides.

## Frontend defaults

**Save preserves your edits in an unconfigured project.** Use `Space cf` when you
want to format the file. A Prettier dependency, an ESLint config or an
`.editorconfig` alone does not enable automatic reformatting.

The [editor policy](nvim/lua/config/web.lua) follows the nearest explicit
formatter settings up to the worktree root. A nested package can override
the workspace. Biome takes precedence in the same directory for supported
file types. Use [Biome format](https://biomejs.dev/reference/cli/#biome-format)
for formatting and request code fixes separately.

For Prettier, Conform uses the local binary when available and otherwise the
Mason copy. The filename is passed through for parser selection, per-file
overrides and ignore rules. A project Prettier file or a `prettier` field in
`package.json` enables formatting on save. A partial project config gets the project's
own defaults for omitted options.
[EditorConfig](https://prettier.io/docs/configuration#editorconfig) can supply
indentation and line endings. No home-directory Prettier file is installed.

For JS, TS, JSX and TSX with no style settings the two personal choices are
single-quoted strings and compact object braces. For example,
`const options = {mode: 'read'};`. Keep the [Prettier 3 defaults](https://prettier.io/docs/options)
for the rest, including two spaces, 80-column target, semicolons, multiline
trailing commas, LF, parentheses around arrow parameters and double-quoted JSX attributes.

| Public project | Practices informing the fallback | Project-specific choices |
| --- | --- | --- |
| [Meta React](https://github.com/facebook/react/blob/main/.prettierrc.js) | Single quotes, compact braces, 80 columns | Hermes and file-specific parser and comma rules |
| [Google TypeScript Style](https://github.com/google/gts/blob/main/.prettierrc.json) | Single quotes, compact braces, trailing commas | Omits optional arrow parameter parentheses |
| [Angular](https://github.com/angular/angular/blob/main/.prettierrc) | Two spaces, semicolons, single quotes, compact braces | 100-column target |

These are repository conventions. The fallback lives in Neovim and leaves
other tools and CI alone. For a shared project, [pin the formatter](https://prettier.io/docs/install)
and check in its settings. Prefer [recommended TypeScript lint rules](https://typescript-eslint.io/users/configs/)
and [React Hooks rules](https://react.dev/reference/eslint-plugin-react-hooks) where
applicable. Keep [formatting rules out of ESLint](https://prettier.io/docs/integrating-with-linters).

Mason installs the ESLint language server. The project supplies its own ESLint
engine, plugins and rules through its normal dependency install. Use `Space ca`
for individual fixes or `:LspEslintFixAll` for the whole file. Saving does not
run ESLint fix-all. Without a project linter, JS and TS get a read-only
[Biome lint](https://biomejs.dev/linter/) check on save. Tailwind starts when
the project has a Tailwind config or declares the package.

## Everyday use

Use `gd` for definitions, `gr` for references, `Space ca` to preview fixes and
`Space cf` to format. `Ctrl-Space` requests broader completion and `Ctrl-x Ctrl-s`
requests snippets. See [keybindings](KEYBINDINGS.md#neovim-completion-and-running).

- Python follows [PEP 8 indentation](https://peps.python.org/pep-0008/#indentation)
  and [Ruff project discovery](https://docs.astral.sh/ruff/configuration/).
  Go uses tabs. Kotlin defaults to [four spaces](https://kotlinlang.org/docs/coding-conventions.html#indentation).
  Both ktlint operations receive the buffer's full path so nested `.editorconfig`
  settings also apply from the worktree root.
- SQL never needs a database login. The sqls launcher skips connection settings.
  Live table and column names require a separate database integration. SQLFluff
  uses the project dialect when configured. With no project SQLFluff settings,
  lint and explicit formatting use ANSI and saving leaves the text unchanged.
- Checkstyle runs on save with `checkstyle.xml` or `config/checkstyle/checkstyle.xml`.
  Project JDK selection is separate from the server runtime. See the
  [Java settings](README.md#java-policy). Compilers, project dependencies, credentials
  and build flags still belong to the project.
- `:ToolingInfo` shows missing tools and attached servers. Use `:LspInfo`,
  `:ConformInfo` and `:MasonLog` for details. `:ToolingInstall` explicitly
  requests missing Mason tools for this filetype and retries configured parser
  repairs. Use bootstrap to repair Homebrew tools or to refresh Kotlin LSP.

## Focused tests

Press `Space t` on a test or in ordinary source. After changing the implementation,
use `Space T` to repeat the most recent test in this checkout. `Space ro`
shows output. These actions use [Overseer](nvim/lua/plugins/workflow.lua)
and the [target selector](nvim/lua/config/testing.lua).

| Language | In a test file | In ordinary source |
| --- | --- | --- |
| Go | [`go test -run`](https://pkg.go.dev/cmd/go#hdr-Testing_flags) selects the enclosing test or the names in this file. The package still compiles with its helpers. | `go test .` in the file's directory |
| Java with Maven | [Surefire](https://maven.apache.org/surefire/maven-surefire-plugin/examples/single-test.html) receives `-Dtest=Class#method` or `-Dtest=Class`. Method filtering depends on the project's test provider. | `test` in the nearest Maven module. Prefer its executable `mvnw` or a parent wrapper in the checkout, then `mvn`. |
| Python | Use [pytest node IDs](https://docs.pytest.org/en/stable/how-to/usage.html) or [unittest discovery](https://docs.python.org/3/library/unittest.html#test-discovery) to select the method or file. | Run pytest from the nearest project root or discover standard-library tests in `tests/` when present, otherwise from that root. |

Python uses the nearest project `.venv/bin/python` or `python3` on PATH.
If that interpreter has pytest, it runs `-m pytest`. A selected top-level
test function or `pytest.ini` also requests pytest, so a missing dependency
appears in the output. Otherwise it uses `-m unittest`. Install project
dependencies in the project environment. Mason manages editor tools.

These defaults cover conventional unit tests. For custom collection rules,
integration-test profiles or an individual Go subtest, use the project's CLI.

## CUDA project requirements

`.cu` and `.cuh` are detected as `cuda`; clangd receives the `cuda-cpp` language
ID. The editor provides clangd, clang-format, and C++ syntax highlighting.

Useful CUDA diagnostics additionally require the real compiler flags and toolkit
headers. Provide the project's `compile_commands.json` (including its include
paths and CUDA target) in a location clangd can discover. If necessary, a
project-local `.clangd` can specify the toolkit path and architecture. Do not
copy Linux build-machine paths into a local macOS configuration unless those
paths are actually available there. Running the editor on the configured remote
build machine is another option.

Installing clangd cannot supply the CUDA toolkit or reconstruct a project's
build configuration. We do not globally suppress missing-toolkit errors, invent
an architecture, or replace project compiler flags. See the upstream [CUDA
FAQ](https://clangd.llvm.org/faq) and [compile-command
configuration](https://clangd.llvm.org/config).

## Buffer closing and Which-key

In normal mode press **Space, b, d** to close the current buffer, with native
confirmation for unsaved changes. Press **Space, b** and pause to see **Close
Current Buffer** in Which-key. `Space w x` closes an editor window/view instead.

Use `Space Space` for a filename and `Space e` for the file's directory.
See [directory navigation and recovery](KEYBINDINGS.md#recovery-undo-and-trash).

## Verification

1. `./bootstrap.sh --check` checks the Mac, including each selected Mason
   receipt and executable, Homebrew jdtls and the Brewfile dependencies.
2. `./scripts/check` covers configuration, installation behavior, missing
   packages, broken executable links and bootstrap idempotence.
3. `python3 tests/first_use.py --installed` runs real servers and formatters in
   disposable projects, checks unchanged saves, explicit formatting, import
   preservation, parser attachment, nested settings, ignored files, lint diagnostics, offline SQL completion and
   file-open behavior. It reuses installed plugins and tools. Omit `--installed`
   for a network test with fresh Mason and parser directories.
4. `python3 tests/neovim_workflow.py` exercises real key input, completion,
   action previews, rename, project save, task execution, focused test selection,
   worktree isolation and frontend servers including TypeScript signature help.

The CUDA fixture uses no SDK. The Java and Kotlin fixtures are small Maven
projects. A passing run establishes editor behavior on these fixtures. A real
project can still require its own SDK, dependencies or internal repositories.
