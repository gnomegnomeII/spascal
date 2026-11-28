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

unit safeRT;

{$mode delphi}{$H+}

interface

uses
  SysUtils, Classes;

const
  SP_LIVE = $53504C56;
  SP_DEAD = $53504445;

type
  ESpMemory = class(Exception);
  ESpBounds = class(Exception);
  ESpNil    = class(Exception);

  PSpHeader = ^TSpHeader;
  TSpHeader = record
    Magic: LongWord;
    Size: PtrUInt;
    Arena: Pointer;
    Tag: LongWord;
    Pad: LongWord;
  end;

  TArena = class
  private
    FName: string;
    FBlocks: TList;
    FActive: Boolean;
  public
    constructor Create(const AName: string);
    destructor Destroy; override;
    procedure Enter;
    procedure Leave;
    function Alloc(ASize: PtrUInt; const ATagName: string): Pointer;
    property Active: Boolean read FActive;
    property Name: string read FName;
  end;

  TSumBase = class
  public
    Tag: Integer;
    KindName: string;
    constructor Create(ATag: Integer; const AKindName: string);
  end;

  TOpt<T> = record
    Has: Boolean;
    Value: T;
  end;

  TInit<T> = record
    Ready: Boolean;
    Value: T;
  end;

  TCheckedArray<T> = class
  private
    FData: array of T;
    FLo: Integer;
    FHi: Integer;
    function GetItem(AIndex: Integer): T;
    procedure SetItem(AIndex: Integer; const AValue: T);
  public
    constructor Create(ALo, AHi: Integer);
    constructor CreateEmpty;
    destructor Destroy; override;
    property Items[AIndex: Integer]: T read GetItem write SetItem; default;
    property Lo: Integer read FLo;
    property Hi: Integer read FHi;
  end;

function SafeAlloc(ASize: PtrUInt; const ATagName: string; AArena: TArena): Pointer;
procedure SafeFreeMem(APtr: Pointer);
procedure SafeCheck(APtr: Pointer);
procedure SafeCheckNil(APtr: Pointer; const AWhere: string);
procedure SafeCheckRange(AIndex, ALo, AHi: Integer);
procedure CheckSumTag(AValue: TSumBase; AExpected: Integer; const AKindName: string);

function Some<T>(const AValue: T): TOpt<T>;
function None<T>: TOpt<T>;
function Unwrap<T>(const AOpt: TOpt<T>): T;
function UnwrapOr<T>(const AOpt: TOpt<T>; const ADefault: T): T;
function InitSet<T>(const AValue: T): TInit<T>;
function InitGet<T>(const AInit: TInit<T>): T;

procedure SpSetLeakReport(AOn: Boolean);
function SpLiveCount: Integer;
function SpQuarantineCount: Integer;

implementation

var
  GLive: TList;
  GQuarantine: TList;
  GHeaderSize: PtrUInt;
  GLeakReport: Boolean = False;

function AlignHeaderSize: PtrUInt;
begin
  Result := (PtrUInt(SizeOf(TSpHeader)) + 15) and not PtrUInt(15);
end;

function HashTag(const S: string): LongWord;
var
  i: Integer;
  h: LongWord;
begin
  h := 2166136261;
  for i := 1 to Length(S) do
  begin
    h := h xor LongWord(Ord(S[i]));
    h := h * 16777619;
  end;
  Result := h;
end;

function BodyToBase(ABody: Pointer): Pointer;
begin
  Result := Pointer(PtrUInt(ABody) - GHeaderSize);
end;

function SafeAlloc(ASize: PtrUInt; const ATagName: string; AArena: TArena): Pointer;
var
  base, body: Pointer;
  h: PSpHeader;
begin
  if ASize = 0 then
    ASize := 1;
  GetMem(base, GHeaderSize + ASize);
  FillChar(PByte(base)^, GHeaderSize, 0);
  h := PSpHeader(base);
  h^.Magic := SP_LIVE;
  h^.Size := ASize;
  h^.Tag := HashTag(ATagName);
  h^.Arena := Pointer(AArena);
  body := Pointer(PtrUInt(base) + GHeaderSize);
  GLive.Add(body);
  if AArena <> nil then
    AArena.FBlocks.Add(body);
  Result := body;
end;

procedure SafeFreeMem(APtr: Pointer);
var
  base: Pointer;
  h: PSpHeader;
  idx: Integer;
begin
  if APtr = nil then
    Exit;
  base := BodyToBase(APtr);
  h := PSpHeader(base);
  if h^.Magic <> SP_LIVE then
    raise ESpMemory.Create('SafeFreeMem: pointer is not live (double free, or not from SafeAlloc)');
  idx := GLive.IndexOf(APtr);
  if idx < 0 then
    raise ESpMemory.Create('SafeFreeMem: pointer missing from live registry');
  GLive.Delete(idx);
  h^.Magic := SP_DEAD;
  if h^.Arena <> nil then
    TArena(h^.Arena).FBlocks.Remove(APtr);
  GQuarantine.Add(base);
end;

procedure SafeCheck(APtr: Pointer);
var
  h: PSpHeader;
begin
  if APtr = nil then
    raise ESpNil.Create('nil pointer');
  h := PSpHeader(BodyToBase(APtr));
  if (h^.Magic <> SP_LIVE) or (GLive.IndexOf(APtr) < 0) then
    raise ESpMemory.Create('use-after-free: pointer is not live');
end;

procedure SafeCheckNil(APtr: Pointer; const AWhere: string);
begin
  if APtr = nil then
    raise ESpNil.Create(AWhere + ': nil pointer');
  SafeCheck(APtr);
end;

procedure SafeCheckRange(AIndex, ALo, AHi: Integer);
begin
  if (AIndex < ALo) or (AIndex > AHi) then
    raise ESpBounds.CreateFmt('index %d outside %d..%d', [AIndex, ALo, AHi]);
end;

function Some<T>(const AValue: T): TOpt<T>;
begin
  Result.Has := True;
  Result.Value := AValue;
end;

function None<T>: TOpt<T>;
begin
  Result := Default(TOpt<T>);
end;

function Unwrap<T>(const AOpt: TOpt<T>): T;
begin
  if not AOpt.Has then
    raise ESpNil.Create('Unwrap on empty option');
  Result := AOpt.Value;
end;

function UnwrapOr<T>(const AOpt: TOpt<T>; const ADefault: T): T;
begin
  if AOpt.Has then
    Result := AOpt.Value
  else
    Result := ADefault;
end;

function InitSet<T>(const AValue: T): TInit<T>;
begin
  Result.Ready := True;
  Result.Value := AValue;
end;

function InitGet<T>(const AInit: TInit<T>): T;
begin
  if not AInit.Ready then
    raise ESpMemory.Create('read of uninitialized value');
  Result := AInit.Value;
end;

constructor TSumBase.Create(ATag: Integer; const AKindName: string);
begin
  inherited Create;
  Tag := ATag;
  KindName := AKindName;
end;

procedure CheckSumTag(AValue: TSumBase; AExpected: Integer; const AKindName: string);
begin
  if AValue = nil then
    raise ESpNil.Create('match on nil sum value');
  if AValue.Tag <> AExpected then
    raise ESpMemory.CreateFmt('pattern %s does not match value of kind %s',
      [AKindName, AValue.KindName]);
end;

constructor TArena.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
  FBlocks := TList.Create;
  FActive := False;
end;

destructor TArena.Destroy;
begin
  Leave;
  FBlocks.Free;
  inherited Destroy;
end;

procedure TArena.Enter;
begin
  if FActive then
    raise ESpMemory.Create('arena "' + FName + '" already entered; nesting is not supported');
  FActive := True;
end;

procedure TArena.Leave;
var
  i: Integer;
begin
  if not FActive then
    Exit;
  for i := FBlocks.Count - 1 downto 0 do
    SafeFreeMem(Pointer(FBlocks[i]));
  FBlocks.Clear;
  FActive := False;
end;

function TArena.Alloc(ASize: PtrUInt; const ATagName: string): Pointer;
begin
  Result := SafeAlloc(ASize, ATagName, Self);
end;

constructor TCheckedArray<T>.Create(ALo, AHi: Integer);
begin
  inherited Create;
  if AHi < ALo then
    raise ESpBounds.Create('array upper bound below lower bound');
  FLo := ALo;
  FHi := AHi;
  SetLength(FData, AHi - ALo + 1);
end;

constructor TCheckedArray<T>.CreateEmpty;
begin
  inherited Create;
  FLo := 0;
  FHi := -1;
  SetLength(FData, 0);
end;

destructor TCheckedArray<T>.Destroy;
begin
  SetLength(FData, 0);
  inherited Destroy;
end;

function TCheckedArray<T>.GetItem(AIndex: Integer): T;
begin
  SafeCheckRange(AIndex, FLo, FHi);
  Result := FData[AIndex - FLo];
end;

procedure TCheckedArray<T>.SetItem(AIndex: Integer; const AValue: T);
begin
  SafeCheckRange(AIndex, FLo, FHi);
  FData[AIndex - FLo] := AValue;
end;

procedure SpSetLeakReport(AOn: Boolean);
begin
  GLeakReport := AOn;
end;

function SpLiveCount: Integer;
begin
  Result := GLive.Count;
end;

function SpQuarantineCount: Integer;
begin
  Result := GQuarantine.Count;
end;

procedure Shutdown;
var
  i: Integer;
begin
  if GLeakReport and (GLive.Count > 0) then
    WriteLn(StdErr, 'safeRT: ', GLive.Count, ' allocation(s) still live at shutdown');
  for i := GLive.Count - 1 downto 0 do
    FreeMem(BodyToBase(Pointer(GLive[i])));
  for i := 0 to GQuarantine.Count - 1 do
    FreeMem(GQuarantine[i]);
  GLive.Free;
  GQuarantine.Free;
end;

initialization
  GLive := TList.Create;
  GQuarantine := TList.Create;
  GHeaderSize := AlignHeaderSize;

finalization
  Shutdown;

end.
