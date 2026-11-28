  {$mode delphi}{$H+}
  program arenademo;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  type PNode =^TNode;
  TNode = record Value: Integer;
  end
  ; var pool: TArena;
  p: PNode;
  begin
  pool := TArena.Create('pool');
  pool.Enter;
  try
  begin
  p := SafeAlloc(SizeOf(p^), 'PNode', pool);
  ; p^.Value := 42; WriteLn(p^.Value);
  end
  finally
  pool.Leave;
  end
  ;
  FreeAndNil(pool);
  end.
