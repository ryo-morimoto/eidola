# MoonBit v0.8 Practice Research (2026-02-20)

## Scope

- Official MoonBit release and documentation (v0.8 era behavior)
- mizchi's MoonBit workflow assets
- Practical defaults for this repository (Phase 0/1 development)

## What Changed in v0.8 (Important for this repo)

1. `moon.pkg` is the recommended package config format.
   - `moon.pkg.json` is deprecated.
2. `nobreak` replaces loop `else` for functional loop exits.
3. `declare` keyword replaces `#declaration_only` and supports spec-first flow.
4. `moon install` behavior changed.
   - Dependency sync is handled by `moon check` / `moon build`.
   - `moon install` is for installing executable packages.
5. `moon ide` tooling was strengthened (`hover`, `rename`), making semantic refactors practical.

## v0.8 Practices We Should Follow

- Keep config split clear:
  - Module-level deps and metadata in `moon.mod.json`
  - Package-level imports/options in `moon.pkg`
- Keep warnings strict during CI/local checks:
  - `moon check --deny-warn`
- Use snapshot tests by default for behavior-oriented validation:
  - `inspect(...)`
  - `moon test --update` for snapshot refresh
- Prefer semantic tooling over plain text search for large refactors:
  - `moon ide peek-def`
  - `moon ide find-references`
  - `moon ide rename`

## mizchi Workflow Findings

From `mizchi/moonbit-template` and `mizchi/moonbit-practice`:

- Standard command surface is consolidated into `just`.
- CI matrix on `js` and `native` backends is used as baseline quality gate.
- Pre-commit checks run `moon fmt` and `moon check --deny-warn`.
- Optional linter (`starlint`) is installable via `moon install`.
- Agent/AI-oriented development encourages `moon ide` + `moon doc` first.

## How It Is Applied in This Repository

- Added bootstrap MoonBit module and package skeleton:
  - `moon.mod.json`
  - `src/moon.pkg`
  - `src/main/moon.pkg`
- Added workflow files inspired by mizchi template:
  - `justfile`
  - `.pre-commit-config.yaml`
  - `.github/workflows/ci.yml`
  - `AGENTS.md`

## Sources

- https://www.moonbitlang.com/blog/moonbit-0-8-0-release
- https://www.moonbitlang.com/download/
- https://docs.moonbitlang.com/en/stable/toolchain/moon/module.html
- https://docs.moonbitlang.com/en/stable/toolchain/moon/package.html
- https://github.com/mizchi/moonbit-template
- https://github.com/mizchi/moonbit-practice
- https://zenn.dev/mizchi/articles/introduce-moonbit
