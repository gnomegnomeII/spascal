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
  TSlice<T> = class
  private
    FData: array of T;
    FLo: Integer;
    FHi: Integer;
  public
    constructor Create(ALo, AHi: Integer);
    destructor Destroy; override;
    procedure Check;
    function Get(AIndex: Integer): T;
    procedure Put(AIndex: Integer; AValue: T);
    function Length: Integer;
    function Lo: Integer;
    function Hi: Integer;
    function Sub(ALo, AHi: Integer): TSlice<T>;
    procedure LoadFrom(AArr: TCheckedArray<T>);
    class function FromRange(AArr: TCheckedArray<T>; ALo, AHi: Integer): TSlice<T>; static;
  end;

implementation

constructor TSlice<T>.Create(ALo, AHi: Integer);
begin
  inherited Create;
  if AHi < ALo then
    raise ESpBounds.Create('slice upper bound below lower bound');
  FLo := ALo;
  FHi := AHi;
  SetLength(FData, AHi - ALo + 1);
end;

destructor TSlice<T>.Destroy;
begin
  SetLength(FData, 0);
  inherited Destroy;
end;

procedure TSlice<T>.Check;
begin
  if Self = nil then
    raise ESpNil.Create('slice is nil');
end;

function TSlice<T>.Get(AIndex: Integer): T;
begin
  Check;
  SafeCheckRange(AIndex, FLo, FHi);
  Result := FData[AIndex - FLo];
end;

procedure TSlice<T>.Put(AIndex: Integer; AValue: T);
begin
  Check;
  SafeCheckRange(AIndex, FLo, FHi);
  FData[AIndex - FLo] := AValue;
end;

function TSlice<T>.Length: Integer;
begin
  Check;
  Result := FHi - FLo + 1;
end;

function TSlice<T>.Lo: Integer;
begin
  Result := FLo;
end;

function TSlice<T>.Hi: Integer;
begin
  Result := FHi;
end;

function TSlice<T>.Sub(ALo, AHi: Integer): TSlice<T>;
var
  i: Integer;
begin
  Check;
  SafeCheckRange(ALo, FLo, FHi);
  SafeCheckRange(AHi, FLo, FHi);
  if AHi < ALo then
    raise ESpBounds.Create('sub-slice upper bound below lower bound');
  Result := TSlice<T>.Create(ALo, AHi);
  for i := ALo to AHi do
    Result.Put(i, Get(i));
end;

class function TSlice<T>.FromRange(AArr: TCheckedArray<T>; ALo, AHi: Integer): TSlice<T>;
begin
  Result := TSlice<T>.Create(ALo, AHi);
  Result.LoadFrom(AArr);
end;

procedure TSlice<T>.LoadFrom(AArr: TCheckedArray<T>);
var
  i: Integer;
begin
  if AArr = nil then
    raise ESpNil.Create('slice load on nil array');
  SafeCheckRange(FLo, AArr.Lo, AArr.Hi);
  SafeCheckRange(FHi, AArr.Lo, AArr.Hi);
  for i := FLo to FHi do
    Put(i, AArr.Items[i]);
end;

end.
