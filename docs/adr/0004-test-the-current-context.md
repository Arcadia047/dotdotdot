# 0004. Run a focused test and repeat it from the editor

Accepted on 2026-12-16. Implemented on 2026-12-17 with [Overseer and the existing runner](../../nvim/lua/config/runner.lua).

## Decision

Provide a test action for Maven, Go, and Python projects. In a test file, prefer the test under the cursor, falling back to the file when individual selection is unavailable. In ordinary source, run the owning package or module's tests. Provide a separate way to repeat the last test after moving to the implementation.

The relevant scope depends on the action. A [name lookup](0002-look-up-code-across-the-worktree.md) can cross package boundaries. A test should start with the smallest relevant unit. Changing tickets must never silently replay a command in another ticket's checkout.

## Alternatives

- The existing [Run action](../../nvim/lua/config/runner.lua) can run a Maven test class, but it executes a Python file or invokes `go run .` in the corresponding languages. It cannot stand in for a test action.
- Running a whole suite on every edit adds unrelated work, especially in a monorepo.
- Requiring a command menu on every run adds an extra decision to the common edit and retest loop. A shell remains useful for unusual invocations.

## Implementation and checks

`Space t` uses [target selection by language](../../LANGUAGE_TOOLS.md#focused-tests).
`Space T` saves current project edits and repeats the last selected test
for this worktree. A normal run or build leaves that choice intact. Another
checkout starts with no remembered test. Overseer receives an argument list
so the shell cannot expand test patterns.

The [editor acceptance test](../../tests/neovim_workflow.py) exercises the keys
and project boundaries. Additional disposable fixtures checked these cases.

1. A Maven JUnit method passed on its own. The file and module commands each exposed the failing sibling.
2. A Go test and the remaining tests in its file passed. Running from source in the same nested package picked up a deliberately failing test from a different file.
3. A Python virtual environment ran both parameter cases of one pytest method. Selecting the file or module included the failing sibling. A standard-library fixture distinguished a test failure, zero collected tests and a missing pytest module in the output.

## Why reuse the runner

[vim-test](https://github.com/vim-test/vim-test#setup) supports nearest and last commands, but outside a test file it can repeat a previous test. That conflicts with the source-file rule above. [Neotest](https://github.com/nvim-neotest/neotest#installation) adds adapters and an explorer. The existing runner covers the requested targets and output without another plugin.
