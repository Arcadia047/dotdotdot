"""Inspect Homebrew declarations and provision one opt-in workflow at a time."""
import argparse
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "dotdotdot"
PROFILES = {p.parent.name: p for p in sorted(ROOT.glob("profiles/*/Brewfile"))}
TEXBIN = Path("/Library/TeX/texbin")
EDITOR = Path("Visual Studio Code.app/Contents/Resources/app/bin/code")
EXTENSION = "james-yu.latex-workshop"


def output(*cmd):
    return subprocess.check_output(cmd, text=True).splitlines()


def names(lines):
    # Bundle list abbreviates some tap-qualified names. Preserve package kind.
    return {s.split()[0].rsplit("/", 1)[-1] for s in lines if s.strip()}


def declared(file):
    return {(kind, name) for kind in ("formula", "cask")
            for name in names(output("brew", "bundle", "list", "--" + kind, "--file", str(file)))}


def inventory():
    formulas = names(output("brew", "list", "--formula", "--versions"))
    casks = names(output("brew", "list", "--cask", "--versions"))
    top = names(output("brew", "leaves", "--installed-on-request"))
    requested = names(output("brew", "list", "--formula", "--installed-on-request"))
    return ({("formula", n) for n in formulas} | {("cask", n) for n in casks},
            {("formula", n) for n in top} | {("cask", n) for n in casks},
            {("formula", n) for n in requested - top})


def audit():
    installed, direct, shared = inventory()
    files = {"foundation": ROOT / "Brewfile"}
    local = CONFIG / "Brewfile.local"
    if local.is_file():
        files["machine"] = local
    files.update(PROFILES)
    restore = CONFIG / "Brewfile.restore"
    if restore.is_file():
        files["restore-only"] = restore
    known = set()
    required_missing = False
    for group, file in files.items():
        wanted = declared(file)
        known.update(wanted)
        missing = sorted(name for _, name in wanted - installed)
        optional = group in PROFILES or group == "restore-only"
        if missing and not optional:
            required_missing = True
        state = "optional" if optional else "required"
        print(f"{group} ({state})  {len(wanted & installed)}/{len(wanted)} Homebrew entries",
              "missing " + ", ".join(missing) if missing else "")
    # The documents profile accepts native installations as well as these casks.
    known.update({("cask", "mactex-no-gui"), ("cask", "visual-studio-code")})
    print("\nDirectly requested leaves and casks outside these Brewfiles")
    for kind in ("formula", "cask"):
        rest = sorted(name for k, name in direct - known if k == kind)
        print(f"{kind} ({len(rest)})  " + (", ".join(rest) or "none"))
    extras = sorted(name for _, name in shared - known)
    print(f"Other requested formulae also used as dependencies ({len(extras)})  "
          + (", ".join(extras) or "none"))
    print("Use --profile NAME --check for non-Homebrew requirements and executable checks.")
    print("Review extra packages individually. This audit never uninstalls them.")
    return int(required_missing)


def editor():
    for root in (Path("/Applications"), Path.home() / "Applications"):
        candidate = root / EDITOR
        if candidate.is_file() and os.access(candidate, os.X_OK):
            return str(candidate)
    return shutil.which("code")


def run(cmd, dry):
    if dry:
        print("[dry-run]", shlex.join(cmd))
    else:
        subprocess.run(cmd, check=True)


def tex_available():
    return all(os.access(TEXBIN / cmd, os.X_OK) for cmd in ("pdflatex", "xelatex", "latexmk", "bibtex"))


def has_extension(code):
    return EXTENSION in {s.strip().lower() for s in output(code, "--list-extensions")}


def documents(dry):
    if not tex_available():
        if TEXBIN.exists() or TEXBIN.is_symlink() or shutil.which("pdflatex"):
            raise RuntimeError("Existing TeX distribution needs review. Check /Library/TeX/texbin.")
        run(["brew", "install", "--cask", "mactex-no-gui"], dry)
    code = editor()
    if not code:
        run(["brew", "install", "--cask", "visual-studio-code"], dry)
        if not dry:
            code = editor()
    if dry:
        print("[dry-run] Check for VS Code extension", EXTENSION, "and install if missing")
    elif code and not has_extension(code):
        run([code or "code", "--install-extension", EXTENSION], dry)


def profile(name, install, dry):
    args = ["--no-upgrade", "--file", str(PROFILES[name])]
    if install:
        run(["brew", "bundle", "install", *args], dry)
        if name == "documents":
            documents(dry)
            run([str(ROOT / "scripts/configure-terminal-settings"), "--app", "vscode"], dry)
        if dry:
            return 0
    subprocess.run(["brew", "bundle", "check", *args], check=True)
    commands = {"cloud": ["aws", "terraform"], "media": ["ffmpeg", "magick", "mpv"],
                "documents": ["gs", "pandoc"], "containers": []}
    missing = [cmd for cmd in commands[name] if not shutil.which(cmd)]
    if name == "documents":
        if not tex_available():
            missing.append("MacTeX binaries")
        code = editor()
        if not code or not has_extension(code):
            missing.append("VS Code with LaTeX Workshop")
    if name == "containers":
        if not any((base / "Docker.app").is_dir()
                   for base in (Path("/Applications"), Path.home() / "Applications")):
            missing.append("Docker.app")
    if missing:
        raise RuntimeError("Missing " + ", ".join(missing))
    print(f"{name} profile passed.")
    return 0


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--profile", choices=sorted(PROFILES))
    actions = parser.add_mutually_exclusive_group(required=True)
    for flag in ("audit", "check", "install"):
        actions.add_argument("--" + flag, action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    if args.audit == bool(args.profile) or (args.dry_run and not args.install):
        parser.error("Use --audit alone, or select a profile with --check or --install.")
    os.environ.update(HOMEBREW_NO_AUTO_UPDATE="1", HOMEBREW_NO_ANALYTICS="1")
    return audit() if args.audit else profile(args.profile, args.install, args.dry_run)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Environment check failed: {exc}")
