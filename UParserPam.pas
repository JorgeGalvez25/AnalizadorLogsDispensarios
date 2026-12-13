unit UParserPam;

interface

uses
  SysUtils, Classes, UVentaModelo, UParserBase;

const
  MAX_POS_PAM = 64;
  MAX_GRADE_PAM = 9;

type
  TEstadoPosPam = record
    Estatus: Integer;
    HoraCambio: TDateTime;
    TienePreInicio: Boolean;
    PreInicioEstAnt: Integer;
    PreInicioEstNvo: Integer;
    HoraPreInicio: TDateTime;
    TsStrPreInicio: string;
    EvidenciaPreInicio: string;
    ArchivoPreInicio: string;
    LineaPreInicio: Integer;
    UltTotal: array[1..MAX_GRADE_PAM] of Double;
    TieneUltTotal: array[1..MAX_GRADE_PAM] of Boolean;
    SnapTotal: array[1..MAX_GRADE_PAM] of Double;
    SnapTieneTotal: array[1..MAX_GRADE_PAM] of Boolean;
    MapaCombMang: array[1..MAX_GRADE_PAM] of Integer;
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
    EsperandoAFinal: Boolean;
    HoraFinPendiente: TDateTime;
    UltimaVentaCerrada: TVenta;
    HoraUltimaVentaCerrada: TDateTime;
  end;

  TParserPam = class(TParserBase)
  private
    FPos: array[1..MAX_POS_PAM] of TEstadoPosPam;
    FMaxPosDetectada: Integer;
    FContadorVentas: Integer;
    FDivImp: Double;
    FDivImpCalibrado: Boolean;
    FUltPosA: Integer;
    FUltTsA: TDateTime;
    FUltPosEnviada: Integer;
    FUltCmdEnviado: string;
    FUltTsEnviado: TDateTime;
    function NombreEstadoPam(AEstatus: Integer): string;
    function ParseFloatInv(const S: string; ADefault: Double = 0): Double;
    function ExtraerToken(const S: string; AIndice: Integer): string;
    function SoloDigitos(const S: string): Boolean;
    function ExtraerPayloadPam(const AResto, APrefijo: string;
      out APayload: string): Boolean;
    function PosDesdeCmdEnviado(const APayload: string): Integer;
    function IniciarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      AArchivo: string; ALinea: Integer; AIncompletaInicio: Boolean;
      const AEvidencia: string): TVenta;
    procedure CerrarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
    procedure RegistrarTotalizador(APos, AGrade: Integer; ATotVal: Double;
      ATs: TDateTime; const ATsStr, ATipoCmd, AResto, AArchivo: string;
      ALinea: Integer);
    procedure ProcesarTramaB(ATs: TDateTime; const ATsStr, APayload,
      AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarTramaA(ATs: TDateTime; const ATsStr, APayload,
      AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarTramaArroba(ATs: TDateTime; const ATsStr, APayload,
      AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarTramaC(ATs: TDateTime; const ATsStr, APayload,
      AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarEnvioSerial(ATs: TDateTime; const ATsStr, APayload,
      AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoPreset(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer; EsLitros: Boolean);
    procedure ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarFinVentaOpenGas(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoPosicion(ATs: TDateTime; const ATsStr,
      ATipo, AResto, AArchivo: string; ALinea: Integer);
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

{ TParserPam }

function TParserPam.NombreMarca: string;
begin
  Result := 'PAM';
end;

procedure TParserPam.IniciarAnalisis;
var
  I: Integer;
begin
  inherited IniciarAnalisis;
  Finalize(FPos);
  FillChar(FPos, SizeOf(FPos), 0);
  for I := 1 to MAX_POS_PAM do
    FPos[I].Estatus := -1;
  FMaxPosDetectada := 0;
  FContadorVentas := 0;
  // Default del driver UIGASPAM.pas: digiImp = 2 (/1000)
  FDivImp := 1000.0;
  FDivImpCalibrado := False;
  FUltPosA := 0;
  FUltTsA := 0;
  FUltPosEnviada := 0;
  FUltCmdEnviado := '';
  FUltTsEnviado := 0;
end;

function TParserPam.NombreEstadoPam(AEstatus: Integer): string;
begin
  case AEstatus of
    0: Result := 'Sin Comunicacion (0)';
    1: Result := 'Inactivo (1)';
    2: Result := 'Despachando (2)';
    3: Result := 'Fin de Venta (3)';
    5: Result := 'Pistola Levantada (5)';
    6: Result := 'Cerrada (6)';
    8: Result := 'Detenida (8)';
    9: Result := 'Autorizada (9)';
  else
    Result := 'Desconocido (' + IntToStr(AEstatus) + ')';
  end;
end;

function TParserPam.ParseFloatInv(const S: string; ADefault: Double): Double;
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

function TParserPam.ExtraerToken(const S: string; AIndice: Integer): string;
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

function TParserPam.SoloDigitos(const S: string): Boolean;
var
  I: Integer;
begin
  Result := (Length(S) > 0);
  for I := 1 to Length(S) do
    if not (S[I] in ['0'..'9']) then
    begin
      Result := False;
      Exit;
    end;
end;

function TParserPam.ExtraerPayloadPam(const AResto, APrefijo: string;
  out APayload: string): Boolean;
var
  LenPref, PStx, PEtx, Inicio: Integer;
begin
  Result := False;
  APayload := '';
  LenPref := Length(APrefijo);
  if (Length(AResto) <= LenPref) or (Copy(AResto, 1, LenPref) <> APrefijo) then
    Exit;

  // AgregaLog convierte #2 en '<STX>' y #3 en '<ETX>'
  PStx := Pos('<STX>', AResto);
  if PStx = LenPref + 1 then
  begin
    Inicio := PStx + 5;
    PEtx := Pos('<ETX>', AResto);
    if PEtx > Inicio then
    begin
      APayload := Copy(AResto, Inicio, PEtx - Inicio);
      Result := (APayload <> '');
    end;
  end;
end;

function TParserPam.PosDesdeCmdEnviado(const APayload: string): Integer;
begin
  Result := 0;
  if APayload = '' then
    Exit;
  case APayload[1] of
    'A', 'C', 'E', 'G', 'L', 'P', 'R', 'S', 'T':
      if Length(APayload) >= 3 then
        Result := StrToIntDef(Copy(APayload, 2, 2), 0);
    'X':
      if (Length(APayload) = 5) then
        Result := StrToIntDef(Copy(APayload, 2, 2), 0);
    '@':
      if Length(APayload) >= 6 then
        Result := StrToIntDef(Copy(APayload, 5, 2), 0);
  end;
  if not (Result in [1..MAX_POS_PAM]) then
    Result := 0;
end;

function TParserPam.IniciarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, AArchivo: string; ALinea: Integer;
  AIncompletaInicio: Boolean; const AEvidencia: string): TVenta;
var
  V: TVenta;
  G: Integer;
begin
  Inc(FContadorVentas);
  V := TVenta.Create;
  V.Id := FContadorVentas;
  V.Posicion := APos;
  V.Manguera := 0;
  V.Combustible := 0;
  V.CombustibleTexto := '';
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
    if FPos[APos].PresetComb > 0 then
    begin
      V.Combustible := FPos[APos].PresetComb;
      if (V.Combustible in [1..MAX_GRADE_PAM]) and
         (FPos[APos].MapaCombMang[V.Combustible] > 0) then
        V.Manguera := FPos[APos].MapaCombMang[V.Combustible];
    end;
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

  // Registrar transicion previa reciente a Pistola Levantada (5) o Autorizada (9)
  if FPos[APos].TienePreInicio and
     ((ATs - FPos[APos].HoraPreInicio) * 86400 <= 90) then
  begin
    V.AgregarCambioEstado(FPos[APos].HoraPreInicio, FPos[APos].TsStrPreInicio,
      NombreEstadoPam(FPos[APos].PreInicioEstAnt),
      NombreEstadoPam(FPos[APos].PreInicioEstNvo),
      FPos[APos].EvidenciaPreInicio, FPos[APos].ArchivoPreInicio,
      FPos[APos].LineaPreInicio);
    V.AgregarCambioEstado(ATs, ATsStr,
      NombreEstadoPam(FPos[APos].PreInicioEstNvo), NombreEstadoPam(2),
      AEvidencia, AArchivo, ALinea);
  end
  else if AIncompletaInicio then
    V.AgregarCambioEstado(ATs, ATsStr, 'En curso (previo)', NombreEstadoPam(FPos[APos].Estatus),
      AEvidencia, AArchivo, ALinea)
  else
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoPam(1), NombreEstadoPam(2),
      AEvidencia, AArchivo, ALinea);

  FPos[APos].TienePreInicio := False;

  // Guardar instantanea de totalizadores previos al inicio del despacho
  // (el grado exacto se confirma al cerrar con la trama A final)
  for G := 1 to MAX_GRADE_PAM do
  begin
    FPos[APos].SnapTotal[G] := FPos[APos].UltTotal[G];
    FPos[APos].SnapTieneTotal[G] := FPos[APos].TieneUltTotal[G];
  end;

  if (V.Combustible in [1..MAX_GRADE_PAM]) and
     FPos[APos].SnapTieneTotal[V.Combustible] then
  begin
    V.TotalInicial := FPos[APos].SnapTotal[V.Combustible];
    V.TieneTotalInicial := True;
  end;

  FPos[APos].VentaActiva := V;
  FPos[APos].EsperandoAFinal := False;
  FPos[APos].HoraFinPendiente := 0;
  FResultado.Ventas.Add(V);
  Result := V;
end;

procedure TParserPam.CerrarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
var
  V: TVenta;
  EstActual: Integer;
begin
  if not (APos in [1..MAX_POS_PAM]) then
    Exit;
  V := FPos[APos].VentaActiva;
  if V = nil then
    Exit;

  V.HoraFin := ATs;
  V.TieneFin := (ATs > 0);
  V.CierreTipo := ACierreTipo;
  V.ArchivoFin := AArchivo;
  V.LineaFin := ALinea;

  EstActual := FPos[APos].Estatus;
  if EstActual < 0 then
    EstActual := 3;
  V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoPam(EstActual),
    'Cierre (' + ACierreTipo + ')', AEvidencia, AArchivo, ALinea);

  FPos[APos].UltimaVentaCerrada := V;
  FPos[APos].HoraUltimaVentaCerrada := ATs;
  FPos[APos].VentaActiva := nil;
  FPos[APos].EsperandoAFinal := False;
  FPos[APos].HoraFinPendiente := 0;
end;

procedure TParserPam.RegistrarTotalizador(APos, AGrade: Integer;
  ATotVal: Double; ATs: TDateTime; const ATsStr, ATipoCmd, AResto,
  AArchivo: string; ALinea: Integer);
var
  V: TVenta;
begin
  if not (APos in [1..MAX_POS_PAM]) or not (AGrade in [1..MAX_GRADE_PAM]) then
    Exit;

  // Asociar a la ultima venta cerrada recientemente en esa posicion y grado
  V := FPos[APos].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[APos].HoraUltimaVentaCerrada) * 86400 <= 45) then
  begin
    if (V.Combustible = AGrade) then
    begin
      V.AgregarComando(ATs, ATsStr, ATipoCmd,
        Format('Comb %d = %.2f L', [AGrade, ATotVal]), AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      if not V.TieneTotalFinal then
      begin
        V.TotalFinal := ATotVal;
        V.TieneTotalFinal := True;
        if (not V.TieneTotalInicial) and FPos[APos].TieneUltTotal[AGrade] then
        begin
          V.TotalInicial := FPos[APos].UltTotal[AGrade];
          V.TieneTotalInicial := True;
        end;
        if V.TieneTotalInicial and (V.TotalFinal >= V.TotalInicial) then
        begin
          V.VolTotalizador := RoundTo(V.TotalFinal - V.TotalInicial, -3);
          V.TieneVolTotalizador := True;
        end;
      end;
    end;
  end;

  FPos[APos].UltTotal[AGrade] := ATotVal;
  FPos[APos].TieneUltTotal[AGrade] := True;
end;

procedure TParserPam.ProcesarTramaB(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  EstadosStr: string;
  NumPos, PosIdx, Est, EstAnt: Integer;
  V: TVenta;
begin
  // Formato PAM: B + 2 chars + 1 digito de estatus por posicion (desde char 4)
  if Length(APayload) < 4 then
    Exit;

  EstadosStr := Copy(APayload, 4, Length(APayload) - 3);
  NumPos := Length(EstadosStr);
  if NumPos > MAX_POS_PAM then
    NumPos := MAX_POS_PAM;
  if NumPos > FMaxPosDetectada then
    FMaxPosDetectada := NumPos;

  for PosIdx := 1 to NumPos do
  begin
    if not (EstadosStr[PosIdx] in ['0'..'9']) then
      Continue;
    Est := Ord(EstadosStr[PosIdx]) - Ord('0');
    EstAnt := FPos[PosIdx].Estatus;

    // Primera observacion de la posicion en el log
    if EstAnt = -1 then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;
      if Est = 2 then
      begin
        V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, True,
          'Posicion ya despachando al inicio del log (' + APayload + ')');
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end
      else if Est = 3 then
      begin
        V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, True,
          'Posicion en Fin de Venta al inicio del log (' + APayload + ')');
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
            NombreEstadoPam(EstAnt), NombreEstadoPam(0),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
        RegistrarIncidencia(ATs, ATsStr, PosIdx, 'Sin Comunicacion',
          siAdvertencia, 'Posicion paso a Sin Comunicacion (estatus 0)', AArchivo, ALinea);
      end
      // Pre-inicio: Pistola Levantada (5) o Autorizada (9) sin venta activa
      else if (Est in [5, 9]) and (FPos[PosIdx].VentaActiva = nil) then
      begin
        FPos[PosIdx].TienePreInicio := True;
        FPos[PosIdx].PreInicioEstAnt := EstAnt;
        FPos[PosIdx].PreInicioEstNvo := Est;
        FPos[PosIdx].HoraPreInicio := ATs;
        FPos[PosIdx].TsStrPreInicio := ATsStr;
        FPos[PosIdx].EvidenciaPreInicio := APayload;
        FPos[PosIdx].ArchivoPreInicio := AArchivo;
        FPos[PosIdx].LineaPreInicio := ALinea;
      end
      // Transicion a Despachando (2)
      else if Est = 2 then
      begin
        if FPos[PosIdx].VentaActiva = nil then
        begin
          V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, False, APayload);
          V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end
        else
        begin
          FPos[PosIdx].EsperandoAFinal := False;
          FPos[PosIdx].HoraFinPendiente := 0;
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoPam(EstAnt), NombreEstadoPam(2),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
      end
      // Cambio de estado durante venta activa (p.ej. 2->3, 2->1, 2->8, 3->1)
      else if FPos[PosIdx].VentaActiva <> nil then
      begin
        FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoPam(EstAnt), NombreEstadoPam(Est),
          APayload, AArchivo, ALinea);
        FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        if Est in [1, 3, 5, 9] then
        begin
          FPos[PosIdx].EsperandoAFinal := True;
          if FPos[PosIdx].HoraFinPendiente = 0 then
            FPos[PosIdx].HoraFinPendiente := ATs;
        end;
      end
      // Cierre final de estado 3 -> 1 tras FINV en la ultima venta cerrada
      else if (EstAnt = 3) and (Est = 1) and (FPos[PosIdx].UltimaVentaCerrada <> nil) and
              ((ATs - FPos[PosIdx].HoraUltimaVentaCerrada) * 86400 <= 300) then
      begin
        FPos[PosIdx].UltimaVentaCerrada.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoPam(3), NombreEstadoPam(1), APayload, AArchivo, ALinea);
        FPos[PosIdx].UltimaVentaCerrada.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end;
    end
    else
    begin
      // Si la venta salio de 2 a Inactivo/Llamando/Autorizada sin trama A final tras > 5s, cerrar
      if (FPos[PosIdx].VentaActiva <> nil) and (Est in [1, 5, 9]) and
         (FPos[PosIdx].HoraFinPendiente > 0) and
         ((ATs - FPos[PosIdx].HoraFinPendiente) * 86400 > 5) then
      begin
        CerrarVenta(PosIdx, FPos[PosIdx].HoraFinPendiente, ATsStr,
          'Cambio Estado', 'Regreso a ' + NombreEstadoPam(Est) + ' sin trama A final',
          AArchivo, ALinea);
      end;
    end;
  end;
end;

procedure TParserPam.ProcesarTramaA(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Grade, K: Integer;
  SVol, SImp, SPrec: string;
  RawVol, RawImp, RawPrec: Double;
  Vol, Imp, Prec, CalcImp, CandImp, MejorErr, Err: Double;
  MejorDiv, CandDiv: Double;
  CierreTipo: string;
  V: TVenta;
begin
  // Formato PAM: A + Pos(2) + Estado/Grado(1) + ...
  if Length(APayload) < 4 then
    Exit;

  PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
  if not (PosNum in [1..MAX_POS_PAM]) then
    Exit;

  FUltPosA := PosNum;
  FUltTsA := ATs;

  // Caso 1: Posicion no mapeada ('\')
  if APayload[4] = '\' then
  begin
    RegistrarIncidencia(ATs, ATsStr, PosNum, 'Posicion No Mapeada',
      siAdvertencia, 'PAM reporto posicion no mapeada (' + APayload + ')', AArchivo, ALinea);
    Exit;
  end;

  // Caso 2: Posicion cargando ('0'), solo reporta importe en curso en chars 14..21
  if APayload[4] = '0' then
  begin
    if Length(APayload) < 21 then
      Exit;
    SImp := Copy(APayload, 14, 8);
    if not SoloDigitos(SImp) then
      Exit;
    Imp := ParseFloatInv(SImp, 0) / FDivImp;

    V := FPos[PosNum].VentaActiva;
    if (V = nil) and (FPos[PosNum].Estatus = 2) and (Imp > 0) then
      V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True,
        'Lectura A en curso con venta activa');

    if V <> nil then
    begin
      if (Abs(Imp - V.Importe) > 0.004) or (V.Importe = 0) then
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      if (Imp > 0) or (V.Importe = 0) then
        V.Importe := RoundTo(Imp, -2);
    end;
    Exit;
  end;

  // Caso 3: Venta concluida (APayload[4] = xGrade)
  if Length(APayload) < 26 then
    Exit;

  SVol  := Copy(APayload, 6, 8);
  SImp  := Copy(APayload, 14, 8);
  SPrec := Copy(APayload, 22, 5);
  if (not SoloDigitos(SVol)) or (not SoloDigitos(SImp)) or (not SoloDigitos(SPrec)) then
    Exit;

  RawVol  := ParseFloatInv(SVol, 0);
  RawImp  := ParseFloatInv(SImp, 0);
  RawPrec := ParseFloatInv(SPrec, 0);

  // Defaults de UIGASPAM.pas: digiVol=2 (/1000), digiPrec=1 (/100), digiImp=2 (/1000)
  Vol  := RawVol / 1000.0;
  Prec := RawPrec / 100.0;
  K := 0;
  while (Prec > 200.0) and (K < 2) do
  begin
    Prec := Prec / 10.0;
    Inc(K);
  end;

  // Autocalibrar divisor de importe contra Vol * Prec la primera vez que haya venta real
  if (not FDivImpCalibrado) and (Vol > 0.05) and (Prec > 0.1) and (RawImp > 0) then
  begin
    CalcImp := Vol * Prec;
    MejorDiv := FDivImp;
    MejorErr := 1E12;
    for K := 1 to 3 do
    begin
      case K of
        1: CandDiv := 100.0;
        2: CandDiv := 1000.0;
      else
        CandDiv := 10000.0;
      end;
      CandImp := RawImp / CandDiv;
      Err := Abs(CandImp - CalcImp);
      if Err < MejorErr then
      begin
        MejorErr := Err;
        MejorDiv := CandDiv;
      end;
    end;
    if (CalcImp > 0) and (MejorErr / CalcImp < 0.25) then
    begin
      FDivImp := MejorDiv;
      FDivImpCalibrado := True;
    end;
  end;

  Imp := RawImp / FDivImp;
  // Mismo ajuste por factor 10 de UIGASPAM.pas (lineas 1145-1148)
  if (Vol > 0) and (Prec > 0) and (Imp > 0) then
  begin
    if 2.0 * Vol * Prec < Imp then
      Imp := Imp / 10.0;
    if 2.0 * Imp < Vol * Prec then
      Imp := Imp * 10.0;
  end;

  Grade := 0;
  if APayload[4] in ['1'..'9'] then
    Grade := Ord(APayload[4]) - Ord('0');

  V := FPos[PosNum].VentaActiva;
  if V <> nil then
  begin
    V.VolDisplay := RoundTo(Vol, -3);
    V.Importe := RoundTo(Imp, -2);
    if Prec > 0 then
      V.Precio := RoundTo(Prec, -2);
    if Grade in [1..MAX_GRADE_PAM] then
    begin
      V.Combustible := Grade;
      if FPos[PosNum].MapaCombMang[Grade] > 0 then
        V.Manguera := FPos[PosNum].MapaCombMang[Grade];
      if (not V.TieneTotalInicial) and FPos[PosNum].SnapTieneTotal[Grade] then
      begin
        V.TotalInicial := FPos[PosNum].SnapTotal[Grade];
        V.TieneTotalInicial := True;
      end;
    end;
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);

    // Si ya salio de estado Despachando (2), cerrar la venta con esta lectura final
    if FPos[PosNum].Estatus <> 2 then
    begin
      if FPos[PosNum].Estatus = 3 then
        CierreTipo := 'EOT / Trama A'
      else
        CierreTipo := 'Trama A Final';
      CerrarVenta(PosNum, ATs, ATsStr, CierreTipo, APayload, AArchivo, ALinea);
    end;
  end
  else
  begin
    // Completar ultima venta recien cerrada si habia cerrado sin datos de display
    V := FPos[PosNum].UltimaVentaCerrada;
    if (V <> nil) and (V.VolDisplay = 0) and (Vol > 0) and
       ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 15) then
    begin
      V.VolDisplay := RoundTo(Vol, -3);
      V.Importe := RoundTo(Imp, -2);
      if Prec > 0 then
        V.Precio := RoundTo(Prec, -2);
      if Grade in [1..MAX_GRADE_PAM] then
      begin
        V.Combustible := Grade;
        if FPos[PosNum].MapaCombMang[Grade] > 0 then
          V.Manguera := FPos[PosNum].MapaCombMang[Grade];
      end;
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end;
  end;
end;

procedure TParserPam.ProcesarTramaArroba(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Bloque, IdxGrade, IdxVal, Grade: Integer;
  SVal: string;
  TotVal: Double;
begin
  // Formato PAM v3: @ + 3 chars + Pos(2) + bloques de 29 chars
  // Grado en 8, 37, 66, 95; Total litros (10 digitos, /100) en 9, 38, 67, 96
  if Length(APayload) < 18 then
    Exit;

  PosNum := StrToIntDef(Copy(APayload, 5, 2), 0);
  if not (PosNum in [1..MAX_POS_PAM]) then
    Exit;

  for Bloque := 0 to 3 do
  begin
    IdxGrade := 8 + Bloque * 29;
    IdxVal   := 9 + Bloque * 29;
    if Length(APayload) < IdxVal + 9 then
      Break;
    if not (APayload[IdxGrade] in ['1'..'9']) then
      Continue;
    SVal := Copy(APayload, IdxVal, 10);
    if not SoloDigitos(SVal) then
      Continue;
    Grade := Ord(APayload[IdxGrade]) - Ord('0');
    TotVal := ParseFloatInv(SVal, 0) / 100.0;
    RegistrarTotalizador(PosNum, Grade, TotVal, ATs, ATsStr,
      'Totalizador @', AResto, AArchivo, ALinea);
  end;
end;

procedure TParserPam.ProcesarTramaC(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Grade: Integer;
  SVal: string;
  TotVal: Double;
begin
  // Formato PAM v2: C + Pos(2) + Grade(1) + 1 char + Total(10, /100)
  if Length(APayload) < 15 then
    Exit;

  PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
  if not (PosNum in [1..MAX_POS_PAM]) then
    Exit;
  if not (APayload[4] in ['1'..'9']) then
    Exit;

  SVal := Copy(APayload, 6, 10);
  if not SoloDigitos(SVal) then
    Exit;

  Grade := Ord(APayload[4]) - Ord('0');
  TotVal := ParseFloatInv(SVal, 0) / 100.0;
  RegistrarTotalizador(PosNum, Grade, TotVal, ATs, ATsStr,
    'Totalizador C', AResto, AArchivo, ALinea);
end;

procedure TParserPam.ProcesarEnvioSerial(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Comb, Mang: Integer;
  Valor: Double;
  V: TVenta;
begin
  if APayload = '' then
    Exit;

  FUltCmdEnviado := APayload;
  FUltTsEnviado := ATs;
  FUltPosEnviada := PosDesdeCmdEnviado(APayload);

  // Mapeo de producto a manguera: X<pos2><comb1><mang1> (longitud 5, pos <> 00)
  if (APayload[1] = 'X') and (Length(APayload) = 5) then
  begin
    PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
    if (PosNum in [1..MAX_POS_PAM]) and
       (APayload[4] in ['1'..'9']) and (APayload[5] in ['1'..'9']) then
    begin
      Comb := Ord(APayload[4]) - Ord('0');
      Mang := Ord(APayload[5]) - Ord('0');
      FPos[PosNum].MapaCombMang[Comb] := Mang;
    end;
    Exit;
  end;

  // Paro total: E00
  if APayload = 'E00' then
  begin
    RegistrarIncidencia(ATs, ATsStr, 0, 'Paro Total', siAdvertencia,
      'Comando serial de paro total (E00)', AArchivo, ALinea);
    Exit;
  end;

  // Preset PAM v2: P<pos2><tipo><nivel>...
  if (APayload[1] = 'P') and (Length(APayload) >= 14) then
  begin
    PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
    if (PosNum in [1..MAX_POS_PAM]) and (not FPos[PosNum].PresetPendiente) then
    begin
      FPos[PosNum].PresetPendiente := True;
      FPos[PosNum].PresetTs := ATs;
      FPos[PosNum].PresetTsStr := ATsStr;
      FPos[PosNum].PresetArchivo := AArchivo;
      FPos[PosNum].PresetLinea := ALinea;
      FPos[PosNum].PresetDetalle := AResto;
      if APayload[4] = '1' then
      begin
        Valor := ParseFloatInv(Copy(APayload, 8, 5), 0) / 100.0;
        FPos[PosNum].PresetTipo := tvPresetLitros;
        FPos[PosNum].PresetValor := Valor;
        FPos[PosNum].PresetTexto := Format('%.3f L', [Valor]);
      end
      else
      begin
        Valor := ParseFloatInv(Copy(APayload, 9, 5), 0) / 100.0;
        FPos[PosNum].PresetTipo := tvPresetImporte;
        FPos[PosNum].PresetValor := Valor;
        FPos[PosNum].PresetTexto := Format('$%.2f', [Valor]);
      end;
    end;
    Exit;
  end;

  // Preset PAM v3: @020<pos2><tipo><nivel><val6><prod6>
  if (Copy(APayload, 1, 3) = '@02') and (Length(APayload) >= 14) then
  begin
    PosNum := StrToIntDef(Copy(APayload, 5, 2), 0);
    if (PosNum in [1..MAX_POS_PAM]) and (not FPos[PosNum].PresetPendiente) then
    begin
      Valor := ParseFloatInv(Copy(APayload, 9, 6), 0) / 100.0;
      FPos[PosNum].PresetPendiente := True;
      FPos[PosNum].PresetTs := ATs;
      FPos[PosNum].PresetTsStr := ATsStr;
      FPos[PosNum].PresetArchivo := AArchivo;
      FPos[PosNum].PresetLinea := ALinea;
      FPos[PosNum].PresetDetalle := AResto;
      if APayload[7] = '1' then
      begin
        FPos[PosNum].PresetTipo := tvPresetLitros;
        FPos[PosNum].PresetValor := Valor;
        FPos[PosNum].PresetTexto := Format('%.3f L', [Valor]);
      end
      else
      begin
        FPos[PosNum].PresetTipo := tvPresetImporte;
        FPos[PosNum].PresetValor := Valor;
        FPos[PosNum].PresetTexto := Format('$%.2f', [Valor]);
      end;
    end;
    Exit;
  end;

  // Venta completa serial: R<pos2>
  if (APayload[1] = 'R') and (Length(APayload) = 3) then
  begin
    PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
    if PosNum in [1..MAX_POS_PAM] then
    begin
      if FPos[PosNum].VentaActiva <> nil then
      begin
        FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, 'Serial R (FINV)',
          AResto, AArchivo, ALinea);
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        CerrarVenta(PosNum, ATs, ATsStr, 'FINV (R)', AResto, AArchivo, ALinea);
      end
      else
      begin
        V := FPos[PosNum].UltimaVentaCerrada;
        if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 300) then
        begin
          V.AgregarComando(ATs, ATsStr, 'Serial R (FINV)', AResto, AArchivo, ALinea);
          V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
      end;
    end;
    Exit;
  end;

  // Detener (E<pos2>) o Reanudar (G<pos2>) durante venta activa
  if ((APayload[1] = 'E') or (APayload[1] = 'G')) and (Length(APayload) = 3) then
  begin
    PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
    if (PosNum in [1..MAX_POS_PAM]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      if APayload[1] = 'E' then
        FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, 'Detener (E)',
          AResto, AArchivo, ALinea)
      else
        FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, 'Reanudar (G)',
          AResto, AArchivo, ALinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end;
    Exit;
  end;
end;

procedure TParserPam.ProcesarComandoPreset(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer; EsLitros: Boolean);
var
  PosNum: Integer;
  Cant: Double;
begin
  // OCC <pos> <importe> <comb> ...  o  OCL <pos> <litros> <comb> ...
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_PAM]) then
    Exit;

  if Pos('Respuesta:', AResto) > 0 then
  begin
    if Pos('Respuesta: OK', AResto) = 0 then
    begin
      FPos[PosNum].PresetPendiente := False;
      RegistrarIncidencia(ATs, ATsStr, PosNum, 'Preset Rechazado',
        siAdvertencia, AResto, AArchivo, ALinea);
    end;
    Exit;
  end;

  Cant := ParseFloatInv(ExtraerToken(AResto, 3), 0);
  FPos[PosNum].PresetPendiente := True;
  FPos[PosNum].PresetComb := StrToIntDef(ExtraerToken(AResto, 4), 0);
  FPos[PosNum].PresetTs := ATs;
  FPos[PosNum].PresetTsStr := ATsStr;
  FPos[PosNum].PresetArchivo := AArchivo;
  FPos[PosNum].PresetLinea := ALinea;
  FPos[PosNum].PresetDetalle := AResto;

  if EsLitros then
  begin
    FPos[PosNum].PresetTipo := tvPresetLitros;
    FPos[PosNum].PresetValor := Cant;
    FPos[PosNum].PresetTexto := Format('%.3f L', [Cant]);
  end
  else if (Cant > 0) and (Cant <= 9999) then
  begin
    FPos[PosNum].PresetTipo := tvPresetImporte;
    FPos[PosNum].PresetValor := Cant;
    FPos[PosNum].PresetTexto := Format('$%.2f', [Cant]);
  end
  else
  begin
    // En UIGASPAM, importe 0 o > 9999 envia S<pos> (autorizacion abierta)
    FPos[PosNum].PresetTipo := tvDirecta;
    FPos[PosNum].PresetValor := 0;
    FPos[PosNum].PresetTexto := '-';
  end;
end;

procedure TParserPam.ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, PResp: Integer;
  Resp: string;
  V: TVenta;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_PAM]) then
    Exit;

  PResp := Pos('Respuesta:', AResto);
  if PResp = 0 then
    Exit;

  Resp := Trim(Copy(AResto, PResp + 10, MaxInt));
  V := FPos[PosNum].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 300) and
     (V.RespuestaTotalOpenGas = '') then
  begin
    V.RespuestaTotalOpenGas := Resp;
    V.HoraRespuestaTotal := ATs;
    V.AgregarComando(ATs, ATsStr, 'TOTAL OpenGas',
      'TOTAL ' + IntToStr(PosNum) + ' -> ' + Resp, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;
end;

procedure TParserPam.ProcesarFinVentaOpenGas(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum: Integer;
  V: TVenta;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_PAM]) then
    Exit;

  if (Pos('Respuesta:', AResto) > 0) and (Pos('Respuesta: OK', AResto) = 0) then
  begin
    RegistrarIncidencia(ATs, ATsStr, PosNum, 'Error FINV',
      siAdvertencia, AResto, AArchivo, ALinea);
  end;

  if FPos[PosNum].VentaActiva <> nil then
  begin
    FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, 'FINV', AResto, AArchivo, ALinea);
    FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    if (Pos('Respuesta:', AResto) = 0) or (Pos('Respuesta: OK', AResto) > 0) then
      CerrarVenta(PosNum, ATs, ATsStr, 'FINV', AResto, AArchivo, ALinea);
    Exit;
  end;

  V := FPos[PosNum].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 300) then
  begin
    V.AgregarComando(ATs, ATsStr, 'FINV', AResto, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;
end;

procedure TParserPam.ProcesarComandoPosicion(ATs: TDateTime; const ATsStr,
  ATipo, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum: Integer;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_PAM]) then
    Exit;

  if FPos[PosNum].VentaActiva <> nil then
  begin
    FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, ATipo, AResto, AArchivo, ALinea);
    FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;
end;

procedure TParserPam.ProcesarLinea(const AArchivo: string;
  ANumLinea: Integer; ATimestamp: TDateTime; const ATsStr, AResto,
  ALineaCompleta: string);
var
  Payload: string;
  PosNum, P: Integer;
  V: TVenta;
begin
  if AResto = '' then
    Exit;

  // 1. Respuestas seriales del PAM: R <STX>...<ETX>... / R <ACK> / R <NAK>
  if (Length(AResto) >= 3) and (AResto[1] = 'R') and (AResto[2] = ' ') then
  begin
    if AResto = 'R <NAK>' then
    begin
      PosNum := 0;
      if (FUltPosEnviada in [1..MAX_POS_PAM]) and
         ((ATimestamp - FUltTsEnviado) * 86400 <= 3) then
        PosNum := FUltPosEnviada;
      RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Checksum',
        siAdvertencia, 'Respuesta NAK del PAM (ultimo envio: ' + FUltCmdEnviado + ')',
        AArchivo, ANumLinea);
      if (PosNum in [1..MAX_POS_PAM]) and (FPos[PosNum].VentaActiva <> nil) then
      begin
        FPos[PosNum].VentaActiva.HuboChecksum := True;
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
      Exit;
    end;

    if ExtraerPayloadPam(AResto, 'R ', Payload) then
    begin
      case Payload[1] of
        'B': ProcesarTramaB(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
        'A': ProcesarTramaA(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
        '@': ProcesarTramaArroba(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
        'C': ProcesarTramaC(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
      end;
    end;
    Exit;
  end;

  // 2. Envios seriales al PAM: E <STX>...<ETX>...
  if (Length(AResto) >= 3) and (AResto[1] = 'E') and (AResto[2] = ' ') then
  begin
    if ExtraerPayloadPam(AResto, 'E ', Payload) then
      ProcesarEnvioSerial(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 3. Comandos OpenGas: OCC, OCL, TOTAL, FINV, DVC, PARAR, REANUDAR, EFV, PAROTOTAL, RESET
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
    ProcesarFinVentaOpenGas(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 4) = 'DVC ' then
  begin
    ProcesarComandoPosicion(ATimestamp, ATsStr, 'DVC', AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 6) = 'PARAR ' then
  begin
    ProcesarComandoPosicion(ATimestamp, ATsStr, 'PARAR', AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 9) = 'REANUDAR ' then
  begin
    ProcesarComandoPosicion(ATimestamp, ATsStr, 'REANUDAR', AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 4) = 'EFV ' then
  begin
    ProcesarComandoPosicion(ATimestamp, ATsStr, 'EFV', AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (AResto = 'PAROTOTAL') or (Copy(AResto, 1, 10) = 'PAROTOTAL ') then
  begin
    if Pos('Respuesta:', AResto) = 0 then
      RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Paro Total',
        siAdvertencia, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (AResto = 'RESET') or (Copy(AResto, 1, 6) = 'RESET ') then
  begin
    if Pos('Respuesta:', AResto) = 0 then
      RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reset',
        siAdvertencia, 'Comando RESET en driver PAM', AArchivo, ANumLinea);
    Exit;
  end;

  // 4. Trazas de diagnostico del driver PAM asociadas a la trama A o reautorizacion
  if (Copy(AResto, 1, 13) = 'swAvanzoVenta') or (Copy(AResto, 1, 12) = 'NOT Estatus=') then
  begin
    if (FUltPosA in [1..MAX_POS_PAM]) and ((ATimestamp - FUltTsA) * 86400 <= 2) then
    begin
      V := FPos[FUltPosA].VentaActiva;
      if V = nil then
        V := FPos[FUltPosA].UltimaVentaCerrada;
      if V <> nil then
        V.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 9) = 'Reenvia: ' then
  begin
    Payload := Trim(Copy(AResto, 10, MaxInt));
    PosNum := PosDesdeCmdEnviado(Payload);
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Reautorizacion',
      siInfo, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 5. Incidencias de preset rechazado, reinicializacion y errores del driver
  if Copy(AResto, 1, 17) = 'Preset no enviado' then
  begin
    P := Pos('Pos: ', AResto);
    PosNum := 0;
    if P > 0 then
      PosNum := StrToIntDef(ExtraerToken(Copy(AResto, P + 5, 10), 1), 0);
    if PosNum in [1..MAX_POS_PAM] then
      FPos[PosNum].PresetPendiente := False;
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Preset Rechazado',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 10) = 'INITIALIZE' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reset',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (Copy(AResto, 1, 6) = 'ERROR ') or (Copy(AResto, 1, 6) = 'Error ') or
     (Copy(AResto, 1, 10) = 'Excepcion ') or
     (AResto = 'rootJSON is nulo') or (AResto = 'rootObj es nulo') or
     (Copy(AResto, 1, 26) = 'No se encontro "PosCarga"') then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Error Driver',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;
end;

procedure TParserPam.FinalizarAnalisis;
var
  I: Integer;
  V: TVenta;
begin
  inherited FinalizarAnalisis;
  for I := 1 to MAX_POS_PAM do
  begin
    V := FPos[I].VentaActiva;
    if V <> nil then
    begin
      V.IncompletaFin := True;
      V.CierreTipo := 'En curso al final del log';
      V.AgregarCambioEstado(FResultado.FechaMax, '', NombreEstadoPam(FPos[I].Estatus),
        'Fin de log (venta abierta)', 'La venta no habia cerrado al terminar los archivos',
        V.ArchivoInicio, V.LineaInicio);
      FPos[I].VentaActiva := nil;
    end;
  end;
end;

end.
