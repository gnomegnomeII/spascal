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

unit spText;

{$mode delphi}{$H+}

interface

uses
  SysUtils, safeRT, safeArrays;

function SafeCopy(const S: string; AStart, ACount: Integer): string;
function SafeIndexOf(const S, ASub: string): Integer;
function SafeSplit(const S: string; ASep: Char; out Parts: TCheckedArray<string>): Integer;
function SafeJoin(const Parts: TCheckedArray<string>; ACount: Integer; const ASep: string): string;

implementation

function SafeCopy(const S: string; AStart, ACount: Integer): string;
begin
  SafeCheckRange(AStart, 1, Length(S) + 1);
  if ACount < 0 then
    raise ESpBounds.Create('negative copy count');
  if AStart + ACount - 1 > Length(S) then
    raise ESpBounds.Create('copy runs past end of string');
  Result := Copy(S, AStart, ACount);
end;

function SafeIndexOf(const S, ASub: string): Integer;
var
  i, lim: Integer;
begin
  Result := 0;
  if ASub = '' then
    Exit;
  lim := Length(S) - Length(ASub) + 1;
  for i := 1 to lim do
    if Copy(S, i, Length(ASub)) = ASub then
    begin
      Result := i;
      Exit;
    end;
end;

function SafeSplit(const S: string; ASep: Char; out Parts: TCheckedArray<string>): Integer;
var
  i, start, n: Integer;
begin
  n := 1;
  for i := 1 to Length(S) do
    if S[i] = ASep then
      Inc(n);
  Parts := TCheckedArray<string>.Create(0, n - 1);
  Result := 0;
  start := 1;
  for i := 1 to Length(S) do
  begin
    if S[i] = ASep then
    begin
      Parts.Items[Result] := Copy(S, start, i - start);
      Inc(Result);
      start := i + 1;
    end;
  end;
  Parts.Items[Result] := Copy(S, start, System.Length(S) - start + 1);
  Inc(Result);
end;

function SafeJoin(const Parts: TCheckedArray<string>; ACount: Integer; const ASep: string): string;
var
  i: Integer;
begin
  Result := '';
  SafeCheckRange(ACount, 0, Parts.Hi + 1);
  for i := Parts.Lo to Parts.Lo + ACount - 1 do
  begin
    if Result <> '' then
      Result := Result + ASep;
    Result := Result + Parts.Items[i];
  end;
end;

end.
