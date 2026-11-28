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

unit safeErrors;

{$mode delphi}{$H+}

interface

uses
  SysUtils, safeRT;

type
  ESpError = class(Exception)
  public
    Code: Integer;
    constructor CreateCode(ACode: Integer; const AMsg: string);
  end;

  TResult<T> = record
  public
    Ok: Boolean;
    Value: T;
    ErrCode: Integer;
    ErrMsg: string;
  end;

procedure Fail(ACode: Integer; const AMsg: string);
function Success<T>(const AValue: T): TResult<T>;
function Failure<T>(ACode: Integer; const AMsg: string): TResult<T>;
function ResultValue<T>(const AResult: TResult<T>): T;
function ResultCode<T>(const AResult: TResult<T>): Integer;
function ResultMessage<T>(const AResult: TResult<T>): string;

implementation

constructor ESpError.CreateCode(ACode: Integer; const AMsg: string);
begin
  inherited Create(AMsg);
  Code := ACode;
end;

procedure Fail(ACode: Integer; const AMsg: string);
begin
  raise ESpError.CreateCode(ACode, AMsg);
end;

function Success<T>(const AValue: T): TResult<T>;
begin
  Result.Ok := True;
  Result.Value := AValue;
  Result.ErrCode := 0;
  Result.ErrMsg := '';
end;

function Failure<T>(ACode: Integer; const AMsg: string): TResult<T>;
begin
  Result := Default(TResult<T>);
  Result.Ok := False;
  Result.ErrCode := ACode;
  Result.ErrMsg := AMsg;
end;

function ResultValue<T>(const AResult: TResult<T>): T;
begin
  if not AResult.Ok then
    raise ESpError.CreateCode(AResult.ErrCode,
      'ResultValue on failure: ' + AResult.ErrMsg);
  Result := AResult.Value;
end;

function ResultCode<T>(const AResult: TResult<T>): Integer;
begin
  Result := AResult.ErrCode;
end;

function ResultMessage<T>(const AResult: TResult<T>): string;
begin
  Result := AResult.ErrMsg;
end;

end.
