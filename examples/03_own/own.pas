  {$mode delphi}{$H+}
  program owndemo;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  type PNode =^TNode;
  TNode = record Value: Integer;
  end
  ; procedure Show(N: Integer); var node: PNode;
  begin
  node := SafeAlloc(SizeOf(node^), 'PNode', nil);
  ; node^.Value := N;
  SafeCheck(Pointer(node));
  WriteLn(node^.Value);
  WriteLn ( 'scope closed' );
  SafeFreeMem(Pointer(node));
  node := nil;
  end
  ;
  begin
  Show(9);
  end.
