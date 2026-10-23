# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repository is

fish is a shell written entirely in Rust (edition 2024, MSRV 1.85). The root `fish` package builds three binaries — `fish`, `fish_indent`, and `fish_key_reader` — from `src/`; `crates/` contains supporting libraries (wide-string, printf, gettext/Fluent localization, `xtask`). User-facing fish script (`share/config.fish`, `share/functions/`, `share/completions/`) is embedded into the binary with rust-embed; on Unix debug builds rust-embed reads from disk, so edits under `share/` take effect without a rebuild.

`doc_internal/rust-devel.md` and `doc_internal/fish-riir-plan.md` describe the historical C++→Rust port (FFI, Corrosion, `fish-rust`). No C++ remains and those instructions are stale — do not follow them.

## Build and run

```sh
cargo build                      # target/debug/{fish,fish_indent,fish_key_reader}
target/debug/fish
cargo build --no-default-features   # skip embedded man pages and localization
```

Default features are `embed-manpages` and `localize-messages`. `msgfmt` (gettext) is optional: if missing, the build warns and localization is disabled. `PCRE2` is downloaded automatically if not installed.

The CMake build is what CI uses and is still supported (it invokes cargo):

```sh
mkdir build && cd build && cmake .. && cmake --build .
# easier: `make`, `make test`, `make install` from the repo root
```

## Tests

```sh
cargo test --workspace                 # Rust unit tests
cargo test --lib <substring>           # a single unit test
tests/test_driver.py target/debug      # all system tests (littlecheck + pexpect)
tests/test_driver.py target/debug tests/checks/abbr.fish       # one littlecheck test
tests/test_driver.py target/debug tests/pexpects/read.py       # one pexpect test
```

The system-test driver requires the three binaries to be built and needs Python 3, `pexpect`, and a C compiler (it compiles `tests/fish_test_helper.c`). Individual tests declare dependencies with `#REQUIRES:`; `tmux-*` checks and many others need `tmux`, `diff`, `git`, or `less`. The driver creates an isolated temporary `$HOME`, sets XDG dirs, and installs `tests/test_functions` and `tests/interactive.config` there, so tests must not assume the real environment.

- Rust unit tests are inline `mod tests { ... }` blocks next to the implementation.
- `tests/checks/*.fish` use littlecheck: the script starts with `#RUN: %fish %s` and expected output lives in `# CHECK:` / `# CHECKERR:` comments; `#REQUIRES:` guards external dependencies. Prefer adding these for non-interactive behavior.
- `tests/pexpects/*.py` drive a real terminal for interactive behavior.
- `tests/checks/check-all-fish-files.fish` and `check-completions.fish` validate all shipped fish scripts/completions and are useful sanity checks after editing `share/`.

## Linting and formatting

```sh
cargo xtask check                  # canonical pre-submit: build, clippy, fmt, l10n, unit + system tests
PATH="$PWD/target/debug:$PATH" cargo xtask format --all          # rewrite
PATH="$PWD/target/debug:$PATH" cargo xtask format --all --check  # CI check
PATH="$PWD/target/debug:$PATH" cargo xtask format src/foo.rs share/functions/foo.fish
```

`cargo xtask check` runs `build_tools/check.sh`; set `FISH_CHECK_LINT=false` to skip linting. It enforces clippy with `-D warnings` across the default, `--no-default-features`, and `--all-features` configurations, rustfmt, shellcheck (if installed), cargo-deny license checks (if installed), gettext/Fluent consistency, docs, and the full test suite.

`xtask format` runs rustfmt, `fish_indent` (must be on `PATH`; build it first), `ruff`, and the built-in Fluent formatter. `fish_indent` formats fish scripts with 4-space indents; line length is 100 except for `share/{completions,functions}`.

## Documentation and localization

```sh
cargo xtask html-docs              # -> target/fish-docs/html
cargo xtask man-pages
```

User docs are reStructuredText in `doc_src/`; builtin and function docs are in `doc_src/cmds/`. Localization lives in `localization/po` (gettext) and `localization/fluent` (Fluent):

```sh
cargo xtask gettext check|update|new <ll_CC>
cargo xtask fluent format|check|show-missing
cargo xtask shellcheck
```

New Rust messages should use the Fluent `localize!("message-id" = "English { $var }", var = ...)` macro; older code uses `wgettext!`/`wgettext_fmt!`. In fish scripts, messages must be quoted inside a command substitution: `echo (_ "message")`. `localization/fluent/en.po` is generated — never edit it manually.

## Architecture

**Evaluation pipeline.** Source text is tokenized in `src/tokenizer.rs`, parsed into the AST in `src/ast.rs` via `src/parse_tree.rs` (`parse_source`, `ParsedSource`). `src/parser.rs` owns evaluation state (environment stack, blocks/scopes, execution depth, cancel state) and drives `src/parse_execution.rs`, which walks statements, performs expansions (`src/expand.rs`, `src/wildcard.rs`, `src/complete.rs`), and creates jobs. `src/exec.rs` runs those jobs — builtins, functions, or external commands — relying on `src/proc.rs`, `src/job_group.rs`, `src/fork_exec/`, `src/io.rs`, and `src/redirection.rs` for processes, job control, file descriptors, and pipelines. `src/operation_context.rs` bundles the parser/environment/cancellation context passed to expansion, highlighting, and completion.

**Interactive shell.** `src/reader/` is the line editor: `reader.rs` (main loop), `input.rs`, `history_search.rs`, `word_motion.rs`, and `iothreads.rs` for async background highlighting/completion. Terminal escape-sequence decoding and key bindings are in `src/input/`; rendering of completions in `src/pager.rs`; syntax highlighting in `src/highlight/`; abbreviations in `src/abbrs.rs`. The reader feeds the same `Parser` used for scripts.

**Environment and history.** `src/env/` implements the scoped variable stack (local, function, global, universal), exports, path variables, and config/data directory resolution (`env/config_paths.rs`). `src/env_dispatch.rs` reacts to variable changes (bindings, colors, terminal settings); universal variables are persisted by the env implementation, with cross-process change notification in `src/universal_notifier/`. `src/history/` stores history in fish's YAML-like append-only format with file locking and a vacuum/rewrite path.

**Builtins and autoloading.** Each builtin is `src/builtins/<name>.rs` and is dispatched from `builtin_run` in `src/builtins/shared/misc.rs`. Fish functions and completions are autoloaded from `fish_function_path`/`fish_complete_path` by `src/autoload.rs`; `src/function.rs` stores definitions, and `src/complete.rs` loads/uses completion scripts. Most shipped functions/completions live under `share/`, so user-visible behavior often belongs there rather than in Rust.

**Startup.** `src/bin/fish.rs:main` initializes signals/threads/locales, builds `ConfigPaths` and the root environment, evaluates the embedded `config.fish` plus `conf.d` snippets, then either runs `-c` commands, a script file, or enters `reader_read` for interactive use. `fish_indent` and `fish_key_reader` have separate binaries that reuse the library.

Background work is coordinated through `src/threads/`, `src/topic_monitor.rs`, and `src/fd_monitor.rs`; much of the core (`Rc`, `RefCell`) is deliberately single-threaded.

## Conventions and gotchas

- Shell data uses fish's UTF-32 strings: `WString`/`&wstr` from `crates/widestring` (imported by `src/prelude.rs`), with `L!("literal")` or the `widestrs` attribute. Do not use `String`/`&str` for arguments, paths, or variable values — fish must represent non-UTF-8 bytes losslessly.
- Library/builtin code must not print directly: `print_stdout` and `print_stderr` are denied by clippy outside tests. Use `fprintf!`, `eprintf!`, `err_fmt!`, or write through `IoStreams`.
- Do not call `libc::setlocale` directly (disallowed by `clippy.toml`); use the wrappers in `src/locale.rs`. Import `nix::unistd::Pid` as `NullablePid` (enforced by CI).
- The version reported by `fish --version` is generated by `build_tools/git_version_gen.sh` from git describe; don't bump it by hand.
- Commit history is linear and recipe-style: each commit should pass checks, and fixups should be rewritten into the relevant commit rather than appended. Add `Fixes #<issue>` when a commit closes an issue.
- Upstream policy (`CONTRIBUTING.rst`) does not accept AI-generated contributions. Do not prepare or submit pull requests, issues, or comments to fish-shell on the user's behalf without their explicit decision to do so.
