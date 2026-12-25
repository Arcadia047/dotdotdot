"""Behavior checks with disposable homes; never touch live sessions or packages."""
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import time
import unittest

REPO = Path(__file__).resolve().parents[1]
NVIM = shutil.which('nvim')


class Configuration(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='dotdotdot-check-')
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.env = os.environ.copy()
        for name in ('JAVA_HOME', 'DOTDOTDOT_JAVA_VERSION', 'DOTDOTDOT_JDTLS_JAVA_VERSION',
                     'DOTFILES_THEME', 'DOTFILES_THEME_FORCE', 'REX_CONFIG', 'ZDOTDIR',
                     '_DOTDOTDOT_ENV_LOADED', '_DOTDOTDOT_FZF_BASE_OPTS'):
            self.env.pop(name, None)
        self.env.update(HOME=str(self.root), XDG_CONFIG_HOME=str(self.root/'config'),
                        XDG_CACHE_HOME=str(self.root/'cache'), XDG_STATE_HOME=str(self.root/'state'),
                        HOMEBREW_PREFIX=str(self.root/'brew'), NVIM_LOG_FILE=str(self.root/'nvim.log'),
                        DOTDOTDOT_TEST_REPO=str(REPO))
        (self.root/'config').mkdir()
        home = self.root/'brew/opt/openjdk/libexec/openjdk.jdk/Contents/Home'
        (home/'bin').mkdir(parents=True)
        (home/'release').write_text('JAVA_VERSION="25.0.1"\n')
        (home/'bin/java').write_text('#!/bin/sh\nexit 0\n')
        (home/'bin/java').chmod(0o755)

    def run_command(self, args, success=True):
        result = subprocess.run(args, cwd=REPO, env=self.env, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=30)
        if success:
            self.assertEqual(result.returncode, 0, result.stdout)
        else:
            self.assertNotEqual(result.returncode, 0, result.stdout)
        return result.stdout

    def test_editor_and_terminal_contracts(self):
        print(self.run_command([NVIM, '--headless', '-u', 'NONE', '-i', 'NONE', '-n',
                                '-l', str(REPO/'tests/config.lua')]))

    def test_editor_local_registers_and_explicit_clipboard(self):
        print(self.run_command([NVIM, '--headless', '-u', 'NONE', '-i', 'NONE', '-n',
                                '-l', str(REPO/'tests/registers.lua')]))

    def test_explicit_tool_installer(self):
        print(self.run_command([NVIM, '--headless', '-u', 'NONE', '-i', 'NONE', '-n',
                                '-l', str(REPO/'tests/tooling.lua')]))

    def test_toolchain_doctor_rejects_empty_or_broken_mason_even_with_host_tools(self):
        self.env['XDG_DATA_HOME'] = str(self.root/'data')
        command = [NVIM, '--headless', '-u', 'NONE', '-i', 'NONE', '-n',
                   '-l', str(REPO/'scripts/check-toolchain.lua')]
        missing = self.run_command(command, success=False)
        for name in ('pyright-langserver', 'ruff', 'gopls', 'checkstyle', 'intellij-server',
                     'clangd', 'sqls', 'sqlfluff', 'bash-language-server', 'shfmt',
                     'vscode-json-language-server', 'yaml-language-server', 'taplo',
                     'marksman', 'markdownlint-cli2', 'prettier', 'Homebrew jdtls', 'Homebrew ShellCheck',
                     'vtsls', 'vscode-eslint-language-server', 'vscode-html-language-server',
                     'vscode-css-language-server', 'tailwindcss-language-server',
                     'emmet-language-server', 'biome'):
            self.assertIn(name, missing)
        for name in ('terraform-ls', 'lua-language-server', 'java-debug-adapter', 'goimports', 'gofumpt'):
            self.assertNotIn(name, missing)
        root = self.root/'data/nvim/mason'
        (root/'bin').mkdir(parents=True)
        (root/'packages/ruff').mkdir(parents=True)
        (root/'packages/ruff/mason-receipt.json').write_text('{}')
        (root/'bin/ruff').symlink_to(self.root/'absent')
        self.assertIn('ruff (ruff)', self.run_command(command, success=False))
        (self.root/'absent').symlink_to('/usr/bin/true')
        self.assertNotIn('ruff (ruff)', self.run_command(command, success=False))

    def test_editor_project_save_boundaries(self):
        print(self.run_command([NVIM, '--headless', '-u', 'NONE', '-i', 'NONE', '-n',
                                '-l', str(REPO/'tests/project.lua')]))

    def test_unsaved_edits_survive_editor_crash(self):
        source = self.root/'recovery.txt'
        source.write_text('saved version\n')
        ready = self.root/'ready'
        script = self.root/'crash.lua'
        script.write_text(f'''
dofile({str(REPO/'nvim/lua/config/options.lua')!r})
vim.cmd.edit({str(source)!r})
vim.api.nvim_buf_set_lines(0, 0, -1, false, {{"unsaved after crash"}})
vim.cmd.preserve()
vim.fn.writefile({{vim.fn.trim(vim.fn.execute("swapname"))}}, {str(ready)!r})
vim.wait(30000, function() return false end)
''')
        editor = subprocess.Popen([NVIM, '--headless', '-u', 'NONE', '-i', 'NONE',
                                   '-c', f'lua dofile({str(script)!r})'],
                                  env=self.env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 8
            while not ready.exists() and editor.poll() is None and time.monotonic() < deadline:
                time.sleep(.05)
            self.assertTrue(ready.exists(), 'Editor did not flush recovery data: ' + (editor.stdout.read().decode() if editor.poll() is not None else 'still running'))
            swap = Path(ready.read_text().strip())
            self.assertTrue(swap.is_file())
            self.assertEqual(swap.parent, self.root/'state/nvim/swap')
            self.assertEqual(swap.parent.stat().st_mode & 0o777, 0o700)
        finally:
            editor.kill()
            editor.communicate(timeout=5)
        recovered = self.root/'recovered.txt'
        script.write_text(f'''
dofile({str(REPO/'nvim/lua/config/options.lua')!r})
vim.cmd.recover({str(source)!r})
vim.fn.writefile(vim.api.nvim_buf_get_lines(0, 0, -1, false), {str(recovered)!r})
vim.cmd("qa!")
''')
        self.run_command([NVIM, '--headless', '-u', 'NONE', '-i', 'NONE', '-l', str(script)])
        self.assertEqual(recovered.read_text(), 'unsaved after crash\n')
        self.assertEqual(source.read_text(), 'saved version\n')
        self.assertEqual(list(self.root.glob('*.sw?')), [])

    def test_saved_undo_history_survives_restart(self):
        source = self.root/'undo.txt'
        source.write_text('original\n')
        script = self.root/'undo.lua'
        setup = f'dofile({str(REPO/"nvim/lua/config/options.lua")!r})\nvim.cmd.edit({str(source)!r})\n'
        script.write_text(setup + '''
vim.api.nvim_buf_set_lines(0, 0, -1, false, {"first save"})
vim.cmd.write()
vim.cmd("let &undolevels = &undolevels")
vim.api.nvim_buf_set_lines(0, 0, -1, false, {"second save"})
vim.cmd.write()
vim.cmd("qa!")
''')
        self.run_command([NVIM, '--headless', '-u', 'NONE', '-i', 'NONE', '-l', str(script)])
        script.write_text(setup + '''
vim.cmd("earlier 1f")
assert(vim.api.nvim_get_current_line() == "first save", "Saved undo history lost")
vim.cmd("qa!")
''')
        self.run_command([NVIM, '--headless', '-u', 'NONE', '-i', 'NONE', '-l', str(script)])
        self.assertEqual(source.read_text(), 'second save\n')

    def test_git_prompt_distinguishes_unchecked_changes_from_clean(self):
        output = self.run_command(['/bin/zsh', '-dfc', '''
source ./.p10k.zsh
print -r -- "$POWERLEVEL9K_VCS_MAX_INDEX_SIZE_DIRTY"
typeset -i VCS_STATUS_HAS_UNSTAGED
for VCS_STATUS_HAS_UNSTAGED in 0 1 -1; do
  P9K_CONTENT=topic
  (( VCS_STATUS_HAS_UNSTAGED == 1 )) && P9K_CONTENT+='*'
  print -r -- "${(e)POWERLEVEL9K_VCS_CONTENT_EXPANSION}"
done
P9K_CONTENT='topic* :⇡'
print -r -- "${(e)POWERLEVEL9K_VCS_CONTENT_EXPANSION}"
source ./.p10k.zsh
print -r -- "${(e)POWERLEVEL9K_VCS_CONTENT_EXPANSION}"
'''])
        self.assertEqual(output.splitlines(), ['10000', 'topic', 'topic*', 'topic…', 'topic* ⇡…', 'topic* ⇡…'])

    def test_shell_palette_refreshes_on_system_appearance_change(self):
        self.env['FZF_DEFAULT_OPTS'] = '--layout=reverse'
        (self.root/'.p10k.zsh').symlink_to(REPO/'.p10k.zsh')
        output = self.run_command(['/bin/zsh', '-dfc', '''
export DOTFILES_THEME_FORCE=dark
source ./zsh/theme.zsh
unset DOTFILES_THEME_FORCE
_mock_appearance=dark
_dotdotdot_system_theme() { print -r -- "$_mock_appearance"; }
p10k() { :; }
source ./.p10k.zsh
_dotdotdot_apply_shell_theme
typeset -g _DOTDOTDOT_APPLIED_THEME="$DOTFILES_THEME"
[[ "$POWERLEVEL9K_DIR_FOREGROUND" == '#31748f' ]] || exit 1
[[ "$ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE" == 'fg=#908caa' ]] || exit 1
_mock_appearance=light
_dotdotdot_refresh_theme
[[ "$DOTFILES_THEME" == light && "$COLORFGBG" == '0;15' ]] || exit 1
[[ "$DOTDOTDOT_COLORS[base]" == '#faf4ed' ]] || exit 1
[[ "$POWERLEVEL9K_DIR_FOREGROUND" == '#286983' ]] || exit 1
[[ "$ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE" == 'fg=#797593' ]] || exit 1
[[ "$FZF_DEFAULT_OPTS" == '--layout=reverse '* && "$FZF_DEFAULT_OPTS" == *'bg:#faf4ed'* ]] || exit 1
_dotdotdot_refresh_theme
print -r -- "$FZF_DEFAULT_OPTS"
DOTFILES_THEME_FORCE=light /bin/zsh -dfc 'source ./zsh/theme.zsh; _dotdotdot_apply_shell_theme; print -r -- "$FZF_DEFAULT_OPTS"'
'''])
        self.assertEqual(len(output.splitlines()), 2)
        for line in output.splitlines():
            self.assertEqual(line.count('--color='), 1)

    @unittest.skipUnless(shutil.which('rex'), 'rex CLI is required for config validation')
    def test_rex_init_lua_passes_rex_config_check(self):
        self.env['REX_CONFIG'] = str(REPO / 'rex/init.lua')
        output = self.run_command([shutil.which('rex'), 'config', 'check'])
        self.assertIn('modes: 1', output)
        self.assertIn('nvim (init.lua:', output)

    def test_bootstrap_links_twice_without_backing_up_twice(self):
        source = self.root/'source'
        target = self.root/'target'
        source.write_text('source')
        target.write_text('original')
        output = self.run_command(['/bin/bash', '-c',
                                  'source ./bootstrap.sh; link_item "$1" "$2"; link_item "$1" "$2"',
                                  'test', str(source), str(target)])
        self.assertTrue(target.is_symlink())
        self.assertEqual(output.count('Backed up:'), 1)

    def test_bootstrap_links_rex_init_lua_without_linking_directory(self):
        rex_dir = self.root/'.config/rex'
        rex_dir.mkdir(parents=True)
        local_ssh = rex_dir/'ssh_config'
        local_ssh.write_text('# machine-local ssh guard\n')
        fake_bin = self.root/'bin'
        fake_bin.mkdir()
        rex = fake_bin/'rex'
        rex.write_text('''#!/bin/sh
printf "%s\\n" "$*" >> "$HOME/rex.calls"
if [ "$1" = client ] && [ "$2" = ls ]; then
  printf '{"clients":[]}\\n'
fi
''')
        rex.chmod(0o755)
        self.env['PATH'] = str(fake_bin) + ':' + self.env['PATH']
        self.run_command(['/bin/bash', '-c', 'source ./bootstrap.sh; link_dotfiles'])
        self.assertFalse(rex_dir.is_symlink())
        self.assertTrue((rex_dir/'init.lua').is_symlink())
        self.assertEqual((rex_dir/'init.lua').resolve(), (REPO/'rex/init.lua').resolve())
        self.assertEqual(local_ssh.read_text(), '# machine-local ssh guard\n')
        calls = (self.root/'rex.calls').read_text().splitlines()
        self.assertEqual(calls, ['terminfo setup', 'skill setup', 'client ls --json'])

    def write_rex_preferences(self, **overrides):
        path = self.root / 'Library/Preferences/com.superlogical.rex.plist'
        path.parent.mkdir(parents=True, exist_ok=True)
        prefs = {
            'appearance': 'system',
            'customThemes': json.dumps([
                {'id': 'day', 'name': 'dotdotdot-rose-pine-dawn'},
                {'id': 'night', 'name': 'dotdotdot-rose-pine-main'},
            ]).encode(),
            'lightThemeID': 'day', 'darkThemeID': 'night',
            'terminalFontName': 'Maple Mono NL NFM', 'terminalFontPointSize': 16,
            'terminalCellHeightPercent': -5, 'terminalCharacterSpacing': '0',
            'terminalFallbackFontNames': ['LXGW WenKai'],
            'terminalUseThemePalette': False, 'terminalAllowsLigatures': False,
        }
        prefs.update(overrides)
        path.write_bytes(plistlib.dumps({'Workspace.' + k: v for k, v in prefs.items()}))

    def test_rex_saved_appearance_is_checked_without_contacting_a_server(self):
        check = ['python3', 'scripts/configure-rex-client', '--check']
        self.run_command(check, success=False)
        self.write_rex_preferences(lightThemeID='night', terminalFontPointSize=20,
                                   terminalCellHeightPercent=0, terminalCharacterSpacing='-1',
                                   terminalFallbackFontNames=['Other', 'LXGW WenKai'],
                                   terminalUseThemePalette=True)
        drift = self.run_command(check, success=False)
        for field in ('themes.light.palette', 'terminal.typography.size', 'terminal.colors.palette',
                      'terminal.typography.line_height', 'terminal.advanced_fonts.character_spacing',
                      'terminal.advanced_fonts.fallback_fonts'):
            self.assertIn(field, drift)
        self.write_rex_preferences()
        self.run_command(check)

    def test_rex_fallback_order_and_native_spacing_type_matter(self):
        settings = self.root / 'rex.json'
        config = json.loads((REPO / 'rex/client-settings.json').read_text())
        config['settings']['client.setting.terminal.advanced_fonts.fallback_fonts'] = 'LXGW WenKai, Menlo'
        settings.write_text(json.dumps(config))
        check = ['scripts/configure-rex-client', '--settings', str(settings), '--check']
        self.write_rex_preferences(terminalFallbackFontNames=['Menlo', 'LXGW WenKai'], terminalCharacterSpacing=0)
        drift = self.run_command(check, success=False)
        self.assertIn('fallback_fonts', drift)
        self.assertIn('character_spacing', drift)
        self.write_rex_preferences(terminalFallbackFontNames=['LXGW WenKai', 'Menlo'])
        self.run_command(check)

    def test_configure_rex_client_applies_themes_and_settings_and_supports_dry_run(self):
        fake_bin = self.root/'bin'
        fake_bin.mkdir()
        launcher = fake_bin/'open'
        launcher.write_text('#!/bin/sh\necho "$*" > "$HOME/launch.calls"\n')
        launcher.chmod(0o755)
        rex = fake_bin/'rex'
        rex.write_text('''#!/bin/sh
if [ "$1" = client ] && [ "$2" = ls ]; then
  if [ -f "$HOME/closed" ] && [ ! -f "$HOME/launch.calls" ]; then
    echo '{"clients":[]}'
    exit 0
  fi
  printf '{"clients":[{"client_id":"client:mac","connection_state":"connected","info":{"kind":"app","platform":"macos"}}]}\\n'
  exit 0
fi
printf "%s\\n" "$*" >> "$HOME/rex-do.calls"
if [ "$4" = client.setting.terminal.advanced_fonts.ligatures ]; then
  cp "$HOME/applied.plist" "$HOME/Library/Preferences/com.superlogical.rex.plist"
fi
''')
        rex.chmod(0o755)
        self.env['PATH'] = str(fake_bin) + ':' + self.env['PATH']
        dry_output = self.run_command(['python3', str(REPO/'scripts/configure-rex-client'), '--dry-run'])
        self.assertIn('[dry-run]', dry_output)
        self.assertFalse((self.root/'rex-do.calls').exists())
        (self.root/'closed').touch()
        command = ['python3', 'scripts/configure-rex-client', '--launch']
        self.run_command(command + ['--dry-run'])
        self.assertFalse((self.root/'launch.calls').exists())
        self.write_rex_preferences()
        self.run_command(command)
        self.assertFalse((self.root/'launch.calls').exists())
        (self.root/'Library/Preferences/com.superlogical.rex.plist').rename(self.root/'applied.plist')
        self.run_command(command)
        self.assertEqual((self.root/'launch.calls').read_text().strip(), '-gj -b com.superlogical.rex')
        calls = (self.root/'rex-do.calls').read_text().splitlines()
        self.assertIn(f'-C client:mac do client.theme.import path={(REPO/"rex/themes/dotdotdot-rose-pine-main").resolve()}', calls)
        self.assertIn(f'-C client:mac do client.theme.import path={(REPO/"rex/themes/dotdotdot-rose-pine-dawn").resolve()}', calls)
        self.assertIn('-C client:mac do client.setting.interface.appearance.scheme value=auto', calls)
        self.assertIn('-C client:mac do client.setting.terminal.typography.font value=Maple Mono NL NFM', calls)
        self.assertIn('-C client:mac do client.setting.themes.dark.palette value=dotdotdot-rose-pine-main', calls)
        self.assertIn('-C client:mac do client.setting.themes.light.palette value=dotdotdot-rose-pine-dawn', calls)
        self.assertIn('-C client:mac do client.setting.terminal.typography.size value=16', calls)
        self.assertIn('-C client:mac do client.setting.terminal.typography.line_height value=-5', calls)
        self.assertIn('-C client:mac do client.setting.terminal.advanced_fonts.character_spacing value=0', calls)
        self.assertIn('-C client:mac do client.setting.terminal.advanced_fonts.fallback_fonts value=LXGW WenKai', calls)
        self.assertIn('-C client:mac do client.setting.terminal.colors.palette value=false', calls)
        self.assertIn('-C client:mac do client.setting.terminal.advanced_fonts.ligatures value=false', calls)
        self.run_command(['/bin/bash', '-c', 'source ./bootstrap.sh; configure_rex'])
        self.assertEqual((self.root/'rex-do.calls').read_text().splitlines(), calls + ['terminfo setup', 'skill setup'])

    def test_bootstrap_check_rex_rejects_missing_terminfo_or_skills(self):
        fake_bin = self.root/'bin'
        fake_bin.mkdir()
        rex = fake_bin/'rex'
        rex.write_text('''#!/bin/sh
case "$1 $2" in
"config check") exit 0 ;;
"terminfo status") printf '{"term":"xterm-256color","downgrade_in_effect":false}\\n' ;;
"skill status") printf '{"harnesses":[{"id":"claude","detected":true,"items":[{"kind":"skill","state":"missing"}]}]}\\n' ;;
esac
''')
        rex.chmod(0o755)
        self.env['PATH'] = str(fake_bin) + ':' + self.env['PATH']
        output = self.run_command(['/bin/bash', '-c',
                                  'source ./bootstrap.sh; check_rex; printf "FAILURES=%d\\n" "$check_failures"'])
        self.assertIn('MISSING: xterm-rex terminfo', output)
        self.assertIn('MISSING: Rex agent skills', output)

    def test_bootstrap_check_rex_accepts_healthy_json_status(self):
        self.write_rex_preferences()
        fake_bin = self.root/'bin'
        fake_bin.mkdir()
        rex = fake_bin/'rex'
        rex.write_text('''#!/bin/sh
case "$1 $2" in
"config check") exit 0 ;;
"terminfo status") printf '{"term":"xterm-rex","downgrade_in_effect":true}\\n' ;;
"skill status") printf '{"harnesses":[{"id":"codex","detected":true,"items":[{"kind":"skill","state":"current"},{"kind":"hook","state":"unsupported"}]}]}\\n' ;;
esac
''')
        rex.chmod(0o755)
        self.env['PATH'] = str(fake_bin) + ':' + self.env['PATH']
        output = self.run_command(['/bin/bash', '-c',
                                  'source ./bootstrap.sh; check_rex; printf "FAILURES=%d\\n" "$check_failures"'])
        self.assertIn('OK: xterm-rex terminfo and SSH guard', output)
        self.assertIn('OK: Rex client themes, true color and typography', output)
        self.assertIn('OK: Rex agent skills', output)

    def test_configure_handy_merges_preserving_local_state_and_checks_drift(self):
        store = self.root / 'Library/Application Support/com.pais.handy/settings_store.json'
        self.run_command(['python3', str(REPO / 'scripts/configure-handy'), '--check'], success=False)
        dry_output = self.run_command(['python3', str(REPO / 'scripts/configure-handy'), '--dry-run'])
        self.assertIn('[dry-run]', dry_output)
        self.assertFalse(store.exists())

        store.parent.mkdir(parents=True)
        store.write_text(json.dumps({
            'settings': {
                'selected_model': 'parakeet-tdt-0.6b-v3',
                'spoken_languages': ['en', 'zh'],
                'onboarding_completed': True,
                'selected_microphone': 'MacBook Pro Microphone',
                'post_process_api_keys': {'openai': 'sk-local-secret'},
                'post_process_models': {'openai': 'gpt-4.1-mini'},
                'post_process_prompts': [
                    {'id': 'default_improve_transcriptions', 'name': 'Improve Transcriptions', 'prompt': 'default'},
                    {'id': 'user_custom', 'name': 'User Custom', 'prompt': 'keep me'},
                    {'id': 'dotdotdot_flow_cleanup', 'name': 'Flow Cleanup', 'prompt': 'old cleanup'},
                ],
                'bindings': {
                    'transcribe': {
                        'id': 'transcribe',
                        'name': 'Transcribe',
                        'description': 'Converts your speech into text.',
                        'default_binding': 'option+space',
                        'current_binding': 'option+space',
                    },
                },
            }
        }))

        self.run_command(['python3', str(REPO / 'scripts/configure-handy')])
        self.run_command(['python3', str(REPO / 'scripts/configure-handy'), '--check'])
        # Idempotent second run reports up-to-date.
        second = self.run_command(['python3', str(REPO / 'scripts/configure-handy')])
        self.assertIn('already up to date', second)

        merged = json.loads(store.read_text())['settings']
        self.assertEqual(merged['selected_model'], 'parakeet-tdt-0.6b-v3')
        self.assertEqual(merged['spoken_languages'], ['en', 'zh'])
        self.assertTrue(merged['onboarding_completed'])
        self.assertEqual(merged['selected_microphone'], 'MacBook Pro Microphone')
        self.assertEqual(merged['post_process_api_keys'], {'openai': 'sk-local-secret'})
        self.assertEqual(merged['post_process_models']['openai'], 'gpt-4.1-mini')
        self.assertEqual(merged['post_process_models']['apple_intelligence'], 'Apple Intelligence')
        self.assertEqual(merged['post_process_provider_id'], 'apple_intelligence')
        self.assertEqual(merged['bindings']['transcribe_with_post_process']['current_binding'], 'option+space')
        self.assertEqual(merged['bindings']['transcribe']['current_binding'], 'option+shift+space')
        prompt_ids = [p['id'] for p in merged['post_process_prompts']]
        self.assertEqual(prompt_ids, ['default_improve_transcriptions', 'user_custom', 'dotdotdot_flow_cleanup'])
        self.assertEqual(merged['post_process_prompts'][1]['prompt'], 'keep me')
        cleanup = merged['post_process_prompts'][2]
        self.assertEqual(merged['post_process_selected_prompt_id'], cleanup['id'])
        self.assertEqual(cleanup['prompt'].count('${output}'), 1)

        # Drift detection catches manual divergence.
        data = json.loads(store.read_text())
        data['settings']['post_process_provider_id'] = 'openai'
        store.write_text(json.dumps(data))
        drift_output = self.run_command(['python3', str(REPO / 'scripts/configure-handy'), '--check'], success=False)
        self.assertIn('post_process_provider_id', drift_output)

    def test_handy_gemma_trial_is_opt_in_and_switches_back_to_apple(self):
        store = self.root / 'handy.json'
        configure = ['python3', 'scripts/configure-handy', '--store', str(store)]
        trial = configure + ['--settings', 'handy/gemma-e4b-mlx.json']
        local = {
            'selected_model': 'cohere-local',
            'post_process_api_keys': {'openai': 'unrelated-key', 'custom': ''},
            'post_process_providers': [
                {'id': 'custom', 'base_url': 'http://localhost:11434/v1', 'api_format': 'anthropic'},
                {'id': 'apple_intelligence', 'base_url': 'apple-intelligence://local'},
            ],
        }
        store.write_text(json.dumps({'settings': local}))
        self.run_command(configure)
        apple = json.loads(store.read_text())['settings']
        self.assertNotIn('custom', apple['post_process_models'])
        self.assertEqual(apple['post_process_providers'], local['post_process_providers'])
        self.run_command(trial + ['--dry-run'])
        self.assertEqual(json.loads(store.read_text())['settings'], apple)

        self.run_command(trial)
        self.run_command(trial + ['--check'])
        self.assertIn('already up to date', self.run_command(trial))
        gemma = json.loads(store.read_text())['settings']
        self.assertEqual(gemma['post_process_provider_id'], 'custom')
        self.assertEqual(gemma['post_process_models']['custom'], 'gemma-4-e4b-it-mlx')
        custom, native = gemma['post_process_providers']
        self.assertEqual(native, local['post_process_providers'][1])
        self.assertEqual(custom['base_url'], 'http://127.0.0.1:1234/v1')
        self.assertEqual(custom['api_format'], 'openai')
        self.assertFalse(custom['supports_structured_output'])
        prompts = {item['id']: item['prompt'] for item in gemma['post_process_prompts']}
        cleanup = prompts[gemma['post_process_selected_prompt_id']]
        self.assertEqual(cleanup.count('${output}'), 1)
        self.assertIn('原文：${output}\n校对：', cleanup)
        self.assertEqual(gemma['post_process_api_keys'], local['post_process_api_keys'])
        self.assertEqual(gemma['selected_model'], local['selected_model'])
        self.assertEqual(gemma['bindings'], apple['bindings'])

        self.run_command(configure)
        self.run_command(configure + ['--check'])
        restored = json.loads(store.read_text())['settings']
        self.assertEqual(restored['post_process_provider_id'], 'apple_intelligence')
        self.assertEqual(restored['post_process_selected_prompt_id'], apple['post_process_selected_prompt_id'])
        self.assertEqual(restored['post_process_prompts'], gemma['post_process_prompts'])

    def test_handy_does_not_forward_a_saved_custom_key_to_a_different_server(self):
        store = self.root / 'handy.json'
        old = json.dumps({'settings': {
            'post_process_providers': [{'id': 'custom', 'base_url': 'https://example.invalid/v1'}],
            'post_process_api_keys': {'custom': 'saved-custom-secret'},
        }})
        store.write_text(old)
        error = self.run_command(['python3', 'scripts/configure-handy', '--store', str(store),
                                  '--settings', 'handy/gemma-e4b-mlx.json'], success=False)
        self.assertIn('API key', error)
        self.assertNotIn('saved-custom-secret', error)
        self.assertEqual(store.read_text(), old)

    def test_bootstrap_and_editor_share_java_policy(self):
        profile = self.root/'config/dotdotdot/machine.zsh'
        profile.parent.mkdir()
        # Legacy typeset-only preferences must also reach the resolver.
        profile.write_text('typeset -g DOTDOTDOT_JAVA_VERSION=17\n')
        output = self.run_command(['/bin/bash', '-c', 'source ./bootstrap.sh; java_runtime check'], success=False)
        self.assertIn('requests Java 17', output)
        profile.write_text('typeset -g DOTDOTDOT_JAVA_VERSION=25\n')
        output = self.run_command(['/bin/bash', '-c', 'source ./bootstrap.sh; java_runtime check'])
        self.assertIn('Project Java 25', output)
        self.assertIn('jdtls Java 25', output)


if __name__ == '__main__':
    unittest.main(verbosity=2)
