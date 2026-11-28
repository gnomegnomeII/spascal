  {$mode delphi}{$H+}
  program threads;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  var counter: TShared<Integer>;
  gate: TGuardLock;
  worker: TSafeThread;
  procedure Bump; var i: Integer;
  begin
  for i := 1 to 1000 do
  begin
  gate.Enter;
  try
  begin
  SharedSetInt(counter, SharedGetInt(counter) + 1);
  end
  finally
  gate.Leave;
  end
  end
  ;
  end
  ;
  begin
  counter := TShared<Integer>.Create;
  gate := TGuardLock.Create;
  worker := TSafeThread.Create(@Bump);
  worker.WaitFor;
  FreeAndNil(worker);
  WriteLn(SharedGetInt(counter));
  FreeAndNil(counter);
  FreeAndNil(gate);
  FreeAndNil(worker);
  end.
