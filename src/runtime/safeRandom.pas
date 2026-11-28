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

unit safeRandom;

{$mode delphi}{$H+}

interface

uses
  SysUtils, safeRT, safeErrors, safeArrays;

type
  TRng = record
  public
    State: LongWord;
    procedure Seed(AValue: LongWord);
    function Next: LongWord;
    function NextInt(ALo, AHi: Integer): Integer;
    function NextFloat: Double;
    function NextBool: Boolean;
  end;

function MakeRng(ASeed: LongWord): TRng;
function SeedRng(var ARng: TRng; AValue: LongWord): TRng;
function RandomInt(var ARng: TRng; ALo, AHi: Integer): Integer;
function RandomFloat(var ARng: TRng): Double;
function RandomBool(var ARng: TRng): Boolean;
function RandomPick<T>(var ARng: TRng; const A: TCheckedArray<T>): T;
procedure Shuffle<T>(var ARng: TRng; var A: TCheckedArray<T>);

implementation

procedure TRng.Seed(AValue: LongWord);
begin
  if AValue = 0 then
    AValue := 2463534242;
  State := AValue;
end;

function TRng.Next: LongWord;
var
  x: LongWord;
begin
  x := State;
  if x = 0 then
    x := 2463534242;
  x := x xor (x shl 13);
  x := x xor (x shr 17);
  x := x xor (x shl 5);
  State := x;
  Result := x;
end;

function TRng.NextInt(ALo, AHi: Integer): Integer;
var
  span: LongWord;
begin
  if AHi < ALo then
    Fail(50, 'random range has upper bound below lower bound');
  span := LongWord(AHi - ALo + 1);
  Result := ALo + Integer(Next mod span);
end;

function TRng.NextFloat: Double;
begin
  Result := Next / 4294967296.0;
end;

function TRng.NextBool: Boolean;
begin
  Result := (Next and 1) = 1;
end;

function MakeRng(ASeed: LongWord): TRng;
begin
  Result.State := 0;
  Result.Seed(ASeed);
end;

function SeedRng(var ARng: TRng; AValue: LongWord): TRng;
begin
  ARng.Seed(AValue);
  Result := ARng;
end;

function RandomInt(var ARng: TRng; ALo, AHi: Integer): Integer;
begin
  Result := ARng.NextInt(ALo, AHi);
end;

function RandomFloat(var ARng: TRng): Double;
begin
  Result := ARng.NextFloat;
end;

function RandomBool(var ARng: TRng): Boolean;
begin
  Result := ARng.NextBool;
end;

function RandomPick<T>(var ARng: TRng; const A: TCheckedArray<T>): T;
begin
  if A = nil then
    raise ESpNil.Create('RandomPick on nil array');
  Result := A.Items[ARng.NextInt(A.Lo, A.Hi)];
end;

procedure Shuffle<T>(var ARng: TRng; var A: TCheckedArray<T>);
var
  i, j: Integer;
  tmp: T;
begin
  if A = nil then
    raise ESpNil.Create('Shuffle on nil array');
  for i := A.Hi downto A.Lo + 1 do
  begin
    j := ARng.NextInt(A.Lo, i);
    tmp := A.Items[i];
    A.Items[i] := A.Items[j];
    A.Items[j] := tmp;
  end;
end;

end.
