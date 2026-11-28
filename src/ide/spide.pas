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

program spide;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  cthreads,
  {$ENDIF}
  Classes, SysUtils, Process, crt;

const
  K_UP     = #72;
  K_DOWN   = #80;
  K_LEFT   = #75;
  K_RIGHT  = #77;
  K_HOME   = #71;
  K_END    = #79;
  K_PGUP   = #73;
  K_PGDN   = #81;
  K_INS    = #82;
  K_DEL    = #83;
  K_F1     = #59;
  K_F2     = #60;
  K_F3     = #61;
  K_F5     = #63;
  K_F6     = #64;
  K_F10    = #68;
  K_CTRL_N = #14;
  K_CTRL_O = #15;
  K_CTRL_S = #19;
  K_TAB    = #9;
  K_ESC    = #27;
  K_ENTER  = #13;
  K_BS     = #8;

  PANEL_W  = 26;
  EDITOR_X = 29;
  NUMBER_W = 5;
  TEXT_X   = EDITOR_X + NUMBER_W;

type
  TFocus = (foEditor, foFiles);

var
  FLines: TStringList;
  FFiles: TStringList;
  FMessages: TStringList;
  FFileName: string;
  FDir: string;
  FRow, FCol, FTop, FLeft: Integer;
  FFileSel: Integer;
  FFocus: TFocus;
  GExt: Char;
  FDirty: Boolean;
  FRunning: Boolean;

function ExeExt: string;
begin
  {$IFDEF WINDOWS}
  Result := '.exe';
  {$ELSE}
  Result := '';
  {$ENDIF}
end;

function ExeNameFor(const ASource: string): string;
begin
  {$IFDEF WINDOWS}
  Result := ChangeFileExt(ASource, '.exe');
  {$ELSE}
  Result := ChangeFileExt(ASource, '');
  {$ENDIF}
end;

function ScreenW: Integer;
begin
  Result := WindMaxX + 1;
end;

function ScreenH: Integer;
begin
  Result := WindMaxY + 1;
end;

function EditorW: Integer;
begin
  Result := ScreenW - TEXT_X + 1;
  if Result < 20 then Result := 20;
end;

function EditorH: Integer;
begin
  Result := ScreenH - 5;
  if Result < 5 then Result := 5;
end;

procedure AddMsg(const S: string);
begin
  FMessages.Add(S);
  while FMessages.Count > 200 do
    FMessages.Delete(0);
end;

procedure Status(const S: string);
var
  i: Integer;
  line: string;
begin
  line := ' ' + S;
  if Length(line) < ScreenW then
    line := line + StringOfChar(' ', ScreenW - Length(line));
  Gotoxy(1, ScreenH);
  TextBackground(Blue);
  TextColor(White);
  Write(Copy(line, 1, ScreenW));
  TextBackground(Black);
end;

function Prompt(const AText: string): string;
var
  ch: Char;
  s: string;
begin
  s := '';
  Status(AText + ': ');
  repeat
    ch := ReadKey;
    if ch = #0 then
      ch := ReadKey
    else if ch = K_BS then
    begin
      if Length(s) > 0 then
      begin
        Delete(s, Length(s), 1);
        Status(AText + ': ' + s + '_');
      end;
    end
    else if ch = K_ENTER then
      Break
    else if ch >= ' ' then
    begin
      s := s + ch;
      Status(AText + ': ' + s + '_');
    end;
  until ch = K_ESC;
  if ch = K_ESC then
    Result := ''
  else
    Result := Trim(s);
  Status('');
end;

procedure RefreshFiles;
var
  sr: TSearchRec;
  old: string;
begin
  if FFiles.Count > 0 then
    old := FFiles[FFileSel]
  else
    old := '';
  FFiles.Clear;
  if FindFirst(FDir + '*.sfp', faAnyFile, sr) = 0 then
  begin
    repeat
      if (sr.Name <> '.') and (sr.Name <> '..') then
        FFiles.Add(sr.Name);
    until FindNext(sr) <> 0;
    FindClose(sr);
  end;
  FFiles.Sorted := True;
  FFileSel := FFiles.IndexOf(old);
  if FFileSel < 0 then
    FFileSel := 0;
end;

procedure LoadFile(const AName: string);
var
  full: string;
begin
  full := AName;
  if not FileExists(full) then
    full := FDir + AName;
  if not FileExists(full) then
  begin
    AddMsg('no such file: ' + AName);
    Exit;
  end;
  FFileName := full;
  FLines.LoadFromFile(full);
  if FLines.Count = 0 then
    FLines.Add('');
  FRow := 1;
  FCol := 1;
  FTop := 1;
  FLeft := 1;
  FDirty := False;
  AddMsg('opened ' + full);
end;

procedure SaveFile;
begin
  if FFileName = '' then
    Exit;
  FLines.SaveToFile(FFileName);
  FDirty := False;
  AddMsg('saved ' + FFileName);
end;

procedure NewFile;
var
  name: string;
begin
  name := Prompt('new file');
  if name = '' then
    Exit;
  if Pos(':', name) = 0 then
    name := FDir + name;
  if Pos('.', ExtractFileName(name)) = 0 then
    name := name + '.sfp';
  FFileName := name;
  FLines.Clear;
  FLines.Add('');
  FRow := 1;
  FCol := 1;
  FTop := 1;
  FDirty := True;
  Status('new buffer: ' + FFileName);
end;

procedure OpenFile;
var
  name: string;
begin
  name := Prompt('open file');
  if name <> '' then
    LoadFile(name);
end;

procedure ClampCursor;
begin
  if FLines.Count = 0 then
    FLines.Add('');
  if FRow < 1 then FRow := 1;
  if FRow > FLines.Count then FRow := FLines.Count;
  if FCol < 1 then FCol := 1;
  if FCol > Length(FLines[FRow - 1]) + 1 then
    FCol := Length(FLines[FRow - 1]) + 1;
  if FTop < 1 then FTop := 1;
  if FRow < FTop then FTop := FRow;
  if FRow > FTop + EditorH - 1 then FTop := FRow - EditorH + 1;
  if FLeft < 1 then FLeft := 1;
  if FCol < FLeft then FLeft := FCol;
  if FCol > FLeft + EditorW - 1 then FLeft := FCol - EditorW + 1;
end;

function IsWordChar(C: Char): Boolean;
begin
  Result := (C = '_') or ((C >= 'A') and (C <= 'Z')) or
            ((C >= 'a') and (C <= 'z')) or ((C >= '0') and (C <= '9'));
end;

function InWords(const S: string; const A: array of string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(A) do
    if SameText(S, A[i]) then
    begin
      Result := True;
      Exit;
    end;
end;

function WordColor(const W: string): Byte;
begin
  if InWords(W, ['program', 'uses', 'var', 'const', 'type', 'procedure',
       'function', 'begin', 'end', 'if', 'then', 'else', 'while', 'do',
       'for', 'to', 'downto', 'repeat', 'until', 'case', 'of', 'try',
       'except', 'finally', 'record', 'class', 'object', 'nil']) then
    Result := LightRed
  else if InWords(W, ['own', 'borrow', 'nonnull', 'uninit', 'opt', 'checked',
       'arena', 'slice', 'variant', 'shortstr', 'fixedstr', 'cstring',
       'internstr', 'utf8text', 'strview', 'shared', 'mutex', 'thread',
       'atomic', 'rng', 'unsafe', 'match', 'with', 'otherwise', 'guard', 'defer',
       'using', 'sync', 'spawn', 'join', 'catch', 'on', 'fail', 'new',
       'dispose']) then
    Result := LightMagenta
  else if InWords(W, ['SafeAlloc', 'SafeFreeMem', 'SafeCheck', 'SafeCheckNil',
       'SafeCheckRange', 'CheckSumTag', 'Some', 'None', 'Unwrap', 'UnwrapOr',
       'InitSet', 'InitGet', 'Fail', 'SliceOf', 'SharedGet', 'SharedSet',
       'AtomicGet', 'AtomicInc', 'AtomicDec', 'UnsafeGet', 'UnsafePut',
       'UnsafeEnter', 'UnsafeLeave', 'MakeRng', 'SeedRng', 'RandomInt',
       'RandomFloat', 'RandomBool', 'RandomPick', 'Shuffle', 'WriteLn',
       'SizeOf', 'Length']) then
    Result := LightCyan
  else if InWords(W, ['Integer', 'Cardinal', 'Byte', 'Boolean', 'Char',
       'string', 'Double', 'Pointer', 'TArena', 'TCheckedArray', 'TOpt',
       'TInit', 'TResult', 'TShared', 'TSafeThread', 'TUnsafeRef',
       'TRng']) then
    Result := LightGreen
  else if InWords(W, ['and', 'or', 'not', 'xor', 'div', 'mod', 'shl', 'shr']) then
    Result := Yellow
  else
    Result := White;
end;

procedure WriteSpan(const S: string; AStart, ALen, AColor: Byte; ABold: Boolean);
var
  k: Integer;
begin
  TextColor(AColor);
  if ABold then
    TextColor(LightGray);
  for k := AStart to AStart + ALen - 1 do
    if (k >= 1) and (k <= Length(S)) then
      Write(S[k]);
end;

procedure RenderLine(const S: string; ALineNo: Integer; var ABlockComment: Boolean);
var
  i, startIdx, n: Integer;
  w: string;
  color: Byte;
  inString: Boolean;
begin
  i := 1;
  n := Length(S);
  while i <= n do
  begin
    if ABlockComment then
    begin
      startIdx := i;
      while (i <= n) and not ((S[i] = '*') and (i < n) and (S[i + 1] = ')')) and
            not (S[i] = '}') do
        Inc(i);
      if i <= n then
      begin
        if S[i] = '}' then
        begin
          WriteSpan(S, startIdx, i - startIdx + 1, LightGray, False);
          Inc(i);
        end
        else
        begin
          WriteSpan(S, startIdx, i - startIdx + 2, LightGray, False);
          Inc(i, 2);
        end;
        ABlockComment := False;
      end
      else
        WriteSpan(S, startIdx, n - startIdx + 1, LightGray, False);
      Continue;
    end;

    if (S[i] = '/') and (i < n) and (S[i + 1] = '/') then
    begin
      WriteSpan(S, i, n - i + 1, LightGray, False);
      Exit;
    end;
    if (S[i] = '{') then
    begin
      WriteSpan(S, i, 1, LightGray, False);
      ABlockComment := True;
      Inc(i);
      Continue;
    end;
    if (S[i] = '(') and (i < n) and (S[i + 1] = '*') then
    begin
      WriteSpan(S, i, 2, LightGray, False);
      ABlockComment := True;
      Inc(i, 2);
      Continue;
    end;
    if S[i] = '''' then
    begin
      startIdx := i;
      Inc(i);
      inString := True;
      while inString and (i <= n) do
      begin
        if S[i] = '''' then
        begin
          if (i < n) and (S[i + 1] = '''') then
            Inc(i, 2)
          else
          begin
            Inc(i);
            inString := False;
          end;
        end
        else
          Inc(i);
      end;
      WriteSpan(S, startIdx, i - startIdx, Yellow, False);
      Continue;
    end;
    if IsWordChar(S[i]) then
    begin
      startIdx := i;
      while (i <= n) and IsWordChar(S[i]) do Inc(i);
      w := Copy(S, startIdx, i - startIdx);
      if (w[1] >= '0') and (w[1] <= '9') then
        color := LightGreen
      else
        color := WordColor(w);
      WriteSpan(S, startIdx, i - startIdx, color, False);
      Continue;
    end;
    WriteSpan(S, i, 1, White, False);
    Inc(i);
  end;
end;

procedure Render;
var
  r, idx, limit, col: Integer;
  block: Boolean;
  s: string;
begin
  TextBackground(Black);
  TextColor(White);
  Gotoxy(1, 1);
  Write(' F1 help  F2 save  F5 build  F6 run  F10 quit  Ctrl+N new  Ctrl+O open  Tab panels');
  ClrEol;

  for r := 0 to EditorH - 1 do
  begin
    Gotoxy(1, 2 + r);
    TextBackground(Black);
    Write(StringOfChar(' ', PANEL_W - 1));
  end;

  for r := 0 to FFiles.Count - 1 do
  begin
    if r >= EditorH then Break;
    Gotoxy(1, 2 + r);
    if (r = FFileSel) and (FFocus = foFiles) then
    begin
      TextColor(White);
      TextBackground(Blue);
    end
    else
    begin
      TextColor(LightGray);
      TextBackground(Black);
    end;
    s := FFiles[r];
    if Length(s) > PANEL_W - 1 then s := Copy(s, 1, PANEL_W - 1);
    Write(s);
    ClrEol;
  end;
  TextColor(White);
  TextBackground(Black);

  block := False;
  limit := EditorH;
  if FTop + limit - 1 > FLines.Count then
    limit := FLines.Count - FTop + 1;
  for r := 0 to limit - 1 do
  begin
    idx := FTop + r;
    Gotoxy(EDITOR_X, 2 + r);
    TextColor(DarkGray);
    Write(Format('%4d ', [idx]));
    Gotoxy(TEXT_X, 2 + r);
    if idx <= FLines.Count then
      RenderLine(Copy(FLines[idx - 1], FLeft, MaxInt), idx, block);
    TextBackground(Black);
    for col := WhereX to ScreenW do
      Write(' ');
  end;

  Gotoxy(1, ScreenH - 2);
  TextColor(LightGray);
  Write('--- messages ');
  for col := WhereX to ScreenW do Write('-');
  for r := 0 to 2 do
  begin
    Gotoxy(1, ScreenH - 1 - r);
    idx := FMessages.Count - r;
    if idx > 0 then
      Write(Copy(FMessages[idx - 1], 1, ScreenW))
    else
      ClrEol;
  end;

  if FFocus = foEditor then
    Status(Format('%s  L%d C%d%s  [F1 help]',
      [ExtractFileName(FFileName), FRow, FCol, BoolToStr(FDirty, ' *', '')]))
  else
    Status('files  ' + IntToStr(FFileSel + 1) + '/' + IntToStr(FFiles.Count) +
      '  Enter to open');

  ClampCursor;
  if FFocus = foEditor then
    Gotoxy(TEXT_X + (FCol - FLeft), 2 + (FRow - FTop))
  else
    Gotoxy(1, 2 + FFileSel);
  TextColor(White);
end;

procedure ShowHelp;
begin
  TextBackground(Black);
  ClrScr;
  TextColor(LightCyan);
  WriteLn('SPascal IDE - keys');
  TextColor(White);
  WriteLn('  arrows        move cursor');
  WriteLn('  Home / End    line start / end');
  WriteLn('  PgUp / PgDn   scroll a page');
  WriteLn('  Enter         new line');
  WriteLn('  Backspace     delete left');
  WriteLn('  Delete        delete right');
  WriteLn('  Ctrl+N        new file');
  WriteLn('  Ctrl+O        open file');
  WriteLn('  Ctrl+S        save file');
  WriteLn('  F2            save file');
  WriteLn('  F5            build with safepascal');
  WriteLn('  F6            run the built program');
  WriteLn('  Tab           switch editor / files');
  WriteLn('  F10           quit');
  WriteLn;
  WriteLn('Press any key.');
  ReadKey;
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

function RunCapture(const ACommand, AArgs: string; var AOutput: string): Integer;
var
  p: TProcess;
begin
  Result := -1;
  AOutput := '';
  p := TProcess.Create(nil);
  try
    p.CommandLine := ACommand + ' ' + AArgs;
    p.Options := p.Options + [poWaitOnExit, poUsePipes];
    try
      p.Execute;
      if p.Output.Size > 0 then
      begin
        p.Output.Position := 0;
        AOutput := AOutput + StreamToString(p.Output);
      end;
      if p.StdErr.Size > 0 then
      begin
        p.StdErr.Position := 0;
        AOutput := AOutput + StreamToString(p.StdErr);
      end;
      Result := p.ExitStatus;
    except
      on E: Exception do
        AOutput := 'cannot run ' + ACommand + ': ' + E.Message;
    end;
  finally
    p.Free;
  end;
end;

function CompilerExe: string;
var
  local: string;
begin
  local := IncludeTrailingPathDelimiter(ExtractFileDir(ParamStr(0))) +
           'safepascal' + ExeExt;
  if FileExists(local) then
    Result := '"' + local + '"'
  else
    Result := 'safepascal';
end;

function FirstErrorLine(const AText: string): Integer;
var
  list: TStringList;
  line, tail, num: string;
  i, p, q: Integer;
begin
  Result := 0;
  list := TStringList.Create;
  try
    list.Text := AText;
    for i := 0 to list.Count - 1 do
    begin
      line := list[i];
      if Pos('error:', LowerCase(line)) = 0 then
        Continue;
      p := Pos(':', line);
      if p = 0 then
        Continue;
      tail := Copy(line, p + 1, MaxInt);
      q := Pos(':', tail);
      if q = 0 then
        Continue;
      num := Copy(tail, 1, q - 1);
      if TryStrToInt(Trim(num), Result) then
        Exit;
    end;
  finally
    list.Free;
  end;
end;

procedure DumpLines(const AText: string);
var
  list: TStringList;
  i: Integer;
begin
  list := TStringList.Create;
  try
    list.Text := AText;
    for i := 0 to list.Count - 1 do
      if list[i] <> '' then
        AddMsg(list[i]);
  finally
    list.Free;
  end;
end;

procedure Build;
var
  outPas, text: string;
  code, errLine: Integer;
begin
  if FFileName = '' then
  begin
    AddMsg('nothing to build');
    Exit;
  end;
  SaveFile;
  outPas := ChangeFileExt(FFileName, '.pas');
  AddMsg('building ' + ExtractFileName(FFileName));
  code := RunCapture(CompilerExe,
    '"' + FFileName + '" -o "' + outPas + '" -c', text);
  DumpLines(text);
  errLine := FirstErrorLine(text);
  if code = 0 then
    AddMsg('build ok: ' + ExeNameFor(outPas))
  else
    AddMsg('build failed (exit ' + IntToStr(code) + ')');
  if errLine > 0 then
  begin
    FRow := errLine;
    FCol := 1;
    FTop := errLine;
    ClampCursor;
  end;
end;

procedure RunBuilt;
var
  exe, text: string;
  code: Integer;
begin
  if FFileName = '' then
  begin
    AddMsg('nothing to run');
    Exit;
  end;
  exe := ExeNameFor(ChangeFileExt(FFileName, '.pas'));
  if not FileExists(exe) then
    exe := ExeNameFor(FFileName);
  if not FileExists(exe) then
  begin
    AddMsg('no executable found; press F5 first');
    Exit;
  end;
  AddMsg('running ' + ExtractFileName(exe));
  code := RunCapture('"' + exe + '"', '', text);
  if text <> '' then
    DumpLines(text);
  AddMsg('exit ' + IntToStr(code));
end;

procedure HandleEditorKey(C: Char);
var
  k: Char;
  line, rest: string;
begin
  if C = #0 then
  begin
    k := GExt;
    case k of
      K_UP: Dec(FRow);
      K_DOWN: Inc(FRow);
      K_LEFT: Dec(FCol);
      K_RIGHT: Inc(FCol);
      K_HOME: FCol := 1;
      K_END: FCol := Length(FLines[FRow - 1]) + 1;
      K_PGUP: Dec(FRow, EditorH - 1);
      K_PGDN: Inc(FRow, EditorH - 1);
      K_DEL:
        begin
          line := FLines[FRow - 1];
          if FCol <= Length(line) then
          begin
            Delete(line, FCol, 1);
            FLines[FRow - 1] := line;
            FDirty := True;
          end;
        end;
    end;
    ClampCursor;
    Exit;
  end;

  case C of
    K_ESC: ;
    K_ENTER:
      begin
        line := FLines[FRow - 1];
        rest := Copy(line, FCol, MaxInt);
        FLines[FRow - 1] := Copy(line, 1, FCol - 1);
        FLines.Insert(FRow, rest);
        Inc(FRow);
        FCol := 1;
        FDirty := True;
      end;
    K_BS:
      begin
        if FCol > 1 then
        begin
          line := FLines[FRow - 1];
          Delete(line, FCol - 1, 1);
          FLines[FRow - 1] := line;
          Dec(FCol);
          FDirty := True;
        end
        else if FRow > 1 then
        begin
          line := FLines[FRow - 1];
          FLines[FRow - 2] := FLines[FRow - 2] + line;
          FLines.Delete(FRow - 1);
          Dec(FRow);
          FCol := Length(FLines[FRow - 1]) - Length(line) + 1;
          if FCol < 1 then FCol := 1;
          FDirty := True;
        end;
      end;
    K_F1: ShowHelp;
    K_F2: SaveFile;
    K_F5: Build;
    K_F6: RunBuilt;
    K_CTRL_S: SaveFile;
    K_CTRL_N: NewFile;
    K_CTRL_O: OpenFile;
    K_TAB: FFocus := foFiles;
    else
      if C >= ' ' then
      begin
        line := FLines[FRow - 1];
        Insert(C, line, FCol);
        FLines[FRow - 1] := line;
        Inc(FCol);
        FDirty := True;
      end;
  end;
  ClampCursor;
end;

procedure HandleFilesKey(C: Char);
var
  k: Char;
begin
  if C = #0 then
  begin
    k := GExt;
    case k of
      K_UP: Dec(FFileSel);
      K_DOWN: Inc(FFileSel);
      K_PGUP: Dec(FFileSel, EditorH - 1);
      K_PGDN: Inc(FFileSel, EditorH - 1);
    end;
    if FFileSel < 0 then FFileSel := 0;
    if FFileSel >= FFiles.Count then FFileSel := FFiles.Count - 1;
    Exit;
  end;
  case C of
    K_ENTER:
      if FFiles.Count > 0 then
      begin
        LoadFile(FFiles[FFileSel]);
        FFocus := foEditor;
      end;
    K_TAB: FFocus := foEditor;
    K_F1: ShowHelp;
    K_F5: Build;
    K_F6: RunBuilt;
    K_F2: SaveFile;
  end;
end;

procedure MainLoop;
var
  c: Char;
begin
  FRunning := True;
  while FRunning do
  begin
    Render;
    c := ReadKey;
    if c = #0 then
    begin
      GExt := ReadKey;
      if GExt = K_F10 then
      begin
        if FDirty then
          SaveFile;
        FRunning := False;
        Continue;
      end;
    end;
    if FFocus = foEditor then
      HandleEditorKey(c)
    else
      HandleFilesKey(c);
  end;
end;

begin
  FLines := TStringList.Create;
  FFiles := TStringList.Create;
  FMessages := TStringList.Create;
  FDir := IncludeTrailingPathDelimiter(GetCurrentDir);
  FFileName := '';
  FRow := 1;
  FCol := 1;
  FTop := 1;
  FLeft := 1;
  FFileSel := 0;
  FFocus := foEditor;
  FDirty := False;
  FLines.Add('');
  RefreshFiles;
  AddMsg('SPascal IDE. F1 for keys.');
  if FFiles.Count > 0 then
    LoadFile(FFiles[0]);
  TextBackground(Black);
  TextColor(White);
  ClrScr;
  try
    MainLoop;
  finally
    FLines.Free;
    FFiles.Free;
    FMessages.Free;
    TextBackground(Black);
    TextColor(LightGray);
    ClrScr;
  end;
end.
