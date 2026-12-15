unit UParserGilbarco;

interface

uses
  SysUtils, Classes, UVentaModelo, UParserBase;

const
  MAX_POS_GILBARCO = 64;
  MAX_MANG_GILBARCO = 4;

type
  TUltimoCmdGilbarco = (gctNone, gctFinVenta, gctLeeTotales, gctLeeVentaProc);

  TEstadoPosGilbarco = record
    Estatus: Integer;
    Manguera: Integer;
    HoraCambio: TDateTime;
    TieneLlamandoPrevio: Boolean;
    HoraLlamando: TDateTime;
    TsStrLlamando: string;
    EvidenciaLlamando: string;
    ArchivoLlamando: string;
    LineaLlamando: Integer;
    TieneAutorizadoPrevio: Boolean;
    HoraAutorizado: TDateTime;
    TsStrAutorizado: string;
    EvidenciaAutorizado: string;
    ArchivoAutorizado: string;
    LineaAutorizado: Integer;
    UltTotal: array[1..MAX_MANG_GILBARCO] of Double;
    TieneUltTotal: array[1..MAX_MANG_GILBARCO] of Boolean;
    SnapTotalIni: array[1..MAX_MANG_GILBARCO] of Double;
    TieneSnapTotalIni: array[1..MAX_MANG_GILBARCO] of Boolean;
    MangToSlot: array[1..MAX_MANG_GILBARCO] of Integer;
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
    HoraFinPendiente: TDateTime;
    UltimaVentaCerrada: TVenta;
    HoraUltimaVentaCerrada: TDateTime;
    VentaCerradaSlotTot: Integer;
  end;

  TParserGilbarco = class(TParserBase)
  private
    FPos: array[1..MAX_POS_GILBARCO] of TEstadoPosGilbarco;
    FMaxPosDetectada: Integer;
    FContadorVentas: Integer;
    FUltCmdTipo: TUltimoCmdGilbarco;
    FUltCmdPos: Integer;
    FUltCmdTs: TDateTime;
    FUltSerialPos: Integer;
    FUltSerialTs: TDateTime;
    function NombreEstadoGilbarco(AEstatus: Integer): string;
    function ParseFloatInv(const S: string; ADefault: Double = 0): Double;
    function ExtraerToken(const S: string; AIndice: Integer): string;
    function ExtraerEnteroDespuesDe(const S, APrefijo: string): Integer;
    function ResolverPosLRC(ATs: TDateTime): Integer;
    function IniciarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      AArchivo: string; ALinea: Integer; AIncompletaInicio: Boolean;
      const AEvidencia: string): TVenta;
    procedure DescartarVentaVacia(APos: Integer);
    procedure CerrarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
    procedure ProcesarEstatusDisp(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarRespuestaR(ATs: TDateTime; const ATsStr, AResto,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
    procedure ProcesarRespuestaFallback(ATs: TDateTime; const ATsStr, AResto,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
    procedure ProcesarVentaPendiente(ATs: TDateTime; const ATsStr, AResto,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoPreset(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer; EsLitros: Boolean);
    procedure ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr, AResto,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
  protected
    procedure IniciarAnalisis; override;
    procedure AlDetectarBrecha(ATsAnterior, ATsNuevo: TDateTime;
      const AArchivoNuevo: string; ALinea: Integer); override;
    procedure ProcesarLinea(const AArchivo: string; ANumLinea: Integer;
      ATimestamp: TDateTime; const ATsStr, AResto, ALineaCompleta: string); override;
    procedure FinalizarAnalisis; override;
  public
    function NombreMarca: string; override;
  end;

implementation

uses
  Math;

{ TParserGilbarco }

function TParserGilbarco.NombreMarca: string;
begin
  Result := 'GILBARCO2W';
end;

procedure TParserGilbarco.IniciarAnalisis;
var
  I, J: Integer;
begin
  inherited IniciarAnalisis;
  for I := 1 to MAX_POS_GILBARCO do
  begin
    FPos[I].Estatus := -1;
    FPos[I].Manguera := 0;
    FPos[I].HoraCambio := 0;
    FPos[I].TieneLlamandoPrevio := False;
    FPos[I].HoraLlamando := 0;
    FPos[I].TsStrLlamando := '';
    FPos[I].EvidenciaLlamando := '';
    FPos[I].ArchivoLlamando := '';
    FPos[I].LineaLlamando := 0;
    FPos[I].TieneAutorizadoPrevio := False;
    FPos[I].HoraAutorizado := 0;
    FPos[I].TsStrAutorizado := '';
    FPos[I].EvidenciaAutorizado := '';
    FPos[I].ArchivoAutorizado := '';
    FPos[I].LineaAutorizado := 0;
    for J := 1 to MAX_MANG_GILBARCO do
    begin
      FPos[I].UltTotal[J] := 0;
      FPos[I].TieneUltTotal[J] := False;
      FPos[I].SnapTotalIni[J] := 0;
      FPos[I].TieneSnapTotalIni[J] := False;
      FPos[I].MangToSlot[J] := 0;
    end;
    FPos[I].PresetPendiente := False;
    FPos[I].PresetTipo := tvDirecta;
    FPos[I].PresetValor := 0;
    FPos[I].PresetComb := 0;
    FPos[I].PresetTexto := '';
    FPos[I].PresetTs := 0;
    FPos[I].PresetTsStr := '';
    FPos[I].PresetArchivo := '';
    FPos[I].PresetLinea := 0;
    FPos[I].PresetDetalle := '';
    FPos[I].VentaActiva := nil;
    FPos[I].HoraFinPendiente := 0;
    FPos[I].UltimaVentaCerrada := nil;
    FPos[I].HoraUltimaVentaCerrada := 0;
    FPos[I].VentaCerradaSlotTot := 0;
  end;
  FMaxPosDetectada := 0;
  FContadorVentas := 0;
  FUltCmdTipo := gctNone;
  FUltCmdPos := 0;
  FUltCmdTs := 0;
  FUltSerialPos := 0;
  FUltSerialTs := 0;
end;

function TParserGilbarco.NombreEstadoGilbarco(AEstatus: Integer): string;
begin
  case AEstatus of
    0: Result := 'Sin Comunicacion (0)';
    1: Result := 'Disponible (1)';
    2: Result := 'Cargando (2)';
    3: Result := 'Fin de Carga (3)';
    5: Result := 'Llamando (5)';
    7: Result := 'Deshabilitado (7)';
    8: Result := 'Detenido (8)';
    9: Result := 'Autorizado (9)';
  else
    Result := 'Desconocido (' + IntToStr(AEstatus) + ')';
  end;
end;

function TParserGilbarco.ParseFloatInv(const S: string; ADefault: Double): Double;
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

function TParserGilbarco.ExtraerToken(const S: string; AIndice: Integer): string;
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

function TParserGilbarco.ExtraerEnteroDespuesDe(const S, APrefijo: string): Integer;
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
  Result := StrToIntDef(NumStr, 0);
end;

function TParserGilbarco.ResolverPosLRC(ATs: TDateTime): Integer;
begin
  if (FUltCmdPos in [1..MAX_POS_GILBARCO]) and
     ((ATs = 0) or (FUltCmdTs = 0) or ((ATs - FUltCmdTs) * 86400 <= 10)) then
    Result := FUltCmdPos
  else if (FUltSerialPos in [1..MAX_POS_GILBARCO]) and
          ((ATs = 0) or (FUltSerialTs = 0) or ((ATs - FUltSerialTs) * 86400 <= 10)) then
    Result := FUltSerialPos
  else
    Result := 0;
end;

function TParserGilbarco.IniciarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, AArchivo: string; ALinea: Integer;
  AIncompletaInicio: Boolean; const AEvidencia: string): TVenta;
var
  V: TVenta;
  J: Integer;
  EstadoPrevio: string;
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

  // Snapshot de totalizadores previos para resolver TotalInicial al conocer el slot
  for J := 1 to MAX_MANG_GILBARCO do
  begin
    FPos[APos].SnapTotalIni[J] := FPos[APos].UltTotal[J];
    FPos[APos].TieneSnapTotalIni[J] := FPos[APos].TieneUltTotal[J];
  end;

  // Aplicar preset pendiente si llego en los ultimos 5 minutos
  if FPos[APos].PresetPendiente and
     ((ATs = 0) or (FPos[APos].PresetTs = 0) or ((ATs - FPos[APos].PresetTs) * 86400 <= 300)) then
  begin
    V.TipoVenta := FPos[APos].PresetTipo;
    V.PresetSolicitado := FPos[APos].PresetValor;
    V.PresetTexto := FPos[APos].PresetTexto;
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

  // Reconstruir transiciones previas inmediatas (1 -> 5 -> 9 -> 2)
  EstadoPrevio := NombreEstadoGilbarco(1);
  if FPos[APos].TieneLlamandoPrevio and
     ((ATs = 0) or (FPos[APos].HoraLlamando = 0) or ((ATs - FPos[APos].HoraLlamando) * 86400 <= 60)) then
  begin
    V.AgregarCambioEstado(FPos[APos].HoraLlamando, FPos[APos].TsStrLlamando,
      NombreEstadoGilbarco(1), NombreEstadoGilbarco(5),
      FPos[APos].EvidenciaLlamando, FPos[APos].ArchivoLlamando,
      FPos[APos].LineaLlamando);
    EstadoPrevio := NombreEstadoGilbarco(5);
  end;

  if FPos[APos].TieneAutorizadoPrevio and
     ((ATs = 0) or (FPos[APos].HoraAutorizado = 0) or ((ATs - FPos[APos].HoraAutorizado) * 86400 <= 60)) then
  begin
    V.AgregarCambioEstado(FPos[APos].HoraAutorizado, FPos[APos].TsStrAutorizado,
      EstadoPrevio, NombreEstadoGilbarco(9),
      FPos[APos].EvidenciaAutorizado, FPos[APos].ArchivoAutorizado,
      FPos[APos].LineaAutorizado);
    EstadoPrevio := NombreEstadoGilbarco(9);
  end;

  if AIncompletaInicio then
    V.AgregarCambioEstado(ATs, ATsStr, 'En curso (previo)', NombreEstadoGilbarco(2),
      AEvidencia, AArchivo, ALinea)
  else
    V.AgregarCambioEstado(ATs, ATsStr, EstadoPrevio, NombreEstadoGilbarco(2),
      AEvidencia, AArchivo, ALinea);

  FPos[APos].TieneLlamandoPrevio := False;
  FPos[APos].TieneAutorizadoPrevio := False;
  FPos[APos].VentaActiva := V;
  FPos[APos].HoraFinPendiente := 0;
  FResultado.Ventas.Add(V);
  Result := V;
end;

procedure TParserGilbarco.DescartarVentaVacia(APos: Integer);
var
  V: TVenta;
begin
  if not (APos in [1..MAX_POS_GILBARCO]) then
    Exit;
  V := FPos[APos].VentaActiva;
  if V = nil then
    Exit;
  FPos[APos].VentaActiva := nil;
  FPos[APos].HoraFinPendiente := 0;
  FPos[APos].Manguera := 0;
  FResultado.Ventas.Remove(V);
end;

procedure TParserGilbarco.AlDetectarBrecha(ATsAnterior, ATsNuevo: TDateTime;
  const AArchivoNuevo: string; ALinea: Integer);
var
  I, J: Integer;
  BrechaSeg: Double;
  V: TVenta;
begin
  inherited AlDetectarBrecha(ATsAnterior, ATsNuevo, AArchivoNuevo, ALinea);
  BrechaSeg := (ATsNuevo - ATsAnterior) * 86400.0;
  for I := 1 to MAX_POS_GILBARCO do
  begin
    for J := 1 to MAX_MANG_GILBARCO do
    begin
      FPos[I].TieneUltTotal[J] := False;
      FPos[I].TieneSnapTotalIni[J] := False;
    end;
    if BrechaSeg > 300.0 then
    begin
      V := FPos[I].VentaActiva;
      if V <> nil then
      begin
        V.IncompletaFin := True;
        CerrarVenta(I, ATsAnterior, '', 'Brecha en log',
          'Brecha de ' + IntToStr(Round(BrechaSeg)) + 's entre archivos de log',
          AArchivoNuevo, ALinea);
      end;
      FPos[I].Estatus := -1;
      FPos[I].HoraFinPendiente := 0;
      FPos[I].TieneLlamandoPrevio := False;
      FPos[I].TieneAutorizadoPrevio := False;
    end;
  end;
end;

procedure TParserGilbarco.CerrarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
var
  V: TVenta;
begin
  if not (APos in [1..MAX_POS_GILBARCO]) then
    Exit;
  V := FPos[APos].VentaActiva;
  if V = nil then
    Exit;

  // Descartar descolgadas sin despacho (0 litros y $0.00) que no quedaron inconclusas
  if (V.VolDisplay <= 0) and (V.Importe <= 0) and (not V.IncompletaFin) and
     (ACierreTipo <> 'Brecha en log') and (ACierreTipo <> 'En curso al final del log') then
  begin
    DescartarVentaVacia(APos);
    Exit;
  end;

  V.HoraFin := ATs;
  V.TieneFin := (ATs > 0);
  V.CierreTipo := ACierreTipo;
  V.ArchivoFin := AArchivo;
  V.LineaFin := ALinea;

  V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoGilbarco(FPos[APos].Estatus),
    'Cierre (' + ACierreTipo + ')', AEvidencia, AArchivo, ALinea);

  FPos[APos].UltimaVentaCerrada := V;
  FPos[APos].HoraUltimaVentaCerrada := ATs;
  FPos[APos].VentaCerradaSlotTot := 0;
  FPos[APos].Manguera := 0;
  FPos[APos].VentaActiva := nil;
  FPos[APos].HoraFinPendiente := 0;
end;

procedure TParserGilbarco.ProcesarEstatusDisp(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  EstStr: string;
  NumPos, PosIdx, Est, EstAnt: Integer;
  V: TVenta;
begin
  // Formato: "Estatus Disp: <d1><d2>...<dN>" (1 digito por posicion)
  EstStr := Trim(Copy(AResto, 14, MaxInt));
  NumPos := Length(EstStr);
  if NumPos < 1 then
    Exit;
  if NumPos > MAX_POS_GILBARCO then
    NumPos := MAX_POS_GILBARCO;
  if NumPos > FMaxPosDetectada then
    FMaxPosDetectada := NumPos;

  for PosIdx := 1 to NumPos do
  begin
    if not (EstStr[PosIdx] in ['0'..'9']) then
      Continue;
    Est := Ord(EstStr[PosIdx]) - Ord('0');
    EstAnt := FPos[PosIdx].Estatus;

    // Primera observacion de la posicion en el log
    if EstAnt = -1 then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;
      if Est = 2 then
      begin
        V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, True,
          'Posicion ya cargando al inicio del log (' + AResto + ')');
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end;
      Continue;
    end;

    if Est <> EstAnt then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;

      if Est = 0 then
      begin
        if FPos[PosIdx].VentaActiva <> nil then
        begin
          FPos[PosIdx].VentaActiva.HuboSinCom := True;
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoGilbarco(EstAnt), NombreEstadoGilbarco(0),
            AResto, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
        RegistrarIncidencia(ATs, ATsStr, PosIdx, 'Sin Comunicacion',
          siAdvertencia, 'Posicion paso a Sin Comunicacion (estatus 0)', AArchivo, ALinea);
      end
      else if (Est = 5) and (FPos[PosIdx].VentaActiva = nil) then
      begin
        FPos[PosIdx].TieneLlamandoPrevio := True;
        FPos[PosIdx].HoraLlamando := ATs;
        FPos[PosIdx].TsStrLlamando := ATsStr;
        FPos[PosIdx].EvidenciaLlamando := AResto;
        FPos[PosIdx].ArchivoLlamando := AArchivo;
        FPos[PosIdx].LineaLlamando := ALinea;
      end
      else if (Est = 9) and (FPos[PosIdx].VentaActiva = nil) then
      begin
        FPos[PosIdx].TieneAutorizadoPrevio := True;
        FPos[PosIdx].HoraAutorizado := ATs;
        FPos[PosIdx].TsStrAutorizado := ATsStr;
        FPos[PosIdx].EvidenciaAutorizado := AResto;
        FPos[PosIdx].ArchivoAutorizado := AArchivo;
        FPos[PosIdx].LineaAutorizado := ALinea;
      end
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
            NombreEstadoGilbarco(EstAnt), NombreEstadoGilbarco(2),
            AResto, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
          FPos[PosIdx].HoraFinPendiente := 0;
        end;
      end
      else if FPos[PosIdx].VentaActiva <> nil then
      begin
        FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoGilbarco(EstAnt), NombreEstadoGilbarco(Est),
          AResto, AArchivo, ALinea);
        FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        if Est in [1, 3] then
          FPos[PosIdx].HoraFinPendiente := ATs;
      end
      else if (Est = 1) and (FPos[PosIdx].VentaActiva = nil) then
      begin
        // Si regreso a Disponible sin iniciar carga, limpiar banderas previas
        FPos[PosIdx].TieneLlamandoPrevio := False;
        FPos[PosIdx].TieneAutorizadoPrevio := False;
      end;
    end
    else
    begin
      // Si salio de Cargando a Disponible sin lectura de FIN DE VENTA y pasaron > 6s, cerrar
      if (FPos[PosIdx].VentaActiva <> nil) and (Est = 1) and
         (FPos[PosIdx].HoraFinPendiente > 0) and
         ((ATs - FPos[PosIdx].HoraFinPendiente) * 86400 > 6) then
      begin
        CerrarVenta(PosIdx, FPos[PosIdx].HoraFinPendiente, ATsStr,
          'Cambio Estado', 'Regreso a Disponible sin lectura de FIN DE VENTA',
          AArchivo, ALinea);
      end;
    end;
  end;
end;

procedure TParserGilbarco.ProcesarRespuestaR(ATs: TDateTime; const ATsStr,
  AResto, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  Body, Rest1, Part1, Part2, Part3: string;
  P1, P2, PosNum, Slot, K: Integer;
  Val1, Val2, Val3: Double;
  Tot: array[1..3] of Double;
  V: TVenta;
begin
  // "R> ..." depende del comando previo E> (Lee Venta Proc, FIN DE VENTA, Lee Totales)
  PosNum := FUltCmdPos;
  if not (PosNum in [1..MAX_POS_GILBARCO]) then
    Exit;
  if (ATs > 0) and (FUltCmdTs > 0) and ((ATs - FUltCmdTs) * 86400 > 15) then
    Exit;

  Body := Trim(Copy(AResto, 4, MaxInt));
  P1 := Pos('/', Body);

  // Caso 1: Lee Venta Proc -> "R> <importe>" (sin '/')
  if (P1 = 0) and (FUltCmdTipo = gctLeeVentaProc) then
  begin
    Val1 := ParseFloatInv(Body, 0);
    V := FPos[PosNum].VentaActiva;
    if (V = nil) and (FPos[PosNum].Estatus = 2) and (Val1 > 0) then
      V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True,
        'Lectura de venta en proceso con despacho activo');
    if V <> nil then
    begin
      if (Abs(Val1 - V.Importe) > 0.004) or (V.Importe = 0) then
        V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
      if (Val1 > 0) or (V.Importe = 0) then
        V.Importe := Val1;
    end;
    Exit;
  end;

  if P1 = 0 then
    Exit;

  Part1 := Trim(Copy(Body, 1, P1 - 1));
  Rest1 := Copy(Body, P1 + 1, MaxInt);
  P2 := Pos('/', Rest1);
  if P2 = 0 then
    Exit;
  Part2 := Trim(Copy(Rest1, 1, P2 - 1));
  Part3 := Trim(Copy(Rest1, P2 + 1, MaxInt));

  Val1 := ParseFloatInv(Part1, 0);
  Val2 := ParseFloatInv(Part2, 0);
  Val3 := ParseFloatInv(Part3, 0);

  // Caso 2: FIN DE VENTA -> "R> <Volumen> / <Precio> / <Importe>"
  if FUltCmdTipo = gctFinVenta then
  begin
    V := FPos[PosNum].VentaActiva;
    if V = nil then
    begin
      // Evitar crear venta vacia en lectura inicial al recuperar comunicacion
      if (Val1 <= 0) and (Val3 <= 0) then
      begin
        FUltCmdTipo := gctNone;
        Exit;
      end;
      // Evitar duplicar si acaba de cerrarse la misma venta hace <= 15s
      if (FPos[PosNum].UltimaVentaCerrada <> nil) and
         ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 15) and
         (Abs(FPos[PosNum].UltimaVentaCerrada.VolDisplay - Val1) < 0.02) and
         (Abs(FPos[PosNum].UltimaVentaCerrada.Importe - Val3) < 0.02) then
      begin
        FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
        FUltCmdTipo := gctNone;
        Exit;
      end;
      V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True,
        'Lectura FIN DE VENTA sin inicio previo en log');
    end;

    V.VolDisplay := Val1;
    if Val2 > 0 then
      V.Precio := Val2;
    V.Importe := Val3;
    if FPos[PosNum].Manguera in [1..MAX_MANG_GILBARCO] then
      V.Manguera := FPos[PosNum].Manguera;
    V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    CerrarVenta(PosNum, ATs, ATsStr, 'Fin de Venta', AResto, AArchivo, ALinea);
    FUltCmdTipo := gctNone;
    Exit;
  end;

  // Caso 3: Lee Totales -> "R> <Tot1> / <Tot2> / <Tot3>"
  if FUltCmdTipo = gctLeeTotales then
  begin
    Tot[1] := Val1;
    Tot[2] := Val2;
    Tot[3] := Val3;

    V := FPos[PosNum].UltimaVentaCerrada;
    if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
    begin
      Slot := FPos[PosNum].VentaCerradaSlotTot;
      if (not (Slot in [1..3])) and (V.Manguera in [1..MAX_MANG_GILBARCO]) then
        Slot := FPos[PosNum].MangToSlot[V.Manguera];
      if (not (Slot in [1..3])) and (V.Manguera in [1..3]) then
        Slot := V.Manguera;

      V.AgregarComando(ATs, ATsStr, 'Totalizador', AResto, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);

      if (Slot in [1..3]) and (Tot[Slot] > 0) and (not V.TieneTotalFinal) then
      begin
        V.TotalFinal := Tot[Slot];
        V.TieneTotalFinal := True;
        if not V.TieneTotalInicial then
        begin
          if FPos[PosNum].TieneSnapTotalIni[Slot] then
          begin
            V.TotalInicial := FPos[PosNum].SnapTotalIni[Slot];
            V.TieneTotalInicial := True;
          end
          else if FPos[PosNum].TieneUltTotal[Slot] then
          begin
            V.TotalInicial := FPos[PosNum].UltTotal[Slot];
            V.TieneTotalInicial := True;
          end;
        end;
        if V.TieneTotalInicial and (V.TotalFinal >= V.TotalInicial) then
        begin
          V.VolTotalizador := RoundTo(V.TotalFinal - V.TotalInicial, -3);
          V.TieneVolTotalizador := True;
        end;
      end;
    end;

    for K := 1 to 3 do
      if Tot[K] > 0 then
      begin
        FPos[PosNum].UltTotal[K] := Tot[K];
        FPos[PosNum].TieneUltTotal[K] := True;
      end;

    FUltCmdTipo := gctNone;
  end;
end;

procedure TParserGilbarco.ProcesarRespuestaFallback(ATs: TDateTime;
  const ATsStr, AResto, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  Body, Rest1, Part1, Part2, Part3: string;
  P1, P2, PosNum, K: Integer;
  Tot: array[1..3] of Double;
  V: TVenta;
begin
  // "R*> <Tot1> / <Tot2> / <Tot3>" (totales estimados por fallback)
  PosNum := FUltCmdPos;
  if not (PosNum in [1..MAX_POS_GILBARCO]) then
    Exit;

  Body := Trim(Copy(AResto, 5, MaxInt));
  P1 := Pos('/', Body);
  if P1 = 0 then
    Exit;
  Part1 := Trim(Copy(Body, 1, P1 - 1));
  Rest1 := Copy(Body, P1 + 1, MaxInt);
  P2 := Pos('/', Rest1);
  if P2 = 0 then
    Exit;
  Part2 := Trim(Copy(Rest1, 1, P2 - 1));
  Part3 := Trim(Copy(Rest1, P2 + 1, MaxInt));

  Tot[1] := ParseFloatInv(Part1, 0);
  Tot[2] := ParseFloatInv(Part2, 0);
  Tot[3] := ParseFloatInv(Part3, 0);

  V := FPos[PosNum].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
  begin
    V.AgregarComando(ATs, ATsStr, 'Totalizador Fallback',
      AResto + ' (estimado)', AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
  end;

  for K := 1 to 3 do
    if Tot[K] > 0 then
    begin
      FPos[PosNum].UltTotal[K] := Tot[K];
      FPos[PosNum].TieneUltTotal[K] := True;
    end;

  FUltCmdTipo := gctNone;
end;

procedure TParserGilbarco.ProcesarVentaPendiente(ATs: TDateTime; const ATsStr,
  AResto, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  PosNum, Mang, Comb, SlotTot, PPlus: Integer;
  Vol: Double;
  V: TVenta;
begin
  // "Venta pendiente Pos XX Mang M Comb C SlotTot S +V.VVV lts"
  PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos ');
  if not (PosNum in [1..MAX_POS_GILBARCO]) then
    Exit;

  Mang := ExtraerEnteroDespuesDe(AResto, 'Mang ');
  Comb := ExtraerEnteroDespuesDe(AResto, 'Comb ');
  SlotTot := ExtraerEnteroDespuesDe(AResto, 'SlotTot ');
  Vol := 0;
  PPlus := Pos('+', AResto);
  if PPlus > 0 then
    Vol := ParseFloatInv(ExtraerToken(Copy(AResto, PPlus + 1, MaxInt), 1), 0);

  if (Mang in [1..MAX_MANG_GILBARCO]) and (SlotTot in [1..MAX_MANG_GILBARCO]) then
    FPos[PosNum].MangToSlot[Mang] := SlotTot;

  V := nil;
  if (FPos[PosNum].UltimaVentaCerrada <> nil) and
     ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 15) then
    V := FPos[PosNum].UltimaVentaCerrada
  else if FPos[PosNum].VentaActiva <> nil then
    V := FPos[PosNum].VentaActiva;

  if V <> nil then
  begin
    if Mang in [1..MAX_MANG_GILBARCO] then
    begin
      V.Manguera := Mang;
      FPos[PosNum].Manguera := Mang;
    end;
    if Comb > 0 then
      V.Combustible := Comb;
    if Vol > 0 then
      V.VolDisplay := Vol;
    if SlotTot in [1..MAX_MANG_GILBARCO] then
    begin
      FPos[PosNum].VentaCerradaSlotTot := SlotTot;
      if not V.TieneTotalInicial then
      begin
        if FPos[PosNum].TieneSnapTotalIni[SlotTot] then
        begin
          V.TotalInicial := FPos[PosNum].SnapTotalIni[SlotTot];
          V.TieneTotalInicial := True;
        end
        else if FPos[PosNum].TieneUltTotal[SlotTot] then
        begin
          V.TotalInicial := FPos[PosNum].UltTotal[SlotTot];
          V.TieneTotalInicial := True;
        end;
      end;
    end;
    V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
  end;
end;

procedure TParserGilbarco.ProcesarComandoPreset(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer; EsLitros: Boolean);
var
  PosNum: Integer;
  Cant: Double;
begin
  // OCC <pos> <importe> <comb> ...  o  OCL <pos> <litros> <comb> ...
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_GILBARCO]) then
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
    if Cant < 0.10 then
      Cant := 999;
    FPos[PosNum].PresetTipo := tvPresetLitros;
    FPos[PosNum].PresetValor := Cant;
    FPos[PosNum].PresetTexto := Format('%.3f L', [Cant]);
  end
  else if Cant >= 0.50 then
  begin
    FPos[PosNum].PresetTipo := tvPresetImporte;
    FPos[PosNum].PresetValor := Cant;
    FPos[PosNum].PresetTexto := Format('$%.2f', [Cant]);
  end
  else
  begin
    // En UIGASGILBARCO, OCC con importe < 0.50 autoriza sin prefijar (directa)
    FPos[PosNum].PresetTipo := tvDirecta;
    FPos[PosNum].PresetValor := 0;
    FPos[PosNum].PresetComb := 0;
    FPos[PosNum].PresetTexto := '-';
  end;
end;

procedure TParserGilbarco.ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr,
  AResto, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  PosNum, PResp: Integer;
  Resp: string;
  V: TVenta;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_GILBARCO]) then
    Exit;

  PResp := Pos('Respuesta:', AResto);
  if PResp = 0 then
    Exit;

  Resp := Trim(Copy(AResto, PResp + 10, MaxInt));
  V := FPos[PosNum].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 45) and
     (V.RespuestaTotalOpenGas = '') then
  begin
    V.RespuestaTotalOpenGas := Resp;
    V.HoraRespuestaTotal := ATs;
    V.AgregarComando(ATs, ATsStr, 'TOTAL OpenGas',
      'TOTAL ' + IntToStr(PosNum) + ' -> ' + Resp, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
  end;
end;

procedure TParserGilbarco.ProcesarLinea(const AArchivo: string;
  ANumLinea: Integer; ATimestamp: TDateTime; const ATsStr, AResto,
  ALineaCompleta: string);
var
  PosNum, Mang, P, PDot, NPos: Integer;
  Sub: string;
  V: TVenta;
begin
  if AResto = '' then
    Exit;

  // 1. Vector de estados de dispensarios
  if Copy(AResto, 1, 13) = 'Estatus Disp:' then
  begin
    ProcesarEstatusDisp(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 2. Comandos enviados al dispensario (E> ...)
  if Copy(AResto, 1, 3) = 'E> ' then
  begin
    if (Copy(AResto, 4, 16) = 'FIN DE VENTA(6):') or
       (Copy(AResto, 4, 16) = 'FIN DE VENTA(8):') then
    begin
      PosNum := StrToIntDef(Trim(Copy(AResto, 20, MaxInt)), 0);
      if PosNum in [1..MAX_POS_GILBARCO] then
      begin
        FUltCmdTipo := gctFinVenta;
        FUltCmdPos := PosNum;
        FUltCmdTs := ATimestamp;
        FPos[PosNum].Manguera := 0;
        if FPos[PosNum].VentaActiva <> nil then
          FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
      Exit;
    end;

    if (Copy(AResto, 4, 15) = 'Lee Totales(6):') or
       (Copy(AResto, 4, 15) = 'Lee Totales(8):') then
    begin
      PosNum := StrToIntDef(Trim(Copy(AResto, 19, MaxInt)), 0);
      if PosNum in [1..MAX_POS_GILBARCO] then
      begin
        FUltCmdTipo := gctLeeTotales;
        FUltCmdPos := PosNum;
        FUltCmdTs := ATimestamp;
      end;
      Exit;
    end;

    if (Copy(AResto, 4, 18) = 'Lee Venta Proc(6):') or
       (Copy(AResto, 4, 18) = 'Lee Venta Proc(8):') then
    begin
      PosNum := StrToIntDef(Trim(Copy(AResto, 22, MaxInt)), 0);
      if PosNum in [1..MAX_POS_GILBARCO] then
      begin
        FUltCmdTipo := gctLeeVentaProc;
        FUltCmdPos := PosNum;
        FUltCmdTs := ATimestamp;
      end;
      Exit;
    end;

    if Copy(AResto, 4, 9) = 'Autoriza:' then
    begin
      PosNum := StrToIntDef(Trim(Copy(AResto, 13, MaxInt)), 0);
      if PosNum in [1..MAX_POS_GILBARCO] then
      begin
        FPos[PosNum].TieneAutorizadoPrevio := True;
        FPos[PosNum].HoraAutorizado := ATimestamp;
        FPos[PosNum].TsStrAutorizado := ATsStr;
        FPos[PosNum].EvidenciaAutorizado := AResto;
        FPos[PosNum].ArchivoAutorizado := AArchivo;
        FPos[PosNum].LineaAutorizado := ANumLinea;
      end;
      Exit;
    end;

    Exit;
  end;

  // 3. Respuestas del dispensario (R> ... y R*> ...)
  if Copy(AResto, 1, 3) = 'R> ' then
  begin
    ProcesarRespuestaR(ATimestamp, ATsStr, AResto, ALineaCompleta, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 4) = 'R*> ' then
  begin
    ProcesarRespuestaFallback(ATimestamp, ATsStr, AResto, ALineaCompleta, AArchivo, ANumLinea);
    Exit;
  end;

  // 4. Manguera recibida y Venta pendiente (detalles de FIN DE VENTA)
  if Copy(AResto, 1, 18) = 'Manguera recibida:' then
  begin
    Mang := StrToIntDef(Trim(Copy(AResto, 19, MaxInt)), 0);
    if (FUltCmdTipo = gctFinVenta) and (FUltCmdPos in [1..MAX_POS_GILBARCO]) and
       (Mang in [1..MAX_MANG_GILBARCO]) then
    begin
      FPos[FUltCmdPos].Manguera := Mang;
      if FPos[FUltCmdPos].VentaActiva <> nil then
        FPos[FUltCmdPos].VentaActiva.Manguera := Mang;
    end;
    Exit;
  end;

  if Copy(AResto, 1, 20) = 'Venta pendiente Pos ' then
  begin
    ProcesarVentaPendiente(ATimestamp, ATsStr, AResto, ALineaCompleta, AArchivo, ANumLinea);
    Exit;
  end;

  // 5. Envio serial crudo "E <ch> - <Hex>.<xNPos>" o continuacion " - <Hex>.<xNPos>" (cuando <ch> es LF en Pos 10)
  if ((Length(AResto) >= 6) and (AResto[1] = 'E') and (AResto[2] = ' ')) or
     (Copy(AResto, 1, 3) = ' - ') then
  begin
    P := Pos(' - ', AResto);
    if P > 0 then
    begin
      Sub := Trim(Copy(AResto, P + 3, MaxInt));
      PDot := Pos('.', Sub);
      if PDot > 0 then
      begin
        NPos := StrToIntDef(Copy(Sub, PDot + 1, MaxInt), -1);
        if NPos = 0 then
          NPos := 16;
        if NPos in [1..MAX_POS_GILBARCO] then
        begin
          FUltSerialPos := NPos;
          FUltSerialTs := ATimestamp;
        end;
      end;
    end;
    Exit;
  end;

  // 5b. Eventos de autorizacion y control FLUACT propios de Gilbarco 2W
  if Copy(AResto, 1, 24) = 'Se autorizo preset Pos: ' then
  begin
    PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos: ');
    if PosNum in [1..MAX_POS_GILBARCO] then
    begin
      if FPos[PosNum].VentaActiva = nil then
      begin
        FPos[PosNum].TieneAutorizadoPrevio := True;
        FPos[PosNum].HoraAutorizado := ATimestamp;
        FPos[PosNum].TsStrAutorizado := ATsStr;
        FPos[PosNum].EvidenciaAutorizado := AResto;
        FPos[PosNum].ArchivoAutorizado := AArchivo;
        FPos[PosNum].LineaAutorizado := ANumLinea;
      end
      else
      begin
        FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
          'Autorizacion', AResto, AArchivo, ANumLinea);
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  if (Copy(AResto, 1, 25) = 'Preset especial Posicion ') or
     (Copy(AResto, 1, 21) = 'Reaplica FLUACT Pos: ') or
     (Copy(AResto, 1, 31) = 'Se detuvo despacho fluact Pos: ') then
  begin
    PosNum := ExtraerEnteroDespuesDe(AResto, 'Posicion ');
    if PosNum = 0 then
      PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos: ');
    if (PosNum in [1..MAX_POS_GILBARCO]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
        'FLUACT', AResto, AArchivo, ANumLinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  // 6. Comandos OpenGas: OCC, OCL, TOTAL, FINV, DVC, REANUDAR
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
    ProcesarTotalOpenGas(ATimestamp, ATsStr, AResto, ALineaCompleta, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 5) = 'FINV ' then
  begin
    PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
    if PosNum in [1..MAX_POS_GILBARCO] then
    begin
      V := nil;
      if (FPos[PosNum].UltimaVentaCerrada <> nil) and
         ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
        V := FPos[PosNum].UltimaVentaCerrada
      else if FPos[PosNum].VentaActiva <> nil then
        V := FPos[PosNum].VentaActiva;
      if V <> nil then
      begin
        V.AgregarComando(ATimestamp, ATsStr, 'FINV', AResto, AArchivo, ANumLinea);
        V.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  if (Copy(AResto, 1, 4) = 'DVC ') or (Copy(AResto, 1, 9) = 'REANUDAR ') then
  begin
    PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
    if (PosNum in [1..MAX_POS_GILBARCO]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      if Copy(AResto, 1, 4) = 'DVC ' then
        FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr, 'DVC', AResto, AArchivo, ANumLinea)
      else
        FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr, 'REANUDAR', AResto, AArchivo, ANumLinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  // 7. Incidencias de protocolo, comunicacion, totales y driver
  if Copy(AResto, 1, 16) = 'LRC/ETX invalido' then
  begin
    PosNum := ResolverPosLRC(ATimestamp);
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Checksum',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if PosNum in [1..MAX_POS_GILBARCO] then
    begin
      if FPos[PosNum].VentaActiva <> nil then
      begin
        FPos[PosNum].VentaActiva.HuboChecksum := True;
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end
      else if (FPos[PosNum].UltimaVentaCerrada <> nil) and
              ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 15) then
      begin
        FPos[PosNum].UltimaVentaCerrada.HuboChecksum := True;
        FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  if Copy(AResto, 1, 28) = 'Sin respuesta de estatus Pos' then
  begin
    PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos ');
    NPos := ExtraerEnteroDespuesDe(AResto, '(');
    if NPos >= 2 then
    begin
      RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Sin Respuesta Estatus',
        siAdvertencia, AResto, AArchivo, ANumLinea);
      if (PosNum in [1..MAX_POS_GILBARCO]) and (FPos[PosNum].VentaActiva <> nil) then
      begin
        FPos[PosNum].VentaActiva.HuboSinCom := True;
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    end
    else
    begin
      // Primer reintento puntual: registrar como info sin marcar perdida de comunicacion en la venta
      RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Sin Respuesta Estatus',
        siInfo, AResto, AArchivo, ANumLinea);
      if (PosNum in [1..MAX_POS_GILBARCO]) and (FPos[PosNum].VentaActiva <> nil) then
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if (Copy(AResto, 1, 4) = 'Pos ') and
     (Pos('recupera comunicacion tras venta en curso', AResto) > 0) then
  begin
    PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Recuperacion Venta',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_GILBARCO]) and (FPos[PosNum].VentaActiva <> nil) then
    begin
      FPos[PosNum].VentaActiva.HuboSinCom := True;
      FPos[PosNum].VentaActiva.AgregarComando(ATimestamp, ATsStr,
        'Recuperacion Com.', AResto, AArchivo, ANumLinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if AResto = 'Error Comunicacion Dispensarios' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Sin Comunicacion',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 10) = 'INITIALIZE' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reset',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 20) = 'Totales incorrectos ' then
  begin
    PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Totales Incorrectos',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_GILBARCO]) and
       (FPos[PosNum].UltimaVentaCerrada <> nil) and
       ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
      FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    Exit;
  end;

  if Copy(AResto, 1, 29) = 'Totales CALCULADOS (fallback)' then
  begin
    PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos ');
    if PosNum in [1..MAX_POS_GILBARCO] then
      FUltCmdPos := PosNum;
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Totales Estimados',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (PosNum in [1..MAX_POS_GILBARCO]) and
       (FPos[PosNum].UltimaVentaCerrada <> nil) and
       ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
    begin
      FPos[PosNum].UltimaVentaCerrada.AgregarComando(ATimestamp, ATsStr,
        'Fallback Totales', AResto, AArchivo, ANumLinea);
      FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 27) = 'WARN CapturarVentaPendiente' then
  begin
    PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos ');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Advertencia Totales',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 21) = '>> Error Estatus Pos:' then
  begin
    PosNum := ExtraerEnteroDespuesDe(AResto, 'Pos:');
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Driver',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (Copy(AResto, 1, 6) = 'Error ') or
     (Copy(AResto, 1, 10) = 'Excepcion ') or
     (Copy(AResto, 1, 16) = 'False|Excepcion:') then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Error Driver',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;
end;

procedure TParserGilbarco.FinalizarAnalisis;
var
  I: Integer;
  V: TVenta;
begin
  inherited FinalizarAnalisis;
  for I := 1 to MAX_POS_GILBARCO do
  begin
    V := FPos[I].VentaActiva;
    if V <> nil then
    begin
      V.IncompletaFin := True;
      V.CierreTipo := 'En curso al final del log';
      V.AgregarCambioEstado(FResultado.FechaMax, '', NombreEstadoGilbarco(FPos[I].Estatus),
        'Fin de log (venta abierta)', 'La venta no habia cerrado al terminar los archivos',
        V.ArchivoInicio, V.LineaInicio);
      FPos[I].VentaActiva := nil;
    end;
  end;
end;

end.
