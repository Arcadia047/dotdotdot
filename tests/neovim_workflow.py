#!/usr/bin/env python3
"""Opt-in workflow acceptance with real installed plugins/LSPs and a private PTY.

All fixtures and editor state are temporary. Never connects to a user's editor,
updates plugins, or changes the system clipboard.
"""
import fcntl
import json
import os
from pathlib import Path
import pty
import re
import select
import shutil
import struct
import subprocess
import tempfile
import termios
import threading
import time


REPO = Path(__file__).resolve().parents[1]


def main():
    shared = Path(os.environ.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))) / "nvim"
    assert (shared / "lazy/lazy.nvim").is_dir(), "Install the configured plugins first"
    with tempfile.TemporaryDirectory(prefix="dotdotdot-editor-") as directory:
        root = Path(directory)
        project = root / "project"
        project.mkdir()
        subprocess.run(["git", "init", "-q", str(project)], check=True)
        (project / ".gitignore").write_text("__pycache__/\nignored.txt\n")
        (project / "pyproject.toml").write_text('[tool.ruff.lint]\nselect = ["E", "F", "W", "I"]\n')
        (project / "newline.py").write_bytes(b'def ratio(a: int, b: int) -> float:\n    return a / b\n\nprint(ratio(3, 5))')
        (project / "helpers.py").write_text('def calculate_score(values: list[int]) -> int:\n    return sum(values)\n\nhidden_project_token = 42\n')
        main_text = 'from helpers import calculate_score\n\ncurrent_score = calculate_score([1, 2, 3])\nprint(current_score)\n'
        (project / "main.py").write_text(main_text)
        (project / "actions.py").write_text('import math\n\nprint(2 + 3)\n')
        (project / "imports.py").write_text('import sys\nimport os\n\nprint(sys.version, os.name)\n')
        (project / "undo.txt").write_text('original\n')
        (project / "file with spaces.txt").write_text('retained Trash routing fixture\n')
        (project / "page.html").write_text('<html lang="en"><body></body></html>\n')
        (project / "audit.json").write_text('{"score": 1,}\n')
        web = project / "web"
        web.mkdir()
        (web / "package.json").write_text('{"name":"editor-workflow-test","private":true}\n')
        (web / "tsconfig.json").write_text('{"compilerOptions":{"strict":true,"target":"ES2022"},"include":["*.ts"]}\n')
        (web / "helpers.ts").write_text('export function calculateScore(values: number[]): number { return values.reduce((sum, value) => sum + value, 0); }\n')
        (web / "main.ts").write_text('import { calculateScore } from "./helpers";\nconst currentScore = calculateScore([1, 2, 3]);\nconsole.log(currentScore);\n')
        (web / "style.css").write_text('h1 { color: blue; }\n')
        (web / "personal.ts").write_text('export const item={name:"demo"}\n')
        go = project / "go"
        go.mkdir()
        (go / "go.mod").write_text('module editor.workflow.test\n\ngo 1.24\n')
        (go / "main.go").write_text('package main\n\nfunc calculateTotal(values []int) int {\n total := 0\n for _, value := range values { total += value }\n return total\n}\n\nfunc main() { println(calculateTotal([]int{1, 2, 3})) }\n')
        (go / "lookup.go").write_text("""package main

type Source interface { Collect() string }
type Worker struct{}
func (w Worker) Collect() string { return "finished" }
func report(s Source) string { return s.Collect() }
func inspect() {
    w := Worker{}
    println(report(w))
    println(report(w))
}
""")
        (go / "other.go").write_text("package main\n\nfunc OtherHelper() {}\n")
        (root / "foreign.py").write_text('foreign_customer_token = 1\n')
        config = root / "config"
        config.mkdir()
        (config / "nvim").symlink_to(REPO / "nvim")
        data = root / "data/nvim"
        data.mkdir(parents=True)
        for name in ("lazy", "mason", "site"):
            assert (shared / name).is_dir(), f"Missing installed runtime: {name}"
            (data / name).symlink_to(shared / name)
        env = dict(os.environ, XDG_CONFIG_HOME=str(config), XDG_DATA_HOME=str(root / "data"),
                   XDG_STATE_HOME=str(root / "state"), XDG_CACHE_HOME=str(root / "cache"),
                   NVIM_LOG_FILE=str(root / "nvim.log"), TERM="xterm-256color",
                   DOTFILES_THEME_FORCE="dark",
                   GOCACHE=str(root / "go-cache"), GOPATH=str(root / "go-path"))
        for name in ("NVIM", "NVIM_LISTEN_ADDRESS", "NVIM_APPNAME"):
            env.pop(name, None)
        socket = root / "editor.sock"
        master, slave = pty.openpty()
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 45, 160, 0, 0))
        editor = subprocess.Popen(["nvim", "-n", "-i", "NONE", "--listen", str(socket), "newline.py"],
                                  cwd=project, env=env, stdin=slave, stdout=slave, stderr=slave)
        os.close(slave)
        stopping = threading.Event()
        output = bytearray()

        def drain():
            while not stopping.is_set():
                try:
                    if select.select([master], [], [], .1)[0]:
                        chunk = os.read(master, 65536)
                        output.extend(chunk)
                        if b"\x1b]11;?" in chunk:
                            os.write(master, b"\x1b]11;rgb:1919/1717/2424\x1b\\")
                except OSError:
                    break

        threading.Thread(target=drain, daemon=True).start()

        def rpc(body):
            expression = 'luaeval(' + json.dumps('vim.json.encode((function() ' + body + ' end)())') + ')'
            result = subprocess.run(["nvim", "--server", str(socket), "--remote-expr", expression],
                                    env=env, capture_output=True, text=True, timeout=8)
            assert result.returncode == 0, result.stderr + result.stdout
            return json.loads(result.stdout)

        def eventually(check, description, timeout=15):
            deadline = time.monotonic() + timeout
            while time.monotonic() < deadline:
                if check():
                    return
                time.sleep(.1)
            raise AssertionError(description)

        def keys(text):
            rpc('vim.api.nvim_input(' + json.dumps(text) + '); return true')
            time.sleep(.3)

        def edit(name):
            keys('<Esc>')
            rpc('vim.cmd.stopinsert(); vim.cmd.edit({args={' + json.dumps(name) + '},bang=true}); return true')

        def items():
            return rpc('local a={};for _,x in ipairs(require("blink.cmp").get_items()) do a[#a+1]={label=x.label,source=x.source_id} end;return a')

        def picker_text():
            return "\n".join(rpc('return vim.api.nvim_buf_get_lines(0,0,-1,false)'))

        def open_picker(shortcut, query=""):
            keys(shortcut)
            eventually(lambda: rpc('return vim.bo.filetype=="fzf" and vim.fn.mode()=="t"'),
                       f"Picker failed to open for {shortcut!r}")
            if query:
                keys(query)

        def shows_removal():
            return rpc('''
                for _, win in ipairs(vim.api.nvim_list_wins()) do
                    if vim.api.nvim_win_get_config(win).relative ~= "" then
                        local buf = vim.api.nvim_win_get_buf(win)
                        if vim.tbl_contains(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "-import math") then
                            return true
                        end
                    end
                end
                return false
            ''')

        try:
            eventually(lambda: socket.exists(), "Editor socket did not start")
            rpc('vim.opt.clipboard=""; _G.workflow_notifications={}; vim.notify=function(m,l) table.insert(_G.workflow_notifications,{message=m,level=l}) end; return true')
            eventually(lambda: rpc('return #vim.lsp.get_clients({bufnr=0})') == 2, "Python LSPs did not attach")
            eventually(lambda: rpc('return #vim.diagnostic.get(0)') > 0, "Missing newline diagnostic")
            keys(' cA')
            eventually(lambda: rpc('return vim.bo.modified'), "Space-cA failed to fix a valid missing newline")
            assert not rpc('return vim.tbl_filter(function(n)return n.level==vim.log.levels.ERROR end,_G.workflow_notifications)'), rpc('return _G.workflow_notifications')
            print("PASS native fix-all handles real Ruff diagnostics", flush=True)

            edit('undo.txt')
            rpc('vim.api.nvim_buf_set_lines(0,0,-1,false,{"branch A"});vim.cmd("let &undolevels=&undolevels");return true')
            rpc('vim.cmd.undo();vim.api.nvim_buf_set_lines(0,0,-1,false,{"branch B"});return true')
            source = rpc('return vim.api.nvim_get_current_buf()')
            keys(' uu')
            assert rpc('return vim.bo.filetype') == 'nvim-undotree', 'Bundled undo tree did not open'
            for key, branch in [('k', 'branch A'), ('j', 'branch B')]:
                keys(key)
                eventually(lambda: rpc(f'return vim.api.nvim_buf_get_lines({source},0,1,false)[1]') == branch,
                           f"Could not recover {branch} from the undo tree")
            keys(' uu')
            assert rpc('return vim.api.nvim_get_current_line() == "branch B" and vim.bo.swapfile')
            keys(':UndotreeToggle<CR>')
            keys('q')
            assert rpc('return vim.api.nvim_get_current_buf()') == source
            open_picker(':FzfLua undotree<CR>')
            keys('<Esc>')
            eventually(lambda: rpc('return vim.bo.filetype~="fzf"'), "Undo preview did not close")
            assert rpc('return vim.api.nvim_get_current_line()') == 'branch B'
            print("PASS native undo tree selects both branches and preserves swap recovery", flush=True)

            edit('file with spaces.txt')
            (project / 'backend' / 'inner').mkdir(parents=True)
            files = rpc('return vim.tbl_map(function(b) return b.bufnr end, vim.fn.getbufinfo({buflisted=1}))')
            keys(' e')
            eventually(lambda: rpc('return vim.bo.filetype=="directory" and vim.fn.getline(".")=="file with spaces.txt"'),
                       "Directory did not reveal the file")
            for child in ('backend', 'inner'):
                keys(f'/^{child}<CR><CR>')
                assert rpc('return vim.api.nvim_buf_get_name(0)').rstrip('/').endswith('/' + child)
                assert rpc('return vim.fn.getline(1)') == '../'
                assert rpc('return vim.tbl_map(function(b) return b.bufnr end, vim.fn.getbufinfo({buflisted=1}))') == files
            keys('R')
            assert rpc('return vim.fn.getline(1,"$")') == ['../']
            assert not rpc('return vim.bo.buflisted')
            keys('gg<CR>')
            assert rpc('return vim.fn.getline(".")') == 'inner/'
            keys('-')
            assert rpc('return vim.fn.getline(".")') == 'backend/'
            keys(' e')
            assert rpc('return vim.fn.expand("%:t")') == 'file with spaces.txt'
            keys(' e')
            # Exercise confirmation and argv without launching Finder or deleting files.
            rpc('''
                _G.saved_system, _G.saved_confirm = vim.system, vim.fn.confirm
                vim.fn.confirm = function(_, _, default) return _G.answer or default end
                vim.system = function(argv, ...)
                    if argv[1] ~= "/usr/bin/trash" then return _G.saved_system(argv, ...) end
                    _G.trash_argv = argv
                    return {wait = function() return {code=0} end}
                end
                return true
            ''')
            keys('d')
            assert rpc('return _G.trash_argv == nil'), 'Default confirmation should cancel'
            rpc('_G.answer=1;return true')
            keys('d')
            assert rpc('return _G.trash_argv') == ['/usr/bin/trash', str((project / 'file with spaces.txt').resolve())]
            assert (project / 'file with spaces.txt').read_text() == 'retained Trash routing fixture\n'
            rpc('vim.system, vim.fn.confirm = _G.saved_system, _G.saved_confirm;return true')
            keys(' e')
            assert rpc('return vim.fn.expand("%:t")') == 'file with spaces.txt'
            keys('-')
            assert rpc('return vim.bo.filetype') == 'directory'
            keys('<CR>')
            assert rpc('return vim.fn.expand("%:t")') == 'file with spaces.txt'
            print("PASS directory navigation, Trash confirmation and paths with spaces", flush=True)

            edit('helpers.py')
            edit('main.py')
            keys('Gohidden_pro')
            eventually(lambda: any(x['label'] == 'hidden_project_token' for x in items()), "Hidden project buffer missing from completion")
            assert all(x['source'] == 'buffer' for x in items()), items()
            keys('<Esc>')
            rpc('vim.cmd.vsplit(' + json.dumps(str(root / "foreign.py")) + ');vim.cmd("wincmd p");return true')
            keys('ccforeign_c')
            time.sleep(.5)
            assert not any(x['label'] == 'foreign_customer_token' for x in items()), items()
            keys('<Esc>')
            rpc('vim.cmd("wincmd p");vim.api.nvim_buf_set_lines(0,0,1,false,{"foreign_customer_token = 2"});vim.cmd.close();return true')
            keys('cccurrent_score.')
            eventually(lambda: any(x['source'] == 'lsp' for x in items()), "Useful member completion disappeared")
            assert all(x['source'] == 'lsp' for x in items()), items()
            keys('<Esc>')
            keys('cccal')
            keys('<C-Space>')
            eventually(lambda: any(x['source'] == 'lsp' for x in items()), "Explicit LSP completion unavailable")
            labels = [x['label'] for x in items()]
            assert labels.count('calculate_score') == 1, items()
            print("PASS project-scoped automatic names, members, and explicit LSP completion", flush=True)

            edit('page.html')
            eventually(lambda: rpc('return #vim.lsp.get_clients({bufnr=0,name="html"})') == 1, "Native command-function HTML server skipped")
            keys('Go<lt>section>')
            eventually(lambda: '<section></section>' in rpc('return vim.api.nvim_get_current_line()'),
                       "Tag completion did not load for the first HTML file")
            keys('<Esc>')
            rpc('vim.api.nvim_buf_set_lines(0,0,-1,false,{""});return true')
            keys('ihtml5')
            assert not any(x['source'] == 'snippets' for x in items()), items()
            keys('<C-x><C-s>')
            eventually(lambda: any(x['source'] == 'snippets' for x in items()), "Explicit snippet completion unavailable")
            keys('<Tab>')
            keys('<CR>')
            eventually(lambda: rpc('return vim.snippet.active({direction=1})'), "HTML snippet did not expand")
            keys('eng')
            assert not rpc('return require("blink.cmp").is_menu_visible()'), "Automatic completion interrupted placeholder editing"
            keys('<Tab>')
            assert rpc('return vim.api.nvim_win_get_cursor(0)[1]') == 6, "Tab did not advance to title placeholder"
            keys('<Esc>')
            rpc('vim.snippet.stop();return true')
            print("PASS manual snippets and uninterrupted placeholder navigation", flush=True)

            edit('audit.json')
            eventually(lambda: rpc('return #vim.lsp.get_clients({bufnr=0,name="jsonls"})') == 1, "Native command-function JSON server skipped")
            eventually(lambda: rpc('return #vim.diagnostic.get(0)') > 0, "JSON diagnostics missing")
            keys(']d')
            eventually(lambda: rpc('''
                if vim.bo.filetype ~= "json" then return false end
                for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
                    if vim.api.nvim_win_get_config(win).relative ~= "" then
                        local text = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false)
                        return table.concat(text, " "):find(vim.diagnostic.get(0)[1].message, 1, true) ~= nil
                    end
                end
                return false
            '''),
                       "The native diagnostic jump failed to show a float without stealing focus")
            print("PASS HTML tags, JSON diagnostics and native jumps with a float", flush=True)

            edit('review.sql')
            eventually(lambda: rpc('return #vim.lsp.get_clients({bufnr=0,name="sqls"})') == 1, "Missing offline SQL service")
            keys('iSEL')
            keys('<C-Space>')
            eventually(lambda: any(x['label'].upper() == 'SELECT' for x in items()), "No offline SQL keyword in Blink")
            keys('<Esc>')
            keys(' rr')
            assert rpc('return vim.bo.modified and vim.fn.filereadable("review.sql")==0'), "Run saved the scratch query"
            print("PASS offline SQL completion and scratch query preservation", flush=True)

            edit('actions.py')
            eventually(lambda: rpc('return #vim.diagnostic.get(0)') > 0, "Unused import diagnostic missing")
            # Recreate an incompatible query without modifying installed files.
            rpc('_G.original_select=vim.ui.select;vim.treesitter.query.set("diff","highlights","(fixture_missing_diff_node) @diff.delta");return true')
            open_picker(' ca', 'fix all')
            eventually(shows_removal, "Missing diff for the Ruff code action")
            keys('<Esc>')
            assert rpc('return vim.ui.select==_G.original_select and not vim.bo.modified'), "Cancel leaked picker state or applied a fix"
            keys('ggV')
            open_picker(' ca', 'unused')
            eventually(shows_removal, "Missing diff for a visual range")
            keys('<CR>')
            eventually(lambda: rpc('return vim.ui.select==_G.original_select and vim.bo.modified and vim.fn.getline(1)~="import math"'),
                       "Visual code action did not apply or restore native selection")
            keys('u')
            rpc('vim.treesitter.query.set("diff","highlights",nil);return true')
            eventually(lambda: rpc('return vim.fn.getline(1)=="import math" and #vim.diagnostic.get(0)>0'), "Undo did not restore the diagnostic")
            keys(' cA')
            eventually(lambda: rpc('return vim.api.nvim_buf_get_lines(0,0,1,false)[1]~="import math"'), "Fix-all did not remove unused import")
            print("PASS preview and safe fixes on a real Ruff action", flush=True)

            edit('imports.py')
            eventually(lambda: rpc('return #vim.diagnostic.get(0)') > 0, "Unsorted import diagnostic missing")
            keys(' co')
            # Native selection remains available if multiple servers offer actions.
            if rpc('return vim.fn.mode()') == 'c':
                keys('1<CR>')
            eventually(lambda: rpc('return vim.api.nvim_buf_get_lines(0,0,1,false)[1]=="import os"'), "Organize imports failed")
            print("PASS native organize-import handling", flush=True)

            edit('main.py')
            rpc('vim.api.nvim_buf_set_lines(0,0,-1,false,vim.json.decode(' + json.dumps(json.dumps(main_text.splitlines())) + '));vim.api.nvim_win_set_cursor(0,{3,18});return true')
            keys('gd')
            eventually(lambda: rpc('return vim.api.nvim_buf_get_name(0):match("helpers.py$")~=nil'), "Definition jump failed")
            keys(' cr')
            eventually(lambda: rpc('return vim.fn.mode()=="c"'), "Rename input missing")
            keys('<C-u>project_total<CR>')
            eventually(lambda: rpc('return vim.api.nvim_get_current_line():find("project_total",1,true)~=nil'), "Rename did not edit helper")
            keys('<C-o>')
            eventually(lambda: rpc('return vim.api.nvim_get_current_line():find("project_total",1,true)~=nil'), "Cross-file rename did not edit caller")
            keys(' rr')
            eventually(lambda: rpc('for _,t in ipairs(require("overseer").list_tasks()) do if t.name=="Run main.py" then return t.status=="SUCCESS" end end;return false'), "Running a cross-file refactor used unsaved project edits")
            assert 'def project_total' in (project / 'helpers.py').read_text()
            assert (root / 'foreign.py').read_text() == 'foreign_customer_token = 1\n'
            assert rpc('return vim.bo[vim.fn.bufnr(' + json.dumps(str(root / 'foreign.py')) + ')].modified'), "Run saved unrelated project edits"
            print("PASS cross-file rename saves the current project before run", flush=True)
            assert rpc('for _,t in ipairs(require("overseer").list_tasks()) do if t.name=="Run main.py" then t:subscribe("on_complete",function(_,status) vim.g.repeated_status=status end);return true end end;return false')
            keys(' rl')
            eventually(lambda: rpc('return vim.g.repeated_status=="SUCCESS"'), "Space rl did not repeat the finished task")
            print("PASS repeat finished task in current checkout", flush=True)

            edit('web/style.css')
            eventually(lambda: rpc('return #vim.lsp.get_clients({bufnr=0,name="cssls"})') == 1, "Native CSS launcher skipped")
            edit('web/main.ts')
            eventually(lambda: rpc('return #vim.lsp.get_clients({bufnr=0,name="vtsls"})') == 1, "TypeScript server did not attach")
            keys('Gocal')
            eventually(lambda: any(x['label'] == 'calculateScore' for x in items()), "TypeScript project names missing")
            assert all(x['source'] == 'buffer' for x in items()), items()
            keys('<C-Space>')
            eventually(lambda: any(x['source'] == 'lsp' and x['label'] == 'calculateScore' for x in items()), "Explicit TypeScript function completion missing")
            rpc('local b=require("blink.cmp");for i,x in ipairs(b.get_items()) do if x.label=="calculateScore" then b.accept({index=i});break end end;return true')
            eventually(lambda: rpc('return vim.api.nvim_get_current_line()=="calculateScore"'), "TypeScript completion inserted unwanted arguments")
            assert not rpc('return vim.snippet.active({direction=1})'), "TypeScript completion unexpectedly started a snippet"
            keys('<Esc>')
            keys('cccurrentScore.')
            eventually(lambda: any(x['source'] == 'lsp' and x['label'] == 'toFixed' for x in items()), "TypeScript member completion missing")
            keys('<Esc>')
            keys('cccalculateScore(')
            eventually(lambda: rpc('for _,w in ipairs(vim.api.nvim_list_wins()) do if vim.api.nvim_win_get_config(w).relative~="" then local b=vim.api.nvim_win_get_buf(w);if table.concat(vim.api.nvim_buf_get_lines(b,0,-1,false)," "):find("calculateScore",1,true) then return true end end end;return false'), "Automatic signature help missing")
            keys('<Esc>')
            print("PASS CSS launcher, quiet TypeScript names, member completion, and signature help", flush=True)

            edit('web/personal.ts')
            keys(':w<CR>')
            assert (web / "personal.ts").read_text() == 'export const item={name:"demo"}\n'
            keys(' cf')
            eventually(lambda: rpc('return vim.api.nvim_get_current_line()') == "export const item = {name: 'demo'};",
                       "Space-cf did not use personal Prettier defaults")
            print("PASS unconfigured TypeScript saves unchanged and Space-cf applies personal defaults", flush=True)

            edit('go/main.go')
            eventually(lambda: rpc('return #vim.lsp.get_clients({bufnr=0,name="gopls"})') == 1, "Go server did not attach")
            keys('Gocal')
            eventually(lambda: any(x['label'] == 'calculateTotal' for x in items()), "Go project names missing")
            assert all(x['source'] == 'buffer' for x in items()), items()
            keys('<Tab>')
            keys('<CR>')
            assert rpc('return vim.api.nvim_get_current_line()') == 'calculateTotal', "Go name completion inserted an unwanted call"
            keys('<Esc>')
            keys('dd')
            keys(' cf')
            eventually(lambda: rpc('return vim.api.nvim_buf_get_lines(0,3,4,false)[1]:match("^\\t")~=nil'), "Go formatter failed")
            keys(' rr')
            eventually(lambda: rpc('for _,t in ipairs(require("overseer").list_tasks()) do if t.name=="Run Go package" then return t.status=="SUCCESS" end end;return false'), "Go package failed to run", timeout=45)
            print("PASS Go names, formatting, and package execution", flush=True)

            go_source = ['package main', 'import "os"', 'func main(){fmt.Println("demo")}']
            rpc('vim.api.nvim_buf_set_lines(0,0,-1,false,vim.json.decode(' + json.dumps(json.dumps(go_source)) + '));return true')
            keys(':w<CR>')
            assert (go / "main.go").read_text().splitlines() == go_source, "go.mod triggered formatting"
            keys(' cf')
            eventually(lambda: rpc('return vim.api.nvim_buf_get_lines(0,-2,-1,false)[1]:match("main%(%) {")~=nil'), "gofmt failed")
            def go_buffer():
                return '\n'.join(rpc('return vim.api.nvim_buf_get_lines(0,0,-1,false)'))
            assert 'import "os"' in go_buffer() and '"fmt"' not in go_buffer(), "Formatting also changed imports"
            keys(' co')
            eventually(lambda: 'import "fmt"' in go_buffer() and '"os"' not in go_buffer(), "gopls did not organize imports")
            print("PASS ordinary Go save, gofmt, and explicit gopls imports are independent", flush=True)

            edit("go/lookup.go")
            eventually(lambda: rpc('return #vim.lsp.get_clients({bufnr=0,name="gopls"})') == 1, "No gopls for navigation")
            keys('6gg0w')
            open_picker('gr')
            eventually(lambda: "2/2" in picker_text() and picker_text().count("println(report") == 2,
                       "References should include both calls and exclude the declaration")
            keys('<Esc>')
            keys('3gg0fCgI')
            eventually(lambda: rpc('return vim.fn.line(".")==5 and vim.bo.filetype=="go"'), "Implementation jump failed")
            keys('9gg0fwgy')
            eventually(lambda: rpc('return vim.fn.line(".")==4 and vim.bo.filetype=="go"'), "Type definition jump failed")
            open_picker(' cs', 'inspect')
            keys('<CR>')
            eventually(lambda: rpc('return vim.fn.line(".")==7 and vim.bo.filetype=="go"'), "Document symbol jump failed")
            open_picker(' cS', 'OtherHelper')
            eventually(lambda: "OtherHelper" in picker_text().partition("\n")[2], "Live workspace symbol missing")
            keys('<CR>')
            eventually(lambda: rpc('return vim.fn.expand("%:t")=="other.go" and vim.fn.line(".")==3'), "Workspace symbol jump failed")
            print("PASS references, implementation, type definition, document and live workspace symbols", flush=True)

            (project / ".hidden-file.txt").write_text("hidden\n")
            (project / "träcked space.txt").write_text("tracked\n")
            subprocess.run(["git", "-C", str(project), "add", "--", "träcked space.txt"], check=True)
            open_picker('  ', '.hidden-file.txt')
            keys('<CR>')
            eventually(lambda: rpc('return vim.fn.expand("%:t")==".hidden-file.txt"'), "Hidden file missing")
            open_picker(' fg')
            eventually(lambda: "träcked space.txt" in picker_text() and "1/1" in picker_text(), "Git picker should only show tracked files")
            keys('<CR>')
            eventually(lambda: rpc('return vim.fn.expand("%:t")=="träcked space.txt"'), "Git path was escaped")
            original_win, original_buf = rpc('return {vim.api.nvim_get_current_win(),vim.api.nvim_get_current_buf()}')
            open_picker(' fb', '.hidden-file.txt')
            keys('<C-x>')
            eventually(lambda: rpc('return vim.fn.expand("%:t")==".hidden-file.txt"'), "Ctrl-X did not open the selected buffer")
            assert rpc(f'return vim.api.nvim_win_get_buf({original_win})=={original_buf} and vim.api.nvim_get_current_win()~={original_win}'), "Ctrl-X replaced the original window"
            keys(':close<CR>')
            open_picker('  ', 'helpers')
            keys('<C-q>')
            eventually(lambda: rpc('return vim.bo.filetype=="qf"'), "Ctrl-Q did not open quickfix")
            names = rpc('return vim.tbl_map(function(i) return vim.fn.fnamemodify(vim.fn.bufname(i.bufnr),":t") end, vim.fn.getqflist())')
            assert sorted(names) == ["helpers.py", "helpers.ts"], names
            keys(':cclose<CR>')
            rpc('vim.v.oldfiles={' + json.dumps(str(project / "helpers.py")) + '};return true')
            for shortcut, query in [(' fc', 'FzfLua'), (' fh', 'quickfix'), (' fk', 'Find Files'), (' fr', 'helpers.py')]:
                open_picker(shortcut, query)
                eventually(lambda: query.lower() in picker_text().partition("\n")[2].lower(), f"Missing {query} result")
                keys('<Esc>')
            print("PASS files, Git paths, buffer splits, commands, help, keymaps and recent files", flush=True)

            # The text in the other 40 hits is a decoy for the path filter.
            needle = 'cache.ttl = "a[b]"'
            target = project / "services/billing/src/main/resources/project folder/production/configs/settings.txt"
            target.parent.mkdir(parents=True)
            target.write_text(f"before\nstart {needle}\nafter\n{needle} {needle}\n")
            (project / "reporting.txt").write_text((needle + " billing\n") * 40 + 'cacheXttl = "ab"\n')
            (project / "ignored.txt").write_text(needle + "\n")
            (web / "start.txt").write_text("start\n")
            edit("web/start.txt")
            rpc('vim.cmd("lcd web");return true')

            keys(' /')
            eventually(lambda: "Filter Paths" in picker_text(), "Worktree grep did not open")
            keys(needle + "x")
            keys('<C-h><C-l>')
            eventually(lambda: "2/2" in picker_text() and "×40" in picker_text() and "×3" in picker_text(),
                       "Expected two file rows and occurrence counts, including two hits on one line")
            keys('<C-g>')
            eventually(lambda: "Search Literal Text" in picker_text(), "Path filter did not open")
            keys('billing')
            eventually(lambda: re.search(r"\b1/2\b.*settings\.txt: ×3", picker_text(), re.S),
                       "Expected only the billing path with its filename and count still visible")
            keys('<C-g>')
            eventually(lambda: needle in picker_text().splitlines()[0] and "2/2" in picker_text(),
                       "Text query was not restored after filtering")
            keys('<C-g>billing')
            keys('<CR>')
            eventually(lambda: rpc('return {vim.api.nvim_buf_get_name(0),vim.fn.line("."),vim.fn.col(".")}') == [str(target.resolve()), 2, 7],
                       "Filtered result did not open the matching line in the long path")
            keys('nn')
            assert rpc('return {vim.fn.line("."),vim.fn.col(".")}') == [4, len(needle) + 2]
            open_picker(' /', needle)
            keys('<C-g>billing')
            keys('<C-o>')
            eventually(lambda: '2/2' in picker_text() and 'Matches' not in picker_text(),
                       'Ctrl-O did not isolate both matching lines of the selected file')
            keys('<C-n><CR>')
            eventually(lambda: rpc('return vim.fn.line(".")') == 4, 'Could not jump to the second matching line')
            open_picker(' /', 'start ' + needle)
            eventually(lambda: '1/1' in picker_text() and 'settings.txt: ×1' in picker_text(),
                       'Literal lookup did not narrow to the expected file')
            keys('<CR>')
            eventually(lambda: rpc('return {vim.fn.line("."),vim.fn.col(".")}') == [2, 1],
                       'Enter without a path filter did not open the first occurrence')
            print("PASS per-file literal counts, path filtering, match navigation and line selection", flush=True)

            rpc('vim.cmd("lcd ..");return true')
            (project / "Cache.java").write_text("class Cache {}\n")
            (project / "Cache.ts").write_text("class Cache {}\n")
            keys(' /')
            eventually(lambda: "Filter Paths" in picker_text(), "Worktree grep did not reopen")
            keys('Cache')
            eventually(lambda: "2/2" in picker_text(), "Expected Java and TypeScript hits")
            keys('<C-g>')
            eventually(lambda: "Search Literal Text" in picker_text(), "Path filter did not reopen")
            keys('.java$')
            eventually(lambda: re.search(r"\b1/2\b.*Cache\.java: ×1", picker_text(), re.S),
                       "Path suffix did not select the Java file")
            keys('<Esc>')
            keys(':FzfLua live_grep<CR>')
            eventually(lambda: rpc('return vim.bo.filetype=="fzf"'), "Regular live grep did not open")
            keys("Cache -- *.java")
            eventually(lambda: re.search(r"\b1/1\b.*Cache\.java:1:", picker_text(), re.S),
                       "Regular live grep lost its Java glob filter")
            keys('<Esc>')
            print("PASS FzfLua live_grep still accepts filename globs", flush=True)

            ticket = root / "ticket B"
            subprocess.run(["git", "init", "-q", str(ticket)], check=True)
            subprocess.run(["python3", "-m", "venv", "--without-pip", ticket / ".venv"], check=True)
            (ticket / "pyproject.toml").touch()
            (ticket / "source.py").write_text('value = "before"\n')
            (ticket / "test_scope.py").write_text("""import unittest
from pathlib import Path
from source import value

class Scope(unittest.TestCase):
    def test_selected(self):
        Path("result").write_text(value)

    def test_sibling(self):
        Path("wrong").touch()
        self.fail("sibling selected")
""")
            edit(str(ticket / "test_scope.py"))
            keys("6G")
            keys(" t")
            result = ticket / "result"
            eventually(lambda: result.exists() and result.read_text() == "before", "Test under cursor did not run")
            edit(str(ticket / "source.py"))
            keys(" rr")
            eventually(lambda: rpc('for _,t in ipairs(require("overseer").list_tasks()) do if t.name=="Run source.py" then return t.status=="SUCCESS" end end;return false'), "Intervening run failed")
            rpc('vim.api.nvim_set_current_line([[value = "after"]]);return true')
            keys(" T")
            eventually(lambda: result.read_text() == "after", "Space T did not save edits and repeat the test")
            assert not (ticket / "wrong").exists(), "Ran a sibling test"
            edit(str(project / "main.py"))
            result.write_text("untouched")
            keys(" T")
            assert result.read_text() == "untouched", "Repeated a different ticket's test"
            print("PASS focused Python test, saving, rerun after a normal run, and ticket isolation", flush=True)

            def target(path, line):
                edit(str(path))
                rpc(f'vim.api.nvim_win_set_cursor(0,{{{line},0}});return true')
                return rpc('local spec=assert(require("config.testing").plan(0));return spec')

            suite = go / "lookup_test.go"
            suite.write_text('package main\nimport "testing"\nfunc TestOne(t *testing.T) {}\nfunc TestTwo(t *testing.T) {}\n')
            assert target(suite, 3)["args"] == ["test", "-run", "^TestOne$", "."]
            assert target(suite, 1)["args"] == ["test", "-run", "^(TestOne|TestTwo)$", "."]
            package = target(go / "lookup.go", 3)
            assert package["args"] == ["test", "."] and Path(package["cwd"]).samefile(go)
            module = ticket / "module"
            module.mkdir()
            (module / "pom.xml").write_text("<project/>")
            (ticket / "mvnw").touch(mode=0o755)
            case = module / "ProbeTest.java"
            case.write_text('class ProbeTest {\n @org.junit.Test void check() {}\n void helper() {}\n}\n')
            method = target(case, 2)
            assert method["args"] == ["-Dtest=ProbeTest#check", "test"], method
            assert Path(method["cmd"]).samefile(ticket / "mvnw") and Path(method["cwd"]).samefile(module)
            assert target(case, 3)["args"] == ["-Dtest=ProbeTest", "test"]
            (module / "Probe.java").write_text("class Probe {}")
            assert target(module / "Probe.java", 1)["args"] == ["test"]
            print("PASS Go and Maven method, file and package or module targets", flush=True)
            print("All Neovim workflow acceptance checks passed.", flush=True)
        except Exception:
            terminal = re.sub(r'\x1b\[[0-?]*[ -/]*[@-~]|\x1b\([^a-zA-Z]*[a-zA-Z]', '', output[-14000:].decode(errors="replace"))
            print("EDITOR OUTPUT:", terminal[-4000:], flush=True)
            raise
        finally:
            if editor.poll() is None:
                subprocess.run(["nvim", "--server", str(socket), "--remote-send", "<CR><Esc>:qa!<CR>"],
                               env=env, capture_output=True, timeout=5)
                try:
                    editor.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    editor.terminate()
                    editor.wait(timeout=5)
            stopping.set()
            os.close(master)


if __name__ == '__main__':
    main()
