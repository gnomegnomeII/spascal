// Copyright 2026 De gnomesky
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

program selftest;

{$mode delphi}{$H+}

uses
  SysUtils, safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency,
  safeFFI, safeRandom, spCollections, spText, spMath, spMaps, spCli, spEvents;

type
  PInt = ^Integer;

var
  failures: Integer = 0;

type
  TTestSink = class
  public
    Seen: Integer;
    procedure Handle(const AName, APayload: string);
  end;

procedure TTestSink.Handle(const AName, APayload: string);
begin
  Inc(Seen);
end;

procedure Check(ACond: Boolean; const AName: string);
begin
  if ACond then
    WriteLn('ok   ', AName)
  else
  begin
    WriteLn('FAIL ', AName);
    Inc(failures);
  end;
end;

procedure CheckRaises(AMethod: TProcedure; const AName: string);
begin
  try
    AMethod();
    Check(False, AName);
  except
    on E: Exception do
      Check(True, AName);
  end;
end;

procedure BadFree;
var
  p: PInt;
begin
  p := SafeAlloc(SizeOf(Integer), 'PInt', nil);
  SafeFreeMem(p);
  SafeFreeMem(p);
end;

procedure BadCheck;
var
  p: PInt;
begin
  p := SafeAlloc(SizeOf(Integer), 'PInt', nil);
  SafeFreeMem(p);
  SafeCheck(p);
end;

procedure BadBounds;
var
  a: TCheckedArray<Integer>;
begin
  a := TCheckedArray<Integer>.Create(0, 2);
  try
    a.Items[5] := 1;
  finally
    a.Free;
  end;
end;

procedure BadUnwrap;
var
  o: TOpt<Integer>;
begin
  o := None<Integer>;
  Unwrap<Integer>(o);
end;

procedure BadSlice;
var
  a: TCheckedArray<Integer>;
  s: TSlice<Integer>;
begin
  a := TCheckedArray<Integer>.Create(0, 2);
  try
    s := TSlice<Integer>.FromRange(a, 1, 9);
  finally
    a.Free;
  end;
end;

procedure RunArena;
var
  a: TArena;
  p: Pointer;
begin
  a := TArena.Create('test');
  try
    a.Enter;
    p := a.Alloc(32, 'block');
    Check(p <> nil, 'arena alloc');
    a.Leave;
    Check(SpLiveCount = 0, 'arena releases on leave');
  finally
    a.Free;
  end;
end;

procedure RunStrings;
var
  s: TShortStr;
  cs: TCString;
  v: TStrView;
  a: TCheckedArray<string>;
  n: Integer;
begin
  s.Text := 'abcdef';
  Check(s.Length = 6, 'short string length');
  Check(s.CharAt(2) = 'b', 'short string indexed char');
  cs := TCString.Create('hello');
  try
    v := ViewOf(cs);
    Check(v.Text = 'hello', 'string view text');
  finally
    cs.Free;
  end;
  n := SafeSplit('a,b,c', ',', a);
  try
    Check(n = 3, 'safe split count');
    Check(SafeJoin(a, n, '-') = 'a-b-c', 'safe join');
  finally
    a.Free;
  end;
end;

procedure RunCollections;
var
  st: TSafeStack<Integer>;
begin
  st := TSafeStack<Integer>.Create(2);
  try
    st.Push(1);
    st.Push(2);
    Check(st.Pop = 2, 'stack lifo');
    Check(st.Count = 1, 'stack count');
  finally
    st.Free;
  end;
end;

procedure RunErrors;
var
  r: TResult<Integer>;
begin
  r := Success<Integer>(5);
  Check(ResultValue<Integer>(r) = 5, 'result value');
  r := Failure<Integer>(9, 'nope');
  Check(ResultCode<Integer>(r) = 9, 'result error code');
end;

procedure RunConcurrency;
var
  a: TAtomicInt;
  s: TShared<Integer>;
begin
  a.SetValue(0);
  Check(AtomicInc(a) = 1, 'atomic increment');
  Check(AtomicGet(a) = 1, 'atomic read');
  s := TShared<Integer>.Create;
  try
    SharedSetInt(s, 5);
    Check(SharedGetInt(s) = 5, 'shared value');
  finally
    s.Free;
  end;
end;

procedure RunFFI;
var
  x: Integer;
  r: TUnsafeRef<Integer>;
begin
  x := 11;
  r.Ptr := @x;
  r.Tag := 'local';
  UnsafeEnter('test boundary');
  try
    Check(UnsafeGet<Integer>(r) = 11, 'unsafe get');
    UnsafePut<Integer>(r, 12);
    Check(x = 12, 'unsafe put');
  finally
    UnsafeLeave;
  end;
end;

procedure RunRandom;
var
  g: TRng;
  a, b: Integer;
  arr: TCheckedArray<Integer>;
  i: Integer;
begin
  g := MakeRng(42);
  a := RandomInt(g, 1, 6);
  Check((a >= 1) and (a <= 6), 'random int in range');
  g := MakeRng(42);
  b := RandomInt(g, 1, 6);
  Check(a = b, 'random is deterministic');
  Check((RandomFloat(g) >= 0) and (RandomFloat(g) < 1), 'random float range');
  arr := TCheckedArray<Integer>.Create(0, 4);
  try
    for i := 0 to 4 do arr.Items[i] := i;
    Shuffle<Integer>(g, arr);
    Check(RandomPick<Integer>(g, arr) >= 0, 'random pick from array');
  finally
    arr.Free;
  end;
end;

procedure RunMathAndMaps;
var
  m: TStringMap<Integer>;
  v: Integer;
begin
  Check(ClampInt(9, 0, 5) = 5, 'clamp');
  Check(SafeDiv(9, 3) = 3, 'safe div');
  Check(GcdInt(12, 18) = 6, 'gcd');
  Check(IsPrime(17), 'prime test');
  m := TStringMap<Integer>.Create;
  try
    m.Put('a', 10);
    Check(m.Get('a') = 10, 'map get');
    Check(m.TryGet('b', v) = False, 'map missing key');
    Check(m.Count = 1, 'map count');
  finally
    m.Free;
  end;
end;

procedure RunCliAndEvents;
var
  cli: TCli;
  args: array of string;
  bus: TEventBus;
  sink: TTestSink;
begin
  SetLength(args, 4);
  args[0] := '--name';
  args[1] := 'ollie';
  args[2] := '--verbose';
  args[3] := 'file.sfp';
  cli := TCli.Create('demo', 'demo app');
  try
    cli.DefineValueOption('name');
    cli.Parse(args);
    Check(cli.Option('name', '') = 'ollie', 'cli option');
    Check(cli.HasFlag('verbose'), 'cli flag');
    Check(cli.Arg(0) = 'file.sfp', 'cli positional');
  finally
    cli.Free;
  end;
  bus := TEventBus.Create;
  sink := TTestSink.Create;
  try
    bus.Subscribe('tick', sink.Handle);
    bus.Publish('tick', 'now');
    Check(sink.Seen = 1, 'event delivered');
    Check(bus.SubscriberCount = 1, 'event subscriber count');
  finally
    sink.Free;
    bus.Free;
  end;
end;

begin
  SpSetLeakReport(True);
  CheckRaises(@BadFree, 'double free detected');
  CheckRaises(@BadCheck, 'use after free detected');
  CheckRaises(@BadBounds, 'array bounds detected');
  CheckRaises(@BadUnwrap, 'empty option detected');
  CheckRaises(@BadSlice, 'slice bounds detected');
  RunArena;
  RunStrings;
  RunCollections;
  RunErrors;
  RunConcurrency;
  RunFFI;
  RunRandom;
  RunMathAndMaps;
  RunCliAndEvents;
  Check(SpLiveCount = 0, 'no leaked tracked allocations');
  WriteLn('failures: ', failures);
  if failures > 0 then
    Halt(1);
end.
