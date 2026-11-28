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

unit spLexer;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes;

type
  TTokenKind = (tkIdent, tkNumber, tkString, tkSymbol, tkEOF);

  TToken = record
    Kind: TTokenKind;
    Text: string;
    Line: Integer;
    Col: Integer;
  end;

  TTokenArray = array of TToken;

function Lex(const ASource: string): TTokenArray;
function Lower(const S: string): string;
function IsIdentStart(C: Char): Boolean;
function IsIdentChar(C: Char): Boolean;

implementation

function Lower(const S: string): string;
begin
  Result := LowerCase(S);
end;

function IsIdentStart(C: Char): Boolean;
begin
  Result := (C = '_') or ((C >= 'A') and (C <= 'Z')) or ((C >= 'a') and (C <= 'z'));
end;

function IsIdentChar(C: Char): Boolean;
begin
  Result := IsIdentStart(C) or ((C >= '0') and (C <= '9'));
end;

procedure AddToken(var AList: TTokenArray; var ACount: Integer;
  AKind: TTokenKind; const AText: string; ALine, ACol: Integer);
begin
  if ACount = Length(AList) then
    SetLength(AList, (ACount + 1) * 2);
  AList[ACount].Kind := AKind;
  AList[ACount].Text := AText;
  AList[ACount].Line := ALine;
  AList[ACount].Col := ACol;
  Inc(ACount);
end;

function Lex(const ASource: string): TTokenArray;
var
  i, n, line, col, start: Integer;
  c, d: Char;
  count: Integer;
  s: string;
  two: string;
begin
  SetLength(Result, 0);
  count := 0;
  i := 1;
  n := Length(ASource);
  line := 1;
  col := 1;

  while i <= n do
  begin
    c := ASource[i];

    if c in [' ', #9, #10, #13] then
    begin
      if c = #10 then
      begin
        Inc(line);
        col := 1;
      end
      else
        Inc(col);
      Inc(i);
      Continue;
    end;

    if (c = '{') or ((c = '(') and (i < n) and (ASource[i + 1] = '*')) then
    begin
      if c = '{' then
      begin
        Inc(i);
        Inc(col);
        while (i <= n) and (ASource[i] <> '}') do
        begin
          if ASource[i] = #10 then
          begin
            Inc(line);
            col := 1;
          end
          else
            Inc(col);
          Inc(i);
        end;
        if i <= n then
        begin
          Inc(i);
          Inc(col);
        end;
      end
      else
      begin
        Inc(i, 2);
        Inc(col, 2);
        while (i < n) and not ((ASource[i] = '*') and (ASource[i + 1] = ')')) do
        begin
          if ASource[i] = #10 then
          begin
            Inc(line);
            col := 1;
          end
          else
            Inc(col);
          Inc(i);
        end;
        if i < n then
        begin
          Inc(i, 2);
          Inc(col, 2);
        end;
      end;
      Continue;
    end;

    if (c = '/') and (i < n) and (ASource[i + 1] = '/') then
    begin
      while (i <= n) and (ASource[i] <> #10) do
      begin
        Inc(i);
        Inc(col);
      end;
      Continue;
    end;

    if IsIdentStart(c) then
    begin
      start := i;
      while (i <= n) and IsIdentChar(ASource[i]) do
        Inc(i);
      s := Copy(ASource, start, i - start);
      AddToken(Result, count, tkIdent, s, line, col);
      Inc(col, i - start);
      Continue;
    end;

    if ((c >= '0') and (c <= '9')) or (c = '$') or
       ((c = '.') and (i < n) and (ASource[i + 1] >= '0') and (ASource[i + 1] <= '9')) then
    begin
      start := i;
      while i <= n do
      begin
        d := ASource[i];
        if IsIdentChar(d) then
          Inc(i)
        else if (d = '.') and (i < n) and (ASource[i + 1] >= '0') and
                (ASource[i + 1] <= '9') and (ASource[i - 1] <> '.') then
          Inc(i)
        else if ((d = '+') or (d = '-')) and (i > start) then
        begin
          if (ASource[i - 1] = 'e') or (ASource[i - 1] = 'E') then
            Inc(i)
          else
            Break;
        end
        else
          Break;
      end;
      s := Copy(ASource, start, i - start);
      AddToken(Result, count, tkNumber, s, line, col);
      Inc(col, i - start);
      Continue;
    end;

    if c = '''' then
    begin
      start := i;
      s := '';
      Inc(i);
      Inc(col);
      while i <= n do
      begin
        if ASource[i] = '''' then
        begin
          if (i < n) and (ASource[i + 1] = '''') then
          begin
            s := s + '''';
            Inc(i, 2);
            Inc(col, 2);
          end
          else
          begin
            Inc(i);
            Inc(col);
            Break;
          end;
        end
        else
        begin
          s := s + ASource[i];
          if ASource[i] = #10 then
          begin
            Inc(line);
            col := 1;
          end
          else
            Inc(col);
          Inc(i);
        end;
      end;
      AddToken(Result, count, tkString, s, line, col - Length(s) - 2);
      Continue;
    end;

    two := '';
    if i < n then
      two := c + ASource[i + 1];
    if (two = ':=') or (two = '<=') or (two = '>=') or (two = '<>') or
       (two = '..') or (two = '+=') or (two = '-=') or (two = '*=') or
       (two = '/=') or (two = '**') then
    begin
      AddToken(Result, count, tkSymbol, two, line, col);
      Inc(i, 2);
      Inc(col, 2);
      Continue;
    end;

    AddToken(Result, count, tkSymbol, c, line, col);
    Inc(i);
    Inc(col);
  end;

  AddToken(Result, count, tkEOF, '', line, col);
  SetLength(Result, count);
end;

end.
