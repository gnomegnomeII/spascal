# SPascal language notes

Safe Pascal keeps Pascal's grammar and adds a small set of qualifiers and
statements. This page describes the ones that matter.

Copyright 2026 De gnomesky. Licensed under Apache 2.0.

Safe Pascal is Pascal plus a set of qualifiers and statements. Everything else
is ordinary Pascal: `if`, `while`, `for`, `repeat`, `case`, records, classes,
procedures, functions, sets. The compiler rewrites the extra bits and passes
the rest through. Generated code targets `{$mode delphi}` in Free Pascal.

## Ownership

`own T` in a `var` block or parameter list means the variable owns the block.
At scope exit the compiler emits `SafeFreeMem(Pointer(v)); v := nil;`.

```pascal
procedure Use;
var
  p: own PNode;
begin
  new(p);
  p^.Value := 1;
end;
```

`new(p)` becomes `p := SafeAlloc(SizeOf(p^), 'PNode', nil)`.
`new(p, pool)` allocates into `pool`.
`dispose(p)` becomes `SafeFreeMem` plus a `nil` assign.

`guard p := expr;` assigns and then calls `SafeCheck(Pointer(p))`.

`defer statement;` runs `statement` at scope exit, before owned pointers are
released. Useful for locks, file closes and log lines.

`using p do statement;` inserts `SafeCheck(Pointer(p))` before the statement.
It does not free; it validates.

`borrow T` marks a non-owning reference. The compiler emits a liveness check
at routine entry. `nonnull T` emits `SafeCheckNil`.

## Arenas

```pascal
var
  pool: arena;
begin
  arena pool do
  begin
    new(p, pool);
    ...
  end;  // end arena; frees every block in the pool
end.
```

`arena` variables declared globally are created at the start of the main body
and freed at program exit. Inside a routine they are created at entry and
freed at exit. `Enter` refuses nesting; use separate arenas for nested scopes.

## Options and definite assignment

`opt T` becomes `TOpt<T>`. `Some(v)` makes a present value, `None<T>` an empty
one. `Unwrap(v)` raises on empty; `UnwrapOr(v, default)` does not.

`uninit T` becomes `TInit<T>`. `InitSet(v)` returns a marked value;
`InitGet(v)` raises if the flag is clear.

Plain local variables are checked at compile time. If a local is never
assigned in the routine body, translation stops with an error. Owned, borrowed,
checked, arena and `uninit` variables are exempt because their runtime handles
cover them.

## Arrays and slices

`checked array[lo..hi] of T` becomes `TCheckedArray<T>`. The backing array is
created at scope entry. Every `arr[i]` is emitted as `arr.Items[i]` and goes
through a checked property.

`slice of T` becomes `TSlice<T>`. `arr[a..b]` becomes
`TSlice<T>.FromRange(arr, a, b)`. A slice owns a snapshot of that range and
rejects indexes outside it. Bounds errors raise instead of reading neighbours.
`checked array` indexes are emitted as `arr.Items[i]`.

## Strings

| Source type | Runtime type | Storage |
| --- | --- | --- |
| `shortstr` | `TShortStr` | fixed buffer, 31 chars, no heap |
| `fixedstr` | `TFixedStr` | fixed buffer, 255 chars, no heap |
| `cstring` | `TCString` | heap buffer plus a tracked token; freed at scope exit |
| `internstr` | `TInternedStr` | pool handle, equality by id |
| `utf8text` | `TUtf8Text` | managed string with UTF-8 validation |
| `strview` | `TStrView` | non-owning view; checks the owner token |

`ViewOf(cstring)` returns a view whose `Check` calls `SafeCheck` on the owner
token, so reading through a view after the owner is freed raises instead of
returning garbage.

## Variants and matching

```pascal
type
  TShape = variant
    Circle(r: Double);
    Rect(w, h: Double);
    Point;
  end;
```

Generates `TShape = class(TSumBase)` with one subclass per case, a constructor
per case, and a helper function named after each case.

```pascal
match shape with
| Circle(r) => WriteLn(r);
| Rect(w, h) => WriteLn(w, h);
| Point => WriteLn('none');
otherwise => WriteLn('?');
end;
```

Becomes a `case` on `.Tag`. Each arm calls `CheckSumTag` before binding fields,
so a mismatched tag raises. Bound names are rewritten to generated globals;
there is no capture of user variables.

## Errors

`fail(code, msg);` raises `ESpError` with `Code` set.

```pascal
catch
  ...
on E do
  ...
end;
```

Becomes `try ... except on E: ESpError do begin ... end; end;`.

For errors as values: `Success<T>(v)` and `Failure<T>(code, msg)` produce
`TResult<T>`. `ResultValue` raises on a failure; `ResultCode` and
`ResultMessage` inspect it without raising.

## Random numbers

`rng` becomes `TRng`, a deterministic xorshift generator. `MakeRng(seed)`
creates one; `SeedRng(g, seed)` reseeds it. `RandomInt(g, lo, hi)` is inclusive,
`RandomFloat(g)` returns `[0, 1)`, `RandomBool(g)` returns a Boolean.
`RandomPick(g, arr)` selects from a checked array and `Shuffle(g, arr)` does an
in-place Fisher-Yates shuffle. Same seed, same sequence.

## Concurrency

`shared T` becomes `TShared<T>`. Reads and writes go through `SharedGet(v)`
and `SharedSet(v, x)`; both take an internal lock. Direct use of a shared
variable is a translation error, so a read cannot quietly skip the lock.

`mutex` becomes `TGuardLock`, created at scope entry and freed at exit.

```
sync gate do
begin
  SharedSet(counter, SharedGet(counter) + 1);
end;
```

Becomes `gate.Enter; try ... finally gate.Leave; end;`.

`atomic` becomes `TAtomicInt`; `AtomicGet`, `AtomicInc` and `AtomicDec` operate
on it with interlocked instructions.

`thread` becomes `TSafeThread`. `spawn h := Proc;` starts `Proc` on `h`.
`join h;` waits and frees. At scope exit any thread still held is waited on
and freed, so a worker cannot be left running against dead locals.

## Unsafe FFI boundary

`unsafe T` becomes `TUnsafeRef<T>`. It holds a raw pointer and a tag. Assign
`.Ptr` and `.Tag` normally, then read or write through `UnsafeGet(v)` and
`UnsafePut(v, x)`.

```
unsafe 'foreign write through raw pointer' do
begin
  UnsafePut(raw, 12);
end;
```

Becomes `UnsafeEnter('...'); try ... finally UnsafeLeave; end;`. Using an
unsafe reference outside an unsafe block raises at runtime, and the compiler
rejects bare use of the variable. The reason string is kept in the runtime so
an audit can tell which boundary was crossed.

## Runtime calls available in generated code

`SafeAlloc`, `SafeFreeMem`, `SafeCheck`, `SafeCheckNil`, `SafeCheckRange`,
`CheckSumTag`, `Unwrap`, `UnwrapOr`, `InitSet`, `InitGet`, `Fail`,
`SafeCopy`, `SafeIndexOf`, `SafeSplit`, `SafeJoin`, `SharedGet`, `SharedSet`,
`AtomicGet`, `AtomicInc`, `AtomicDec`, `UnsafeGet`, `UnsafePut`, `UnsafeEnter`,
`UnsafeLeave`, `MakeRng`, `SeedRng`, `RandomInt`, `RandomFloat`, `RandomBool`,
`RandomPick`, `Shuffle`.

`SpSetLeakReport(True)` prints live allocations at shutdown.
`SpLiveCount` and `SpQuarantineCount` report registry sizes.
