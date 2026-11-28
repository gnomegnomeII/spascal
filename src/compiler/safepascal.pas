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

program safepascal;

{$mode objfpc}{$H+}

uses
  Classes, SysUtils, Process, spLexer, spSymbols, spAdt, spTranslate;

procedure Usage;
begin
  WriteLn('safepascal - Pascal with ownership, arenas and pattern matching');
  WriteLn('usage: safepascal <input.sfp> [-o output.pas] [-c]');
  WriteLn('  -c  also run fpc on the generated Pascal');
end;

function ReadAll(const APath: string): string;
var
  fs: TFileStream;
begin
  fs := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, fs.Size);
    if fs.Size > 0 then
      fs.ReadBuffer(Result[1], fs.Size);
  finally
    fs.Free;
  end;
end;

procedure WriteAll(const APath, AData: string);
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

function StreamToString(AStream: TStream): string;
var
  n: LongInt;
begin
  n := AStream.Size;
  SetLength(Result, n);
  if n > 0 then
  begin
    AStream.Position := 0;
    AStream.ReadBuffer(Result[1], n);
  end;
end;

procedure CompileOutput(const AOutput, ABaseDir: string);
var
  p: TProcess;
  rtDir: string;
begin
  rtDir := ExpandFileName(IncludeTrailingPathDelimiter(ABaseDir) + '..\runtime');
  p := TProcess.Create(nil);
  try
    p.CommandLine := 'fpc -Mdelphi -Fu"' + rtDir + '" "' + AOutput + '"';
    p.Options := p.Options + [poWaitOnExit, poUsePipes];
    try
      p.Execute;
    except
      on E: Exception do
        WriteLn(StdErr, 'safepascal: fpc not found: ', E.Message);
    end;
    if p.Output.Size > 0 then
    begin
      p.Output.Position := 0;
      WriteLn(StreamToString(p.Output));
    end;
    if p.StdErr.Size > 0 then
    begin
      p.StdErr.Position := 0;
      WriteLn(StdErr, StreamToString(p.StdErr));
    end;
  finally
    p.Free;
  end;
end;

var
  inFile, outFile, baseDir: string;
  doCompile: Boolean;
  i: Integer;
  src, resultText, errMsg: string;
  tokens: TTokenArray;
  tr: TTranslator;
  failed: Boolean;
  errLine, errCol: Integer;
begin
  if ParamCount = 0 then
  begin
    Usage;
    Halt(1);
  end;

  inFile := ParamStr(1);
  if not FileExists(inFile) then
  begin
    WriteLn(StdErr, inFile, ':1:1: error: no such file');
    Halt(1);
  end;

  outFile := ChangeFileExt(inFile, '.pas');
  doCompile := False;
  i := 2;
  while i <= ParamCount do
  begin
    if ParamStr(i) = '-o' then
    begin
      if i < ParamCount then
      begin
        outFile := ParamStr(i + 1);
        Inc(i);
      end;
    end
    else if ParamStr(i) = '-c' then
      doCompile := True;
    Inc(i);
  end;

  baseDir := ExtractFileDir(ParamStr(0));
  src := ReadAll(inFile);
  tokens := Lex(src);
  tr := TTranslator.Create(tokens);
  failed := False;
  errMsg := '';
  try
    try
      resultText := tr.Translate;
    except
      on E: Exception do
      begin
        failed := True;
        errMsg := E.Message;
        errLine := tr.ErrorLine;
        errCol := tr.ErrorCol;
      end;
    end;
  finally
    tr.Free;
  end;
  if failed then
  begin
    WriteLn(StdErr, inFile, ':', errLine, ':', errCol, ': error: ', errMsg);
    Halt(2);
  end;
  WriteAll(outFile, resultText);
  WriteLn('safepascal: ', outFile);

  if doCompile then
    CompileOutput(outFile, baseDir);
end.
