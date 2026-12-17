"""Verify OSC 7577 from actual :mksession events, then replay the signed argv."""
import base64
import hashlib
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[1]


class SessionReplay(unittest.TestCase):
    def test_nested_saves_and_replay_from_another_directory(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp).resolve()
            work = home/'project with spaces'
            work.mkdir()
            (work/'focus.txt').write_text('source\n' * 80)
            (work/'other.txt').write_text('second split\n')
            session = home/'state/nvim/sessions/%project with spaces%ticket#1.vim'
            session.parent.mkdir(parents=True)
            env = dict(os.environ, HOME=str(home), XDG_STATE_HOME=str(home/'state'),
                       XDG_CONFIG_HOME=str(home/'config'), XDG_CACHE_HOME=str(home/'cache'),
                       NVIM_LOG_FILE=str(home/'nvim.log'), REPO=str(REPO), SESSION=str(session))
            env.pop('OSC7577_TOKEN', None)
            init = home/'save.lua'
            init.write_text(r"""
local resume = dofile(vim.env.REPO .. "/nvim/lua/config/rex_resume.lua")
vim.env.OSC7577_TOKEN = "fixture"
resume.setup()
resume.attach_persistence({ save = function()
    vim.cmd("mksession! " .. vim.fn.fnameescape(vim.env.SESSION))
end })
vim.cmd.edit("other.txt")
vim.cmd.vsplit("focus.txt")
vim.api.nvim_win_set_cursor(0, { 12, 0 })
vim.cmd("silent write")
vim.api.nvim_win_set_cursor(0, { 33, 0 })
vim.api.nvim_exec_autocmds("FocusLost", {})
""")
            opts = ['--headless', '-n', '-i', 'NONE', '-u', 'NONE']
            saved = subprocess.run(['nvim', *opts, '-l', str(init)], cwd=work, env=env,
                                   capture_output=True, check=True, timeout=15)
            reports = re.findall(rb'\x1b\]7577;([^\x1b]+):mac=([a-f0-9]+)\x1b', saved.stderr)
            self.assertEqual(len(reports), 2, saved.stderr)
            body, mac = reports[-1]
            self.assertEqual(mac.decode(), hashlib.sha256(body + b':fixture').hexdigest())
            argv = [base64.b64decode(a).decode() for a in body.split(b'argv=')[1].split(b',')]
            self.assertEqual(argv[:2], ['nvim', '-S'])
            self.assertEqual(Path(argv[2]).resolve(strict=True), session)
            result = subprocess.run([argv[0], *opts, *argv[1:],
                                     "+lua print(vim.fn.expand('%:t'),vim.fn.line('.'),vim.fn.winnr('$'))",
                                     '+qa!'], cwd=home, env=env, capture_output=True, text=True, timeout=15)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn('focus.txt 33 2', result.stdout + result.stderr)
