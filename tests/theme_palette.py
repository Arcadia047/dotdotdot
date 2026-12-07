#!/usr/bin/env python3
"""Opt-in Rex Ghostty theme and installed Neovim palette checks with disposable state."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

REPO = Path(__file__).resolve().parents[1]
shared = Path(os.environ.get('XDG_DATA_HOME', str(Path.home() / '.local/share'))) / 'nvim'
assert (shared / 'lazy/lazy.nvim').is_dir(), 'Install the configured Neovim plugins first'

for variant, text, base in (('dawn', '#464261', '#faf4ed'), ('main', '#e0def4', '#191724')):
    content = (REPO / f'rex/themes/dotdotdot-rose-pine-{variant}').read_text()
    assert f'foreground = {text}' in content and f'background = {base}' in content, content
    print(f'PASS Rex Ghostty theme {variant} foreground/background match shared palette', flush=True)

with tempfile.TemporaryDirectory(prefix='dotdotdot-palette-') as directory:
    root = Path(directory)
    config = root / 'config'
    config.mkdir()
    (config / 'nvim').symlink_to(REPO / 'nvim')
    data = root / 'data/nvim'
    data.mkdir(parents=True)
    for name in ('lazy', 'mason', 'site'):
        (data / name).symlink_to(shared / name)
    env = dict(os.environ, HOME=directory, XDG_CONFIG_HOME=str(config),
               XDG_DATA_HOME=str(root / 'data'), XDG_STATE_HOME=str(root / 'state'),
               XDG_CACHE_HOME=str(root / 'cache'), NVIM_LOG_FILE=str(root / 'nvim.log'),
               DOTFILES_THEME_FORCE='dark', DOTDOTDOT_TEST_REPO=str(REPO))
    for name in ('NVIM', 'DOTFILES_THEME'):
        env.pop(name, None)
    subprocess.run([shutil.which('nvim'), '--headless', '-i', 'NONE', '-n',
                    '-c', 'lua local ok, err = pcall(dofile, ' + json.dumps(str(REPO / 'tests/theme_palette.lua')) + '); if not ok then print(err); vim.cmd("cquit") end'],
                   env=env, check=True, timeout=30)
