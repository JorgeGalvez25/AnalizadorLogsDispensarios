unit UParserWayne2W;

interface

uses
  SysUtils, Classes, UVentaModelo, UParserBase;

const
  MAX_POS_WAYNE2W = 64;
  MAX_MANG_WAYNE2W = 4;

type
  TEstadoPosWayne2W = record
    Estatus: Integer;
    Manguera: Integer;
    HoraCambio: TDateTime;
    TienePrevio: Boolean;
    EstadoPrevio: Integer;
    HoraPrevio: TDateTime;
    TsStrPrevio: string;
    EvidenciaPrevio: string;
    ArchivoPrevio: string;
    LineaPrevio: Integer;
    UltTotal: array[1..MAX_MANG_WAYNE2W] of Double;
    TieneUltTotal: array[1..MAX_MANG_WAYNE2W] of Boolean;
    PresetPendiente: Boolean;
    PresetTipo: TTipoVenta;
    PresetValor: Double;
    PresetComb: Integer;
    PresetTexto: string;
    PresetTs: TDateTime;
    PresetTsStr: string;
    PresetArchivo: string;
    PresetLinea: Integer;
    PresetDetalle: string;
    VentaActiva: TVenta;
    EsperandoLecturaFinal: Boolean;
    HoraFinPendiente: TDateTime;
    UltimaVentaCerrada: TVenta;
    HoraUltimaVentaCerrada: TDateTime;
  end;

  TParserWayne2W = class(TParserBase)
  private
    FPos: array[1..MAX_POS_WAYNE2W] of TEstadoPosWayne2W;
    FMaxPosDetectada: Integer;
    FContadorVentas: Integer;
    FPosCicloActual: Integer;
    FNumPasoActual: Integer;
    FUltPosFinVenta: Integer;
    FUltPosTotales: Integer;
    FUltMangTotales: Integer;
    function NombreEstadoWayne2W(AEstatus: Integer): string;
    function ParseFloatInv(const S: string; ADefault: Double = 0): Double;
    function ExtraerToken(const S: string; AIndice: Integer): string;
    function ExtraerEnteroDespues(const S, APrefijo: string): Integer;
    function IniciarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      AArchivo: string; ALinea: Integer; AIncompletaInicio: Boolean;
      const AEvidencia: string): TVenta;
    procedure CerrarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
    procedure ProcesarEstatusDisp(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarLecturaFinalR(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarTotalR(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoPreset(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer; EsLitros: Boolean);
    procedure ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarLineaEmu(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
  protected
    procedure IniciarAnalisis; override;
    procedure ProcesarLinea(const AArchivo: string; ANumLinea: Integer;
      ATimestamp: TDateTime; const ATsStr, AResto, ALineaCompleta: string); override;
    procedure FinalizarAnalisis; override;
  public
    function NombreMarca: string; override;
  end;

implementation

uses
  Math;

{ TParserWayne2W }

function TParserWayne2W.NombreMarca: string;
begin
  Result := 'WAYNE2W';
end;

procedure TParserWayne2W.IniciarAnalisis;
var
  I: Integer;
begin
  inherited IniciarAnalisis;
  FillChar(FPos, SizeOf(FPos), 0);
  for I := 1 to MAX_POS_WAYNE2W do
    FPos[I].Estatus := -1;
  FMaxPosDetectada := 0;
  FContadorVentas := 0;
  FPosCicloActual := 0;
  FNumPasoActual := -1;
  FUltPosFinVenta := 0;
  FUltPosTotales := 0;
  FUltMangTotales := 0;
end;

function TParserWayne2W.NombreEstadoWayne2W(AEstatus: Integer): string;
begin
  case AEstatus of
    0: Result := 'Sin Comunicacion (0)';
    1: Result := 'Inactivo (1)';
    2: Result := 'Despachando (2)';
    3: Result := 'Fin de Venta (3)';
    5: Result := 'Llamando (5)';
    7: Result := 'Deshabilitado (7)';
    8: Result := 'Detenido (8)';
    9: Result := 'Autorizado (9)';
  else
    Result := 'Desconocido (' + IntToStr(AEstatus) + ')';
  end;
end;

function TParserWayne2W.ParseFloatInv(const S: string; ADefault: Double): Double;
var
  Clean: string;
  OldSep: Char;
begin
  Clean := Trim(StringReplace(S, ',', '', [rfReplaceAll]));
  OldSep := DecimalSeparator;
  DecimalSeparator := '.';
  try
    Result := StrToFloatDef(Clean, ADefault);
  finally
    DecimalSeparator := OldSep;
  end;
end;

function TParserWayne2W.ExtraerToken(const S: string; AIndice: Integer): string;
var
  I, Len, Count, StartPos: Integer;
begin
  Result := '';
  Len := Length(S);
  I := 1;
  Count := 0;
  while I <= Len do
  begin
    while (I <= Len) and (S[I] = ' ') do
      Inc(I);
    if I > Len then
      Break;
    StartPos := I;
    while (I <= Len) and (S[I] <> ' ') do
      Inc(I);
    Inc(Count);
    if Count = AIndice then
    begin
      Result := Copy(S, StartPos, I - StartPos);
      Exit;
    end;
  end;
end;

function TParserWayne2W.ExtraerEnteroDespues(const S, APrefijo: string): Integer;
var
  P, I, Len: Integer;
  NumStr: string;
begin
  Result := 0;
  P := Pos(APrefijo, S);
  if P = 0 then
    Exit;
  I := P + Length(APrefijo);
  Len := Length(S);
  while (I <= Len) and (S[I] = ' ') do
    Inc(I);
  NumStr := '';
  while (I <= Len) and (S[I] in ['0'..'9']) do
  begin
    NumStr := NumStr + S[I];
    Inc(I);
  end;
  if NumStr <> '' then
    Result := StrToIntDef(NumStr, 0);
end;

function TParserWayne2W.IniciarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, AArchivo: string; ALinea: Integer;
  AIncompletaInicio: Boolean; const AEvidencia: string): TVenta;
var
  V: TVenta;
begin
  Inc(FContadorVentas);
  V := TVenta.Create;
  V.Id := FContadorVentas;
  V.Posicion := APos;
  V.Manguera := 0;
  V.HoraInicio := ATs;
  V.TieneInicio := (ATs > 0);
  V.IncompletaInicio := AIncompletaInicio;
  V.ArchivoInicio := AArchivo;
  V.LineaInicio := ALinea;

  // Aplicar preset pendiente si llego en los ultimos 5 minutos
  if FPos[APos].PresetPendiente and
     ((ATs = 0) or (FPos[APos].PresetTs = 0) or ((ATs - FPos[APos].PresetTs) * 86400 <= 300)) then
  begin
    V.TipoVenta := FPos[APos].PresetTipo;
    V.PresetSolicitado := FPos[APos].PresetValor;
    V.PresetTexto := FPos[APos].PresetTexto;
    // Solo asignar combustible si vino explicito (> 0) en el comando
    if FPos[APos].PresetComb > 0 then
      V.Combustible := FPos[APos].PresetComb;
    V.AgregarComando(FPos[APos].PresetTs, FPos[APos].PresetTsStr,
      V.TipoVentaTexto, FPos[APos].PresetDetalle,
      FPos[APos].PresetArchivo, FPos[APos].PresetLinea);
    FPos[APos].PresetPendiente := False;
    FPos[APos].PresetComb := 0;
  end
  else
  begin
    V.TipoVenta := tvDirecta;
    V.PresetTexto := '-';
  end;

  // Registrar estado previo (Llamando 5 o Autorizado 9) si ocurrio en los ultimos 120s
  if FPos[APos].TienePrevio and
     ((ATs = 0) or (FPos[APos].HoraPrevio = 0) or ((ATs - FPos[APos].HoraPrevio) * 86400 <= 120)) then
  begin
    V.AgregarCambioEstado(FPos[APos].HoraPrevio, FPos[APos].TsStrPrevio,
      NombreEstadoWayne2W(1), NombreEstadoWayne2W(FPos[APos].EstadoPrevio),
      FPos[APos].EvidenciaPrevio, FPos[APos].ArchivoPrevio,
      FPos[APos].LineaPrevio);
    V.AgregarCambioEstado(ATs, ATsStr,
      NombreEstadoWayne2W(FPos[APos].EstadoPrevio), NombreEstadoWayne2W(2),
      AEvidencia, AArchivo, ALinea);
  end
  else if AIncompletaInicio then
    V.AgregarCambioEstado(ATs, ATsStr, 'En curso (previo)', NombreEstadoWayne2W(2),
      AEvidencia, AArchivo, ALinea)
  else
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoWayne2W(1), NombreEstadoWayne2W(2),
      AEvidencia, AArchivo, ALinea);

  FPos[APos].TienePrevio := False;

  FPos[APos].VentaActiva := V;
  FPos[APos].EsperandoLecturaFinal := False;
  FPos[APos].HoraFinPendiente := 0;
  FResultado.Ventas.Add(V);
  Result := V;
end;

procedure TParserWayne2W.CerrarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
var
  V: TVenta;
begin
  if not (APos in [1..MAX_POS_WAYNE2W]) then
    Exit;
  V := FPos[APos].VentaActiva;
  if V = nil then
    Exit;

  V.HoraFin := ATs;
  V.TieneFin := (ATs > 0);
  V.CierreTipo := ACierreTipo;
  V.ArchivoFin := AArchivo;
  V.LineaFin := ALinea;

  V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoWayne2W(3),
    'Cierre (' + ACierreTipo + ')', AEvidencia, AArchivo, ALinea);

  FPos[APos].UltimaVentaCerrada := V;
  FPos[APos].HoraUltimaVentaCerrada := ATs;
  FPos[APos].VentaActiva := nil;
  FPos[APos].EsperandoLecturaFinal := False;
  FPos[APos].HoraFinPendiente := 0;
end;

procedure TParserWayne2W.ProcesarEstatusDisp(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  Vec: string;
  NumPos, PosIdx, Est, EstAnt: Integer;
  V: TVenta;
begin
  // Formato: "Estatus Disp: 11211..." (un digito por posicion)
  Vec := Trim(Copy(AResto, 15, MaxInt));
  if Vec = '' then
    Exit;

  NumPos := Length(Vec);
  if NumPos > MAX_POS_WAYNE2W then
    NumPos := MAX_POS_WAYNE2W;
  if NumPos > FMaxPosDetectada then
    FMaxPosDetectada := NumPos;

  for PosIdx := 1 to NumPos do
  begin
    if not (Vec[PosIdx] in ['0'..'9']) then
      Continue;
    Est := Ord(Vec[PosIdx]) - Ord('0');
    EstAnt := FPos[PosIdx].Estatus;

    // Primera observacion de la posicion en el log
    if EstAnt = -1 then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;
      if Est = 2 then
      begin
        V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, True,
          'Posicion ya despachando al inicio del log (' + AResto + ')');
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end
      else if Est = 8 then
      begin
        V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, True,
          'Posicion detenida con venta en curso al inicio del log (' + AResto + ')');
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end;
      Continue;
    end;

    if Est <> EstAnt then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;

      // Perdida de comunicacion (0)
      if Est = 0 then
      begin
        if FPos[PosIdx].VentaActiva <> nil then
        begin
          FPos[PosIdx].VentaActiva.HuboSinCom := True;
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoWayne2W(EstAnt), NombreEstadoWayne2W(0),
            AResto, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
        RegistrarIncidencia(ATs, ATsStr, PosIdx, 'Sin Comunicacion',
          siAdvertencia, 'Posicion paso a Sin Comunicacion (estatus 0)', AArchivo, ALinea);
      end
      // Llamando (5) o Autorizado (9) sin venta activa
      else if (Est in [5, 9]) and (FPos[PosIdx].VentaActiva = nil) then
      begin
        FPos[PosIdx].TienePrevio := True;
        FPos[PosIdx].EstadoPrevio := Est;
        FPos[PosIdx].HoraPrevio := ATs;
        FPos[PosIdx].TsStrPrevio := ATsStr;
        FPos[PosIdx].EvidenciaPrevio := AResto;
        FPos[PosIdx].ArchivoPrevio := AArchivo;
        FPos[PosIdx].LineaPrevio := ALinea;
      end
      // Despachando (2)
      else if Est = 2 then
      begin
        if FPos[PosIdx].VentaActiva = nil then
        begin
          V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, False, AResto);
          V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end
        else
        begin
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoWayne2W(EstAnt), NombreEstadoWayne2W(2),
            AResto, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
      end
      // Otros cambios de estado durante venta activa (2->3, 2->8, 3->1, 2->1, etc.)
      else if FPos[PosIdx].VentaActiva <> nil then
      begin
        FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoWayne2W(EstAnt), NombreEstadoWayne2W(Est),
          AResto, AArchivo, ALinea);
        FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        if (Est in [1, 3]) and (not FPos[PosIdx].EsperandoLecturaFinal) then
          FPos[PosIdx].HoraFinPendiente := ATs;
      end;
    end
    else
    begin
      // Si la venta regreso a Inactivo (1) sin lectura final y pasaron > 5s, cerrar
      if (FPos[PosIdx].VentaActiva <> nil) and (Est = 1) and
         (not FPos[PosIdx].EsperandoLecturaFinal) and (FPos[PosIdx].HoraFinPendiente > 0) and
         ((ATs - FPos[PosIdx].HoraFinPendiente) * 86400 > 5) then
      begin
        CerrarVenta(PosIdx, FPos[PosIdx].HoraFinPendiente, ATsStr,
          'Cambio Estado', 'Regreso a Inactivo sin lectura final explicita',
          AArchivo, ALinea);
      end;
    end;
  end;
end;

procedure TParserWayne2W.ProcesarLecturaFinalR(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  Body, SVol, SPrec, SImp: string;
  P1, P2, PosNum: Integer;
  Vol, Prec, Imp: Double;
  V: TVenta;
begin
  // Formato: "R> 12.34 / 23.50 / 289.99"
  Body := Trim(Copy(AResto, 4, MaxInt));
  P1 := Pos(' / ', Body);
  if P1 = 0 then
    Exit;
  SVol := Trim(Copy(Body, 1, P1 - 1));
  Body := Copy(Body, P1 + 3, MaxInt);
  P2 := Pos(' / ', Body);
  if P2 = 0 then
    Exit;
  SPrec := Trim(Copy(Body, 1, P2 - 1));
  SImp := Trim(Copy(Body, P2 + 3, MaxInt));

  Vol := ParseFloatInv(SVol, 0);
  Prec := ParseFloatInv(SPrec, 0);
  Imp := ParseFloatInv(SImp, 0);

  PosNum := FUltPosFinVenta;
  if not (PosNum in [1..MAX_POS_WAYNE2W]) then
  begin
    if (FNumPasoActual = 2) and (FPosCicloActual in [1..MAX_POS_WAYNE2W]) then
      PosNum := FPosCicloActual
    else
      Exit;
  end;

  V := FPos[PosNum].VentaActiva;
  if V = nil then
    V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True,
      'Lectura final sin inicio previo (' + AResto + ')');

  V.VolDisplay := Vol;
  V.Precio := Prec;
  V.Importe := Imp;
  if (V.Precio = 0) and (Vol > 0) and (Imp > 0) then
    V.Precio := RoundTo(Imp / Vol, -2);
  V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);

  CerrarVenta(PosNum, ATs, ATsStr, 'Fin de Venta', AResto, AArchivo, ALinea);
  FUltPosFinVenta := 0;
end;

procedure TParserWayne2W.ProcesarTotalR(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Mang: Integer;
  TotVal: Double;
  V: TVenta;
begin
  // Formato: "R> 123,456.78"
  PosNum := FUltPosTotales;
  Mang := FUltMangTotales;
  if not (PosNum in [1..MAX_POS_WAYNE2W]) or not (Mang in [1..MAX_MANG_WAYNE2W]) then
    Exit;

  TotVal := ParseFloatInv(Copy(AResto, 4, MaxInt), 0);

  // Asociar a la ultima venta cerrada recientemente en esa posicion
  V := FPos[PosNum].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 45) then
  begin
    V.AgregarComando(ATs, ATsStr, 'Totalizador',
      Format('M%d = %.2f L (%s)', [Mang, TotVal, AResto]), AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    if V.Manguera = 0 then
      V.Manguera := Mang;
    if (Mang = V.Manguera) and (not V.TieneTotalFinal) then
    begin
      V.TotalFinal := TotVal;
      V.TieneTotalFinal := True;
      if (not V.TieneTotalInicial) and FPos[PosNum].TieneUltTotal[Mang] then
      begin
        V.TotalInicial := FPos[PosNum].UltTotal[Mang];
        V.TieneTotalInicial := True;
      end;
      if V.TieneTotalInicial and (V.TotalFinal >= V.TotalInicial) then
      begin
        V.VolTotalizador := RoundTo(V.TotalFinal - V.TotalInicial, -3);
        V.TieneVolTotalizador := True;
      end;
    end;
  end;

  FPos[PosNum].UltTotal[Mang] := TotVal;
  FPos[PosNum].TieneUltTotal[Mang] := True;
  FUltPosTotales := 0;
  FUltMangTotales := 0;
end;

procedure TParserWayne2W.ProcesarComandoPreset(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer; EsLitros: Boolean);
var
  PosNum, Comb: Integer;
  Cant: Double;
begin
  // OCC <pos> <importe> <comb> [espera]  o  OCL <pos> <litros> <comb> [espera]
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_WAYNE2W]) then
    Exit;

  if Pos('Respuesta:', AResto) > 0 then
  begin
    if Pos('Respuesta: OK', AResto) = 0 then
    begin
      FPos[PosNum].PresetPendiente := False;
      FPos[PosNum].PresetComb := 0;
      RegistrarIncidencia(ATs, ATsStr, PosNum, 'Preset Rechazado',
        siAdvertencia, AResto, AArchivo, ALinea);
    end;
    Exit;
  end;

  Cant := ParseFloatInv(ExtraerToken(AResto, 3), 0);
  Comb := StrToIntDef(ExtraerToken(AResto, 4), 0);

  FPos[PosNum].PresetPendiente := True;
  if Comb > 0 then
    FPos[PosNum].PresetComb := Comb
  else
    FPos[PosNum].PresetComb := 0;
  FPos[PosNum].PresetTs := ATs;
  FPos[PosNum].PresetTsStr := ATsStr;
  FPos[PosNum].PresetArchivo := AArchivo;
  FPos[PosNum].PresetLinea := ALinea;
  FPos[PosNum].PresetDetalle := AResto;

  if EsLitros then
  begin
    if Cant > 0 then
    begin
      FPos[PosNum].PresetTipo := tvPresetLitros;
      FPos[PosNum].PresetValor := Cant;
      FPos[PosNum].PresetTexto := Format('%.3f L', [Cant]);
    end
    else
    begin
      FPos[PosNum].PresetTipo := tvDirecta;
      FPos[PosNum].PresetValor := 0;
      FPos[PosNum].PresetTexto := '-';
    end;
  end
  else
  begin
    if Cant > 0 then
    begin
      FPos[PosNum].PresetTipo := tvPresetImporte;
      FPos[PosNum].PresetValor := Cant;
      FPos[PosNum].PresetTexto := Format('$%.2f', [Cant]);
    end
    else
    begin
      FPos[PosNum].PresetTipo := tvDirecta;
      FPos[PosNum].PresetValor := 0;
      FPos[PosNum].PresetTexto := '-';
    end;
  end;
end;

procedure TParserWayne2W.ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, PResp, I, MangIdx, PBar: Integer;
  Resp, Payload, Tok: string;
  Vol: Double;
  V: TVenta;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_WAYNE2W]) then
    Exit;

  PResp := Pos('Respuesta:', AResto);
  if PResp = 0 then
    Exit;

  Resp := Trim(Copy(AResto, PResp + 10, MaxInt));
  V := FPos[PosNum].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) and
     (V.RespuestaTotalOpenGas = '') then
  begin
    V.RespuestaTotalOpenGas := Resp;
    V.HoraRespuestaTotal := ATs;
    V.AgregarComando(ATs, ATsStr, 'TOTAL OpenGas',
      'TOTAL ' + IntToStr(PosNum) + ' -> ' + Resp, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;

  // Formato: OK<vol1>|<imp1>|<vol2>|<imp2>|<vol3>|<imp3>[|<vol4>|<imp4>]
  if (Copy(Resp, 1, 2) = 'OK') and (Pos('|', Resp) > 0) then
  begin
    Payload := Copy(Resp, 3, MaxInt);
    I := 0;
    while (Payload <> '') and (I < MAX_MANG_WAYNE2W * 2) do
    begin
      PBar := Pos('|', Payload);
      if PBar > 0 then
      begin
        Tok := Copy(Payload, 1, PBar - 1);
        Delete(Payload, 1, PBar);
      end
      else
      begin
        Tok := Payload;
        Payload := '';
      end;
      if (I mod 2) = 0 then
      begin
        MangIdx := (I div 2) + 1;
        Vol := ParseFloatInv(Tok, 0);
        if (MangIdx in [1..MAX_MANG_WAYNE2W]) and (Vol > 0) then
        begin
          FPos[PosNum].UltTotal[MangIdx] := Vol;
          FPos[PosNum].TieneUltTotal[MangIdx] := True;
        end;
      end;
      Inc(I);
    end;
  end;
end;

procedure TParserWayne2W.ProcesarLineaEmu(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Comb, P1, P2: Integer;
  Imp, Vol: Double;
  V: TVenta;
begin
  // EMU OCC Pos X $200.00 Comb:1 Precio:23.50
  if Copy(AResto, 1, 12) = 'EMU OCC Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'EMU OCC Pos ');
    if not (PosNum in [1..MAX_POS_WAYNE2W]) then
      Exit;
    Comb := ExtraerEnteroDespues(AResto, 'Comb:');
    if (Comb > 0) and FPos[PosNum].PresetPendiente then
      FPos[PosNum].PresetComb := Comb;
    Exit;
  end;

  // EMU OCL Pos X 10.000 lts Comb:1 Precio:23.50
  if Copy(AResto, 1, 12) = 'EMU OCL Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'EMU OCL Pos ');
    if not (PosNum in [1..MAX_POS_WAYNE2W]) then
      Exit;
    Comb := ExtraerEnteroDespues(AResto, 'Comb:');
    if (Comb > 0) and FPos[PosNum].PresetPendiente then
      FPos[PosNum].PresetComb := Comb;
    Exit;
  end;

  // EMU Pos X: Autorizada -> Despachando
  if (Copy(AResto, 1, 8) = 'EMU Pos ') and (Pos('Autorizada -> Despachando', AResto) > 0) then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'EMU Pos ');
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva = nil) then
    begin
      V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, False, AResto);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end;
    Exit;
  end;

  // EMU Pos X: Despacho completo $123.45 / 5.250 lts
  if (Copy(AResto, 1, 8) = 'EMU Pos ') and (Pos('Despacho completo $', AResto) > 0) then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'EMU Pos ');
    if not (PosNum in [1..MAX_POS_WAYNE2W]) then
      Exit;
    P1 := Pos('$', AResto);
    P2 := Pos(' / ', AResto);
    if (P1 > 0) and (P2 > P1) then
    begin
      Imp := ParseFloatInv(Copy(AResto, P1 + 1, P2 - P1 - 1), 0);
      Vol := ParseFloatInv(ExtraerToken(Copy(AResto, P2 + 3, MaxInt), 1), 0);
      V := FPos[PosNum].VentaActiva;
      if V = nil then
        V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True, AResto);
      V.Importe := Imp;
      V.VolDisplay := Vol;
      if (Vol > 0) and (Imp > 0) then
        V.Precio := RoundTo(Imp / Vol, -2);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      CerrarVenta(PosNum, ATs, ATsStr, 'EMU Fin Venta', AResto, AArchivo, ALinea);
    end;
    Exit;
  end;
end;

procedure TParserWayne2W.ProcesarLinea(const AArchivo: string;
  ANumLinea: Integer; ATimestamp: TDateTime; const ATsStr, AResto,
  ALineaCompleta: string);
var
  PosNum, Mang: Integer;
  V: TVenta;
begin
  if AResto = '' then
    Exit;

  // 1. Contexto de ciclo: "PosCiclo: X - NumPaso: Y"
  if Copy(AResto, 1, 10) = 'PosCiclo: ' then
  begin
    FPosCicloActual := ExtraerEnteroDespues(AResto, 'PosCiclo: ');
    FNumPasoActual := ExtraerEnteroDespues(AResto, 'NumPaso: ');
    Exit;
  end;

  // 2. Vector consolidado de estados: "Estatus Disp: 1121..."
  if Copy(AResto, 1, 14) = 'Estatus Disp: ' then
  begin
    ProcesarEstatusDisp(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 3. Tramas seriales crudas E  / R  (solo rastrear timeout durante venta activa)
  if (Length(AResto) >= 3) and (AResto[1] = 'E') and (AResto[2] = ' ') and (AResto[3] = ' ') then
    Exit;

  if (Length(AResto) >= 3) and (AResto[1] = 'R') and (AResto[2] = ' ') and (AResto[3] = ' ') then
  begin
    if Pos('Sin respuesta', AResto) > 0 then
    begin
      if (FPosCicloActual in [1..MAX_POS_WAYNE2W]) and
         (FPos[FPosCicloActual].VentaActiva <> nil) then
      begin
        FPos[FPosCicloActual].VentaActiva.HuboSinCom := True;
        FPos[FPosCicloActual].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  // 4. Respuestas decodificadas "R> ..." (lectura final de venta o totalizador)
  if Copy(AResto, 1, 3) = 'R> ' then
  begin
    if Pos(' / ', AResto) > 0 then
      ProcesarLecturaFinalR(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea)
    else
      ProcesarTotalR(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 5. Deteccion de fin de venta y lectura final
  if Copy(AResto, 1, 19) = 'Detecto Fin Venta: ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Detecto Fin Venta: ');
    if PosNum in [1..MAX_POS_WAYNE2W] then
    begin
      V := FPos[PosNum].VentaActiva;
      if V = nil then
        V := IniciarVenta(PosNum, ATimestamp, ATsStr, AArchivo, ANumLinea, True, AResto);
      FPos[PosNum].EsperandoLecturaFinal := True;
      FPos[PosNum].HoraFinPendiente := ATimestamp;
      V.AgregarCambioEstado(ATimestamp, ATsStr, NombreEstadoWayne2W(2),
        NombreEstadoWayne2W(3), AResto, AArchivo, ANumLinea);
      V.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 17) = 'E> FIN DE VENTA: ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'E> FIN DE VENTA: ');
    if PosNum in [1..MAX_POS_WAYNE2W] then
    begin
      FUltPosFinVenta := PosNum;
      FUltPosTotales := 0;
      V := FPos[PosNum].VentaActiva;
      if V = nil then
        V := IniciarVenta(PosNum, ATimestamp, ATsStr, AArchivo, ANumLinea, True, AResto);
      FPos[PosNum].EsperandoLecturaFinal := True;
      V.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  // 6. Lectura de totalizadores: "E> Lee Totales: XX MangCiclo:M NoComb:N"
  if Copy(AResto, 1, 16) = 'E> Lee Totales: ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'E> Lee Totales: ');
    Mang := ExtraerEnteroDespues(AResto, 'MangCiclo:');
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (Mang in [1..MAX_MANG_WAYNE2W]) then
    begin
      FUltPosTotales := PosNum;
      FUltMangTotales := Mang;
      FUltPosFinVenta := 0;
      FPos[PosNum].Manguera := Mang;
      V := FPos[PosNum].UltimaVentaCerrada;
      if (V <> nil) and ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 45) then
      begin
        if V.Manguera = 0 then
          V.Manguera := Mang;
        if (V.Manguera = Mang) and (not V.TieneTotalFinal) and
           (not V.TieneTotalInicial) and FPos[PosNum].TieneUltTotal[Mang] then
        begin
          V.TotalInicial := FPos[PosNum].UltTotal[Mang];
          V.TieneTotalInicial := True;
        end;
      end;
    end;
    Exit;
  end;

  if Copy(AResto, 1, 21) = 'E> Autoriza Prepago: ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'E> Autoriza Prepago: ');
    if PosNum in [1..MAX_POS_WAYNE2W] then
    begin
      if FPos[PosNum].VentaActiva <> nil then
      begin
        FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
          'Autoriza Prepago', AResto, AArchivo, ANumLinea);
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  if (Copy(AResto, 1, 18) = 'E> Lee Venta Proc:') or
     (Copy(AResto, 1, 17) = 'E> Cambia Precio:') then
    Exit;

  // 7. Comandos OpenGas: OCC, OCL, TOTAL, FINV, DVC, PARAR, REANUDAR
  if Copy(AResto, 1, 4) = 'OCC ' then
  begin
    ProcesarComandoPreset(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea, False);
    Exit;
  end;

  if Copy(AResto, 1, 4) = 'OCL ' then
  begin
    ProcesarComandoPreset(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea, True);
    Exit;
  end;

  if Copy(AResto, 1, 6) = 'TOTAL ' then
  begin
    ProcesarTotalOpenGas(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 5) = 'FINV ' then
  begin
    if Pos('Respuesta:', AResto) > 0 then
    begin
      PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
      if PosNum in [1..MAX_POS_WAYNE2W] then
      begin
        if FPos[PosNum].VentaActiva <> nil then
          V := FPos[PosNum].VentaActiva
        else if (FPos[PosNum].UltimaVentaCerrada <> nil) and
                ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
          V := FPos[PosNum].UltimaVentaCerrada
        else
          V := nil;
        if V <> nil then
        begin
          V.AgregarComando(ATimestamp, ATsStr, 'FINV', AResto, AArchivo, ANumLinea);
          V.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
        end;
      end;
    end;
    Exit;
  end;

  if (Copy(AResto, 1, 4) = 'DVC ') or (Copy(AResto, 1, 6) = 'PARAR ') or
     (Copy(AResto, 1, 9) = 'REANUDAR ') then
  begin
    if Pos('Respuesta:', AResto) > 0 then
    begin
      PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
      if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva <> nil) then
      begin
        FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
          ExtraerToken(AResto, 1), AResto, AArchivo, ANumLinea);
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  // 8. Eventos de preset y protecciones Wayne 2-Wire
  if Copy(AResto, 1, 11) = 'Preset Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Preset Pos ');
    if (PosNum in [1..MAX_POS_WAYNE2W]) and FPos[PosNum].PresetPendiente then
      FPos[PosNum].PresetDetalle := FPos[PosNum].PresetDetalle + ' | ' + AResto;
    Exit;
  end;

  if Copy(AResto, 1, 20) = 'Preset excedido Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Preset excedido Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Preset Excedido',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
        'Preset Excedido', AResto, AArchivo, ANumLinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 41) = 'Despacho detenido por preset excedido Pos' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Pos ');
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
        'Detenido Preset', AResto, AArchivo, ANumLinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 45) = 'No se pudo detener el despacho por preset exc' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Detener Preset',
      siError, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
        'Error Detener Preset', AResto, AArchivo, ANumLinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 23) = 'Importe desbordado Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Importe desbordado Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Importe Desbordado',
      siInfo, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
        'Desborde Importe', AResto, AArchivo, ANumLinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 33) = 'Transaccion abierta en bomba Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Transaccion Abierta',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].UltimaVentaCerrada <> nil) and
       ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
    begin
      FPos[PosNum].UltimaVentaCerrada.AgregarComando(ATimestamp, ATsStr,
        'Sale End', AResto, AArchivo, ANumLinea);
      FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 31) = 'Bomba cerro la transaccion Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Sale End Cerrado',
      siInfo, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 21) = 'Desautorizo posicion:' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'posicion:');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Desautorizacion',
      siInfo, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
        'Desautorizacion', AResto, AArchivo, ANumLinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  // 9. Incidencias de comunicacion, tramas corruptas, resets y errores
  if Copy(AResto, 1, 29) = 'Sin respuesta de estatus Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Sin Comunicacion',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.HuboSinCom := True;
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 33) = 'Sin respuesta de totalizador Pos ' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Totalizador',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].UltimaVentaCerrada <> nil) and
       ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 45) then
    begin
      FPos[PosNum].UltimaVentaCerrada.AgregarComando(ATimestamp, ATsStr,
        'Error Totalizador', AResto, AArchivo, ANumLinea);
      FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 17) = 'Se evitaron ceros' then
  begin
    PosNum := FPosCicloActual;
    if not (PosNum in [1..MAX_POS_WAYNE2W]) then
      PosNum := 0;
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Checksum',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_WAYNE2W]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.HuboChecksum := True;
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 17) = 'Preset no enviado' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Pos:');
    if PosNum in [1..MAX_POS_WAYNE2W] then
    begin
      FPos[PosNum].PresetPendiente := False;
      FPos[PosNum].PresetComb := 0;
    end;
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Preset Rechazado',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 26) = 'Desconexion de Dispositivo' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Sin Comunicacion',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 35) = 'Se perdio comunicacion con Bridge R' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Sin Comunicacion',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 10) = 'INITIALIZE' then
  begin
    // Reinicializacion global del servicio (no marcar HuboReset en ventas activas)
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reset',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 18) = 'Error Estatus Pos:' then
  begin
    PosNum := ExtraerEnteroDespues(AResto, 'Pos:');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Driver',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (Copy(AResto, 1, 6) = 'Error ') or (Copy(AResto, 1, 10) = 'Excepcion ') then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Error Driver',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 10. Modo emulacion (opcional)
  if Copy(AResto, 1, 4) = 'EMU ' then
  begin
    ProcesarLineaEmu(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;
end;

procedure TParserWayne2W.FinalizarAnalisis;
var
  I: Integer;
  V: TVenta;
begin
  inherited FinalizarAnalisis;
  for I := 1 to MAX_POS_WAYNE2W do
  begin
    V := FPos[I].VentaActiva;
    if V <> nil then
    begin
      V.IncompletaFin := True;
      V.CierreTipo := 'En curso al final del log';
      V.AgregarCambioEstado(FResultado.FechaMax, '', NombreEstadoWayne2W(FPos[I].Estatus),
        'Fin de log (venta abierta)', 'La venta no habia cerrado al terminar los archivos',
        V.ArchivoInicio, V.LineaInicio);
      FPos[I].VentaActiva := nil;
    end;
  end;
end;

end.
