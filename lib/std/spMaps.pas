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

unit spMaps;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils, safeRT, safeErrors, safeArrays;

type
  TValueBox<T> = class
  public
    Data: T;
  end;

  TStringMap<T> = class
  private
    FMap: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Has(const AKey: string): Boolean;
    procedure Put(const AKey: string; const AValue: T);
    function Get(const AKey: string): T;
    function TryGet(const AKey: string; out AValue: T): Boolean;
    function Count: Integer;
    function Keys: TCheckedArray<string>;
    procedure Clear;
  end;

implementation

constructor TStringMap<T>.Create;
begin
  inherited Create;
  FMap := TStringList.Create;
  FMap.Sorted := True;
  FMap.CaseSensitive := False;
  FMap.Duplicates := dupIgnore;
end;

destructor TStringMap<T>.Destroy;
begin
  Clear;
  FMap.Free;
  inherited Destroy;
end;

function TStringMap<T>.Has(const AKey: string): Boolean;
begin
  Result := FMap.IndexOf(AKey) >= 0;
end;

procedure TStringMap<T>.Put(const AKey: string; const AValue: T);
var
  idx: Integer;
  v: TValueBox<T>;
begin
  if AKey = '' then
    Fail(60, 'empty map key');
  idx := FMap.IndexOf(AKey);
  if idx < 0 then
  begin
    v := TValueBox<T>.Create;
    v.Data := AValue;
    FMap.AddObject(AKey, v);
  end
  else
    TValueBox<T>(FMap.Objects[idx]).Data := AValue;
end;

function TStringMap<T>.Get(const AKey: string): T;
var
  idx: Integer;
begin
  idx := FMap.IndexOf(AKey);
  if idx < 0 then
    Fail(61, 'map key not found: ' + AKey);
  Result := TValueBox<T>(FMap.Objects[idx]).Data;
end;

function TStringMap<T>.TryGet(const AKey: string; out AValue: T): Boolean;
var
  idx: Integer;
begin
  idx := FMap.IndexOf(AKey);
  Result := idx >= 0;
  if Result then
    AValue := TValueBox<T>(FMap.Objects[idx]).Data;
end;

function TStringMap<T>.Count: Integer;
begin
  Result := FMap.Count;
end;

function TStringMap<T>.Keys: TCheckedArray<string>;
var
  i: Integer;
begin
  if FMap.Count = 0 then
  begin
    Result := TCheckedArray<string>.CreateEmpty;
    Exit;
  end;
  Result := TCheckedArray<string>.Create(0, FMap.Count - 1);
  for i := 0 to FMap.Count - 1 do
    Result.Items[i] := FMap[i];
end;

procedure TStringMap<T>.Clear;
var
  i: Integer;
begin
  for i := 0 to FMap.Count - 1 do
    FMap.Objects[i].Free;
  FMap.Clear;
end;

end.
