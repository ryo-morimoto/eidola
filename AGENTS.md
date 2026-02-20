# Codex Agent Guide

## Project Overview

Tachikoma is a MoonBit-first decentralized multi-agent infrastructure where agents persist on the network and diverge by experience.

## Development Workflow

### 1) Local setup

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
export PATH="$HOME/.moon/bin:$PATH"
moon version
moon update
```

### 2) Daily commands

```bash
just           # check + test
just fmt       # format code
just check     # type check (deny warnings)
just test      # run tests
just test-update  # update snapshots
just run       # run main package
just info      # regenerate .mbti interfaces
```

### 3) Pre-merge gate

```bash
just release-check
```

Note: `native` target checks require a system C compiler (`gcc` or `clang`).

## MoonBit Practices

- Use `moon.pkg` (DSL), not `moon.pkg.json`.
- Keep `moon check --deny-warn` green at all times.
- Use `inspect(...)` + `moon test --update` for snapshot-style testing.
- Use `nobreak` for functional loop exit values.
- Prefer `moon ide` and `moon doc` over text grep for refactors and API discovery.

```bash
moon ide peek-def Symbol::name
moon ide find-references Symbol
moon ide rename old_name new_name
moon doc "@pkg"
```
