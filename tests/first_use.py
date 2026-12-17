#!/usr/bin/env python3
"""Exercise the selected stack using a disposable home and the locked plugins.

By default download the bootstrap tool set into empty Mason/parser directories.
--installed checks the local installation without reinstalling any packages.
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

args = argparse.ArgumentParser(description=__doc__)
args.add_argument('--installed', action='store_true')
repo = Path(__file__).resolve().parents[1]
installed = args.parse_args().installed
shared = Path(os.environ.get('XDG_DATA_HOME', Path.home()/'.local/share'))/'nvim'
assert (shared/'lazy/lazy.nvim').is_dir(), 'Install the locked Neovim plugins first'
prefix = Path(os.environ.get('HOMEBREW_PREFIX', '/opt/homebrew'))
node = shutil.which('node')
assert node, 'Start a shell with the default fnm Node runtime'
# Biome puts a Unix socket under HOME/Library/Caches. The default macOS
# temporary path plus a disposable home can exceed the socket path limit.
with tempfile.TemporaryDirectory(prefix='dd-', dir='/tmp') as directory:
    root = Path(directory).resolve()
    data = root/'data/nvim'
    data.mkdir(parents=True)
    (root/'config').mkdir()
    (root/'config/nvim').symlink_to(repo/'nvim')
    (data/'lazy').symlink_to(shared/'lazy')
    project = root/'projects'
    project.mkdir()
    subprocess.run(['git', 'init', '-q'], cwd=project, check=True)
    if installed:
        for name in ('mason', 'site'):
            (data/name).symlink_to(shared/name)
    env = dict(os.environ, HOME=str(root), XDG_CONFIG_HOME=str(root/'config'),
               XDG_DATA_HOME=str(root/'data'), XDG_STATE_HOME=str(root/'state'),
               XDG_CACHE_HOME=str(root/'cache'), NVIM_LOG_FILE=str(root/'nvim.log'),
               DOTFILES_THEME_FORCE='dark', GOPATH=str(root/'go'), GOCACHE=str(root/'go-cache'),
               PATH=f'{Path(node).parent}:{prefix}/opt/python@3.14/libexec/bin:{prefix}/bin:/usr/bin:/bin:/usr/sbin:/sbin')
    for name in ('NVIM', 'NVIM_LISTEN_ADDRESS', 'NVIM_APPNAME', 'VIRTUAL_ENV'):
        env.pop(name, None)

    def run(command, timeout=300):
        subprocess.run(command, cwd=project, env=env, timeout=timeout, check=True)

    nvim = ['nvim', '--headless', '-n', '-i', 'NONE']
    if not installed:
        run(nvim + ["+lua require('config.toolchain').install()", "+lua if vim.v.errmsg ~= '' then vim.cmd('cquit') end", '+qa'], 900)
        run(nvim + ['+TSInstallConfigured', '+qa'], 420)
    run(nvim + ['-u', 'NONE', '-l', str(repo/'scripts/check-toolchain.lua')])
    (root/'.prettierrc').write_text('{"semi":false}')
    (root/'.prettierignore').write_text('**/*.ts')
    env['DOTDOTDOT_TEST_SCRATCH'] = str(root/'scratch')
    env['DOTDOTDOT_FIRST_USE_TEST'] = str(repo/'tests/first_use.lua')
    command = ('lua vim.defer_fn(function() local ok,err=pcall(dofile,vim.env.DOTDOTDOT_FIRST_USE_TEST); '
               'if not ok then print(err); vim.cmd.cquit() end end,100)')
    run(nvim + ['-c', command])
