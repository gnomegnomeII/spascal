  {$mode delphi}{$H+}
  program hello;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  var name: TShortStr;
  begin
  name.Text := 'kitchen'; WriteLn('hello ', name.Text);
  end.
