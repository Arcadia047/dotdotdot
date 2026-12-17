# 0005. Provision the languages in regular use during setup

Accepted on 2026-12-16. The setup and editor policy is implemented. The [test workflow](0004-test-the-current-context.md) is a separate decision.

## Decision

Prepare a small, explicit set of languages on both Macs during installation. For those languages, the first code lookup or edit should work without a background tool installation. Preserve project-specific runtimes and formatting conventions. Give files outside the selected set basic reading support without silently expanding the installed toolchain.

## Scope for both Macs

The last column records the original candidates. See the [active tools and checks](../../LANGUAGE_TOOLS.md) for the final choices.

| Scope | What should work | Existing tools to evaluate |
| --- | --- | --- |
| Python | Navigation, completion, diagnostics, fixes, formatting, tests using the project environment | Pyright and Ruff |
| Go | Package navigation, imports, diagnostics, formatting, tests | gopls, goimports, gofumpt and the Go toolchain |
| Java with Maven | Project import, navigation, code actions, formatting, focused tests | jdtls and the project Maven wrapper or Maven. Respect the project's JDK and formatter |
| Kotlin | Project-aware navigation, completion, diagnostics and formatting | Kotlin LSP, ktlint and project-configured detekt |
| C and C++ | Navigation and diagnostics using the real build flags, formatting | clangd and clang-format |
| SQL | Read and edit queries, lint and format for the project dialect, without requiring a database login | SQLFluff. Schema-aware completion without a connection remains an open question |
| Shell | Work on shell scripts and the user's zsh configuration | Bash language server and ShellCheck for supported scripts. For zsh, try the installed shfmt's zsh dialect and check with `zsh -n` |
| JSON, YAML and TOML | Schema-aware editing where available, diagnostics and formatting | JSON and YAML servers with SchemaStore, Taplo for TOML. Verify formatter coverage separately |
| Markdown | Read rendered documents, follow links, and edit source | Render Markdown and Marksman |
| Frontend | JavaScript, TypeScript, JSX, TSX, HTML, CSS and SCSS with tag completion and mixed-language comments | vtsls, ESLint, HTML and CSS language servers, Emmet, Tailwind, Biome and Prettier |

Frontend support was initially deferred and is now included on both Macs. Without formatter settings, saving a web file preserves the user's edits and explicit formatting uses the [personal defaults](../../LANGUAGE_TOOLS.md#frontend-defaults). Installing Prettier as a dependency alone does not opt a project into format-on-save.

Apply the same [save policy](../../LANGUAGE_TOOLS.md#saving-and-formatting) across languages. A build manifest identifies a project but says little about which formatter the team uses. Applying a personal style on each save can turn a one-line fix into a file-wide diff. Use explicit formatting for that choice and keep fix-all and import actions separate. For Go, use the toolchain's gofmt and the existing gopls import action. This removes goimports and gofumpt from the default install and leaves existing copies available.

Scala, Terraform and Lua were outside the requested list. Treat them as basic reading by default. Keep repository maintenance requirements separate. For instance, [the repository checks](../../scripts/check) still use StyLua for the editor configuration. No language choice here implies removing a standalone CLI or a runtime needed by a local service.

## Implementation

Reuse native LSP, Blink, Conform and nvim-lint. [Bootstrap](../../bootstrap.sh) and the installation check share [one Mason inventory](../../nvim/lua/config/toolchain.lua). Homebrew provides ShellCheck and stable jdtls. The Mason jdtls snapshot returned HTTP 404 during a clean install. One installed Kotlin preview had already expired, so setup refreshes that package even when its binary exists. SQL uses sqls for offline keywords and SQLFluff for lint and format. Live schema discovery stays outside the default workflow.

## Alternatives

- Installing every supported language up front simplifies first use but adds tools and maintenance for languages the user does not work in.
- Installing missing tools when a file opens reduces the initial download. It also makes the first visit to an unfamiliar project depend on a successful install and can grow the toolchain just by reading a file.
- Separate editor configurations per Mac make it harder to transfer habits. Keep machine-specific paths and runtime versions local.

## Migration checks

A clean user environment on this Mac reused Homebrew and started with empty Node, plugin, Mason and parser directories. Setup restored the locked plugins and installed the selected language tools. The initial setup installed 25 Mason packages. A separate empty Mason and parser installation confirmed the expanded set of 32 packages and the frontend grammars. The [acceptance test](../../tests/first_use.lua) checked real language servers, formatting, diagnostics and offline SQL completion on fixtures. Java worked without Metals. Reading Terraform, Scala and Lua left the package inventory unchanged.

After simplifying Go, the same acceptance test passed with only the 30 current Mason packages visible, reusing local binaries. A terminal test exercised ordinary save, explicit formatting and import organization as separate actions.

Setup covers editor tooling. Project dependencies, credentials, and local runtime choices remain separate. Changing defaults does not authorize deleting existing packages or tools used by unrelated projects.
