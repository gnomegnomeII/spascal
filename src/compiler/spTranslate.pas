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

unit spTranslate;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, spLexer, spSymbols, spAdt;

type
  TScopeKind = (skProgram, skRoutine, skBlock, skArena, skOther, skSync, skUnsafe);

  TScope = class
  public
    Kind: TScopeKind;
    Owned: TStringList;
    Borrowed: TStringList;
    NonNull: TStringList;
    ToFree: TStringList;
    Arenas: TStringList;
    Threads: TStringList;
    Shareds: TStringList;
    UnsafeRefs: TStringList;
    Inits: TStringList;
    Deferred: TStringList;
    Declared: TStringList;
    ArenaName: string;
    BodyStarted: Boolean;
    StartIdx: Integer;
    constructor Create(AKind: TScopeKind; AStart: Integer);
    destructor Destroy; override;
  end;

  TTranslator = class
  private
    FT: TTokenArray;
    FLines: TStringList;
    FSym: TSymbols;
    FAdt: TAdtTable;
    FScopes: TList;
    FGlobalInits: TStringList;
    FGlobalArenas: TStringList;
    FGlobalExtraVars: TStringList;
    FVariantHelpers: TStringList;
    FSubst: TStringList;
    FNeedBodyInit: Boolean;
    FIndent: string;
    FSubMode: Boolean;
    FOwnerMode: Boolean;
    FLinesOwned: Boolean;
    FSharedExtraVars: Boolean;
    FLastText: string;
    FPrevText: string;
    FLastChar: Char;
    FSyncDepth: Integer;
    FUnsafeDepth: Integer;
    FBodyStartedAny: Boolean;
    FBoundCounter: Integer;
    FErrorLine: Integer;
    FErrorCol: Integer;
    function CurScope: TScope;
    procedure Append(const S: string);
    procedure PutLine(const S: string);
    procedure PutText(const S: string);
    procedure PutTok(const Tok: TToken);
    procedure NL;
    function SubstName(const S: string): string;
    function IsSectionWord(const S: string): Boolean;
    procedure PushScope(AKind: TScopeKind);
    procedure PopScope;
    function CopyRange(AStart, AEnd: Integer): TTokenArray;
    procedure EmitDeferred(AScope: TScope);
    procedure EmitCleanup(AScope: TScope);
    procedure CheckAssigned(AScope: TScope);
    procedure InsertGenerated;
    procedure HandleUses(var i: Integer);
    procedure CopySection(var i: Integer);
    procedure ParseVarSection(var i: Integer; AParams: Boolean = False);
    procedure ParseTypeSpec(var i: Integer; const ANames: TStrings; AParam: Boolean);
    procedure ParseTypeSection(var i: Integer);
    procedure ParseVariantType(var i: Integer; const ATypeName: string);
    procedure ParseRoutineHeader(var i: Integer);
    procedure HandleBegin(var i: Integer);
    procedure HandleEnd(var i: Integer);
    procedure HandleArena(var i: Integer);
    procedure HandleGuard(var i: Integer);
    procedure HandleDefer(var i: Integer);
    procedure HandleUsing(var i: Integer);
    procedure HandleNew(var i: Integer);
    procedure HandleDispose(var i: Integer);
    procedure HandleFail(var i: Integer);
    procedure HandleCatch(var i: Integer);
    procedure HandleMatch(var i: Integer);
    function BracketHasDots(AOpen: Integer): Boolean;
    procedure HandleSliceExpr(var i: Integer);
    procedure MaybeSpecialize(var i: Integer);
    procedure SkipArrow(var i: Integer);
    procedure HandleSync(var i: Integer);
    procedure HandleSpawn(var i: Integer);
    procedure HandleJoin(var i: Integer);
    procedure HandleUnsafeBlock(var i: Integer);
    procedure CheckRestricted(const AText, ANext: string);
  public
    constructor Create(const ATokens: TTokenArray);
    constructor CreateSub(AOwner: TTranslator; const ATokens: TTokenArray);
    destructor Destroy; override;
    function Translate: string;
    property ErrorLine: Integer read FErrorLine;
    property ErrorCol: Integer read FErrorCol;
  end;

implementation

function TokenLiteral(const Tok: TToken): string;
begin
  if Tok.Kind = tkString then
    Result := '''' + StringReplace(Tok.Text, '''', '''''', [rfReplaceAll]) + ''''
  else
    Result := Tok.Text;
end;

function InNames(const S: string; const A: array of string): Boolean;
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

constructor TScope.Create(AKind: TScopeKind; AStart: Integer);
begin
  inherited Create;
  Kind := AKind;
  StartIdx := AStart;
  Owned := TStringList.Create;
  Borrowed := TStringList.Create;
  NonNull := TStringList.Create;
  ToFree := TStringList.Create;
  Arenas := TStringList.Create;
  Threads := TStringList.Create;
  Shareds := TStringList.Create;
  UnsafeRefs := TStringList.Create;
  Inits := TStringList.Create;
  Deferred := TStringList.Create;
  Declared := TStringList.Create;
  Owned.CaseSensitive := False;
  Borrowed.CaseSensitive := False;
  NonNull.CaseSensitive := False;
  Declared.CaseSensitive := False;
end;

destructor TScope.Destroy;
begin
  Owned.Free;
  Borrowed.Free;
  NonNull.Free;
  ToFree.Free;
  Arenas.Free;
  Threads.Free;
  Shareds.Free;
  UnsafeRefs.Free;
  Inits.Free;
  Deferred.Free;
  Declared.Free;
  inherited Destroy;
end;

constructor TTranslator.Create(const ATokens: TTokenArray);
begin
  inherited Create;
  FT := ATokens;
  FLines := TStringList.Create;
  FLinesOwned := True;
  FSym := TSymbols.Create;
  FAdt := TAdtTable.Create;
  FOwnerMode := True;
  FScopes := TList.Create;
  FGlobalInits := TStringList.Create;
  FGlobalArenas := TStringList.Create;
  FGlobalExtraVars := TStringList.Create;
  FVariantHelpers := TStringList.Create;
  FSubst := TStringList.Create;
  FSubst.NameValueSeparator := '=';
  FSharedExtraVars := False;
  FErrorLine := 1;
  FErrorCol := 1;
  FIndent := '  ';
end;

constructor TTranslator.CreateSub(AOwner: TTranslator; const ATokens: TTokenArray);
begin
  inherited Create;
  FT := ATokens;
  FLines := AOwner.FLines;
  FLinesOwned := False;
  FSym := AOwner.FSym;
  FAdt := AOwner.FAdt;
  FOwnerMode := False;
  FScopes := TList.Create;
  FGlobalInits := TStringList.Create;
  FGlobalArenas := TStringList.Create;
  FGlobalExtraVars := AOwner.FGlobalExtraVars;
  FSharedExtraVars := True;
  FVariantHelpers := TStringList.Create;
  FSubst := TStringList.Create;
  FSubst.NameValueSeparator := '=';
  FIndent := '      ';
  FSubMode := True;
  FErrorLine := AOwner.ErrorLine;
  FErrorCol := AOwner.ErrorCol;
end;

destructor TTranslator.Destroy;
var
  i: Integer;
begin
  for i := 0 to FScopes.Count - 1 do
    TScope(FScopes[i]).Free;
  FScopes.Free;
  FGlobalInits.Free;
  FGlobalArenas.Free;
  if not FSharedExtraVars then
    FGlobalExtraVars.Free;
  FVariantHelpers.Free;
  FSubst.Free;
  if FLinesOwned then
    FLines.Free;
  if FOwnerMode then
  begin
    FSym.Free;
    FAdt.Free;
  end;
  inherited Destroy;
end;

function TTranslator.CurScope: TScope;
begin
  if FScopes.Count = 0 then
    Result := nil
  else
    Result := TScope(FScopes[FScopes.Count - 1]);
end;

procedure TTranslator.PushScope(AKind: TScopeKind);
begin
  FScopes.Add(TScope.Create(AKind, 0));
end;

procedure TTranslator.PopScope;
begin
  if FScopes.Count = 0 then
    Exit;
  TScope(FScopes[FScopes.Count - 1]).Free;
  FScopes.Delete(FScopes.Count - 1);
end;

procedure TTranslator.Append(const S: string);
begin
  if FLines.Count = 0 then
    FLines.Add(FIndent);
  if FLines[FLines.Count - 1] = '' then
    FLines[FLines.Count - 1] := FIndent;
  FLines[FLines.Count - 1] := FLines[FLines.Count - 1] + S;
end;

procedure TTranslator.PutLine(const S: string);
begin
  if FLines.Count = 0 then
    FLines.Add(FIndent)
  else if FLines[FLines.Count - 1] <> FIndent then
    FLines.Add(FIndent);
  FLines[FLines.Count - 1] := FIndent + S;
  FLines.Add(FIndent);
  FLastText := '';
  FPrevText := '';
  FLastChar := #0;
end;

procedure TTranslator.NL;
begin
  FLines.Add(FIndent);
  FLastText := '';
  FPrevText := '';
  FLastChar := #0;
end;

function TTranslator.SubstName(const S: string): string;
var
  idx: Integer;
begin
  idx := FSubst.IndexOfName(S);
  if idx < 0 then
    Result := S
  else
    Result := FSubst.ValueFromIndex[idx];
end;

procedure TTranslator.PutText(const S: string);
var
  needSpace: Boolean;
begin
  if S = '' then
    Exit;
  needSpace := True;
  if InNames(S, [';', ',', ')', ']', '.', ':', '^', '(', '[', '..', '<', '>']) then
    needSpace := False;
  if (FLastChar = #0) or (Pos(FLastChar, '([.^@<') > 0) then
    needSpace := False;
  if needSpace then
    Append(' ');
  Append(SubstName(S));
  FPrevText := FLastText;
  FLastText := S;
  FLastChar := S[Length(S)];
end;

procedure TTranslator.PutTok(const Tok: TToken);
var
  s: string;
begin
  if Tok.Kind = tkString then
  begin
    s := '''' + StringReplace(Tok.Text, '''', '''''', [rfReplaceAll]) + '''';
    PutText(s);
    Exit;
  end;
  PutText(Tok.Text);
end;

function TTranslator.CopyRange(AStart, AEnd: Integer): TTokenArray;
var
  k, n: Integer;
begin
  n := 0;
  if AEnd < AStart then
    AEnd := AStart;
  SetLength(Result, AEnd - AStart);
  for k := AStart to AEnd - 1 do
  begin
    Result[n] := FT[k];
    Inc(n);
  end;
end;

function TTranslator.IsSectionWord(const S: string): Boolean;
begin
  Result := InNames(S, ['var', 'const', 'type', 'procedure', 'function',
    'implementation', 'interface', 'begin', 'end', 'uses', 'threadvar',
    'resourcestring', 'label', 'initialization', 'finalization', 'asm',
    'exports']);
end;

procedure TTranslator.HandleUses(var i: Integer);
var
  parts: TStringList;
  s: string;
  j: Integer;
begin
  Inc(i);
  parts := TStringList.Create;
  try
    while (i < Length(FT)) and (FT[i].Text <> ';') do
    begin
      s := Lower(FT[i].Text);
      if not InNames(s, ['safert', 'safestrings', 'safearrays', 'safeerrors',
                         'safeconcurrency', 'safeffi', 'saferandom',
                         'sysutils', 'classes']) then
        parts.Add(FT[i].Text);
      Inc(i);
    end;
    if i < Length(FT) then
      Inc(i);
    s := 'uses safeRT, safeStrings, safeArrays, safeErrors, ' +
         'safeConcurrency, safeFFI, safeRandom, SysUtils, Classes';
    if parts.Count > 0 then
    begin
      for j := 0 to parts.Count - 1 do
        s := s + ', ' + parts[j];
    end;
    PutLine(s + ';');
  finally
    parts.Free;
  end;
end;

procedure TTranslator.CopySection(var i: Integer);
var
  s: string;
begin
  PutTok(FT[i]);
  Inc(i);
  while i < Length(FT) do
  begin
    s := Lower(FT[i].Text);
    if IsSectionWord(s) then
      Break;
    PutTok(FT[i]);
    if FT[i].Text = ';' then
      NL;
    Inc(i);
  end;
end;

procedure TTranslator.ParseTypeSpec(var i: Integer; const ANames: TStrings; AParam: Boolean);
var
  isOwn, isBorrow, isNonNull, isInitFlag, isChecked, isArena: Boolean;
  baseName, lowText, highText, typeText: string;
  j, depth: Integer;
  sym: TSym;
  sc: TScope;
  s: string;
begin
  isOwn := False;
  isBorrow := False;
  isNonNull := False;
  isInitFlag := False;
  isChecked := False;
  isArena := False;
  baseName := '';
  lowText := '0';
  highText := '0';

  while i < Length(FT) do
  begin
    s := Lower(FT[i].Text);
    if s = 'own' then isOwn := True
    else if s = 'borrow' then isBorrow := True
    else if s = 'nonnull' then isNonNull := True
    else if s = 'uninit' then isInitFlag := True
    else if s = 'checked' then isChecked := True
    else if s = 'arena' then isArena := True
    else Break;
    Inc(i);
  end;

  if i >= Length(FT) then
    Exit;

  if isArena then
  begin
    PutText('TArena');
    baseName := 'TArena';
    typeText := 'TArena';
  end
  else if Lower(FT[i].Text) = 'shared' then
  begin
    Inc(i);
    baseName := FT[i].Text;
    typeText := 'TShared<' + baseName + '>';
    PutText('TShared<');
    PutText(baseName);
    PutText('>');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'unsafe' then
  begin
    Inc(i);
    baseName := FT[i].Text;
    typeText := 'TUnsafeRef<' + baseName + '>';
    PutText('TUnsafeRef<');
    PutText(baseName);
    PutText('>');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'rng' then
  begin
    typeText := 'TRng';
    baseName := 'TRng';
    PutText('TRng');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'mutex' then
  begin
    typeText := 'TGuardLock';
    baseName := 'TGuardLock';
    PutText('TGuardLock');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'thread' then
  begin
    typeText := 'TSafeThread';
    baseName := 'TSafeThread';
    PutText('TSafeThread');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'atomic' then
  begin
    typeText := 'TAtomicInt';
    baseName := 'TAtomicInt';
    PutText('TAtomicInt');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'opt' then
  begin
    Inc(i);
    baseName := FT[i].Text;
    typeText := 'TOpt<' + baseName + '>';
    PutText('TOpt<');
    PutText(baseName);
    PutText('>');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'slice' then
  begin
    Inc(i);
    if (i < Length(FT)) and (Lower(FT[i].Text) = 'of') then Inc(i);
    baseName := FT[i].Text;
    typeText := 'TSlice<' + baseName + '>';
    PutText('TSlice<');
    PutText(baseName);
    PutText('>');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'shortstr' then
  begin
    typeText := 'TShortStr';
    baseName := 'TShortStr';
    PutText('TShortStr');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'fixedstr' then
  begin
    typeText := 'TFixedStr';
    baseName := 'TFixedStr';
    PutText('TFixedStr');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'cstring' then
  begin
    typeText := 'TCString';
    baseName := 'TCString';
    PutText('TCString');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'internstr' then
  begin
    typeText := 'TInternedStr';
    baseName := 'TInternedStr';
    PutText('TInternedStr');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'utf8text' then
  begin
    typeText := 'TUtf8Text';
    baseName := 'TUtf8Text';
    PutText('TUtf8Text');
    Inc(i);
  end
  else if Lower(FT[i].Text) = 'strview' then
  begin
    typeText := 'TStrView';
    baseName := 'TStrView';
    PutText('TStrView');
    Inc(i);
  end
  else
  begin
    if isChecked and (Lower(FT[i].Text) = 'array') then
    begin
      Inc(i);
      if (i < Length(FT)) and (FT[i].Text = '[') then Inc(i);
      lowText := '';
      while (i < Length(FT)) and (FT[i].Text <> '..') do
      begin
        lowText := lowText + FT[i].Text;
        Inc(i);
      end;
      if i < Length(FT) then Inc(i);
      highText := '';
      while (i < Length(FT)) and (FT[i].Text <> ']') do
      begin
        highText := highText + FT[i].Text;
        Inc(i);
      end;
      if i < Length(FT) then Inc(i);
      if (i < Length(FT)) and (Lower(FT[i].Text) = 'of') then Inc(i);
      baseName := FT[i].Text;
      typeText := 'TCheckedArray<' + baseName + '>';
      PutText('TCheckedArray<');
      PutText(baseName);
      PutText('>');
      Inc(i);
    end
    else
    begin
      if isInitFlag then
        PutText('TInit<');
      depth := 0;
      while i < Length(FT) do
      begin
        s := Lower(FT[i].Text);
        if (depth = 0) and ((FT[i].Text = ';') or (FT[i].Text = ')') or
           (FT[i].Text = '=') or IsSectionWord(s)) then Break;
        if (FT[i].Text = '[') or (FT[i].Text = '(') then Inc(depth);
        if (FT[i].Text = ']') or (FT[i].Text = ')') then Dec(depth);
        if (FT[i].Kind = tkIdent) and
           not InNames(s, ['array', 'of', 'record', 'class', 'set', 'file', 'packed']) then
          baseName := FT[i].Text;
        PutTok(FT[i]);
        Inc(i);
      end;
      if isInitFlag then
      begin
        PutText('>');
        typeText := 'TInit<' + baseName + '>';
      end
      else
        typeText := baseName;
    end;
  end;

  sc := CurScope;
  for j := 0 to ANames.Count - 1 do
  begin
    sym := TSym.Create(ANames[j], typeText);
    sym.Owned := isOwn;
    sym.Borrowed := isBorrow;
    sym.NonNull := isNonNull;
    sym.Checked := isChecked;
    sym.IsArena := isArena;
    sym.Init := isInitFlag;
    sym.Param := AParam;
    sym.IsShared := Pos('TShared<', typeText) = 1;
    sym.IsUnsafe := Pos('TUnsafeRef<', typeText) = 1;
    sym.IsThread := typeText = 'TSafeThread';
    sym.Lo := StrToIntDef(lowText, 0);
    sym.Hi := StrToIntDef(highText, 0);
    FSym.Add(sym);

    if (sc <> nil) and (sc.Kind = skRoutine) then
    begin
      if not AParam then
        sc.Declared.Add(ANames[j]);
      if isOwn then sc.Owned.Add(ANames[j]);
      if isBorrow then sc.Borrowed.Add(ANames[j]);
      if isNonNull then sc.NonNull.Add(ANames[j]);
      if isArena then
      begin
        sc.Arenas.Add(ANames[j]);
        sc.Inits.Add(ANames[j] + ' := TArena.Create(''' + ANames[j] + ''');');
      end;
      if typeText = 'TCString' then
      begin
        sc.ToFree.Add(ANames[j]);
        sc.Inits.Add(ANames[j] + ' := TCString.Create('''');');
      end;
      if isChecked then
        sc.Inits.Add(ANames[j] + ' := ' + typeText + '.Create(' +
          lowText + ',' + highText + ');');
      if sym.IsShared then
      begin
        sc.Shareds.Add(ANames[j]);
        sc.Inits.Add(ANames[j] + ' := ' + typeText + '.Create;');
        sc.ToFree.Add(ANames[j]);
      end;
      if sym.IsUnsafe then
        sc.UnsafeRefs.Add(ANames[j]);
      if Pos('TSlice<', typeText) = 1 then
        sc.ToFree.Add(ANames[j]);
      if sym.IsThread then
        sc.Threads.Add(ANames[j]);
      if typeText = 'TGuardLock' then
      begin
        sc.Inits.Add(ANames[j] + ' := TGuardLock.Create;');
        sc.ToFree.Add(ANames[j]);
      end;
    end
    else
    begin
      if isArena then
      begin
        FGlobalArenas.Add(ANames[j]);
        FGlobalInits.Add(ANames[j] + ' := TArena.Create(''' + ANames[j] + ''');');
      end;
      if typeText = 'TCString' then
        FGlobalArenas.Add(ANames[j]);
      if isChecked then
        FGlobalInits.Add(ANames[j] + ' := ' + typeText + '.Create(' +
          lowText + ',' + highText + ');');
      if sym.IsShared then
      begin
        FGlobalInits.Add(ANames[j] + ' := ' + typeText + '.Create;');
        FGlobalArenas.Add(ANames[j]);
      end;
      if sym.IsThread then
        FGlobalArenas.Add(ANames[j]);
      if Pos('TSlice<', typeText) = 1 then
        FGlobalArenas.Add(ANames[j]);
      if typeText = 'TGuardLock' then
      begin
        FGlobalInits.Add(ANames[j] + ' := TGuardLock.Create;');
        FGlobalArenas.Add(ANames[j]);
      end;
    end;
  end;
end;

procedure TTranslator.ParseVarSection(var i: Integer; AParams: Boolean);
var
  names: TStringList;
  sc: TScope;
begin
  if not AParams then
  begin
    PutTok(FT[i]);
    Inc(i);
  end;
  sc := CurScope;
  names := TStringList.Create;
  try
    while i < Length(FT) do
    begin
      if (not AParams) and IsSectionWord(Lower(FT[i].Text)) then Break;
      if AParams and (FT[i].Text = ')') then Break;
      names.Clear;

      if (AParams and (i < Length(FT))) and
         InNames(Lower(FT[i].Text), ['var', 'const', 'out']) then
      begin
        PutTok(FT[i]);
        Inc(i);
      end;

      while (i < Length(FT)) and (FT[i].Kind = tkIdent) do
      begin
        names.Add(FT[i].Text);
        PutTok(FT[i]);
        Inc(i);
        if (i < Length(FT)) and (FT[i].Text = ',') then
        begin
          PutTok(FT[i]);
          Inc(i);
        end
        else
          Break;
      end;

      if (i < Length(FT)) and (FT[i].Text = ':') then
      begin
        PutTok(FT[i]);
        Inc(i);
      end;

      ParseTypeSpec(i, names, AParams);

      if (i < Length(FT)) and (FT[i].Text = '=') then
      begin
        PutTok(FT[i]);
        Inc(i);
        while (i < Length(FT)) and (FT[i].Text <> ';') and (FT[i].Text <> ')') do
        begin
          PutTok(FT[i]);
          Inc(i);
        end;
      end;

      if (i < Length(FT)) and (FT[i].Text = ';') then
      begin
        PutTok(FT[i]);
        Inc(i);
        NL;
      end;
      if AParams and (i < Length(FT)) and (FT[i].Text = ')') then Break;
    end;
  finally
    names.Free;
  end;
end;

procedure TTranslator.ParseVariantType(var i: Integer; const ATypeName: string);
var
  def: TAdtDef;
  cse: TAdtCase;
  names: TStringList;
  params, args, fieldLines: TStringList;
  typeName, caseName, line: string;
  j: Integer;
begin
  Inc(i);
  def := FAdt.Add(ATypeName);
  PutLine(ATypeName + ' = class(TSumBase)');
  PutLine('end;');

  names := TStringList.Create;
  params := TStringList.Create;
  args := TStringList.Create;
  fieldLines := TStringList.Create;
  try
    while (i < Length(FT)) and (Lower(FT[i].Text) <> 'end') do
    begin
      if FT[i].Text = ';' then
      begin
        Inc(i);
        Continue;
      end;
      caseName := FT[i].Text;
      cse := def.AddCase(caseName);
      Inc(i);
      names.Clear;
      params.Clear;
      args.Clear;
      fieldLines.Clear;

      if (i < Length(FT)) and (FT[i].Text = '(') then
      begin
        Inc(i);
        while (i < Length(FT)) and (FT[i].Text <> ')') do
        begin
          names.Clear;
          while (i < Length(FT)) and (FT[i].Kind = tkIdent) do
          begin
            names.Add(FT[i].Text);
            Inc(i);
            if (i < Length(FT)) and (FT[i].Text = ',') then Inc(i) else Break;
          end;
          if (i < Length(FT)) and (FT[i].Text = ':') then Inc(i);
          typeName := '';
          while (i < Length(FT)) and (FT[i].Text <> ';') and (FT[i].Text <> ')') do
          begin
            if typeName <> '' then typeName := typeName + ' ';
            typeName := typeName + FT[i].Text;
            Inc(i);
          end;
          for j := 0 to names.Count - 1 do
          begin
            cse.AddField(names[j], typeName);
            fieldLines.Add('  ' + names[j] + ': ' + typeName + ';');
            params.Add('A' + names[j] + ': ' + typeName);
            args.Add('A' + names[j]);
          end;
          if (i < Length(FT)) and (FT[i].Text = ';') then Inc(i);
        end;
        if i < Length(FT) then Inc(i);
      end;

      PutLine(ATypeName + '_' + caseName + ' = class(' + ATypeName + ')');
      for j := 0 to fieldLines.Count - 1 do
        PutLine(fieldLines[j]);
      line := '  constructor Create(';
      for j := 0 to params.Count - 1 do
      begin
        if j > 0 then line := line + '; ';
        line := line + params[j];
      end;
      PutLine(line + ');');
      PutLine('end;');

      line := 'function ' + caseName + '(';
      for j := 0 to params.Count - 1 do
      begin
        if j > 0 then line := line + '; ';
        line := line + params[j];
      end;
      if params.Count = 0 then
        line := line + '): ' + ATypeName + ';'
      else
        line := line + '): ' + ATypeName + ';';
      FVariantHelpers.Add(line);
      FVariantHelpers.Add('begin');
      line := '  Result := ' + ATypeName + '_' + caseName + '.Create(';
      for j := 0 to args.Count - 1 do
      begin
        if j > 0 then line := line + ', ';
        line := line + args[j];
      end;
      FVariantHelpers.Add(line + ');');
      FVariantHelpers.Add('end;');

      line := 'constructor ' + ATypeName + '_' + caseName + '.Create(';
      for j := 0 to params.Count - 1 do
      begin
        if j > 0 then line := line + '; ';
        line := line + params[j];
      end;
      FVariantHelpers.Add(line + ');');
      FVariantHelpers.Add('begin');
      FVariantHelpers.Add('  inherited Create(' + IntToStr(cse.Tag) + ', ''' + caseName + ''');');
      for j := 0 to cse.FieldCount - 1 do
        FVariantHelpers.Add('  ' + cse.Field(j).Name + ' := A' + cse.Field(j).Name + ';');
      FVariantHelpers.Add('end;');

      if (i < Length(FT)) and (FT[i].Text = ';') then Inc(i);
      NL;
    end;
    if (i < Length(FT)) and (Lower(FT[i].Text) = 'end') then Inc(i);
    if (i < Length(FT)) and (FT[i].Text = ';') then Inc(i);
  finally
    names.Free;
    params.Free;
    args.Free;
    fieldLines.Free;
  end;
end;

procedure TTranslator.ParseTypeSection(var i: Integer);
var
  s, nameText: string;
  nameTok: TToken;
  depth: Integer;
  sc: TScope;
  hasEq: Boolean;
begin
  PutTok(FT[i]);
  Inc(i);
  while i < Length(FT) do
  begin
    s := Lower(FT[i].Text);
    if IsSectionWord(s) then Break;
    if FT[i].Kind <> tkIdent then
    begin
      PutTok(FT[i]);
      Inc(i);
      Continue;
    end;
    nameText := FT[i].Text;
    nameTok := FT[i];
    Inc(i);
    hasEq := False;
    if (i < Length(FT)) and (FT[i].Text = '=') then
    begin
      hasEq := True;
      Inc(i);
    end;
    if (i < Length(FT)) and (Lower(FT[i].Text) = 'variant') then
    begin
      ParseVariantType(i, nameText);
      Continue;
    end;
    PutTok(nameTok);
    if hasEq then
      PutText('=');
    depth := 0;
    while i < Length(FT) do
    begin
      s := Lower(FT[i].Text);
      if (s = 'record') or (s = 'object') or
         ((s = 'class') and ((i + 1 >= Length(FT)) or
           not InNames(Lower(FT[i + 1].Text), ['function', 'procedure', 'var',
             'operator', 'property', 'constructor', 'destructor']))) then
      begin
        PushScope(skOther);
        PutTok(FT[i]);
        Inc(i);
        Continue;
      end;
      if (s = 'end') and (CurScope <> nil) and (CurScope.Kind = skOther) then
      begin
        PutTok(FT[i]);
        Inc(i);
        PopScope;
        if (i < Length(FT)) and (FT[i].Text = ';') then
        begin
          PutTok(FT[i]);
          Inc(i);
        end;
        NL;
        Break;
      end;
      if (FT[i].Text = ';') and (depth = 0) then
      begin
        PutTok(FT[i]);
        Inc(i);
        NL;
        Break;
      end;
      if IsSectionWord(s) and (depth = 0) then Break;
      if (FT[i].Text = '(') or (FT[i].Text = '[') then Inc(depth);
      if (FT[i].Text = ')') or (FT[i].Text = ']') then Dec(depth);
      PutTok(FT[i]);
      Inc(i);
    end;
  end;
end;

procedure TTranslator.ParseRoutineHeader(var i: Integer);
var
  sc: TScope;
  hasBody: Boolean;
  s: string;
  directives: array of string;
  j: Integer;
begin
  sc := TScope.Create(skRoutine, i);
  FScopes.Add(sc);
  PutTok(FT[i]);
  Inc(i);
  while (i < Length(FT)) and (FT[i].Text <> '(') and (FT[i].Text <> ';') do
  begin
    PutTok(FT[i]);
    Inc(i);
  end;
  if (i < Length(FT)) and (FT[i].Text = '(') then
  begin
    PutTok(FT[i]);
    Inc(i);
    ParseVarSection(i, True);
    if (i < Length(FT)) and (FT[i].Text = ')') then
    begin
      PutTok(FT[i]);
      Inc(i);
    end;
  end;
  if (i < Length(FT)) and (FT[i].Text = ':') then
  begin
    PutTok(FT[i]);
    Inc(i);
    while (i < Length(FT)) and (FT[i].Text <> ';') do
    begin
      PutTok(FT[i]);
      Inc(i);
    end;
  end;
  if (i < Length(FT)) and (FT[i].Text = ';') then
  begin
    PutTok(FT[i]);
    Inc(i);
  end;

  SetLength(directives, 0);
  while i < Length(FT) do
  begin
    s := Lower(FT[i].Text);
    if not InNames(s, ['forward', 'external', 'cdecl', 'stdcall', 'safecall',
                  'register', 'pascal', 'inline', 'overload', 'override',
                  'virtual', 'abstract', 'reintroduce', 'deprecated', 'static',
                  'assembler', 'varargs', 'export', 'far', 'near', 'local',
                  'platform', 'experimental', 'unimplemented']) then Break;
    j := Length(directives);
    SetLength(directives, j + 1);
    directives[j] := FT[i].Text;
    PutTok(FT[i]);
    Inc(i);
  end;

  hasBody := False;
  if i < Length(FT) then
  begin
    s := Lower(FT[i].Text);
    hasBody := (s = 'begin') or (s = 'var') or (s = 'const') or (s = 'type');
  end;
  if hasBody then
  begin
    FNeedBodyInit := True;
    FBodyStartedAny := False;
  end
  else
  begin
    FScopes.Delete(FScopes.Count - 1);
    sc.Free;
  end;
end;

procedure TTranslator.HandleBegin(var i: Integer);
var
  sc: TScope;
  j: Integer;
begin
  sc := CurScope;
  if (sc <> nil) and (sc.Kind = skRoutine) and (not sc.BodyStarted) and FNeedBodyInit then
  begin
    PutLine('begin');
    for j := 0 to sc.Inits.Count - 1 do PutLine(sc.Inits[j]);
    for j := 0 to sc.NonNull.Count - 1 do
      PutLine('SafeCheckNil(Pointer(' + sc.NonNull[j] + '), ''' + sc.NonNull[j] + ''');');
    for j := 0 to sc.Borrowed.Count - 1 do
      PutLine('SafeCheck(Pointer(' + sc.Borrowed[j] + '));');
    sc.BodyStarted := True;
    FNeedBodyInit := False;
    FBodyStartedAny := True;
    Inc(i);
    Exit;
  end;
  if (sc <> nil) and (sc.Kind = skProgram) and (not sc.BodyStarted) then
  begin
    PutLine('{SPASCAL_MAIN}');
    PutLine('begin');
    for j := 0 to FGlobalInits.Count - 1 do PutLine(FGlobalInits[j]);
    sc.BodyStarted := True;
    FBodyStartedAny := True;
    Inc(i);
    Exit;
  end;
  PutLine('begin');
  PushScope(skBlock);
  Inc(i);
end;

procedure TTranslator.EmitDeferred(AScope: TScope);
var
  j: Integer;
begin
  for j := 0 to AScope.Deferred.Count - 1 do
    PutLine(AScope.Deferred[j] + ';');
end;

procedure TTranslator.EmitCleanup(AScope: TScope);
var
  j: Integer;
begin
  EmitDeferred(AScope);
  for j := 0 to AScope.Threads.Count - 1 do
  begin
    PutLine('if ' + AScope.Threads[j] + ' <> nil then');
    PutLine('begin');
    PutLine('  ' + AScope.Threads[j] + '.WaitFor;');
    PutLine('  FreeAndNil(' + AScope.Threads[j] + ');');
    PutLine('end;');
  end;
  for j := 0 to AScope.ToFree.Count - 1 do
    PutLine('FreeAndNil(' + AScope.ToFree[j] + ');');
  for j := 0 to AScope.Arenas.Count - 1 do
    PutLine('FreeAndNil(' + AScope.Arenas[j] + ');');
  for j := 0 to AScope.Owned.Count - 1 do
  begin
    PutLine('SafeFreeMem(Pointer(' + AScope.Owned[j] + '));');
    PutLine(AScope.Owned[j] + ' := nil;');
  end;
end;

procedure TTranslator.CheckAssigned(AScope: TScope);
var
  k, idx: Integer;
  sym: TSym;
  s: string;
  assigned: Boolean;
begin
  for idx := 0 to AScope.Declared.Count - 1 do
  begin
    s := AScope.Declared[idx];
    sym := FSym.Find(s);
    if sym = nil then Continue;
    if sym.Owned or sym.Borrowed or sym.Checked or sym.IsArena or
       sym.Init or sym.Param or sym.IsShared or sym.IsUnsafe or sym.IsThread or
       (sym.TypeName = 'TCString') then Continue;
    assigned := False;
    for k := AScope.StartIdx to Length(FT) - 2 do
    begin
      if SameText(FT[k].Text, s) and (FT[k + 1].Text = ':=') then
      begin
        assigned := True;
        Break;
      end;
      if SameText(FT[k].Text, 'for') and (k + 1 < Length(FT)) and
         SameText(FT[k + 1].Text, s) then
      begin
        assigned := True;
        Break;
      end;
      if (FT[k].Text = 'Inc') or (FT[k].Text = 'Dec') then
      begin
        if (k + 1 < Length(FT)) and (FT[k + 1].Text = '(') and
           (k + 2 < Length(FT)) and SameText(FT[k + 2].Text, s) then
        begin
          assigned := True;
          Break;
        end;
      end;
    end;
    if not assigned then
      raise Exception.CreateFmt('safepascal: local "%s" may be uninitialized', [s]);
  end;
end;

procedure TTranslator.HandleEnd(var i: Integer);
var
  sc, parent: TScope;
  next: string;
  j: Integer;
begin
  next := '';
  if i + 1 < Length(FT) then
    next := Lower(FT[i + 1].Text);
  sc := CurScope;

  if (next = 'arena') and (sc <> nil) and (sc.Kind = skArena) then
  begin
    EmitDeferred(sc);
    PutLine('finally');
    PutLine(sc.ArenaName + '.Leave;');
    PutLine('end');
    PopScope;
    Inc(i);
    Inc(i);
    Exit;
  end;

  if (sc <> nil) and (sc.Kind = skBlock) and (FScopes.Count >= 2) then
  begin
    if TScope(FScopes[FScopes.Count - 2]).Kind = skArena then
    begin
      parent := TScope(FScopes[FScopes.Count - 2]);
      PutLine('end');
      PutLine('finally');
      PutLine(parent.ArenaName + '.Leave;');
      PutLine('end');
      PopScope;
      PopScope;
      Inc(i);
      Exit;
    end;
    if TScope(FScopes[FScopes.Count - 2]).Kind = skSync then
    begin
      parent := TScope(FScopes[FScopes.Count - 2]);
      PutLine('end');
      PutLine('finally');
      PutLine(parent.ArenaName + '.Leave;');
      PutLine('end');
      PutLine('end');
      Dec(FSyncDepth);
      PopScope;
      PopScope;
      Inc(i);
      Exit;
    end;
    if TScope(FScopes[FScopes.Count - 2]).Kind = skUnsafe then
    begin
      PutLine('end');
      PutLine('finally');
      PutLine('UnsafeLeave;');
      PutLine('end');
      PutLine('end');
      Dec(FUnsafeDepth);
      PopScope;
      PopScope;
      Inc(i);
      Exit;
    end;
  end;

  if (sc <> nil) and ((sc.Kind = skOther) or (sc.Kind = skBlock)) then
  begin
    PutLine('end');
    PopScope;
    Inc(i);
    Exit;
  end;

  if (sc <> nil) and (sc.Kind = skRoutine) then
  begin
    CheckAssigned(sc);
    EmitCleanup(sc);
    PutLine('end');
    PopScope;
    Inc(i);
    Exit;
  end;

  if sc <> nil then
  begin
    EmitCleanup(sc);
    for j := 0 to FGlobalArenas.Count - 1 do
      PutLine('FreeAndNil(' + FGlobalArenas[j] + ');');
    if (i + 1 < Length(FT)) and (FT[i + 1].Text = '.') then
    begin
      PutLine('end.');
      Inc(i, 2);
    end
    else
    begin
      PutLine('end');
      Inc(i);
    end;
    NL;
    PopScope;
    Exit;
  end;

  PutLine('end');
  Inc(i);
end;

procedure TTranslator.HandleArena(var i: Integer);
var
  arenaName: string;
  sc: TScope;
begin
  Inc(i);
  arenaName := SubstName(FT[i].Text);
  Inc(i);
  if (i < Length(FT)) and (Lower(FT[i].Text) = 'do') then
    Inc(i);
  sc := TScope.Create(skArena, i);
  sc.ArenaName := arenaName;
  FScopes.Add(sc);
  PutLine(arenaName + '.Enter;');
  PutLine('try');
end;

procedure TTranslator.HandleGuard(var i: Integer);
var
  name, expr: string;
begin
  Inc(i);
  name := SubstName(FT[i].Text);
  Inc(i);
  if (i < Length(FT)) and (FT[i].Text = ':=') then Inc(i);
  expr := '';
  while (i < Length(FT)) and (FT[i].Text <> ';') do
  begin
    expr := expr + ' ' + SubstName(TokenLiteral(FT[i]));
    Inc(i);
  end;
  if i < Length(FT) then Inc(i);
  PutLine(name + ' :=' + expr + ';');
  PutLine('SafeCheck(Pointer(' + name + '));');
end;

procedure TTranslator.HandleDefer(var i: Integer);
var
  st: string;
begin
  Inc(i);
  st := '';
  while (i < Length(FT)) and (FT[i].Text <> ';') do
  begin
    st := st + ' ' + SubstName(TokenLiteral(FT[i]));
    Inc(i);
  end;
  if i < Length(FT) then Inc(i);
  if CurScope <> nil then
    CurScope.Deferred.Add(Trim(st))
  else
    FGlobalInits.Add('defer ' + st);
end;

procedure TTranslator.HandleUsing(var i: Integer);
var
  name: string;
begin
  Inc(i);
  name := SubstName(FT[i].Text);
  Inc(i);
  if (i < Length(FT)) and (Lower(FT[i].Text) = 'do') then Inc(i);
  PutLine('SafeCheck(Pointer(' + name + '));');
end;

procedure TTranslator.HandleNew(var i: Integer);
var
  name, pool: string;
begin
  Inc(i);
  if (i < Length(FT)) and (FT[i].Text = '(') then Inc(i);
  name := SubstName(FT[i].Text);
  Inc(i);
  pool := 'nil';
  if (i < Length(FT)) and (FT[i].Text = ',') then
  begin
    Inc(i);
    pool := SubstName(FT[i].Text);
    Inc(i);
  end;
  if (i < Length(FT)) and (FT[i].Text = ')') then Inc(i);
  PutLine(name + ' := SafeAlloc(SizeOf(' + name + '^), ''' +
    FSym.TypeOf(name) + ''', ' + pool + ');');
end;

procedure TTranslator.HandleDispose(var i: Integer);
var
  name: string;
begin
  Inc(i);
  if (i < Length(FT)) and (FT[i].Text = '(') then Inc(i);
  name := SubstName(FT[i].Text);
  if i + 1 < Length(FT) then Inc(i);
  if (i < Length(FT)) and (FT[i].Text = ')') then Inc(i);
  PutLine('SafeFreeMem(Pointer(' + name + '));');
  PutLine(name + ' := nil;');
end;

procedure TTranslator.HandleFail(var i: Integer);
var
  expr: string;
begin
  Inc(i);
  if (i < Length(FT)) and (FT[i].Text = '(') then Inc(i);
  expr := '';
  while (i < Length(FT)) and (FT[i].Text <> ')') do
  begin
    expr := expr + ' ' + SubstName(TokenLiteral(FT[i]));
    Inc(i);
  end;
  if i < Length(FT) then Inc(i);
  if (i < Length(FT)) and (FT[i].Text = ';') then Inc(i);
  PutLine('Fail(' + Trim(expr) + ');');
end;

procedure TTranslator.HandleCatch(var i: Integer);
var
  bodyStart, bodyEnd, recStart, recEnd, depth, onIdx, endIdx: Integer;
  excName, s: string;
  sub: TTranslator;
begin
  Inc(i);
  bodyStart := i;
  depth := 0;
  onIdx := -1;
  endIdx := -1;
  while i < Length(FT) do
  begin
    s := Lower(FT[i].Text);
    if (depth = 0) and (s = 'on') then
    begin
      onIdx := i;
      Break;
    end;
    if (depth = 0) and (s = 'end') then
    begin
      endIdx := i;
      Break;
    end;
    if InNames(s, ['begin', 'case', 'try', 'match', 'record', 'asm']) then Inc(depth);
    if s = 'end' then Dec(depth);
    Inc(i);
  end;
  if onIdx < 0 then
    raise Exception.Create('safepascal: catch without on clause');
  bodyEnd := onIdx;
  excName := FT[onIdx + 1].Text;
  Inc(i, 2);
  if (i < Length(FT)) and (Lower(FT[i].Text) = 'do') then Inc(i);
  recStart := i;
  depth := 0;
  while i < Length(FT) do
  begin
    s := Lower(FT[i].Text);
    if (depth = 0) and (s = 'end') then Break;
    if InNames(s, ['begin', 'case', 'try', 'match', 'record', 'asm']) then Inc(depth);
    if s = 'end' then Dec(depth);
    Inc(i);
  end;
  recEnd := i;
  endIdx := i;

  PutLine('try');
  sub := TTranslator.CreateSub(Self, CopyRange(bodyStart, bodyEnd));
  try
    sub.Translate;
  finally
    sub.Free;
  end;
  PutLine('except');
  PutLine('on ' + excName + ': ESpError do');
  PutLine('begin');
  sub := TTranslator.CreateSub(Self, CopyRange(recStart, recEnd));
  try
    sub.Translate;
  finally
    sub.Free;
  end;
  PutLine('end;');
  PutLine('end');
  i := endIdx + 1;
end;

procedure TTranslator.SkipArrow(var i: Integer);
begin
  if i + 1 < Length(FT) then
  begin
    if (FT[i].Text = '=') and (FT[i + 1].Text = '>') then
    begin
      Inc(i, 2);
      Exit;
    end;
    if FT[i].Text = '=>' then
    begin
      Inc(i);
      Exit;
    end;
  end;
end;

procedure TTranslator.HandleMatch(var i: Integer);
var
  valueName, caseName, boundName, genName, typeName, s: string;
  def: TAdtDef;
  cse: TAdtCase;
  fld: TAdtField;
  boundNames, genNames: TStringList;
  bodyStart, bodyEnd, depth, stopIdx: Integer;
  isOtherwise: Boolean;
  sub: TTranslator;
  j: Integer;
begin
  Inc(i);
  valueName := SubstName(FT[i].Text);
  Inc(i);
  if (i < Length(FT)) and (Lower(FT[i].Text) = 'with') then Inc(i);
  def := FAdt.Find(FSym.TypeOf(valueName));
  if def = nil then
    raise Exception.CreateFmt('safepascal: no variant type for "%s"', [valueName]);

  PutLine('case ' + valueName + '.Tag of');
  boundNames := TStringList.Create;
  genNames := TStringList.Create;
  try
    while i < Length(FT) do
    begin
      s := Lower(FT[i].Text);
      if s = 'end' then Break;
      if s = '|' then Inc(i);
      if i >= Length(FT) then Break;
      isOtherwise := Lower(FT[i].Text) = 'otherwise';
      if isOtherwise then
      begin
        Inc(i);
        SkipArrow(i);
      end
      else
      begin
        caseName := FT[i].Text;
        cse := def.FindCase(caseName);
        if cse = nil then
          raise Exception.CreateFmt('safepascal: unknown variant "%s"', [caseName]);
        Inc(i);
        boundNames.Clear;
        genNames.Clear;
        if (i < Length(FT)) and (FT[i].Text = '(') then
        begin
          Inc(i);
          while (i < Length(FT)) and (FT[i].Text <> ')') do
          begin
            boundNames.Add(FT[i].Text);
            Inc(i);
            if (i < Length(FT)) and (FT[i].Text = ',') then Inc(i);
          end;
          if i < Length(FT) then Inc(i);
        end;
        SkipArrow(i);
      end;

      bodyStart := i;
      depth := 0;
      stopIdx := i;
      while i < Length(FT) do
      begin
        s := Lower(FT[i].Text);
        if (depth = 0) and ((s = '|') or (s = 'end') or (s = 'otherwise') or
                            (s = '=>')) then Break;
        if InNames(s, ['begin', 'case', 'try', 'match', 'record', 'asm']) then Inc(depth);
        if s = 'end' then Dec(depth);
        Inc(i);
        stopIdx := i;
      end;
      bodyEnd := stopIdx;

      if isOtherwise then
      begin
        PutLine('else');
        PutLine('begin');
        sub := TTranslator.CreateSub(Self, CopyRange(bodyStart, bodyEnd));
        try
          sub.Translate;
        finally
          sub.Free;
        end;
        PutLine('end;');
      end
      else
      begin
        PutLine(IntToStr(cse.Tag) + ':');
        PutLine('begin');
        PutLine('CheckSumTag(' + valueName + ', ' + IntToStr(cse.Tag) +
          ', ''' + cse.Name + ''');');
        for j := 0 to boundNames.Count - 1 do
        begin
          boundName := boundNames[j];
          fld := cse.FindField(boundName);
          if fld = nil then
            raise Exception.CreateFmt('safepascal: variant "%s" has no field "%s"',
              [cse.Name, boundName]);
          Inc(FBoundCounter);
          genName := 'sp_bind_' + IntToStr(FBoundCounter) + '_' + fld.Name;
          typeName := fld.TypeName;
          FGlobalExtraVars.Add(genName + ': ' + typeName + ';');
          genNames.Add(genName);
          PutLine(genName + ' := ' + def.TypeName + '_' + cse.Name + '(' +
            valueName + ').' + fld.Name + ';');
        end;
        sub := TTranslator.CreateSub(Self, CopyRange(bodyStart, bodyEnd));
        try
          for j := 0 to boundNames.Count - 1 do
            sub.FSubst.Add(boundNames[j] + '=' + genNames[j]);
          sub.Translate;
        finally
          sub.Free;
        end;
        PutLine('end;');
      end;
      i := bodyEnd;
    end;
  finally
    boundNames.Free;
    genNames.Free;
  end;
  if (i < Length(FT)) and (Lower(FT[i].Text) = 'end') then Inc(i);
  PutLine('end');
end;

procedure TTranslator.CheckRestricted(const AText, ANext: string);
var
  sym: TSym;
begin
  if not FBodyStartedAny then
    Exit;
  if ANext = '.' then
    Exit;
  sym := FSym.Find(AText);
  if sym = nil then
    Exit;
  if FLastText = '.' then
    Exit;
  if (FLastText = '(') and InNames(FPrevText,
       ['SharedGet', 'SharedSet', 'SharedGetInt', 'SharedSetInt',
        'AtomicGet', 'AtomicInc', 'AtomicDec']) then
    Exit;
  if sym.IsShared then
    raise Exception.CreateFmt(
      'safepascal: shared "%s" must be used through SharedGet/SharedSet', [AText]);
  if (FLastText = '(') and InNames(FPrevText, ['UnsafeGet', 'UnsafePut']) then
    Exit;
  if sym.IsUnsafe and (FUnsafeDepth = 0) then
    raise Exception.CreateFmt(
      'safepascal: unsafe "%s" must be used inside an unsafe block', [AText]);
end;

procedure TTranslator.HandleSync(var i: Integer);
var
  lockName: string;
  sc: TScope;
begin
  Inc(i);
  lockName := SubstName(FT[i].Text);
  Inc(i);
  if (i < Length(FT)) and (Lower(FT[i].Text) = 'do') then Inc(i);
  PutLine('begin');
  PutLine(lockName + '.Enter;');
  PutLine('try');
  Inc(FSyncDepth);
  sc := TScope.Create(skSync, i);
  sc.ArenaName := lockName;
  FScopes.Add(sc);
end;

procedure TTranslator.HandleSpawn(var i: Integer);
var
  name, procName: string;
begin
  Inc(i);
  name := SubstName(FT[i].Text);
  Inc(i);
  if (i < Length(FT)) and (FT[i].Text = ':=') then Inc(i);
  procName := SubstName(FT[i].Text);
  if i + 1 < Length(FT) then Inc(i);
  if (i < Length(FT)) and (FT[i].Text = ';') then Inc(i);
  PutLine(name + ' := TSafeThread.Create(@' + procName + ');');
end;

procedure TTranslator.HandleJoin(var i: Integer);
var
  name: string;
begin
  Inc(i);
  name := SubstName(FT[i].Text);
  if i + 1 < Length(FT) then Inc(i);
  if (i < Length(FT)) and (FT[i].Text = ';') then Inc(i);
  PutLine(name + '.WaitFor;');
  PutLine('FreeAndNil(' + name + ');');
end;

procedure TTranslator.HandleUnsafeBlock(var i: Integer);
var
  reason: string;
  sc: TScope;
begin
  Inc(i);
  reason := TokenLiteral(FT[i]);
  Inc(i);
  if (i < Length(FT)) and (Lower(FT[i].Text) = 'do') then Inc(i);
  PutLine('begin');
  PutLine('UnsafeEnter(' + reason + ');');
  PutLine('try');
  Inc(FUnsafeDepth);
  sc := TScope.Create(skUnsafe, i);
  FScopes.Add(sc);
end;

function TTranslator.BracketHasDots(AOpen: Integer): Boolean;
var
  k, depth: Integer;
begin
  Result := False;
  depth := 0;
  for k := AOpen + 1 to Length(FT) - 1 do
  begin
    if FT[k].Text = ']' then
    begin
      if depth = 0 then Exit;
      Dec(depth);
    end
    else if FT[k].Text = '[' then
      Inc(depth)
    else if (FT[k].Text = '..') and (depth = 0) then
      Result := True;
  end;
end;

procedure TTranslator.HandleSliceExpr(var i: Integer);
var
  baseName, loText, hiText, rawType, inner: string;
  sym: TSym;
  depth, p: Integer;
begin
  baseName := SubstName(FT[i].Text);
  sym := FSym.Find(FT[i].Text);
  rawType := '';
  if sym <> nil then
    rawType := sym.TypeName;
  inner := 'Integer';
  p := Pos('<', rawType);
  if p > 0 then
  begin
    inner := Copy(rawType, p + 1, Length(rawType));
    p := Pos('>', inner);
    if p > 0 then
      inner := Copy(inner, 1, p - 1);
  end;
  Inc(i);
  if (i < Length(FT)) and (FT[i].Text = '[') then Inc(i);
  loText := '';
  while (i < Length(FT)) and (FT[i].Text <> '..') do
  begin
    loText := loText + ' ' + SubstName(FT[i].Text);
    Inc(i);
  end;
  if i < Length(FT) then Inc(i);
  hiText := '';
  depth := 0;
  while i < Length(FT) do
  begin
    if (FT[i].Text = '[') then Inc(depth);
    if (FT[i].Text = ']') then
    begin
      if depth = 0 then Break;
      Dec(depth);
    end;
    hiText := hiText + ' ' + SubstName(FT[i].Text);
    Inc(i);
  end;
  if i < Length(FT) then Inc(i);
  PutText('TSlice<' + inner + '>.FromRange(' + baseName + ',' + loText + ',' + hiText + ')');
end;

procedure TTranslator.MaybeSpecialize(var i: Integer);
var
  name, t, orig, emitName: string;
  sym: TSym;
  p, argIdx: Integer;
begin
  name := Lower(FT[i].Text);
  if not InNames(name, ['some', 'none', 'unwrap', 'unwrapor', 'initset',
                        'initget', 'success', 'failure', 'resultvalue',
                        'sharedget', 'sharedset', 'randompick', 'shuffle',
                        'unsafeget', 'unsafeput']) then
    Exit;
  if i + 1 >= Length(FT) then
    Exit;
  if FT[i + 1].Text = '<' then
    Exit;
  if FT[i + 1].Text <> '(' then
    Exit;
  t := 'Integer';
  argIdx := i + 2;
  if InNames(name, ['shuffle', 'randompick']) and (i + 4 < Length(FT)) then
    argIdx := i + 4;
  if argIdx < Length(FT) then
  begin
    sym := FSym.Find(FT[argIdx].Text);
    if sym <> nil then
    begin
      t := sym.TypeName;
      p := Pos('<', t);
      if p > 0 then
      begin
        t := Copy(t, p + 1, MaxInt);
        p := Pos('>', t);
        if p > 0 then
          t := Copy(t, 1, p - 1);
      end;
    end;
  end;
  orig := FT[i].Text;
  emitName := orig;
  if InNames(name, ['sharedget', 'sharedset']) and (t = 'Integer') then
  begin
    if name = 'sharedget' then emitName := 'SharedGetInt' else emitName := 'SharedSetInt';
    PutText(emitName);
    FLastText := emitName;
    FLastChar := emitName[Length(emitName)];
    Inc(i);
    Exit;
  end;
  PutText(orig);
  PutText('<');
  PutText(t);
  PutText('>');
  FLastText := orig;
  FLastChar := orig[Length(orig)];
  Inc(i);
end;

procedure TTranslator.InsertGenerated;
var
  idx, j, after: Integer;
begin
  idx := -1;
  for j := 0 to FLines.Count - 1 do
    if FLines[j] = FIndent + '{SPASCAL_MAIN}' then
    begin
      idx := j;
      Break;
    end;
  if idx < 0 then
    Exit;
  after := idx;
  if FGlobalExtraVars.Count > 0 then
  begin
    FLines.Insert(after, FIndent + 'var');
    Inc(after);
    for j := 0 to FGlobalExtraVars.Count - 1 do
      FLines.Insert(after + j, FIndent + '  ' + FGlobalExtraVars[j]);
    Inc(after, FGlobalExtraVars.Count);
  end;
  if FVariantHelpers.Count > 0 then
    for j := 0 to FVariantHelpers.Count - 1 do
      FLines.Insert(after + j, FVariantHelpers[j]);
  for j := FLines.Count - 1 downto 0 do
    if FLines[j] = FIndent + '{SPASCAL_MAIN}' then
    begin
      FLines.Delete(j);
      Break;
    end;
end;

function TTranslator.Translate: string;
var
  i: Integer;
  s: string;
  dummy: TScope;
  sym: TSym;
begin
  if not FSubMode then
    PutLine('{$mode delphi}{$H+}');
  dummy := TScope.Create(skProgram, 0);
  FScopes.Add(dummy);

  i := 0;
  while i < Length(FT) do
  begin
    s := Lower(FT[i].Text);
    FErrorLine := FT[i].Line;
    FErrorCol := FT[i].Col;

    if s = 'program' then
    begin
      PutTok(FT[i]);
      Inc(i);
      while (i < Length(FT)) and (FT[i].Text <> ';') do
      begin
        PutTok(FT[i]);
        Inc(i);
      end;
      if i < Length(FT) then
      begin
        PutTok(FT[i]);
        Inc(i);
        NL;
      end;
    end
    else if s = 'uses' then HandleUses(i)
    else if (s = 'var') or (s = 'threadvar') then ParseVarSection(i)
    else if (s = 'const') or (s = 'resourcestring') or (s = 'label') then CopySection(i)
    else if s = 'type' then ParseTypeSection(i)
    else if (s = 'procedure') or (s = 'function') then ParseRoutineHeader(i)
    else if s = 'begin' then HandleBegin(i)
    else if s = 'end' then HandleEnd(i)
    else if s = 'arena' then HandleArena(i)
    else if s = 'guard' then HandleGuard(i)
    else if s = 'defer' then HandleDefer(i)
    else if s = 'using' then HandleUsing(i)
    else if s = 'new' then HandleNew(i)
    else if s = 'dispose' then HandleDispose(i)
    else if s = 'fail' then HandleFail(i)
    else if s = 'catch' then HandleCatch(i)
    else if s = 'match' then HandleMatch(i)
    else if s = 'sync' then HandleSync(i)
    else if s = 'unsafe' then HandleUnsafeBlock(i)
    else if s = 'spawn' then HandleSpawn(i)
    else if s = 'join' then HandleJoin(i)
    else if (s = 'case') or (s = 'try') or (s = 'record') or (s = 'object') or
            (s = 'asm') or
            ((s = 'class') and ((i + 1 >= Length(FT)) or
              not InNames(Lower(FT[i + 1].Text),
                ['function', 'procedure', 'var', 'operator', 'property',
                 'constructor', 'destructor']))) then
    begin
      PushScope(skOther);
      PutTok(FT[i]);
      Inc(i);
    end
    else if (FT[i].Kind = tkIdent) and (i + 1 < Length(FT)) and
            (FT[i + 1].Text = '[') then
    begin
      sym := FSym.Find(FT[i].Text);
      if BracketHasDots(i + 1) then
        HandleSliceExpr(i)
      else if (sym <> nil) and sym.Checked then
      begin
        PutTok(FT[i]);
        PutText('.Items');
        Inc(i);
      end
      else
      begin
        PutTok(FT[i]);
        Inc(i);
      end;
    end
    else
    begin
      if FT[i].Kind = tkIdent then
      begin
        MaybeSpecialize(i);
        if i + 1 < Length(FT) then
          CheckRestricted(FT[i].Text, FT[i + 1].Text)
        else
          CheckRestricted(FT[i].Text, '');
      end;
      PutTok(FT[i]);
      Inc(i);
    end;
  end;

  if FScopes.Count > 0 then
    PopScope;

  if not FSubMode then
    InsertGenerated;

  while (FLines.Count > 0) and (Trim(FLines[FLines.Count - 1]) = '') do
    FLines.Delete(FLines.Count - 1);
  Result := FLines.Text;
end;

end.
