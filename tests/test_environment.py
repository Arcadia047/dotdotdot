"""Exercise the read-only paths and optional installs without touching live packages."""
import contextlib
import io
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("environment", ROOT / "scripts/environment.py")
env = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(env)


class Environment(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name).resolve()
        self.vars = dict(os.environ, HOME=str(self.home), XDG_CONFIG_HOME=str(self.home),
                         PATH=str(self.home) + ":" + os.environ["PATH"])
        self.calls = self.home / "calls"
        self.executable("brew", 'echo "$@" >> "$HOME/calls"')
        for name in ("aws", "terraform"):
            self.executable(name, "exit 0")

    def executable(self, name, script):
        file = self.home / name
        file.write_text("#!/bin/sh\n" + script + "\n")
        file.chmod(0o755)

    def bootstrap(self, *args):
        return subprocess.run([ROOT / "bootstrap.sh", *args], env=self.vars, cwd=self.home,
                              text=True, capture_output=True, timeout=20)

    def test_invalid_combinations_stop_before_homebrew(self):
        for args in (("--audit", "--install"), ("--profile", "cloud"),
                     ("--profile", "unknown", "--install"), ("--profile",),
                     ("--profile", "media", "--check", "--dry-run"),
                     ("--profile", "media", "--profile", "cloud", "--install")):
            with self.subTest(args=args):
                self.assertNotEqual(self.bootstrap(*args).returncode, 0)
        self.assertFalse(self.calls.exists())
        self.assertFalse((self.home / ".zshrc").is_symlink())

    def test_install_only_selected_profile_and_preview_has_no_install(self):
        (self.home / ".zshrc").write_text("keep this\n")
        args = ("--profile", "cloud", "--install")
        trial = self.bootstrap(*args, "--dry-run")
        self.assertEqual(trial.returncode, 0, trial.stderr)
        self.assertIn("bundle install --no-upgrade", trial.stdout)
        self.assertNotIn("install", self.calls.read_text())
        result = self.bootstrap(*args)
        self.assertEqual(result.returncode, 0, result.stderr)
        calls = [line for line in self.calls.read_text().splitlines() if line.startswith("bundle")]
        self.assertEqual(calls, [f"bundle {verb} --no-upgrade --file {ROOT}/profiles/cloud/Brewfile"
                                 for verb in ("install", "check")])
        self.assertEqual((self.home / ".zshrc").read_text(), "keep this\n")
        self.assertFalse((self.home / ".dotfiles-backups").exists())

    def test_audit_distinguishes_missing_required_optional_and_restore_only(self):
        (self.home / "Brewfile.restore").touch()
        (self.home / "Brewfile.local").touch()
        current = {("formula", "git"), ("formula", "jdk"), ("cask", "extra")}
        def wanted(file):
            return {ROOT / "Brewfile": {("formula", "git")},
                    self.home / "Brewfile.local": {("formula", "jdk")},
                    self.home / "Brewfile.restore": {("cask", "saved")}}.get(
                        file, {("formula", "optional")})
        with patch.object(env, "CONFIG", self.home), patch.object(env, "declared", wanted), \
                patch.object(env, "inventory", return_value=(current, current, {("formula", "shared")})), \
                contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(env.audit(), 0)
            self.assertIn("cask (1)  extra", out.getvalue())
            self.assertIn("as dependencies (1)  shared", out.getvalue())
            self.assertIn("restore-only (optional)  0/1", out.getvalue())
            current.remove(("formula", "jdk"))
            self.assertEqual(env.audit(), 1)
            current.add(("formula", "jdk"))
            current.remove(("formula", "git"))
            self.assertEqual(env.audit(), 1)

    def test_documents_preserves_working_native_installation_and_stops_on_partial_tex(self):
        with patch.object(env, "TEXBIN", self.home), patch.object(env, "editor", return_value="code"), \
                patch.object(env, "has_extension", return_value=True), patch.object(env, "run") as run:
            with self.assertRaisesRegex(RuntimeError, "Existing TeX"):
                env.documents(False)
            for cmd in ("pdflatex", "xelatex", "latexmk", "bibtex"):
                self.executable(cmd, "exit 0")
            env.documents(False)
            run.assert_not_called()

    def test_documents_install_configures_only_the_vs_code_terminal(self):
        for cmd in ("gs", "pandoc"):
            self.executable(cmd, "exit 0")
        settings = self.home / "Library/Application Support/Code/User/settings.json"
        with patch.dict(os.environ, self.vars), patch.object(env, "tex_available", return_value=True), \
                patch.object(env, "editor", return_value="code"), patch.object(env, "has_extension", return_value=True):
            env.profile("documents", True, True)
            self.assertFalse(settings.exists())
            env.profile("documents", True, False)
        self.assertEqual(json.loads(settings.read_bytes())["terminal.integrated.fontSize"], 16)
        self.assertFalse((self.home / ".orca/settings.json").exists())

    def test_profile_fails_when_brew_or_a_command_is_missing(self):
        with patch.object(env.subprocess, "run", side_effect=subprocess.CalledProcessError(1, "brew")):
            with self.assertRaises(subprocess.CalledProcessError):
                env.profile("cloud", False, False)
        with patch.object(env.subprocess, "run"), patch.object(env.shutil, "which", return_value=None):
            with self.assertRaisesRegex(RuntimeError, "aws, terraform"):
                env.profile("cloud", False, False)


class WorktreeReport(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name).resolve()
        self.repo = self.home / "projects/software/app"
        self.repo.mkdir(parents=True)
        self.ticket = self.home / "worktrees/app/test ticket"
        self.vars = dict(os.environ, HOME=str(self.home), GIT_CONFIG_NOSYSTEM="1",
                         GIT_CONFIG_GLOBAL="/dev/null", PATH=str(self.home) + ":" + os.environ["PATH"])
        self.git("init", "-qb", "main")
        (self.repo / ".gitignore").write_text("generated/\n")
        self.git("add", ".gitignore")
        self.git("commit", "-qm", "start")
        self.git("worktree", "add", "-qb", "ticket", str(self.ticket))
        (self.home / "projects/shortcut").symlink_to(self.repo)
        tool = self.home / "lsof"
        tool.write_text('#!/bin/sh\nprintf "n%s\\n" "$HOME"\n')
        tool.chmod(0o755)

    def git(self, *args, cwd=None):
        return subprocess.check_output(["git", "-c", "user.name=Test", "-c", "user.email=t@example.org",
                                        *args], cwd=cwd or self.repo, env=self.vars, text=True)

    def report(self, *args, code=0):
        result = subprocess.run([ROOT / "scripts/worktree-report", "--json", *args],
                                env=self.vars, text=True, capture_output=True, timeout=30)
        self.assertEqual(result.returncode, code, result.stderr)
        data = json.loads(result.stdout)
        self.assertEqual(data["repositories_scanned"], 1)
        return data["repositories"][0]["linked"][0]

    def test_integrated_ignored_dirty_and_locked(self):
        before = self.git("worktree", "list", "--porcelain")
        self.assertEqual(self.report()["action"], "review")
        self.assertIsNone(self.report("--base", "unknown", code=1)["ahead"])
        (self.ticket / "generated").mkdir()
        (self.ticket / "generated/unique").touch()
        self.assertEqual(self.report()["action"], "inspect ignored files")
        (self.ticket / "new file").touch()
        (self.ticket / ".gitignore").write_text("generated/\nother/\n")
        row = self.report("--repo", str(self.repo), "--sizes")
        self.assertEqual((row["action"], row["tracked"], row["untracked"]), ("hold", 1, 1))
        self.assertGreater(row["kib"], 0)
        self.assertEqual(self.git("worktree", "list", "--porcelain"), before)
        self.git("worktree", "lock", str(self.ticket))
        locked = self.report()
        self.assertTrue(locked["locked"])
        self.assertEqual(locked["action"], "hold")
        self.assertTrue((self.ticket / "generated/unique").exists())

    def test_unknown_or_active_cwd_and_unmerged_branch(self):
        tool = self.home / "lsof"
        tool.write_text("#!/bin/sh\nexit 1\n")
        self.assertEqual(self.report()["action"], "hold")
        tool.write_text(f"#!/bin/sh\necho 'n{self.ticket}'\n")
        self.assertTrue(self.report()["cwd"])
        self.git("commit", "--allow-empty", "-qm", "ticket", cwd=self.ticket)
        row = self.report()
        self.assertEqual((row["owner"], row["branch"], row["ahead"]), ("manual", "ticket", 1))
        self.assertEqual(row["action"], "hold")
