# SPascal (Safe Pascal)

SPascal, or Safe Pascal, is a high-level programming language. It is a superset
of Pascal with safety: the same syntax you already know, plus ownership,
arenas, checked arrays, slices, options, variants, pattern matching and locked
concurrency.

The compiler is written in Pascal. The runtime is written in Pascal. What it
emits is plain Pascal that Free Pascal compiles. I wanted a language that
keeps Pascal's head-clear syntax and stops the usual ways of shooting yourself
in the foot.

Copyright 2026 De gnomesky. Apache License 2.0 — see `LICENSE`.

## What is here

```
safepascal/
  LICENSE
  README.md
  src/
    compiler/   lexer, symbols, ADT table, translator, driver
    runtime/    allocator, strings, arrays, errors, concurrency, FFI
  lib/std/      collections, text, math, maps, files, logging
  lib/framework/ command line, event bus and application shell
  examples/     one directory per example
  tests/        runtime self-test and translation checks
  tools/        build and test scripts
  docs/         language and build notes
  bin/          build output
```

## Install

Windows: `installers\install.bat`. macOS: `bash installers/install.sh`.
Both install Free Pascal if needed, build the tools, add `bin` to PATH and
install the VS Code extension. Details in `installers/README.md`.

## IDE

`bin/spide` is a full-screen editor written in Pascal. It colours SPascal
source, builds with F5, runs with F6 and jumps to the first error line after a
failed build. F1 lists every key.

## VS Code

`vscode/` holds an extension with syntax colouring, completion, hover notes and
compiler diagnostics for `.sfp` files. Copy that folder to your extensions
directory, or build a `.vsix` with `vsce`. See `vscode/README.md`.

## Build

Needs Free Pascal 3.2 or newer (`fpc` on PATH).

```
powershell -File tools/build.ps1
```

or on a shell with bash:

```
bash tools/build.sh
```

Then:

```
bin/safepascal examples/06_adt/adt.sfp -o out.pas -c
```

`-c` calls `fpc` on the generated file with the runtime unit path set.

## The short version

```pascal
program demo;
uses SysUtils;
type
  PNode = ^TNode;
  TNode = record Value: Integer; end;
var
  pool: arena;
  node: own PNode;
begin
  arena pool do
  begin
    new(node, pool);
    node^.Value := 7;
    using node do WriteLn(node^.Value);
  end;
end.
```

`own` frees at scope exit. `arena` frees everything allocated into it at
`end arena`. `borrow` and `nonnull` check the pointer at routine entry.
`checked array` and `slice` reject out-of-range indexes instead of corrupting
neighbours. `opt` and `uninit` make missing values loud. `variant` plus
`match` gives sum types with checked patterns. `catch` plus `fail` gives
typed errors. `defer` runs a statement at scope exit. `shared`, `mutex`,
`sync`, `atomic`, `thread`, `spawn` and `join` give data-race-free concurrency.
`unsafe` marks the raw-pointer boundary explicitly. `rng` gives deterministic
random numbers. The libraries and frameworks are described in
`docs/LIBRARIES.md`.

Full wording in `docs/LANGUAGE.md`. Build notes in `docs/BUILD.md`.

## Why the runtime exists

`SafeFreeMem` quarantines freed blocks instead of returning them to the
allocator immediately. A stale pointer still points at a header with a dead
magic value, so `SafeCheck` catches use-after-free instead of reading whatever
the allocator handed out next. Live allocations are tracked in a registry;
double frees raise. At shutdown the registry reports leaks when reporting is
on. Nothing here moves garbage collection into the program — allocation is
still explicit, the accounting is not.
