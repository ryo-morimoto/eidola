# MoonBit Project Guide

This repository uses MoonBit v0.8-style workflows.

## Quick Commands

```bash
just           # check + test
just fmt       # format code
just check     # type check
just test      # run tests
just test-update  # update snapshot tests
just run       # run main
just info      # generate .mbti interface files
```

## Conventions

- Use `moon.pkg` (DSL), not `moon.pkg.json`
- Use `moon ide` for code navigation and rename
- Keep `moon check --deny-warn` green
- Use `inspect(...)` and `moon test --update` for snapshots
- Use `nobreak` for functional `for` loop exits

## Recommended Refactor Commands

```bash
moon ide peek-def Symbol::name
moon ide find-references Symbol
moon ide rename old_name new_name
```

## Pre-release

```bash
just release-check
```
