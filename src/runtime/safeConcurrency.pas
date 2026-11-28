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

unit safeConcurrency;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils, safeRT, safeErrors;

type
  TGuardLock = class
  private
    FLock: TRTLCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Enter;
    procedure Leave;
  end;

  TAtomicInt = record
  private
    FValue: LongInt;
  public
    function Get: LongInt;
    procedure SetValue(AValue: LongInt);
    function Increment: LongInt;
    function Decrement: LongInt;
  end;

  TShared<T> = class
  private
    FLock: TGuardLock;
    FValue: T;
  public
    constructor Create;
    destructor Destroy; override;
    function Get: T;
    procedure SetValue(const AValue: T);
  end;

  TSafeThread = class(TThread)
  private
    FProc: TProcedure;
  protected
    procedure Execute; override;
  public
    constructor Create(AProc: TProcedure);
    destructor Destroy; override;
  end;

function SharedGet<T>(AValue: TShared<T>): T;
procedure SharedSet<T>(AValue: TShared<T>; const AData: T);
function SharedGetInt(AValue: TShared<Integer>): Integer;
procedure SharedSetInt(AValue: TShared<Integer>; AData: Integer);
function AtomicGet(var AValue: TAtomicInt): LongInt;
function AtomicInc(var AValue: TAtomicInt): LongInt;
function AtomicDec(var AValue: TAtomicInt): LongInt;

implementation

constructor TGuardLock.Create;
begin
  inherited Create;
  InitCriticalSection(FLock);
end;

destructor TGuardLock.Destroy;
begin
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TGuardLock.Enter;
begin
  EnterCriticalSection(FLock);
end;

procedure TGuardLock.Leave;
begin
  LeaveCriticalSection(FLock);
end;

function TAtomicInt.Get: LongInt;
begin
  Result := InterlockedExchangeAdd(FValue, 0);
end;

procedure TAtomicInt.SetValue(AValue: LongInt);
begin
  InterlockedExchange(FValue, AValue);
end;

function TAtomicInt.Increment: LongInt;
begin
  Result := InterlockedIncrement(FValue);
end;

function TAtomicInt.Decrement: LongInt;
begin
  Result := InterlockedDecrement(FValue);
end;

constructor TShared<T>.Create;
begin
  inherited Create;
  FLock := TGuardLock.Create;
end;

destructor TShared<T>.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TShared<T>.Get: T;
begin
  FLock.Enter;
  try
    Result := FValue;
  finally
    FLock.Leave;
  end;
end;

procedure TShared<T>.SetValue(const AValue: T);
begin
  FLock.Enter;
  try
    FValue := AValue;
  finally
    FLock.Leave;
  end;
end;

function SharedGet<T>(AValue: TShared<T>): T;
begin
  if Pointer(AValue) = nil then
    raise ESpNil.Create('SharedGet on nil');
  Result := AValue.Get;
end;

procedure SharedSet<T>(AValue: TShared<T>; const AData: T);
begin
  if Pointer(AValue) = nil then
    raise ESpNil.Create('SharedSet on nil');
  AValue.SetValue(AData);
end;

function SharedGetInt(AValue: TShared<Integer>): Integer;
begin
  if Pointer(AValue) = nil then
    raise ESpNil.Create('SharedGetInt on nil');
  Result := AValue.Get;
end;

procedure SharedSetInt(AValue: TShared<Integer>; AData: Integer);
begin
  if Pointer(AValue) = nil then
    raise ESpNil.Create('SharedSetInt on nil');
  AValue.SetValue(AData);
end;

function AtomicGet(var AValue: TAtomicInt): LongInt;
begin
  Result := AValue.Get;
end;

function AtomicInc(var AValue: TAtomicInt): LongInt;
begin
  Result := AValue.Increment;
end;

function AtomicDec(var AValue: TAtomicInt): LongInt;
begin
  Result := AValue.Decrement;
end;

constructor TSafeThread.Create(AProc: TProcedure);
begin
  if not Assigned(AProc) then
    raise ESpNil.Create('spawn requires a procedure');
  inherited Create(True);
  FreeOnTerminate := False;
  FProc := AProc;
  Start;
end;

destructor TSafeThread.Destroy;
begin
  if not Terminated then
  begin
    WaitFor;
  end;
  inherited Destroy;
end;

procedure TSafeThread.Execute;
begin
  try
    FProc();
  except
    on E: Exception do
      WriteLn(StdErr, 'safeConcurrency: thread raised ', E.ClassName, ': ', E.Message);
  end;
end;

end.
