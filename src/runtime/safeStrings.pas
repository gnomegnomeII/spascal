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

unit safeStrings;

{$mode delphi}{$H+}

interface

uses
  SysUtils, Classes, safeRT;

const
  SP_SHORT_CAP = 31;
  SP_FIXED_CAP = 255;

type
  ESpString = class(Exception);

  TShortStr = record
  private
    FData: array[0..SP_SHORT_CAP] of Char;
    FLen: Integer;
    procedure SetText(const S: string);
    function GetText: string;
  public
    function Length: Integer;
    function CharAt(AIndex: Integer): Char;
    function Slice(AStart, ACount: Integer): string;
    property Text: string read GetText write SetText;
  end;

  TFixedStr = record
  private
    FData: array[0..SP_FIXED_CAP] of Char;
    FLen: Integer;
    procedure SetText(const S: string);
    function GetText: string;
  public
    function Length: Integer;
    function CharAt(AIndex: Integer): Char;
    property Text: string read GetText write SetText;
  end;

  TCString = class
  private
    FData: PChar;
    FLen: Integer;
    FToken: Pointer;
  public
    constructor Create(const S: string);
    destructor Destroy; override;
    function Length: Integer;
    function CharAt(AIndex: Integer): Char;
    function Text: string;
    property Token: Pointer read FToken;
    property Data: PChar read FData;
  end;

  TStrView = record
  public
    Data: PChar;
    Len: Integer;
    Owner: Pointer;
    procedure Check;
    function Text: string;
    function CharAt(AIndex: Integer): Char;
  end;

  TInternedStr = record
  public
    Id: Integer;
    function Text: string;
    function Same(const AOther: TInternedStr): Boolean;
  end;

  TUtf8Text = record
  private
    FValue: string;
  public
    procedure Load(const S: string);
    function Valid: Boolean;
    function Count: Integer;
    function CodepointAt(AIndex: Integer): string;
    function Text: string;
  end;

function MakeShort(const S: string): TShortStr;
function MakeFixed(const S: string): TFixedStr;
function Intern(const S: string): TInternedStr;
function ViewOf(AString: TCString): TStrView;
function InternedCount: Integer;

implementation

var
  GPool: TStringList;

function ShortToText(const AData: array of Char; ALen: Integer): string;
begin
  SetLength(Result, ALen);
  if ALen > 0 then
    Move(AData[0], Result[1], ALen * SizeOf(Char));
end;

procedure TShortStr.SetText(const S: string);
var
  i, lim: Integer;
begin
  lim := System.Length(S);
  if lim > SP_SHORT_CAP then
    lim := SP_SHORT_CAP;
  for i := 1 to lim do
    FData[i - 1] := S[i];
  FLen := lim;
end;

function TShortStr.GetText: string;
begin
  Result := ShortToText(FData, FLen);
end;

function TShortStr.Length: Integer;
begin
  Result := FLen;
end;

function TShortStr.CharAt(AIndex: Integer): Char;
begin
  SafeCheckRange(AIndex, 1, FLen);
  Result := FData[AIndex - 1];
end;

function TShortStr.Slice(AStart, ACount: Integer): string;
begin
  if AStart < 1 then
    raise ESpBounds.Create('slice start below 1');
  if ACount < 0 then
    raise ESpBounds.Create('negative slice count');
  if AStart + ACount - 1 > FLen then
    raise ESpBounds.Create('slice runs past end of short string');
  SetLength(Result, ACount);
  if ACount > 0 then
    Move(FData[AStart - 1], Result[1], ACount * SizeOf(Char));
end;

procedure TFixedStr.SetText(const S: string);
var
  i, lim: Integer;
begin
  lim := System.Length(S);
  if lim > SP_FIXED_CAP then
    lim := SP_FIXED_CAP;
  for i := 1 to lim do
    FData[i - 1] := S[i];
  FLen := lim;
end;

function TFixedStr.GetText: string;
begin
  Result := ShortToText(FData, FLen);
end;

function TFixedStr.Length: Integer;
begin
  Result := FLen;
end;

function TFixedStr.CharAt(AIndex: Integer): Char;
begin
  SafeCheckRange(AIndex, 1, FLen);
  Result := FData[AIndex - 1];
end;

constructor TCString.Create(const S: string);
begin
  inherited Create;
  FLen := System.Length(S);
  GetMem(FData, (FLen + 1) * SizeOf(Char));
  if FLen > 0 then
    Move(S[1], FData^, FLen * SizeOf(Char));
  FData[FLen] := #0;
  FToken := SafeAlloc(1, 'TCString.token', nil);
end;

destructor TCString.Destroy;
begin
  SafeFreeMem(FToken);
  FToken := nil;
  FreeMem(FData);
  inherited Destroy;
end;

function TCString.Length: Integer;
begin
  Result := FLen;
end;

function TCString.CharAt(AIndex: Integer): Char;
begin
  SafeCheckRange(AIndex, 1, FLen);
  Result := FData[AIndex - 1];
end;

function TCString.Text: string;
begin
  SetLength(Result, FLen);
  if FLen > 0 then
    Move(FData^, Result[1], FLen * SizeOf(Char));
end;

procedure TStrView.Check;
begin
  if (Data = nil) or (Len < 0) then
    raise ESpString.Create('invalid string view');
  if Owner = nil then
    raise ESpString.Create('string view has no owner');
  SafeCheck(Owner);
end;

function TStrView.Text: string;
begin
  Check;
  SetLength(Result, Len);
  if Len > 0 then
    Move(Data^, Result[1], Len * SizeOf(Char));
end;

function TStrView.CharAt(AIndex: Integer): Char;
begin
  Check;
  SafeCheckRange(AIndex, 1, Len);
  Result := Data[AIndex - 1];
end;

function TInternedStr.Text: string;
begin
  if (Id < 0) or (Id >= GPool.Count) then
    raise ESpString.Create('interned string handle out of range');
  Result := GPool[Id];
end;

function TInternedStr.Same(const AOther: TInternedStr): Boolean;
begin
  Result := Id = AOther.Id;
end;

function TUtf8Text.Valid: Boolean;
var
  i, n: Integer;
  b: Byte;
  need: Integer;
begin
  Result := False;
  i := 1;
  n := System.Length(FValue);
  need := 0;
  while i <= n do
  begin
    b := Byte(FValue[i]);
    if need = 0 then
    begin
      if b < $80 then
        need := 0
      else if (b >= $C2) and (b <= $DF) then
        need := 1
      else if (b >= $E0) and (b <= $EF) then
        need := 2
      else if (b >= $F0) and (b <= $F4) then
        need := 3
      else
        Exit;
    end
    else
    begin
      if (b and $C0) <> $80 then
        Exit;
      Dec(need);
    end;
    Inc(i);
  end;
  Result := need = 0;
end;

procedure TUtf8Text.Load(const S: string);
begin
  FValue := S;
  if not Valid then
    raise ESpString.Create('invalid UTF-8 byte sequence');
end;

function TUtf8Text.Count: Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 1 to System.Length(FValue) do
    if (Byte(FValue[i]) and $C0) <> $80 then
      Inc(Result);
end;

function TUtf8Text.CodepointAt(AIndex: Integer): string;
var
  i, start, seen, n: Integer;
begin
  if AIndex < 1 then
    raise ESpBounds.Create('codepoint index below 1');
  seen := 0;
  start := 0;
  n := System.Length(FValue);
  i := 1;
  while i <= n do
  begin
    if (Byte(FValue[i]) and $C0) <> $80 then
    begin
      Inc(seen);
      start := i;
      if seen = AIndex then
        Break;
    end;
    Inc(i);
  end;
  if seen <> AIndex then
    raise ESpBounds.Create('codepoint index past end');
  if i < n then
  begin
    while (i < n) and ((Byte(FValue[i + 1]) and $C0) = $80) do
      Inc(i);
  end;
  Result := Copy(FValue, start, i - start + 1);
end;

function TUtf8Text.Text: string;
begin
  Result := FValue;
end;

function MakeShort(const S: string): TShortStr;
begin
  Result.Text := S;
end;

function MakeFixed(const S: string): TFixedStr;
begin
  Result.Text := S;
end;

function Intern(const S: string): TInternedStr;
var
  idx: Integer;
begin
  idx := GPool.IndexOf(S);
  if idx < 0 then
  begin
    GPool.Add(S);
    idx := GPool.Count - 1;
  end;
  Result.Id := idx;
end;

function ViewOf(AString: TCString): TStrView;
begin
  if AString = nil then
    raise ESpString.Create('cannot view a nil TCString');
  Result.Data := AString.Data;
  Result.Len := AString.Length;
  Result.Owner := AString.Token;
end;

function InternedCount: Integer;
begin
  Result := GPool.Count;
end;

initialization
  GPool := TStringList.Create;
  GPool.Sorted := True;
  GPool.CaseSensitive := True;

finalization
  GPool.Free;

end.
