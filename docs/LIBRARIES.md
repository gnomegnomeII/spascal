<!--
Copyright 2026 De gnomesky
Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
-->

# Libraries and frameworks

All of it is Pascal, built by `tools/build.ps1` or `tools/build.sh` alongside
the compiler. Units under `lib/std` are small tools. Units under
`lib/framework` are skeletons you subclass or wire together.

## Runtime additions

`safeRandom` holds the generator. `TRng` is a record with deterministic
xorshift state. `MakeRng(seed)` seeds it; `SeedRng` reseeds. `RandomInt` takes
an inclusive range, `RandomFloat` returns `[0, 1)`, `RandomBool` flips a coin.
`RandomPick` selects from a checked array and `Shuffle` does Fisher-Yates over
one. The SPascal type name is `rng`, so `g: rng;` emits `g: TRng;`.

## lib/std

| Unit | What is in it |
| --- | --- |
| `spCollections` | `TSafeStack<T>`, `TSafeQueue<T>` over checked arrays |
| `spText` | `SafeCopy`, `SafeIndexOf`, `SafeSplit`, `SafeJoin` |
| `spMath` | `ClampInt`, `SafeDiv`, `SafeMod`, `GcdInt`, `PowInt`, `SqrtFloor`, `IsPrime`, `RandInt`, checked parsing |
| `spMaps` | `TStringMap<T>` with `Put`, `Get`, `TryGet`, `Keys` |
| `spFiles` | `ReadAllText`, `WriteAllText`, `AppendText`, `FileSizeChecked`, `SafeFileName`, `ListFiles` |
| `spLogging` | `TLogger` with levels, thread-safe append and optional console output |

Failures use `ESpError` with numeric codes. Nothing here returns a half-read
file or an unchecked index.

## lib/framework

`spCli` is a command-line parser: `TCli.Parse` reads `--name value`,
`--name=value`, `--flag` and positional arguments. `Option`, `OptionInt`,
`OptionFloat`, `HasFlag` and `Arg` read them back. `Help` returns the banner.

`spEvents` is an observer bus. `TEventBus.Subscribe` registers a method,
`Publish` calls subscribers with a name and payload, `Unsubscribe` removes
one. Subscribers are snapshotted under a lock before dispatch, so a handler
can unsubscribe itself without breaking the loop.

`spApp` ties those together. Descend from `TApp`, override `Run`, call
`SetInfo` in the constructor, then call `RunApp(TMyApp, Args)`. It parses
arguments, handles `--help`, logs errors and returns a process exit code.
`ESpError.Code` becomes the exit code.

## Example using RNG

See `examples/10_random/random.sfp`:

```pascal
var
  gen: rng;
  deck: checked array[0..4] of Integer;
begin
  gen := MakeRng(1337);
  Shuffle(gen, deck);
  WriteLn(RandomInt(gen, 1, 6));
end.
```
