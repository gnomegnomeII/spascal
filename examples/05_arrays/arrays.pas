  {$mode delphi}{$H+}
  program arraydemo;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  var numbers: TCheckedArray<Integer>;
  window: TSlice<Integer>;
  begin
  numbers := TCheckedArray<Integer>.Create(0,4);
  numbers .Items[0] := 10; numbers .Items[1] := 20; numbers .Items[2] := 30; window := TSlice<Integer>.FromRange(numbers, 0, 2); WriteLn(window.Get(0), ' ', window.Get(2), ' ', window.Length);
  FreeAndNil(window);
  end.
