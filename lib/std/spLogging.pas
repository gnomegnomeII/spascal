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

unit spLogging;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils, safeRT, safeConcurrency, spFiles;

type
  TLogLevel = (llDebug, llInfo, llWarn, llError);

  TLogger = class
  private
    FLock: TGuardLock;
    FLevel: TLogLevel;
    FPath: string;
    FToConsole: Boolean;
    function LevelName(ALevel: TLogLevel): string;
  public
    constructor Create(const APath: string; ALevel: TLogLevel; AConsole: Boolean = True);
    destructor Destroy; override;
    procedure Log(ALevel: TLogLevel; const AMessage: string);
    procedure Debug(const AMessage: string);
    procedure Info(const AMessage: string);
    procedure Warn(const AMessage: string);
    procedure Error(const AMessage: string);
    function Text: string;
  end;

implementation

constructor TLogger.Create(const APath: string; ALevel: TLogLevel; AConsole: Boolean);
begin
  inherited Create;
  FLock := TGuardLock.Create;
  FLevel := ALevel;
  FPath := APath;
  FToConsole := AConsole;
end;

destructor TLogger.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TLogger.LevelName(ALevel: TLogLevel): string;
begin
  case ALevel of
    llDebug: Result := 'DEBUG';
    llInfo:  Result := 'INFO ';
    llWarn:  Result := 'WARN ';
    llError: Result := 'ERROR';
  else
    Result := '?????';
  end;
end;

procedure TLogger.Log(ALevel: TLogLevel; const AMessage: string);
var
  line: string;
begin
  if ALevel < FLevel then
    Exit;
  line := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' [' +
    LevelName(ALevel) + '] ' + AMessage;
  FLock.Enter;
  try
    if FPath <> '' then
      AppendText(FPath, line + LineEnding);
    if FToConsole then
      WriteLn(line);
  finally
    FLock.Leave;
  end;
end;

procedure TLogger.Debug(const AMessage: string);
begin
  Log(llDebug, AMessage);
end;

procedure TLogger.Info(const AMessage: string);
begin
  Log(llInfo, AMessage);
end;

procedure TLogger.Warn(const AMessage: string);
begin
  Log(llWarn, AMessage);
end;

procedure TLogger.Error(const AMessage: string);
begin
  Log(llError, AMessage);
end;

function TLogger.Text: string;
begin
  if FPath = '' then
    Result := ''
  else
    Result := ReadAllText(FPath);
end;

end.
