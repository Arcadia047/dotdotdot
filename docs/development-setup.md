# Development setup and ticket checkouts

Run commands from the dotfiles checkout. On a migrated Mac, start with
the checks. An install can update runtime selections or configuration.

```sh
./bootstrap.sh --check
./bootstrap.sh --audit
./scripts/worktree-report --sizes
```

## Choose what belongs on this Mac

| Scope | Where to declare it | When it runs |
| --- | --- | --- |
| Everyday shell, editor, Git and shared language tooling | [Brewfile](../Brewfile) and the [language toolchain](../LANGUAGE_TOOLS.md) | Base install and check |
| A machine's JDK or other required exception | `~/.config/dotdotdot/Brewfile.local` and `machine.zsh` | Base install and check |
| A workflow that can stand alone | One of the profiles below | Only when selected |
| Independent personal utilities and apps | Optional `~/.config/dotdotdot/Brewfile.restore` | Audit only. Restore selected entries by hand |
| App versions, SDKs, dependencies and data | The project's own manifests, setup instructions and backups | Per project |

Local files use `$XDG_CONFIG_HOME/dotdotdot` when set. Bootstrap never writes
these files. Only use Brewfiles you trust. Keep credentials out of them.
Install Rex separately before the [base setup](../README.md#install-and-check).
A profile assumes a working development shell with Python and Homebrew.

| Profile | What the check verifies |
| --- | --- |
| [cloud](../profiles/cloud/Brewfile) | AWS CLI and Terraform commands, without signing in |
| [containers](../profiles/containers/Brewfile) | Docker Desktop package and application, without starting the engine |
| [documents](../profiles/documents/Brewfile) | Pandoc, Ghostscript, MacTeX commands and VS Code with LaTeX Workshop |
| [media](../profiles/media/Brewfile) | FFmpeg, ImageMagick and mpv |

To check, preview or install one workflow, substitute its name here.

```sh
./bootstrap.sh --profile documents --check
./bootstrap.sh --profile documents --install --dry-run
./bootstrap.sh --profile documents --install
```

Profile installation uses Homebrew Bundle with `--no-upgrade`. It skips
dotfile linking, Rex setup and default runtime selection. The documents
installer reuses a working MacTeX installation in `/Library/TeX/texbin`
and an existing VS Code. If absent, it uses the MacTeX distribution without
the extra GUI applications, VS Code and LaTeX Workshop. The profile merges
[terminal typography](../README.md#terminal-typography) into VS Code's user
settings and leaves the editor font alone. An incomplete TeX installation
needs review first. Preview shows the extension check and terminal settings
command without invoking VS Code.

The audit compares formula and cask names, ignoring tap prefixes and versions.
Missing base or machine packages fail the audit. Optional gaps are informational.
It also lists requested leaves, casks and other explicitly requested formulae
outside these declarations. A shared dependency can appear there because a
different package still needs it. Check the applicable profile for actual
commands, applications and non-Homebrew components. An audit never uninstalls
anything. Keep the restore inventory local and select only the packages needed.

## One checkout per parallel ticket

Keep the primary checkout available for ordinary work and services. In a
repository with local `main`, an example for a new manual ticket is

```sh
mkdir -p "$HOME/worktrees/sample"
git worktree add -b codex/search "$HOME/worktrees/sample/search" main
```

Choose the real repository name and ticket. Open a named Rex session there
for the editor, shell and agent. For an Orca or Codex workspace, use its
own creation and retirement controls. Never relocate its directory manually.

From the dotfiles checkout, inspect linked checkouts as needed.

```sh
./scripts/worktree-report
./scripts/worktree-report --repo "$HOME/projects/software/sample" --base main --sizes
./scripts/worktree-report --json
```

The default scan looks under `~/projects`, skips symlink directories and common
generated folders, and groups linked checkouts by their primary repository.
Pass `--repo` for archived, external or skipped repositories. Repeat it for
multiple repositories. Use `--base` to override local `main` or `master`.
There is no network fetch. `ahead` counts commits absent from the local base.
Squash merges can leave this count positive. Any scan error gives a nonzero exit.

- **Hold** covers unintegrated or changed checkouts, locks, missing paths,
  visible working directories and incomplete evidence. Locked checkouts
  skip the file inspection.
- **Inspect ignored files** means Git found ignored paths. Directory groups
  can contain caches, data, credentials or original work.
- **Review** means the basic checks passed. Check for live sessions, open
  files, submodules, local configuration, notes and dependent workspaces.
  Process detection only samples this user's working directories. The owner
  is inferred from the path. Disk usage is an estimate, especially for shared files.

Before retirement, save unique files and record the branch and full commit
in a private location. For a clean manual checkout use `git worktree remove
<path>` from the primary checkout after review. Git may remove ignored files.
Avoid force flags. Keep the branch and verify `git worktree list` afterwards.
Recreate a retained branch with `git worktree add <new-path> <branch>` or a
detached checkout with `git worktree add --detach <new-path> <commit>`.
Workspace conversations may need separate recovery.

See [the decision record](adr/0007-development-setup-and-worktree-lifecycle.md)
for the boundaries between projects, machines and ticket checkouts.
