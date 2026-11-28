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
  safeFFI, spCollections, spText;

type
  PInt = ^Integer;

var
  failures: Integer = 0;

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
    a[5] := 1;
  finally
    a.Free;
  end;
end;

procedure BadUnwrap;
var
  o: TOpt<Integer>;
begin
  o := None<Integer>;
  Unwrap(o);
end;

procedure BadSlice;
var
  a: TCheckedArray<Integer>;
  s: TSlice<Integer>;
begin
  a := TCheckedArray<Integer>.Create(0, 2);
  try
    s := SliceOf<Integer>(a, 1, 9);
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
  Check(ResultValue(r) = 5, 'result value');
  r := Failure<Integer>(9, 'nope');
  Check(ResultCode(r) = 9, 'result error code');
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
    SharedSet(s, 5);
    Check(SharedGet(s) = 5, 'shared value');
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
    Check(UnsafeGet(r) = 11, 'unsafe get');
    UnsafePut(r, 12);
    Check(x = 12, 'unsafe put');
  finally
    UnsafeLeave;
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
  Check(SpLiveCount = 0, 'no leaked tracked allocations');
  WriteLn('failures: ', failures);
  if failures > 0 then
    Halt(1);
end.
