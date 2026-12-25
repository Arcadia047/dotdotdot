#!/usr/bin/env bash

set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
timestamp="$(date +%Y%m%d-%H%M%S)"
machine_config="${XDG_CONFIG_HOME:-$HOME/.config}/dotdotdot/machine.zsh"
machine_brewfile="${XDG_CONFIG_HOME:-$HOME/.config}/dotdotdot/Brewfile.local"
backup_root=""
brew_bin=""
dry_run=0
install_tools=0
check_only=0
audit_only=0
selected_profile=""
check_failures=0

usage() {
  cat <<'EOF'
Usage: ./bootstrap.sh [--dry-run] [--install] [--check]
       ./bootstrap.sh --profile NAME (--check | --install [--dry-run])
       ./bootstrap.sh --audit

Links this repository into $HOME and backs up conflicting paths under:
  ~/.dotfiles-backups/<timestamp>/

Options:
  --dry-run   Show actions without changing the machine
  --install   Install the base and machine packages, or only a selected profile
  --profile   Select cloud, containers, documents or media without relinking dotfiles
  --audit     Compare installed Homebrew packages with package declarations
  --check     Read-only report for dependencies, links, terminal fonts and settings, Java and editor tools
  -h, --help  Show this help message

Examples:
  ./bootstrap.sh --dry-run --install
  ./bootstrap.sh --install
  ./bootstrap.sh --check
  ./bootstrap.sh --audit
  ./bootstrap.sh --profile documents --check

Machine preferences are read from ~/.config/dotdotdot/machine.zsh.
Copy zsh/machine.example.zsh there to override the default Java version or PATH.
The optional ~/.config/dotdotdot/Brewfile.local can declare machine-only packages.
Neither local file is created, linked, or overwritten by bootstrap.
Theme appearance follows macOS system light/dark mode automatically across Rex,
zsh/Powerlevel10k, and Neovim using palettes from theme/palette.tsv.
EOF
}

log() {
  printf '%s\n' "$*"
}

die() {
  log "Error: $*" >&2
  exit 1
}

run() {
  if ((dry_run)); then
    {
      printf '[dry-run]'
      printf ' %q' "$@"
      printf '\n'
    } >&2
    return 0
  fi

  "$@"
}

require_supported_system() {
  [[ "$(uname -s)" == "Darwin" ]] || die "bootstrap currently supports macOS only."
  [[ "$(uname -m)" == "arm64" ]] || die "bootstrap currently supports Apple Silicon Macs only."
}

ensure_command_line_tools() {
  if /usr/bin/xcode-select -p >/dev/null 2>&1; then
    return
  fi

  if ((dry_run)); then
    log "[dry-run] request installation of Apple's Command Line Tools"
    return
  fi

  /usr/bin/xcode-select --install >/dev/null 2>&1 || true
  die "Command Line Tools installation was requested. Complete it, then rerun bootstrap."
}

find_homebrew() {
  if command -v brew >/dev/null 2>&1; then
    command -v brew
  elif [[ -x /opt/homebrew/bin/brew ]]; then
    printf '%s\n' /opt/homebrew/bin/brew
  else
    return 1
  fi
}

install_homebrew() {
  local installer
  local installer_url="https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh"

  if ((dry_run)); then
    log "[dry-run] install Homebrew from $installer_url"
    brew_bin=/opt/homebrew/bin/brew
    export HOMEBREW_PREFIX=/opt/homebrew
    export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
    return
  fi

  installer="$(mktemp -t dotdotdot-homebrew)"
  /usr/bin/curl --fail --silent --show-error --location "$installer_url" --output "$installer"
  /bin/bash "$installer"
  rm -f "$installer"

  [[ -x /opt/homebrew/bin/brew ]] || die "Homebrew installation completed without /opt/homebrew/bin/brew."
}

configure_homebrew() {
  if brew_bin="$(find_homebrew)"; then
    :
  elif ((install_tools)); then
    install_homebrew
  else
    return 1
  fi

  if ((dry_run)) && [[ ! -x "$brew_bin" ]]; then
    return
  fi

  eval "$("$brew_bin" shellenv)"
}

install_brew_bundles() {
  run env HOMEBREW_NO_AUTO_UPDATE=1 "$brew_bin" bundle --no-upgrade --file "$repo_root/Brewfile"
  if [[ -r "$machine_brewfile" ]]; then
    run env HOMEBREW_NO_AUTO_UPDATE=1 "$brew_bin" bundle --no-upgrade --file "$machine_brewfile"
  fi

  if [[ -n "${HOMEBREW_PREFIX:-}" && -O "$HOMEBREW_PREFIX/share" ]]; then
    run chmod g-w "$HOMEBREW_PREFIX/share"
  fi
}

ensure_backup_root() {
  if [[ -n "$backup_root" ]]; then
    return
  fi

  backup_root="${HOME}/.dotfiles-backups/${timestamp}"
  run mkdir -p "$backup_root"
}

backup_destination() {
  local target="$1"
  local relative_path
  local destination

  ensure_backup_root

  if [[ "$target" == "$HOME"/* ]]; then
    relative_path="${target#"$HOME"/}"
  else
    relative_path="$(basename "$target")"
  fi

  destination="${backup_root}/${relative_path}"
  while [[ -e "$destination" || -L "$destination" ]]; do
    destination="${destination}.bak"
  done

  printf '%s\n' "$destination"
}

same_target() {
  local source="$1"
  local target="$2"

  [[ -e "$target" && "$target" -ef "$source" ]]
}

backup_item() {
  local target="$1"
  local destination

  ensure_backup_root
  destination="$(backup_destination "$target")"
  run mkdir -p "$(dirname "$destination")"
  run mv "$target" "$destination"
  log "Backed up: $target -> $destination"
}

link_item() {
  local source="$1"
  local target="$2"

  if [[ ! -e "$source" && ! -L "$source" ]]; then
    log "Skipping missing source: $source"
    return
  fi

  run mkdir -p "$(dirname "$target")"

  if same_target "$source" "$target"; then
    log "Already linked: $target -> $source"
    return
  fi

  if [[ -e "$target" || -L "$target" ]]; then
    backup_item "$target"
  fi

  run ln -s "$source" "$target"

  if ((dry_run == 0)) && ! same_target "$source" "$target"; then
    die "Failed to link $target -> $source"
  fi

  log "Linked: $target -> $source"
}

configure_rex() {
  local rex_bin=""
  if command -v rex >/dev/null 2>&1; then
    rex_bin="$(command -v rex)"
  elif [[ -x "$HOME/.local/bin/rex" ]]; then
    rex_bin="$HOME/.local/bin/rex"
  else
    log "INFO: Rex CLI not found; install Rex.app and its CLI, then rerun bootstrap for terminfo and agent skills."
    return 0
  fi

  run "$rex_bin" terminfo setup
  run "$rex_bin" skill setup
  if ((dry_run)); then
    "$repo_root/scripts/configure-rex-client" --dry-run
  elif "$repo_root/scripts/configure-rex-client" --check >/dev/null 2>&1; then
    log "Saved Rex client settings are up to date."
  elif ((install_tools)); then
    # Finish installing the other tools before the final installation check.
    "$repo_root/scripts/configure-rex-client" --launch || log "Rex appearance setup is pending."
  else
    "$repo_root/scripts/configure-rex-client" || log "Rex appearance setup is pending."
  fi
}

configure_handy() {
  if [[ ! -d /Applications/Handy.app ]]; then
    log "INFO: Handy.app not found; run ./bootstrap.sh --install, then rerun bootstrap to apply dictation settings."
    return 0
  fi

  if ((dry_run)); then
    "$repo_root/scripts/configure-handy" --dry-run
  else
    "$repo_root/scripts/configure-handy"
  fi
}

link_dotfiles() {
  link_item "$repo_root/nvim" "$HOME/.config/nvim"
  # Link only init.lua so machine-local Rex files (ssh_config, terminfo-hosts) stay outside Git.
  link_item "$repo_root/rex/init.lua" "$HOME/.config/rex/init.lua"
  link_item "$repo_root/aerospace" "$HOME/.config/aerospace"
  link_item "$repo_root/.zprofile" "$HOME/.zprofile"
  link_item "$repo_root/.zshrc" "$HOME/.zshrc"
  link_item "$repo_root/.p10k.zsh" "$HOME/.p10k.zsh"
  if ((dry_run)); then
    "$repo_root/scripts/configure-terminal-settings" --dry-run
  else
    "$repo_root/scripts/configure-terminal-settings"
  fi
  configure_rex
  configure_handy
}

# Use exactly Neovim's resolver, with the same machine profile. No plugins,
# interactive shell startup, runtime installation, or project code is loaded.
java_runtime() {
  local nvim_bin
  nvim_bin="$(command -v nvim)" || return 1
  /bin/zsh -dfc '
    if [[ -r "$1" ]]; then source "$1" >/dev/null; fi
    export DOTDOTDOT_JAVA_VERSION DOTDOTDOT_JDTLS_JAVA_VERSION JAVA_HOME
    exec "$2" --headless -u NONE -i NONE -n -l "$3" "$4"
  ' dotdotdot "$machine_config" "$nvim_bin" "$repo_root/scripts/java-runtime.lua" "$1"
}

configure_runtime_environment() {
  local java_home
  if ((dry_run)); then
    log "[dry-run] resolve installed Java after Homebrew provisioning"
  else
    java_home="$(java_runtime project)" || die "Java resolution failed; check $machine_config."
    export JAVA_HOME="$java_home"
    export PATH="$JAVA_HOME/bin:$PATH"
  fi
  export PATH="$HOMEBREW_PREFIX/opt/python@3.14/libexec/bin:$HOMEBREW_PREFIX/opt/libpq/bin:$PATH"
}

install_runtime_tools() {
  # Node 25+/26 unbundled Corepack; disable fnm's corepack hook during install.
  run env FNM_COREPACK_ENABLED=false fnm install --lts
  run fnm default lts-latest
  if ((dry_run == 0)); then
    eval "$(fnm env --shell bash)"
  fi
  run fnm use default

  install_editor_tools
}

install_editor_tools() {
  run fnm exec --using=default nvim --headless "+Lazy! restore" +qa
  run fnm exec --using=default nvim --headless "+lua print('Neovim startup OK')" "+lua if vim.v.errmsg ~= '' then vim.cmd('cquit') end" +qa
  run fnm exec --using=default nvim --headless "+lua require('config.toolchain').install()" "+lua if vim.v.errmsg ~= '' then vim.cmd('cquit') end" +qa
  run nvim --headless -u NONE -i NONE -n -l "$repo_root/scripts/check-toolchain.lua"
  run fnm exec --using=default nvim --headless "+TSInstallConfigured" "+lua if vim.v.errmsg ~= '' then vim.cmd('cquit') end" +qa
}

check_ok() {
  log "OK: $*"
}

check_bad() {
  log "MISSING: $*"
  check_failures=$((check_failures + 1))
}

check_command() {
  local name="$1"
  if command -v "$name" >/dev/null 2>&1; then
    check_ok "$name"
  else
    check_bad "$name"
  fi
}

check_file() {
  local label="$1"
  local path="$2"
  if [[ -e "$path" ]]; then
    check_ok "$label ($path)"
  else
    check_bad "$label ($path)"
  fi
}

check_link() {
  local source="$1"
  local target="$2"
  if same_target "$source" "$target"; then
    check_ok "$target -> $source"
  else
    check_bad "$target is not linked to $source"
  fi
}

check_rex() {
  local json_output
  check_file "Rex application" "/Applications/Rex.app"
  if ! command -v rex >/dev/null 2>&1; then
    return 0
  fi
  if REX_CONFIG="$repo_root/rex/init.lua" rex config check >/dev/null 2>&1; then
    check_ok "Rex config ($repo_root/rex/init.lua)"
  else
    check_bad "Rex config check failed ($repo_root/rex/init.lua)"
  fi
  if "$repo_root/scripts/configure-rex-client" --check; then
    check_ok "Rex client themes, true color and typography"
  else
    check_bad "Rex client settings (open Rex.app and run ./scripts/configure-rex-client)"
  fi
  if json_output="$(rex terminfo status --json 2>/dev/null)" && python3 -c '
import json, sys
data = json.loads(sys.stdin.read())
ok = (
    data.get("term") == "xterm-rex"
    and data.get("downgrade_in_effect") is True
    and not data.get("errors")
)
sys.exit(0 if ok else 1)
' <<<"$json_output" 2>/dev/null; then
    check_ok "xterm-rex terminfo and SSH guard"
  else
    check_bad "xterm-rex terminfo (run: rex terminfo setup)"
  fi
  if json_output="$(rex skill status --json 2>/dev/null)" && python3 -c '
import json, sys
data = json.loads(sys.stdin.read())
harnesses = [h for h in data.get("harnesses") or [] if h.get("detected")]
if not harnesses:
    sys.exit(0)
for harness in harnesses:
    for item in harness.get("items") or []:
        if item.get("state") not in ("current", "unsupported"):
            sys.exit(1)
sys.exit(0)
' <<<"$json_output" 2>/dev/null; then
    check_ok "Rex agent skills"
  else
    check_bad "Rex agent skills (run: rex skill setup)"
  fi
}

check_handy() {
  check_file "Handy application" "/Applications/Handy.app"
  if [[ ! -d /Applications/Handy.app ]]; then
    return 0
  fi
  if "$repo_root/scripts/configure-handy" --check >/dev/null 2>&1; then
    check_ok "Handy dictation settings ($repo_root/handy/settings.json)"
  else
    check_bad "Handy dictation settings (run: ./scripts/configure-handy)"
  fi
}

check_java() {
  local details
  if details="$(java_runtime check 2>&1)"; then
    check_ok "$details"
  else
    check_bad "Java runtime selection: $details"
  fi
}

check_editor_tools() {
  local details
  if details="$(nvim --headless -u NONE -i NONE -n -l "$repo_root/scripts/check-toolchain.lua" 2>&1)"; then
    check_ok "$details"
  else
    check_bad "$details"
  fi
}

check_installation() {
  local command_name

  require_supported_system
  if ! configure_homebrew; then
    check_bad "Homebrew"
  else
    check_ok "Homebrew ($HOMEBREW_PREFIX)"
  fi

  # Include machine-local commands and the runtimes used during setup.
  local _dotdotdot_path_entry
  local _dotdotdot_java_home=""
  if [[ -r "$machine_config" ]]; then
    _dotdotdot_java_home="$(/bin/zsh -dfc 'source "$1" >/dev/null 2>&1; print -r -- "${JAVA_HOME:-}"' dotdotdot "$machine_config")"
  fi
  for _dotdotdot_path_entry in \
    "$HOME/.local/bin" \
    "$HOME/go/bin" \
    "${HOMEBREW_PREFIX:-/opt/homebrew}/opt/python@3.14/libexec/bin" \
    "$HOME/.bun/bin" \
    "${_dotdotdot_java_home:-/nonexistent}/bin" \
    "${XDG_DATA_HOME:-$HOME/.local/share}/nvim/mason/bin"; do
    [[ -d "$_dotdotdot_path_entry" ]] && PATH="$_dotdotdot_path_entry:$PATH"
  done
  export PATH

  for command_name in aerospace brew clang cmake direnv fd fnm gh git git-lfs go gofmt java kotlin kotlinc lazygit lua make mvn nvim psql python3 rex rg shellcheck sqlite3 zoxide zsh; do
    check_command "$command_name"
  done
  if fzf --freeze-right=2 --version >/dev/null 2>&1; then
    check_ok "fzf with pinned filename and count"
  else
    check_bad "fzf 0.67+ (brew upgrade fzf if already installed)"
  fi
  # The shell that launched a fresh install has not loaded the new zsh profile.
  if fnm exec --using=default /bin/sh -c 'command -v node && command -v npm' >/dev/null 2>&1; then
    check_ok "Node and npm (fnm default)"
  else
    check_bad "Node and npm (fnm default)"
  fi

  check_link "$repo_root/nvim" "$HOME/.config/nvim"
  check_link "$repo_root/rex/init.lua" "$HOME/.config/rex/init.lua"
  check_link "$repo_root/aerospace" "$HOME/.config/aerospace"
  check_link "$repo_root/.zprofile" "$HOME/.zprofile"
  check_link "$repo_root/.zshrc" "$HOME/.zshrc"
  check_link "$repo_root/.p10k.zsh" "$HOME/.p10k.zsh"
  if "$repo_root/scripts/terminal-fonts" --check; then
    check_ok "Maple Mono NL NFM and LXGW WenKai"
  else
    check_bad "terminal fonts (run ./bootstrap.sh --install and check Font Book)"
  fi
  if ! "$repo_root/scripts/configure-terminal-settings" --check; then
    check_bad "terminal settings files (run ./scripts/configure-terminal-settings)"
  fi
  check_rex
  check_handy

  check_java
  check_editor_tools

  if [[ -n "$brew_bin" ]] && ! env HOMEBREW_NO_AUTO_UPDATE=1 "$brew_bin" bundle check --no-upgrade --file "$repo_root/Brewfile"; then
    check_bad "shared Brewfile dependencies"
  elif [[ -n "$brew_bin" ]]; then
    check_ok "shared Brewfile dependencies"
  fi
  if [[ -r "$machine_brewfile" && -n "$brew_bin" ]]; then
    if env HOMEBREW_NO_AUTO_UPDATE=1 "$brew_bin" bundle check --no-upgrade --file "$machine_brewfile"; then
      check_ok "machine-local Brewfile dependencies"
    else
      check_bad "machine-local Brewfile dependencies"
    fi
  fi

  if [[ -r "$machine_config" ]]; then
    check_ok "machine profile ($machine_config)"
  else
    log "INFO: no machine profile; shared defaults are active (copy zsh/machine.example.zsh to customize)"
  fi

  if ((check_failures > 0)); then
    die "$check_failures installation check(s) failed."
  fi
  log "Installation checks passed."
}

main() {
  while (($# > 0)); do
    case "$1" in
    --dry-run)
      dry_run=1
      ;;
    --install)
      install_tools=1
      ;;
    --check)
      check_only=1
      ;;
    --audit)
      audit_only=1
      ;;
    --profile)
      [[ -z "$selected_profile" && $# -gt 1 && -n "$2" ]] || die "Specify one profile name."
      shift
      selected_profile="$1"
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      usage
      die "Unknown argument: $1"
      ;;
    esac
    shift
  done

  if ((check_only)) && ((dry_run || install_tools)); then
    die "--check cannot be combined with --dry-run or --install."
  fi

  if ((audit_only)) && [[ -n "$selected_profile" || $check_only == 1 || $dry_run == 1 || $install_tools == 1 ]]; then
    die "--audit must be used alone."
  fi

  require_supported_system

  if ((audit_only)) || [[ -n "$selected_profile" ]]; then
    if [[ -n "$selected_profile" ]]; then
      case "$selected_profile" in
      cloud | containers | documents | media) ;;
      *) die "Unknown profile: $selected_profile" ;;
      esac
      ((install_tools || check_only)) || die "Choose --install or --check with --profile."
    fi
    local -a flags
    flags=(--audit)
    if ((install_tools)); then
      ensure_command_line_tools
      flags=(--profile "$selected_profile" --install)
      if ((dry_run)); then flags+=(--dry-run); fi
    elif ((check_only)); then
      flags=(--profile "$selected_profile" --check)
    fi
    configure_homebrew || die "Homebrew is required for this check."
    python3 -B "$repo_root/scripts/environment.py" "${flags[@]}"
    return
  fi

  if ((check_only)); then
    check_installation
    exit 0
  fi

  if ((install_tools)); then
    ensure_command_line_tools
    configure_homebrew
    install_brew_bundles
    run "$repo_root/scripts/terminal-fonts" --install
  fi

  link_dotfiles

  if ((install_tools)); then
    configure_runtime_environment
    install_runtime_tools
    if ((dry_run == 0)); then
      check_installation
    fi
  fi

  if [[ -n "$backup_root" ]]; then
    log "Backups stored in: $backup_root"
  fi
  if [[ ! -r "$machine_config" ]]; then
    log "No machine profile; editor Java follows JAVA_HOME or the newest installed JDK. jdtls needs Java 21+. Copy zsh/machine.example.zsh to $machine_config to customize."
  fi

  log "Bootstrap complete. Run ./bootstrap.sh --check to verify the machine."
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
