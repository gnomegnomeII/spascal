  {$mode delphi}{$H+}
  program randdemo;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  var gen: TRng;
  deck: TCheckedArray<Integer>;
  i: Integer;
  begin
  deck := TCheckedArray<Integer>.Create(0,4);
  gen := MakeRng(1337); for i := 0 to 4 do deck .Items[i] := i; WriteLn('roll ', RandomInt(gen, 1, 6)); WriteLn('unit ', RandomFloat(gen): 0: 3); Shuffle<Integer>(gen, deck); for i := 0 to 4 do Write(deck .Items[i], ' '); WriteLn;
  end.
