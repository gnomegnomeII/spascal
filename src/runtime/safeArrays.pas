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

unit safeArrays;

{$mode delphi}{$H+}

interface

uses
  SysUtils, safeRT;

type
  TSlice<T> = record
  public
    Arr: TCheckedArray<T>;
    Lo: Integer;
    Hi: Integer;
    procedure Check;
    function Get(AIndex: Integer): T;
    procedure Put(AIndex: Integer; const AValue: T);
    function Length: Integer;
    function Sub(ALo, AHi: Integer): TSlice<T>;
  end;

function SliceOf<T>(AArr: TCheckedArray<T>; ALo, AHi: Integer): TSlice<T>;
function SliceOfRange<T>(AArr: TCheckedArray<T>; ALo, AHi: Integer): TSlice<T>;

implementation

procedure TSlice<T>.Check;
begin
  if Arr = nil then
    raise ESpNil.Create('slice has no backing array');
  if (Lo < Arr.Lo) or (Hi > Arr.Hi) or (Hi < Lo) then
    raise ESpBounds.CreateFmt('slice %d..%d outside %d..%d',
      [Lo, Hi, Arr.Lo, Arr.Hi]);
end;

function TSlice<T>.Get(AIndex: Integer): T;
begin
  Check;
  SafeCheckRange(AIndex, Lo, Hi);
  Result := Arr[AIndex];
end;

procedure TSlice<T>.Put(AIndex: Integer; const AValue: T);
begin
  Check;
  SafeCheckRange(AIndex, Lo, Hi);
  Arr[AIndex] := AValue;
end;

function TSlice<T>.Length: Integer;
begin
  Check;
  Result := Hi - Lo + 1;
end;

function TSlice<T>.Sub(ALo, AHi: Integer): TSlice<T>;
begin
  Check;
  SafeCheckRange(ALo, Lo, Hi);
  SafeCheckRange(AHi, Lo, Hi);
  if AHi < ALo then
    raise ESpBounds.Create('sub-slice upper bound below lower bound');
  Result.Arr := Arr;
  Result.Lo := ALo;
  Result.Hi := AHi;
end;

function SliceOf<T>(AArr: TCheckedArray<T>; ALo, AHi: Integer): TSlice<T>;
begin
  if AArr = nil then
    raise ESpNil.Create('SliceOf on nil array');
  SafeCheckRange(ALo, AArr.Lo, AArr.Hi);
  SafeCheckRange(AHi, AArr.Lo, AArr.Hi);
  if AHi < ALo then
    raise ESpBounds.Create('slice upper bound below lower bound');
  Result.Arr := AArr;
  Result.Lo := ALo;
  Result.Hi := AHi;
end;

function SliceOfRange<T>(AArr: TCheckedArray<T>; ALo, AHi: Integer): TSlice<T>;
begin
  Result := SliceOf<T>(AArr, ALo, AHi);
end;

end.
