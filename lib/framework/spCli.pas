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

unit spCli;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils, safeErrors;

type
  TCli = class
  private
    FAppName: string;
    FHelpText: string;
    FOptions: TStringList;
    FFlags: TStringList;
    FPositionals: TStringList;
    FValueOptions: TStringList;
    function Normalize(const AName: string): string;
  public
    constructor Create(const AAppName, AHelpText: string);
    destructor Destroy; override;
    procedure DefineValueOption(const AName: string);
    procedure Parse(const AArgs: array of string);
    function HasFlag(const AName: string): Boolean;
    function Option(const AName, ADefault: string): string;
    function OptionInt(const AName: string; ADefault: Integer): Integer;
    function OptionFloat(const AName: string; ADefault: Double): Double;
    function Arg(AIndex: Integer): string;
    function ArgCount: Integer;
    function Help: string;
  end;

implementation

constructor TCli.Create(const AAppName, AHelpText: string);
begin
  inherited Create;
  FAppName := AAppName;
  FHelpText := AHelpText;
  FOptions := TStringList.Create;
  FFlags := TStringList.Create;
  FPositionals := TStringList.Create;
  FValueOptions := TStringList.Create;
  FValueOptions.Sorted := True;
  FValueOptions.CaseSensitive := False;
  FOptions.Sorted := True;
  FFlags.Sorted := True;
  FOptions.CaseSensitive := False;
  FFlags.CaseSensitive := False;
end;

destructor TCli.Destroy;
begin
  FOptions.Free;
  FFlags.Free;
  FPositionals.Free;
  FValueOptions.Free;
  inherited Destroy;
end;

procedure TCli.DefineValueOption(const AName: string);
begin
  if FValueOptions.IndexOf(Normalize(AName)) < 0 then
    FValueOptions.Add(Normalize(AName));
end;

function TCli.Normalize(const AName: string): string;
begin
  Result := AName;
  while Result <> '' do
  begin
    if Result[1] <> '-' then
      Break;
    Delete(Result, 1, 1);
  end;
end;

procedure TCli.Parse(const AArgs: array of string);
var
  i: Integer;
  s, key, value: string;
  eq: Integer;
  nextIsValue: Boolean;
begin
  FOptions.Clear;
  FFlags.Clear;
  FPositionals.Clear;
  i := 0;
  while i < Length(AArgs) do
  begin
    s := AArgs[i];
    if (s = '--help') or (s = '-h') then
    begin
      FFlags.Add('help');
      Inc(i);
      Continue;
    end;
    if (Length(s) > 1) and (s[1] = '-') then
    begin
      key := Normalize(s);
      eq := Pos('=', key);
      if eq > 0 then
      begin
        value := Copy(key, eq + 1, MaxInt);
        key := Copy(key, 1, eq - 1);
        FOptions.Add(key + '=' + value);
      end
      else
      begin
        nextIsValue := False;
        if i + 1 < Length(AArgs) then
          if AArgs[i + 1] <> '' then
            nextIsValue := AArgs[i + 1][1] <> '-';
        if nextIsValue and (FValueOptions.IndexOf(key) >= 0) then
        begin
          FOptions.Add(key + '=' + AArgs[i + 1]);
          Inc(i);
        end
        else
          FFlags.Add(key);
      end;
    end
    else
      FPositionals.Add(s);
    Inc(i);
  end;
end;

function TCli.HasFlag(const AName: string): Boolean;
begin
  Result := FFlags.IndexOf(Normalize(AName)) >= 0;
end;

function TCli.Option(const AName, ADefault: string): string;
var
  idx: Integer;
begin
  idx := FOptions.IndexOfName(Normalize(AName));
  if idx < 0 then
    Result := ADefault
  else
    Result := FOptions.ValueFromIndex[idx];
end;

function TCli.OptionInt(const AName: string; ADefault: Integer): Integer;
var
  s: string;
begin
  s := Option(AName, '');
  if (s = '') or not TryStrToInt(s, Result) then
    Result := ADefault;
end;

function TCli.OptionFloat(const AName: string; ADefault: Double): Double;
var
  s: string;
begin
  s := Option(AName, '');
  if (s = '') or not TryStrToFloat(s, Result) then
    Result := ADefault;
end;

function TCli.Arg(AIndex: Integer): string;
begin
  if (AIndex < 0) or (AIndex >= FPositionals.Count) then
    Fail(80, 'argument index out of range');
  Result := FPositionals[AIndex];
end;

function TCli.ArgCount: Integer;
begin
  Result := FPositionals.Count;
end;

function TCli.Help: string;
begin
  Result := FAppName + LineEnding + FHelpText;
end;

end.
