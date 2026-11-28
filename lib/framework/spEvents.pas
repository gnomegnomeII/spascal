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

unit spEvents;

{$mode delphi}{$H+}

interface

uses
  Classes, SysUtils, safeRT, safeConcurrency;

type
  TEventHandler = procedure(const AName, APayload: string) of object;

  TSubscriber = class
  public
    EventName: string;
    Handler: TEventHandler;
  end;

  TEventBus = class
  private
    FLock: TGuardLock;
    FList: TList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Subscribe(const AName: string; AHandler: TEventHandler);
    procedure Unsubscribe(const AName: string; AHandler: TEventHandler);
    procedure Publish(const AName, APayload: string);
    function SubscriberCount: Integer;
  end;

implementation

constructor TEventBus.Create;
begin
  inherited Create;
  FLock := TGuardLock.Create;
  FList := TList.Create;
end;

destructor TEventBus.Destroy;
var
  i: Integer;
begin
  for i := 0 to FList.Count - 1 do
    TObject(FList[i]).Free;
  FList.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TEventBus.Subscribe(const AName: string; AHandler: TEventHandler);
var
  s: TSubscriber;
begin
  if not Assigned(AHandler) then
    raise ESpNil.Create('subscribe needs a handler');
  s := TSubscriber.Create;
  s.EventName := AName;
  s.Handler := AHandler;
  FLock.Enter;
  try
    FList.Add(s);
  finally
    FLock.Leave;
  end;
end;

procedure TEventBus.Unsubscribe(const AName: string; AHandler: TEventHandler);
var
  i: Integer;
  s: TSubscriber;
begin
  FLock.Enter;
  try
    for i := FList.Count - 1 downto 0 do
    begin
      s := TSubscriber(FList[i]);
      if SameText(s.EventName, AName) and (TMethod(s.Handler).Code = TMethod(AHandler).Code) and
         (TMethod(s.Handler).Data = TMethod(AHandler).Data) then
      begin
        s.Free;
        FList.Delete(i);
      end;
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TEventBus.Publish(const AName, APayload: string);
var
  i: Integer;
  s: TSubscriber;
  snapshot: TList;
begin
  snapshot := TList.Create;
  try
    FLock.Enter;
    try
      for i := 0 to FList.Count - 1 do
      begin
        s := TSubscriber(FList[i]);
        if SameText(s.EventName, AName) then
          snapshot.Add(s);
      end;
    finally
      FLock.Leave;
    end;
    for i := 0 to snapshot.Count - 1 do
      TSubscriber(snapshot[i]).Handler(AName, APayload);
  finally
    snapshot.Free;
  end;
end;

function TEventBus.SubscriberCount: Integer;
begin
  FLock.Enter;
  try
    Result := FList.Count;
  finally
    FLock.Leave;
  end;
end;

end.
