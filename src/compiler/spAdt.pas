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

unit spAdt;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils;

type
  TAdtField = class
    Name: string;
    TypeName: string;
    constructor Create(const AName, ATypeName: string);
  end;

  TAdtCase = class
  private
    FFields: TList;
  public
    Name: string;
    Tag: Integer;
    constructor Create(const AName: string; ATag: Integer);
    destructor Destroy; override;
    function AddField(const AName, ATypeName: string): TAdtField;
    function FieldCount: Integer;
    function Field(AIndex: Integer): TAdtField;
    function FindField(const AName: string): TAdtField;
  end;

  TAdtDef = class
  private
    FCases: TList;
  public
    TypeName: string;
    constructor Create(const ATypeName: string);
    destructor Destroy; override;
    function AddCase(const AName: string): TAdtCase;
    function CaseCount: Integer;
    function CaseAt(AIndex: Integer): TAdtCase;
    function FindCase(const AName: string): TAdtCase;
  end;

  TAdtTable = class
  private
    FMap: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Add(const ATypeName: string): TAdtDef;
    function Find(const ATypeName: string): TAdtDef;
    function Count: Integer;
    function Def(AIndex: Integer): TAdtDef;
  end;

implementation

constructor TAdtField.Create(const AName, ATypeName: string);
begin
  inherited Create;
  Name := AName;
  TypeName := ATypeName;
end;

constructor TAdtCase.Create(const AName: string; ATag: Integer);
begin
  inherited Create;
  Name := AName;
  Tag := ATag;
  FFields := TList.Create;
end;

destructor TAdtCase.Destroy;
var
  i: Integer;
begin
  for i := 0 to FFields.Count - 1 do
    TObject(FFields[i]).Free;
  FFields.Free;
  inherited Destroy;
end;

function TAdtCase.AddField(const AName, ATypeName: string): TAdtField;
begin
  Result := TAdtField.Create(AName, ATypeName);
  FFields.Add(Result);
end;

function TAdtCase.FieldCount: Integer;
begin
  Result := FFields.Count;
end;

function TAdtCase.Field(AIndex: Integer): TAdtField;
begin
  Result := TAdtField(FFields[AIndex]);
end;

function TAdtCase.FindField(const AName: string): TAdtField;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FFields.Count - 1 do
    if SameText(Field(i).Name, AName) then
    begin
      Result := Field(i);
      Exit;
    end;
end;

constructor TAdtDef.Create(const ATypeName: string);
begin
  inherited Create;
  TypeName := ATypeName;
  FCases := TList.Create;
end;

destructor TAdtDef.Destroy;
var
  i: Integer;
begin
  for i := 0 to FCases.Count - 1 do
    TObject(FCases[i]).Free;
  FCases.Free;
  inherited Destroy;
end;

function TAdtDef.AddCase(const AName: string): TAdtCase;
begin
  Result := TAdtCase.Create(AName, FCases.Count);
  FCases.Add(Result);
end;

function TAdtDef.CaseCount: Integer;
begin
  Result := FCases.Count;
end;

function TAdtDef.CaseAt(AIndex: Integer): TAdtCase;
begin
  Result := TAdtCase(FCases[AIndex]);
end;

function TAdtDef.FindCase(const AName: string): TAdtCase;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FCases.Count - 1 do
    if SameText(CaseAt(i).Name, AName) then
    begin
      Result := CaseAt(i);
      Exit;
    end;
end;

constructor TAdtTable.Create;
begin
  inherited Create;
  FMap := TStringList.Create;
  FMap.Sorted := True;
  FMap.CaseSensitive := False;
  FMap.Duplicates := dupIgnore;
end;

destructor TAdtTable.Destroy;
var
  i: Integer;
begin
  for i := 0 to FMap.Count - 1 do
    FMap.Objects[i].Free;
  FMap.Free;
  inherited Destroy;
end;

function TAdtTable.Add(const ATypeName: string): TAdtDef;
begin
  Result := TAdtDef.Create(ATypeName);
  FMap.AddObject(ATypeName, Result);
end;

function TAdtTable.Find(const ATypeName: string): TAdtDef;
var
  idx: Integer;
begin
  idx := FMap.IndexOf(ATypeName);
  if idx < 0 then
    Result := nil
  else
    Result := TAdtDef(FMap.Objects[idx]);
end;

function TAdtTable.Count: Integer;
begin
  Result := FMap.Count;
end;

function TAdtTable.Def(AIndex: Integer): TAdtDef;
begin
  Result := TAdtDef(FMap.Objects[AIndex]);
end;

end.
