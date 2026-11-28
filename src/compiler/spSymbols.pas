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

unit spSymbols;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, spLexer;

type
  TSym = class
    Name: string;
    TypeName: string;
    Owned: Boolean;
    Borrowed: Boolean;
    Checked: Boolean;
    NonNull: Boolean;
    IsArena: Boolean;
    Init: Boolean;
    Param: Boolean;
    IsShared: Boolean;
    IsUnsafe: Boolean;
    IsThread: Boolean;
    Lo: Integer;
    Hi: Integer;
    constructor Create(const AName, ATypeName: string);
  end;

  TSymbols = class
  private
    FMap: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(ASym: TSym);
    function Find(const AName: string): TSym;
    function TypeOf(const AName: string): string;
    function TagFor(const ATypeName: string): string;
    function Tags: TStringList;
  end;

function NormalizeType(const S: string): string;

implementation

function NormalizeType(const S: string): string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to Length(S) do
  begin
    if S[i] = '^' then
      Continue;
    if IsIdentChar(S[i]) then
      Result := Result + S[i]
    else
      Result := Result + '_';
  end;
  if Result = '' then
    Result := 'unknown';
end;

constructor TSym.Create(const AName, ATypeName: string);
begin
  inherited Create;
  Name := AName;
  TypeName := ATypeName;
end;

constructor TSymbols.Create;
begin
  inherited Create;
  FMap := TStringList.Create;
  FMap.Sorted := True;
  FMap.CaseSensitive := False;
  FMap.Duplicates := dupIgnore;
end;

destructor TSymbols.Destroy;
var
  i: Integer;
begin
  for i := 0 to FMap.Count - 1 do
    FMap.Objects[i].Free;
  FMap.Free;
  inherited Destroy;
end;

procedure TSymbols.Add(ASym: TSym);
var
  idx: Integer;
begin
  if ASym.Name = '' then
  begin
    ASym.Free;
    Exit;
  end;
  idx := FMap.IndexOf(ASym.Name);
  if idx >= 0 then
  begin
    FMap.Objects[idx].Free;
    FMap.Objects[idx] := ASym;
  end
  else
    FMap.AddObject(ASym.Name, ASym);
end;

function TSymbols.Find(const AName: string): TSym;
var
  idx: Integer;
begin
  idx := FMap.IndexOf(AName);
  if idx < 0 then
    Result := nil
  else
    Result := TSym(FMap.Objects[idx]);
end;

function TSymbols.TypeOf(const AName: string): string;
var
  s: TSym;
begin
  s := Find(AName);
  if s = nil then
    Result := 'unknown'
  else
    Result := NormalizeType(s.TypeName);
end;

function TSymbols.TagFor(const ATypeName: string): string;
begin
  Result := 'TAG_' + NormalizeType(ATypeName);
end;

function TSymbols.Tags: TStringList;
begin
  Result := FMap;
end;

end.
