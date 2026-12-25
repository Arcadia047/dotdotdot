"""Exercise installation and JSONC edits offline in disposable homes."""
import contextlib
import hashlib
import io
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

ROOT = Path(__file__).resolve().parents[1]
CONFIGURE = ROOT / 'scripts/configure-terminal-settings'
LOADER = SourceFileLoader('fonts', str(ROOT / 'scripts/terminal-fonts'))
fonts = module_from_spec(spec_from_loader('fonts', LOADER))
LOADER.exec_module(fonts)


class FontInstallation(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.directory = self.home / 'Library/Fonts'
        self.package = self.home / 'release.zip'
        with zipfile.ZipFile(self.package, 'w') as archive:
            for face in fonts.FACES:
                archive.writestr(face + '.ttf', face)
            archive.writestr('../other.ttf', 'unexpected')
        self.digest = hashlib.sha256(self.package.read_bytes()).hexdigest()

    def inventory(self, *args):
        faces = [('LXGW WenKai', 'LXGWWenKai-Regular')]
        faces.extend(('Maple Mono NL NFM', path.stem) for path in self.directory.glob('*.ttf'))
        return json.dumps({'SPFontsDataType': [
            {'enabled': 'yes', 'valid': 'yes', 'typefaces': [
                {'enabled': 'yes', 'valid': 'yes', 'family': family, '_name': face}
            ]} for family, face in faces
        ]})

    def download(self, cmd, check):
        self.assertTrue(check)
        self.assertIn('v8.0-beta.3/MapleMonoNL-NFMono-unhinted.zip', cmd[-1])
        shutil.copyfile(self.package, cmd[cmd.index('--output') + 1])

    def test_complete_install_then_repeat_and_check_without_downloading(self):
        self.assertIn('cask "font-lxgw-wenkai"', (ROOT / 'Brewfile').read_text())
        self.assertEqual(len(fonts.FACES), 16)
        self.assertTrue({'MapleMonoNL-NFM-' + s for s in ['Regular', 'Medium', 'Bold']} <= fonts.FACES)
        with patch.dict(os.environ, HOME=str(self.home)), patch.object(fonts, 'SHA256', self.digest), \
                patch.object(subprocess, 'check_output', self.inventory), \
                patch.object(subprocess, 'run', side_effect=self.download) as fetch:
            for flag in ['--install', '--install', '--check']:
                with patch('sys.argv', ['terminal-fonts', flag]):
                    self.assertEqual(fonts.main(), 0)
            fetch.assert_called_once()
        self.assertEqual({p.stem for p in self.directory.iterdir()}, fonts.FACES)
        self.assertFalse((self.directory.parent / 'other.ttf').exists())

    def test_bad_digest_and_file_collision_leave_existing_fonts_alone(self):
        with patch.object(subprocess, 'run', side_effect=self.download) as fetch:
            with self.assertRaisesRegex(RuntimeError, 'SHA-256'):
                fonts.install_maple(self.directory, fonts.FACES)
            self.assertFalse(list(self.directory.iterdir()))
            other = self.directory / 'MapleMonoNL-NFM-Regular.ttf'
            other.write_bytes(b'local font')
            with self.assertRaisesRegex(RuntimeError, 'Font Book'):
                fonts.install_maple(self.directory, fonts.FACES)
            self.assertEqual(other.read_bytes(), b'local font')
            fetch.assert_called_once()

    def test_check_rejects_lookalikes_and_disabled_faces_without_installing(self):
        self.directory.mkdir(parents=True)
        for name in fonts.FACES:
            (self.directory / (name + '.ttf')).touch()
        inventory = self.inventory()
        for bad, hint in [(inventory.replace('Maple Mono NL NFM', 'Maple Mono NL NF'), 'Maple Mono NL NFM'),
                          (inventory.replace('LXGW WenKai', 'LXGW WenKai Mono'), 'LXGW WenKai'),
                          (inventory.replace('"enabled": "yes"', '"enabled": "no"', 1), 'LXGW WenKai')]:
            with patch.object(subprocess, 'check_output', return_value=bad), \
                    patch.object(subprocess, 'run') as fetch, patch('sys.argv', ['terminal-fonts', '--check']), \
                    contextlib.redirect_stderr(io.StringIO()) as errors:
                self.assertNotEqual(fonts.main(), 0)
                self.assertIn(hint, errors.getvalue())
                fetch.assert_not_called()


class TerminalSettings(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        self.vscode = self.home / 'Library/Application Support/Code/User/settings.json'
        self.orca = self.home / '.orca/settings.json'
        self.env = dict(os.environ, HOME=str(self.home), XDG_CONFIG_HOME=str(self.home / '.config'))

    def command(self, *args, success=True):
        result = subprocess.run(args, cwd=ROOT, env=self.env, capture_output=True, text=True, timeout=20)
        self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
        return result.stdout + result.stderr

    def test_bootstrap_preview_then_link_twice_and_check(self):
        for name in ['Orca.app', 'Visual Studio Code.app']:
            (self.home / 'Applications' / name).mkdir(parents=True)
        rex = self.home / 'rex'
        rex.write_text('#!/bin/sh\nif [ "$1" = client ]; then echo \'{"clients":[]}\'; fi\n')
        rex.chmod(0o755)
        self.env['PATH'] = str(self.home) + ':' + self.env['PATH']
        preview = self.command('./bootstrap.sh', '--install', '--dry-run')
        self.assertIn('terminal-fonts --install', preview)
        self.assertIn('terminal.boldFontWeight', preview)
        self.assertIn('terminal.integrated.fontFamily', preview)
        self.command(CONFIGURE, '--check', success=False)
        self.assertFalse(self.orca.exists() or self.vscode.exists())
        self.command('./bootstrap.sh')
        self.assertEqual(json.loads(self.orca.read_bytes()), {
            'terminal.fontFamily': 'Maple Mono NL NFM, LXGW WenKai',
            'terminal.fontSize': 16, 'terminal.fontWeight': 500, 'terminal.boldFontWeight': 700,
            'terminal.lineHeight': 1, 'terminal.ligatures': 'off',
        })
        self.assertEqual(json.loads(self.vscode.read_bytes()), {
            'terminal.integrated.fontFamily': "'Maple Mono NL NFM', 'LXGW WenKai', Menlo, monospace",
            'terminal.integrated.fontSize': 16, 'terminal.integrated.lineHeight': 1,
            'terminal.integrated.letterSpacing': 0, 'terminal.integrated.fontLigatures.enabled': False,
        })
        def snapshot():
            return [(p.stat().st_ino, p.read_bytes()) for p in (self.vscode, self.orca)]
        first = snapshot()
        self.command('./bootstrap.sh')
        self.command(CONFIGURE, '--check')
        self.assertEqual(snapshot(), first)

    def test_jsonc_patch_preserves_comments_escapes_nested_keys_bom_and_symlink(self):
        self.vscode.parent.mkdir(parents=True)
        target = self.home / 'user.json'
        self.vscode.symlink_to(target)
        original = r'''// Keep my settings
{
	"editor.fontFamily": "User \"Face\" // /* ,} ",
	"example": [{"terminal.integrated.fontSize": 7,},],
	/* "terminal.integrated.fontSize": 4 */
	"terminal.integrated.font\u0053ize" /* size */: 19, // changed
	"terminal.integrated.letterSpacing": false,
	"terminal.integrated.fontLigatures.enabled": 0,
	"terminal.integrated.env.osx": {"URL": "https://example.test/a,b"},
}
'''.replace('\n', '\r\n').encode('utf-8-sig')
        target.write_bytes(original)
        target.chmod(0o640)
        args = [CONFIGURE, '--app', 'vscode']
        self.assertIn('terminal.integrated.fontSize', self.command(*args, '--check', success=False))
        self.command(*args, '--dry-run')
        self.assertEqual(target.read_bytes(), original)
        self.command(*args)
        self.assertTrue(self.vscode.is_symlink())
        self.assertEqual(target.stat().st_mode & 0o777, 0o640)
        expected = original.replace(b': 19,', b': 16,').replace(b'Spacing": false', b'Spacing": 0')
        expected = expected.replace(b'enabled": 0', b'enabled": false')
        new = target.read_bytes()
        self.assertTrue(new.startswith(expected.split(b'{', 1)[0]))
        self.assertTrue(new.endswith(expected.split(b'{', 1)[1]))
        self.assertIn(b'\r\n\t"terminal.integrated.lineHeight": 1,', new)
        self.command(*args, '--check')
        self.assertFalse(self.orca.exists())

    def test_orca_keeps_unrelated_preferences_and_rejects_malformed_or_ambiguous_input(self):
        self.orca.parent.mkdir()
        args = [CONFIGURE, '--app', 'orca']
        for bad in ['[]', '{,}', '{"x": 1', '{"x": 2 /*', '{"x":1, "x":2}', '{"x":NaN}']:
            self.orca.write_text(bad)
            self.command(*args, success=False)
            self.assertEqual(self.orca.read_text(), bad)
        self.orca.write_text('{"appearance.theme":"light", /* keep */ "terminal.ligatures":"on"}')
        self.command(*args)
        self.assertIn('"appearance.theme":"light", /* keep */ "terminal.ligatures":"off"', self.orca.read_text())
        self.command(*args, '--check')
        self.assertFalse(self.vscode.exists())
