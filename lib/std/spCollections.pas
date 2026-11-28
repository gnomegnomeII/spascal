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

unit spCollections;

{$mode delphi}{$H+}

interface

uses
  SysUtils, safeRT, safeErrors;

type
  TSafeStack<T> = class
  private
    FArr: TCheckedArray<T>;
    FTop: Integer;
  public
    constructor Create(ACapacity: Integer);
    destructor Destroy; override;
    procedure Push(const AValue: T);
    function Pop: T;
    function Count: Integer;
  end;

  TSafeQueue<T> = class
  private
    FArr: TCheckedArray<T>;
    FHead: Integer;
    FTail: Integer;
    FCount: Integer;
  public
    constructor Create(ACapacity: Integer);
    destructor Destroy; override;
    procedure Push(const AValue: T);
    function Pop: T;
    function Count: Integer;
  end;

implementation

constructor TSafeStack<T>.Create(ACapacity: Integer);
begin
  inherited Create;
  if ACapacity < 1 then
    raise ESpBounds.Create('stack capacity must be positive');
  FArr := TCheckedArray<T>.Create(0, ACapacity - 1);
  FTop := 0;
end;

destructor TSafeStack<T>.Destroy;
begin
  FArr.Free;
  inherited Destroy;
end;

procedure TSafeStack<T>.Push(const AValue: T);
begin
  if FTop >= FArr.Hi + 1 then
    Fail(20, 'stack overflow');
  FArr.Items[FTop] := AValue;
  Inc(FTop);
end;

function TSafeStack<T>.Pop: T;
begin
  if FTop = 0 then
    Fail(21, 'pop from empty stack');
  Dec(FTop);
  Result := FArr.Items[FTop];
end;

function TSafeStack<T>.Count: Integer;
begin
  Result := FTop;
end;

constructor TSafeQueue<T>.Create(ACapacity: Integer);
begin
  inherited Create;
  if ACapacity < 1 then
    raise ESpBounds.Create('queue capacity must be positive');
  FArr := TCheckedArray<T>.Create(0, ACapacity - 1);
  FHead := 0;
  FTail := 0;
  FCount := 0;
end;

destructor TSafeQueue<T>.Destroy;
begin
  FArr.Free;
  inherited Destroy;
end;

procedure TSafeQueue<T>.Push(const AValue: T);
begin
  if FCount = (FArr.Hi - FArr.Lo + 1) then
    Fail(30, 'queue full');
  FArr.Items[FTail] := AValue;
  FTail := FArr.Lo + ((FTail - FArr.Lo + 1) mod (FArr.Hi - FArr.Lo + 1));
  Inc(FCount);
end;

function TSafeQueue<T>.Pop: T;
begin
  if FCount = 0 then
    Fail(31, 'pop from empty queue');
  Result := FArr.Items[FHead];
  FHead := FArr.Lo + ((FHead - FArr.Lo + 1) mod (FArr.Hi - FArr.Lo + 1));
  Dec(FCount);
end;

function TSafeQueue<T>.Count: Integer;
begin
  Result := FCount;
end;

end.
