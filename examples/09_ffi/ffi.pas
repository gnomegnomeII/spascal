  {$mode delphi}{$H+}
  program ffidemo;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  var raw: TUnsafeRef<Integer>;
  procedure Poke; var local: Integer;
  begin
  local := 5; raw.Ptr := @local; raw.Tag := 'local int';
  begin
  UnsafeEnter('foreign write through raw pointer');
  try
  begin
  UnsafePut<Integer>(raw, 12); WriteLn(UnsafeGet<Integer>(raw));
  end
  finally
  UnsafeLeave;
  end
  end
  ;
  end
  ;
  begin
  Poke;
  end.
