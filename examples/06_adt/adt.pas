  {$mode delphi}{$H+}
  program adtdemo;
  uses safeRT, safeStrings, safeArrays, safeErrors, safeConcurrency, safeFFI, safeRandom, SysUtils, Classes;
  type
  TShape = class(TSumBase)
  end;
  TShape_Circle = class(TShape)
    r: Double;
    constructor Create(Ar: Double);
  end;
  
  TShape_Rect = class(TShape)
    w: Double;
    h: Double;
    constructor Create(Aw: Double; Ah: Double);
  end;
  
  TShape_Point = class(TShape)
    constructor Create();
  end;
  
  var shape: TShape;
  var
    sp_bind_1_r: Double;
    sp_bind_2_w: Double;
    sp_bind_3_h: Double;
function Circle(Ar: Double): TShape;
begin
  Result := TShape_Circle.Create(Ar);
end;
constructor TShape_Circle.Create(Ar: Double);
begin
  inherited Create(0, 'Circle');
  r := Ar;
end;
function Rect(Aw: Double; Ah: Double): TShape;
begin
  Result := TShape_Rect.Create(Aw, Ah);
end;
constructor TShape_Rect.Create(Aw: Double; Ah: Double);
begin
  inherited Create(1, 'Rect');
  w := Aw;
  h := Ah;
end;
function Point(): TShape;
begin
  Result := TShape_Point.Create();
end;
constructor TShape_Point.Create();
begin
  inherited Create(2, 'Point');
end;
  begin
  shape := Circle(2.5);
  case shape.Tag of
  0:
  begin
  CheckSumTag(shape, 0, 'Circle');
  sp_bind_1_r := TShape_Circle(shape).r;
  WriteLn('circle ', sp_bind_1_r);
  end;
  1:
  begin
  CheckSumTag(shape, 1, 'Rect');
  sp_bind_2_w := TShape_Rect(shape).w;
  sp_bind_3_h := TShape_Rect(shape).h;
  WriteLn('rect ', sp_bind_2_w, 'x', sp_bind_3_h);
  end;
  2:
  begin
  CheckSumTag(shape, 2, 'Point');
  WriteLn('point');
  end;
  else
  begin
  WriteLn('unknown');
  end;
  end
  ;
  end.
