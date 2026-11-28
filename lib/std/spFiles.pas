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

unit spFiles;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils, safeRT, safeErrors, safeArrays;

const
  SP_MAX_FILE = 64 * 1024 * 1024;

function ReadAllText(const APath: string): string;
procedure WriteAllText(const APath, AData: string);
procedure AppendText(const APath, AData: string);
function FileSizeChecked(const APath: string): PtrUInt;
function SafeFileName(const APath: string): Boolean;
function ListFiles(const ADir, AMask: string): TCheckedArray<string>;
function EnsureDir(const APath: string): Boolean;

implementation

function ReadAllText(const APath: string): string;
var
  fs: TFileStream;
  n: PtrUInt;
begin
  if not FileExists(APath) then
    Fail(70, 'file not found: ' + APath);
  fs := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    n := PtrUInt(fs.Size);
    if n > SP_MAX_FILE then
      Fail(71, 'file exceeds size limit: ' + APath);
    SetLength(Result, n);
    if n > 0 then
      fs.ReadBuffer(Result[1], n);
  finally
    fs.Free;
  end;
end;

procedure WriteAllText(const APath, AData: string);
var
  fs: TFileStream;
begin
  fs := TFileStream.Create(APath, fmCreate);
  try
    if Length(AData) > 0 then
      fs.WriteBuffer(AData[1], Length(AData));
  finally
    fs.Free;
  end;
end;

procedure AppendText(const APath, AData: string);
var
  fs: TFileStream;
begin
  if FileExists(APath) then
    fs := TFileStream.Create(APath, fmOpenWrite or fmShareDenyNone)
  else
    fs := TFileStream.Create(APath, fmCreate);
  try
    fs.Seek(0, soEnd);
    if Length(AData) > 0 then
      fs.WriteBuffer(AData[1], Length(AData));
  finally
    fs.Free;
  end;
end;

function FileSizeChecked(const APath: string): PtrUInt;
var
  fs: TFileStream;
begin
  if not FileExists(APath) then
    Fail(72, 'file not found: ' + APath);
  fs := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    Result := PtrUInt(fs.Size);
  finally
    fs.Free;
  end;
end;

function SafeFileName(const APath: string): Boolean;
var
  s: string;
begin
  s := StringReplace(APath, '\', '/', [rfReplaceAll]);
  Result := (s <> '') and (Pos('..', s) = 0) and
            (s[1] <> '/') and (Pos(':', s) = 0);
end;

function ListFiles(const ADir, AMask: string): TCheckedArray<string>;
var
  sr: TSearchRec;
  names: TStringList;
  i: Integer;
  base: string;
begin
  names := TStringList.Create;
  try
    base := IncludeTrailingPathDelimiter(ADir);
    if FindFirst(base + AMask, faAnyFile, sr) = 0 then
    begin
      repeat
        if (sr.Name <> '.') and (sr.Name <> '..') then
          names.Add(sr.Name);
      until FindNext(sr) <> 0;
      FindClose(sr);
    end;
    names.Sorted := True;
    if names.Count = 0 then
    begin
      Result := TCheckedArray<string>.CreateEmpty;
      Exit;
    end;
    Result := TCheckedArray<string>.Create(0, names.Count - 1);
    for i := 0 to names.Count - 1 do
      Result.Items[i] := names[i];
  finally
    names.Free;
  end;
end;

function EnsureDir(const APath: string): Boolean;
begin
  Result := DirectoryExists(APath) or ForceDirectories(APath);
end;

end.
