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

unit safeFFI;

{$mode delphi}{$H+}

interface

uses
  SysUtils, safeRT;

type
  TUnsafeRef<T> = record
  public
    Ptr: Pointer;
    Tag: string;
    function Check: Pointer;
  end;

procedure UnsafeEnter(const AReason: string);
procedure UnsafeLeave;
function UnsafeDepth: Integer;
function UnsafeReason: string;

function UnsafeGet<T>(const ARef: TUnsafeRef<T>): T;
procedure UnsafePut<T>(var ARef: TUnsafeRef<T>; const AValue: T);

implementation

var
  GUnsafeDepth: Integer = 0;
  GUnsafeReason: string = '';

function TUnsafeRef<T>.Check: Pointer;
begin
  if Ptr = nil then
    raise ESpNil.Create('unsafe reference is nil');
  if GUnsafeDepth = 0 then
    raise ESpMemory.Create('unsafe reference used outside an unsafe block');
  Result := Ptr;
end;

procedure UnsafeEnter(const AReason: string);
begin
  if AReason = '' then
    raise ESpMemory.Create('unsafe block needs a reason');
  Inc(GUnsafeDepth);
  GUnsafeReason := AReason;
end;

procedure UnsafeLeave;
begin
  if GUnsafeDepth = 0 then
    raise ESpMemory.Create('UnsafeLeave without UnsafeEnter');
  Dec(GUnsafeDepth);
  if GUnsafeDepth = 0 then
    GUnsafeReason := '';
end;

function UnsafeDepth: Integer;
begin
  Result := GUnsafeDepth;
end;

function UnsafeReason: string;
begin
  Result := GUnsafeReason;
end;

function UnsafeGet<T>(const ARef: TUnsafeRef<T>): T;
var
  p: Pointer;
begin
  p := ARef.Check;
  Move(p^, Result, SizeOf(T));
end;

procedure UnsafePut<T>(var ARef: TUnsafeRef<T>; const AValue: T);
var
  p: Pointer;
begin
  p := ARef.Check;
  Move(AValue, p^, SizeOf(T));
end;

end.
