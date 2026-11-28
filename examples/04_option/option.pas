  {$mode delphi}{$H+}
  program optdemo;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  procedure Find(A: Integer); var found: TOpt<Integer>;
  seen: TInit<Integer>;
  begin
  if A> 0 then found := Some<Integer>(A) else found := None<Integer>; seen := InitSet<Integer>(A * 2); WriteLn(UnwrapOr<Integer>(found, - 1), ' ', InitGet<Integer>(seen));
  end
  ;
  begin
  Find(4); Find(- 1);
  end.
