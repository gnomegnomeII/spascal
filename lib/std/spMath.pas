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

unit spMath;

{$mode delphi}{$H+}

interface

uses
  SysUtils, safeErrors;

function ClampInt(AValue, ALo, AHi: Integer): Integer;
function SafeDiv(ANumerator, ADenominator: Integer): Integer;
function SafeMod(ANumerator, ADenominator: Integer): Integer;
function GcdInt(A, B: Integer): Integer;
function PowInt(ABase, AExponent: Integer): Int64;
function SqrtFloor(ANumber: Int64): Int64;
function IsPrime(ANumber: Integer): Boolean;
function RandInt(var AState: LongWord; ALo, AHi: Integer): Integer;
function ParseIntChecked(const AText: string; out AValue: Integer): Boolean;
function ParseFloatChecked(const AText: string; out AValue: Double): Boolean;

implementation

function ClampInt(AValue, ALo, AHi: Integer): Integer;
begin
  if ALo > AHi then
    Fail(40, 'clamp lower bound above upper bound');
  if AValue < ALo then
    Result := ALo
  else if AValue > AHi then
    Result := AHi
  else
    Result := AValue;
end;

function SafeDiv(ANumerator, ADenominator: Integer): Integer;
begin
  if ADenominator = 0 then
    Fail(41, 'division by zero');
  Result := ANumerator div ADenominator;
end;

function SafeMod(ANumerator, ADenominator: Integer): Integer;
begin
  if ADenominator = 0 then
    Fail(42, 'modulo by zero');
  Result := ANumerator mod ADenominator;
end;

function GcdInt(A, B: Integer): Integer;
var
  t: Integer;
begin
  if A < 0 then A := -A;
  if B < 0 then B := -B;
  while B <> 0 do
  begin
    t := B;
    B := A mod B;
    A := t;
  end;
  Result := A;
end;

function PowInt(ABase, AExponent: Integer): Int64;
var
  i: Integer;
begin
  if AExponent < 0 then
    Fail(43, 'negative exponent for integer power');
  Result := 1;
  for i := 1 to AExponent do
  begin
    Result := Result * ABase;
    if (Result > High(Int64) div 2) or (Result < Low(Int64) div 2) then
      Fail(44, 'integer power overflow');
  end;
end;

function SqrtFloor(ANumber: Int64): Int64;
var
  lo, hi, mid: Int64;
begin
  if ANumber < 0 then
    Fail(45, 'square root of negative number');
  if ANumber < 2 then
  begin
    Result := ANumber;
    Exit;
  end;
  lo := 1;
  hi := ANumber div 2 + 1;
  while lo + 1 < hi do
  begin
    mid := (lo + hi) div 2;
    if mid * mid <= ANumber then
      lo := mid
    else
      hi := mid;
  end;
  Result := lo;
end;

function IsPrime(ANumber: Integer): Boolean;
var
  i, stop: Integer;
begin
  if ANumber < 2 then
  begin
    Result := False;
    Exit;
  end;
  if ANumber = 2 then
  begin
    Result := True;
    Exit;
  end;
  if ANumber mod 2 = 0 then
  begin
    Result := False;
    Exit;
  end;
  stop := SqrtFloor(ANumber);
  i := 3;
  while i <= stop do
  begin
    if ANumber mod i = 0 then
    begin
      Result := False;
      Exit;
    end;
    Inc(i, 2);
  end;
  Result := True;
end;

function RandInt(var AState: LongWord; ALo, AHi: Integer): Integer;
var
  x: LongWord;
  span: LongWord;
begin
  if AHi < ALo then
    Fail(46, 'random upper bound below lower bound');
  x := AState;
  if x = 0 then x := 2463534242;
  x := x xor (x shl 13);
  x := x xor (x shr 17);
  x := x xor (x shl 5);
  AState := x;
  span := LongWord(AHi - ALo + 1);
  Result := ALo + Integer(x mod span);
end;

function ParseIntChecked(const AText: string; out AValue: Integer): Boolean;
begin
  Result := TryStrToInt(Trim(AText), AValue);
end;

function ParseFloatChecked(const AText: string; out AValue: Double): Boolean;
begin
  Result := TryStrToFloat(Trim(AText), AValue);
end;

end.
