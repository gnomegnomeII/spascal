# Build notes

Copyright 2026 De gnomesky. Licensed under Apache 2.0.

## Units and order

The runtime units have no compiler dependency:

1. `src/runtime/safeRT.pas`
2. `src/runtime/safeStrings.pas`
3. `src/runtime/safeArrays.pas`
4. `src/runtime/safeErrors.pas`
5. `src/runtime/safeConcurrency.pas`
6. `src/runtime/safeFFI.pas`
7. `src/runtime/safeRandom.pas`

Library units:

8. `lib/std/spCollections.pas`
9. `lib/std/spText.pas`
10. `lib/std/spMath.pas`
11. `lib/std/spMaps.pas`
12. `lib/std/spFiles.pas`
13. `lib/std/spLogging.pas`
14. `lib/framework/spCli.pas`
15. `lib/framework/spEvents.pas`
16. `lib/framework/spApp.pas`

The compiler and IDE:

17. `src/compiler/spLexer.pas`
18. `src/compiler/spSymbols.pas`
19. `src/compiler/spAdt.pas`
20. `src/compiler/spTranslate.pas`
21. `src/compiler/safepascal.pas`
22. `src/ide/spide.pas`

`tools/build.ps1` and `tools/build.sh` compile them in that order with
`-Mdelphi -Sh`, unit output to `bin/`, executable output to `bin/`.

## Generated files

`safepascal in.sfp -o out.pas` writes standard Pascal. It always emits
`{$mode delphi}{$H+}` because the runtime uses generics and advanced records.

`uses` is rewritten to include `safeRT`, `safeStrings`, `safeArrays`,
`safeErrors`, `SysUtils` and `Classes`. Duplicate runtime unit names in the
source are dropped.

`-c` runs `fpc -Mdelphi -Fu<runtime> out.pas` using the runtime directory next
to the compiler executable. If the binary lives elsewhere, compile by hand
with `-Fu` pointing at `src/runtime`.

## Tests

`tools/run_tests.ps1` translates every example and checks for a marker in the
output. `tests/selftest.pas` exercises the runtime: double free, use-after-free,
bounds, empty option, bad slice, arena teardown, strings, collections and
results. Compile and run it with:

```
fpc -Mdelphi -Fusrc/runtime -Fulib/std -FEbin -FUbin tests/selftest.pas
bin/selftest
```

## Known boundaries

- Generated variant helpers and binding variables are placed before the main
  `begin`. The compiler finds the first `begin` line and inserts there.
- Pattern bindings become generated globals with unique names, so arms cannot
  capture locals by name; they bind from the variant fields.
- `match` takes a variable name, not an arbitrary expression. Assign the
  expression to a variable first.
- `arena.Enter` does not nest. Use a second arena for an inner scope.
- `SafeCheck` assumes the pointer came from `SafeAlloc` or is nil. A random
  address passed to it is not a pointer the runtime can validate.
- Definite-assignment checking looks for `name :=`, `for name :=`, `Inc(name)`
  and `Dec(name)`. Assignments through `var` parameters are not recognised.
