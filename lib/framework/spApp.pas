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

unit spApp;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils, safeErrors, spCli, spLogging;

type
  TApp = class
  private
    FCli: TCli;
    FLogger: TLogger;
  public
    constructor Create; virtual;
    destructor Destroy; override;
    procedure SetInfo(const AName, AHelp: string);
    procedure ParseArgs(const AArgs: array of string);
    property Cli: TCli read FCli;
    property Log: TLogger read FLogger;
    procedure Run; virtual; abstract;
  end;

  TAppClass = class of TApp;

function RunApp(AClass: TAppClass; const AArgs: array of string): Integer;

implementation

constructor TApp.Create;
begin
  inherited Create;
  FCli := TCli.Create('app', 'SPascal application');
  FLogger := TLogger.Create('', llInfo, True);
end;

procedure TApp.SetInfo(const AName, AHelp: string);
begin
  FCli.Free;
  FCli := TCli.Create(AName, AHelp);
end;

destructor TApp.Destroy;
begin
  FLogger.Free;
  FCli.Free;
  inherited Destroy;
end;

procedure TApp.ParseArgs(const AArgs: array of string);
begin
  FCli.Parse(AArgs);
end;

function RunApp(AClass: TAppClass; const AArgs: array of string): Integer;
var
  app: TApp;
begin
  Result := 1;
  app := AClass.Create;
  try
    try
      app.ParseArgs(AArgs);
      if app.Cli.HasFlag('help') then
      begin
        WriteLn(app.Cli.Help);
        Result := 0;
        Exit;
      end;
      app.Run;
      Result := 0;
    except
      on E: ESpError do
      begin
        app.Log.Error(E.ClassName + ' (' + IntToStr(E.Code) + '): ' + E.Message);
        Result := E.Code;
        if Result = 0 then Result := 1;
      end;
      on E: Exception do
      begin
        app.Log.Error(E.ClassName + ': ' + E.Message);
        Result := 1;
      end;
    end;
  finally
    app.Free;
  end;
end;

end.
