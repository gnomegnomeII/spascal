  {$mode delphi}{$H+}
  program errdemo;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  procedure Run(N: Integer);
  begin
  try
  if N<0 then
      Fail(10 , 'negative input');
      WriteLn('ok ', N);
  except
  on E: ESpError do
  begin
  WriteLn('error ', E.Code, ': ', E.Message);
  end;
  end
  ;
  end
  ;
  begin
  Run(3); Run(- 1);
  end.
