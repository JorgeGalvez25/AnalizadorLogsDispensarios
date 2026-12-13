unit UParserBennett;

interface

uses
  SysUtils, Classes, UVentaModelo, UParserBase;

const
  MAX_POS_BENNETT = 64;
  MAX_MANG_BENNETT = 4;
  MAX_PREV_ESTADOS_BENNETT = 6;

type
  TEstadoPrevioBennett = record
    Timestamp: TDateTime;
    TsStr: string;
    EstadoAnt: Integer;
    EstadoNvo: Integer;
    Evidencia: string;
    Archivo: string;
    Linea: Integer;
  end;

  TEstadoPosBennett = record
    Estatus: Integer;
    Manguera: Integer;
    HoraCambio: TDateTime;
    PrevEstados: array[0..MAX_PREV_ESTADOS_BENNETT - 1] of TEstadoPrevioBennett;
    PrevEstadosCount: Integer;
    UltTotal: array[1..MAX_MANG_BENNETT] of Double;
    TieneUltTotal: array[1..MAX_MANG_BENNETT] of Boolean;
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
    UltVentaCmdTotal: TVenta;
    UltVentaCmdFinv: TVenta;
  end;

  TParserBennett = class(TParserBase)
  private
    FPos: array[1..MAX_POS_BENNETT] of TEstadoPosBennett;
    FUltPosEnviada: Integer;
    FUltTsEnviado: TDateTime;
    FContadorVentas: Integer;
    function NombreEstadoBennett(AEstatus: Integer): string;
    function ParseFloatInv(const S: string; ADefault: Double = 0): Double;
    function ExtraerToken(const S: string; AIndice: Integer): string;
    function ExtraerPayloadTrama(const ATexto: string): string;
    function ExtraerValorEtiqueta(const S, AEtiqueta: string): string;
    function EsSoloDigitos(const S: string): Boolean;
    procedure LimpiarPrevEstados(APos: Integer);
    procedure AgregarPrevEstado(APos: Integer; ATs: TDateTime;
      const ATsStr: string; AEstAnt, AEstNvo: Integer;
      const AEvidencia, AArchivo: string; ALinea: Integer);
    function IniciarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      AArchivo: string; ALinea: Integer; AIncompletaInicio: Boolean;
      const AEvidencia: string): TVenta;
    procedure CerrarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
    procedure ProcesarVectorB(ATs: TDateTime; const ATsStr, APayload,
      AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarTramaDisplay(ATs: TDateTime; const ATsStr, APayload,
      AResto, AArchivo: string; ALinea: Integer; Es8Digitos: Boolean);
    procedure ProcesarTramaN(ATs: TDateTime; const ATsStr, APayload,
      AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarEnvioSerial(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarRecepcionSerial(ATs: TDateTime; const ATsStr, AResto,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
    procedure ProcesarGuardaVenta(ATs: TDateTime; const ATsStr, AResto,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
    procedure ProcesarTotalesFinVenta(ATs: TDateTime; const ATsStr, AResto,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoPreset(ATs: TDateTime; const ATsStr, ACmd,
      AArchivo: string; ALinea: Integer; EsLitros: Boolean);
    procedure ProcesarComandoSimple(ATs: TDateTime; const ATsStr, ACmd,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
    procedure ProcesarRespuestaComandoC(ATs: TDateTime; const ATsStr, AResto,
      ALineaCompleta, AArchivo: string; ALinea: Integer);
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

{ TParserBennett }

function TParserBennett.NombreMarca: string;
begin
  Result := 'BENNETT';
end;

procedure TParserBennett.IniciarAnalisis;
var
  I: Integer;
begin
  inherited IniciarAnalisis;
  Finalize(FPos);
  FillChar(FPos, SizeOf(FPos), 0);
  for I := 1 to MAX_POS_BENNETT do
    FPos[I].Estatus := -1;
  FUltPosEnviada := 0;
  FUltTsEnviado := 0;
  FContadorVentas := 0;
end;

function TParserBennett.NombreEstadoBennett(AEstatus: Integer): string;
begin
  case AEstatus of
    0: Result := 'Sin Comunicacion (0)';
    1: Result := 'Inactivo (1)';
    2: Result := 'Autorizado (2)';
    3: Result := 'Pistola Levantada (3)';
    4: Result := 'Listo para Despachar (4)';
    5: Result := 'Despachando (5)';
    6: Result := 'Detenido (6)';
    7: Result := 'Fin de Venta (7)';
    8: Result := 'Venta Pendiente (8)';
    9: Result := 'Error (9)';
  else
    Result := 'Desconocido (' + IntToStr(AEstatus) + ')';
  end;
end;

function TParserBennett.ParseFloatInv(const S: string; ADefault: Double): Double;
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

function TParserBennett.ExtraerToken(const S: string; AIndice: Integer): string;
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

function TParserBennett.ExtraerPayloadTrama(const ATexto: string): string;
var
  PStx, PEtx: Integer;
  S: string;
begin
  Result := '';
  S := ATexto;
  PStx := Pos('<STX>', S);
  if PStx > 0 then
  begin
    S := Copy(S, PStx + 5, MaxInt);
    // Por si viene <STX><STX>...
    while Copy(S, 1, 5) = '<STX>' do
      Delete(S, 1, 5);
  end;
  PEtx := Pos('<ETX>', S);
  if PEtx > 0 then
    S := Copy(S, 1, PEtx - 1);
  Result := TrimLeft(S);
end;

function TParserBennett.ExtraerValorEtiqueta(const S, AEtiqueta: string): string;
var
  P, StartPos, I, Len: Integer;
begin
  Result := '';
  P := Pos(AEtiqueta, S);
  if P = 0 then
    Exit;
  StartPos := P + Length(AEtiqueta);
  Len := Length(S);
  I := StartPos;
  while (I <= Len) and (S[I] <> ' ') do
    Inc(I);
  Result := Copy(S, StartPos, I - StartPos);
end;

function TParserBennett.EsSoloDigitos(const S: string): Boolean;
var
  I: Integer;
begin
  Result := (Length(S) > 0);
  if not Result then
    Exit;
  for I := 1 to Length(S) do
    if not (S[I] in ['0'..'9']) then
    begin
      Result := False;
      Exit;
    end;
end;

procedure TParserBennett.LimpiarPrevEstados(APos: Integer);
var
  I: Integer;
begin
  if not (APos in [1..MAX_POS_BENNETT]) then
    Exit;
  for I := 0 to MAX_PREV_ESTADOS_BENNETT - 1 do
  begin
    FPos[APos].PrevEstados[I].Timestamp := 0;
    FPos[APos].PrevEstados[I].TsStr := '';
    FPos[APos].PrevEstados[I].EstadoAnt := -1;
    FPos[APos].PrevEstados[I].EstadoNvo := -1;
    FPos[APos].PrevEstados[I].Evidencia := '';
    FPos[APos].PrevEstados[I].Archivo := '';
    FPos[APos].PrevEstados[I].Linea := 0;
  end;
  FPos[APos].PrevEstadosCount := 0;
end;

procedure TParserBennett.AgregarPrevEstado(APos: Integer; ATs: TDateTime;
  const ATsStr: string; AEstAnt, AEstNvo: Integer;
  const AEvidencia, AArchivo: string; ALinea: Integer);
var
  I, Idx: Integer;
begin
  if not (APos in [1..MAX_POS_BENNETT]) then
    Exit;
  if FPos[APos].PrevEstadosCount >= MAX_PREV_ESTADOS_BENNETT then
  begin
    for I := 0 to MAX_PREV_ESTADOS_BENNETT - 2 do
      FPos[APos].PrevEstados[I] := FPos[APos].PrevEstados[I + 1];
    Idx := MAX_PREV_ESTADOS_BENNETT - 1;
  end
  else
  begin
    Idx := FPos[APos].PrevEstadosCount;
    Inc(FPos[APos].PrevEstadosCount);
  end;
  FPos[APos].PrevEstados[Idx].Timestamp := ATs;
  FPos[APos].PrevEstados[Idx].TsStr := ATsStr;
  FPos[APos].PrevEstados[Idx].EstadoAnt := AEstAnt;
  FPos[APos].PrevEstados[Idx].EstadoNvo := AEstNvo;
  FPos[APos].PrevEstados[Idx].Evidencia := AEvidencia;
  FPos[APos].PrevEstados[Idx].Archivo := AArchivo;
  FPos[APos].PrevEstados[Idx].Linea := ALinea;
end;

function TParserBennett.IniciarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, AArchivo: string; ALinea: Integer;
  AIncompletaInicio: Boolean; const AEvidencia: string): TVenta;
var
  V: TVenta;
  M, I, UltEst: Integer;
  HuboPrevio: Boolean;
begin
  Inc(FContadorVentas);
  V := TVenta.Create;
  V.Id := FContadorVentas;
  V.Posicion := APos;
  M := FPos[APos].Manguera;
  if not (M in [1..MAX_MANG_BENNETT]) then
    M := 1;
  V.Manguera := M;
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
    // Solo asignar combustible si vino explicito en el comando OCC/OCL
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

  // Volcar transiciones previas recientes (p. ej. 1->3->2->4) dentro de los ultimos 120s
  HuboPrevio := False;
  UltEst := 1;
  for I := 0 to FPos[APos].PrevEstadosCount - 1 do
  begin
    if (ATs = 0) or (FPos[APos].PrevEstados[I].Timestamp = 0) or
       ((ATs - FPos[APos].PrevEstados[I].Timestamp) * 86400 <= 120) then
    begin
      V.AgregarCambioEstado(
        FPos[APos].PrevEstados[I].Timestamp,
        FPos[APos].PrevEstados[I].TsStr,
        NombreEstadoBennett(FPos[APos].PrevEstados[I].EstadoAnt),
        NombreEstadoBennett(FPos[APos].PrevEstados[I].EstadoNvo),
        FPos[APos].PrevEstados[I].Evidencia,
        FPos[APos].PrevEstados[I].Archivo,
        FPos[APos].PrevEstados[I].Linea);
      UltEst := FPos[APos].PrevEstados[I].EstadoNvo;
      HuboPrevio := True;
    end;
  end;
  LimpiarPrevEstados(APos);

  if AIncompletaInicio then
    V.AgregarCambioEstado(ATs, ATsStr, 'En curso (previo)', NombreEstadoBennett(5),
      AEvidencia, AArchivo, ALinea)
  else if HuboPrevio then
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoBennett(UltEst), NombreEstadoBennett(5),
      AEvidencia, AArchivo, ALinea)
  else
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoBennett(1), NombreEstadoBennett(5),
      AEvidencia, AArchivo, ALinea);

  // Totalizador inicial conocido para esa manguera
  if FPos[APos].TieneUltTotal[M] then
  begin
    V.TotalInicial := FPos[APos].UltTotal[M];
    V.TieneTotalInicial := True;
  end;

  FPos[APos].VentaActiva := V;
  FPos[APos].EsperandoLecturaFinal := False;
  FPos[APos].HoraFinPendiente := 0;
  FResultado.Ventas.Add(V);
  Result := V;
end;

procedure TParserBennett.CerrarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
var
  V: TVenta;
  EstActual: Integer;
begin
  if not (APos in [1..MAX_POS_BENNETT]) then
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
  if not (EstActual in [0..9]) then
    EstActual := 7;

  V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoBennett(EstActual),
    'Cierre (' + ACierreTipo + ')', AEvidencia, AArchivo, ALinea);

  FPos[APos].UltimaVentaCerrada := V;
  FPos[APos].HoraUltimaVentaCerrada := ATs;
  FPos[APos].VentaActiva := nil;
  FPos[APos].EsperandoLecturaFinal := False;
  FPos[APos].HoraFinPendiente := 0;
end;

procedure TParserBennett.ProcesarVectorB(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  SSLin: string;
  NumPos, PosIdx, Mang, Est, EstAnt: Integer;
  V: TVenta;
begin
  // Formato payload: B00 + pares (PosActual, Estatus) por cada posicion
  if (Length(APayload) < 5) or (APayload[1] <> 'B') then
    Exit;

  SSLin := Copy(APayload, 4, Length(APayload) - 3);
  NumPos := Length(SSLin) div 2;
  if NumPos > MAX_POS_BENNETT then
    NumPos := MAX_POS_BENNETT;

  for PosIdx := 1 to NumPos do
  begin
    Mang := Ord(SSLin[PosIdx * 2 - 1]) - Ord('0');
    Est  := Ord(SSLin[PosIdx * 2]) - Ord('0');
    if not (Mang in [0..9]) or not (Est in [0..9]) then
      Continue;

    if Mang = 0 then
      Mang := 1;

    EstAnt := FPos[PosIdx].Estatus;
    if Mang in [1..MAX_MANG_BENNETT] then
      FPos[PosIdx].Manguera := Mang;

    // Primera observacion de la posicion en el log
    if EstAnt = -1 then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;
      if Est = 5 then
      begin
        V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, True,
          'Posicion ya despachando al inicio del log (' + APayload + ')');
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end;
      Continue;
    end;

    if Est <> EstAnt then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;

      // Perdida de comunicacion (solo si venia comunicando, EstAnt > 0)
      if Est = 0 then
      begin
        if EstAnt > 0 then
        begin
          if FPos[PosIdx].VentaActiva <> nil then
          begin
            FPos[PosIdx].VentaActiva.HuboSinCom := True;
            FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
              NombreEstadoBennett(EstAnt), NombreEstadoBennett(0),
              APayload, AArchivo, ALinea);
            FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
          end;
          RegistrarIncidencia(ATs, ATsStr, PosIdx, 'Sin Comunicacion',
            siAdvertencia, 'Posicion paso a Sin Comunicacion (estatus 0)', AArchivo, ALinea);
        end;
      end
      // Error de dispensario (estatus 9)
      else if Est = 9 then
      begin
        if FPos[PosIdx].VentaActiva <> nil then
        begin
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoBennett(EstAnt), NombreEstadoBennett(9),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
        RegistrarIncidencia(ATs, ATsStr, PosIdx, 'Error Dispensario',
          siError, 'Posicion reporto estado Error (estatus 9)', AArchivo, ALinea);
      end
      // Transiciones previas al despacho: Autorizado (2), Pistola Levantada (3), Listo (4)
      else if (Est in [2, 3, 4]) and (FPos[PosIdx].VentaActiva = nil) then
      begin
        AgregarPrevEstado(PosIdx, ATs, ATsStr, EstAnt, Est, APayload, AArchivo, ALinea);
      end
      // Regreso a Inactivo (1) sin venta activa: limpiar estados previos cancelados
      else if (Est = 1) and (FPos[PosIdx].VentaActiva = nil) then
      begin
        LimpiarPrevEstados(PosIdx);
      end
      // Transicion a Despachando (5)
      else if Est = 5 then
      begin
        if FPos[PosIdx].VentaActiva = nil then
        begin
          V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, False, APayload);
          V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end
        else
        begin
          // Reanudacion (p. ej. 6 -> 5) o recuperacion de sin comunicacion
          if FPos[PosIdx].EsperandoLecturaFinal then
          begin
            // Si ya estaba esperando cierre en 7/8 y volvio a 5, cerrar la venta previa y abrir nueva
            CerrarVenta(PosIdx, ATs, ATsStr, 'Cambio Estado',
              'Nuevo despacho detectado antes de lectura final', AArchivo, ALinea);
            V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, False, APayload);
            V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
          end
          else
          begin
            FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
              NombreEstadoBennett(EstAnt), NombreEstadoBennett(5),
              APayload, AArchivo, ALinea);
            FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
          end;
        end;
      end
      // Cambio de estado durante venta activa (5->6 Detenido, 5->7 Fin Venta, 5->8 Pendiente, 5->1 Inactivo)
      else if FPos[PosIdx].VentaActiva <> nil then
      begin
        FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoBennett(EstAnt), NombreEstadoBennett(Est),
          APayload, AArchivo, ALinea);
        FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        if Est in [7, 8] then
        begin
          FPos[PosIdx].EsperandoLecturaFinal := True;
          if FPos[PosIdx].HoraFinPendiente = 0 then
            FPos[PosIdx].HoraFinPendiente := ATs;
        end
        else if (Est = 1) and (FPos[PosIdx].HoraFinPendiente = 0) then
          FPos[PosIdx].HoraFinPendiente := ATs;
      end;
    end
    else
    begin
      // Si la venta salio a Inactivo (1) sin lectura final y ya pasaron > 4s, cerrar
      if (FPos[PosIdx].VentaActiva <> nil) and (Est = 1) and
         (FPos[PosIdx].HoraFinPendiente > 0) and
         ((ATs - FPos[PosIdx].HoraFinPendiente) * 86400 > 4) then
      begin
        CerrarVenta(PosIdx, FPos[PosIdx].HoraFinPendiente, ATsStr,
          'Cambio Estado', 'Regreso a Inactivo sin lectura final explicita',
          AArchivo, ALinea);
      end;
    end;
  end;
end;

procedure TParserBennett.ProcesarTramaDisplay(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer; Es8Digitos: Boolean);
var
  PosNum: Integer;
  SVol, SImp, SPre: string;
  Vol, Imp, Prec, XImpo, XVol: Double;
  V: TVenta;
begin
  // Formato 6 digitos ('A'): A + Pos(2) + X(1) + Vol(6,/100) + Imp(6,/100) + Prec(4,/100) = 20 chars
  // Formato 8 digitos ('1'): 1 + Pos(2) + X(1) + Vol(8,/100) + Imp(8,/100) + Prec(5,/100) = 25 chars
  if Es8Digitos then
  begin
    if Length(APayload) < 25 then
      Exit;
    PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
    SVol := Copy(APayload, 5, 8);
    SImp := Copy(APayload, 13, 8);
    SPre := Copy(APayload, 21, 5);
  end
  else
  begin
    if Length(APayload) < 20 then
      Exit;
    PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
    SVol := Copy(APayload, 5, 6);
    SImp := Copy(APayload, 11, 6);
    SPre := Copy(APayload, 17, 4);
  end;

  if not (PosNum in [1..MAX_POS_BENNETT]) then
    Exit;
  if not (EsSoloDigitos(SVol) and EsSoloDigitos(SImp) and EsSoloDigitos(SPre)) then
    Exit;

  Vol  := ParseFloatInv(SVol, 0) / 100.0;
  Imp  := ParseFloatInv(SImp, 0) / 100.0;
  Prec := ParseFloatInv(SPre, 0) / 100.0;

  // Ajuste de ventas > 10000 en 6 digitos (misma logica que UIGASBENNETT)
  if (not Es8Digitos) and (Prec > 0) then
  begin
    XImpo := Vol * Prec;
    if Abs(XImpo - Imp) >= 900.0 then
      Imp := RoundTo(XImpo, -2);
  end;

  // Ajuste de tercer decimal de volumen a partir de importe/precio
  if (Prec > 0) and (Imp > 0) then
  begin
    XVol := RoundTo(Imp / Prec, -3);
    if Abs(Vol - XVol) < 0.05 then
      Vol := XVol;
  end;

  V := FPos[PosNum].VentaActiva;
  // Si no habia venta activa pero llego lectura con despacho mientras esta en 5
  if (V = nil) and (FPos[PosNum].Estatus = 5) and ((Vol > 0) or (Imp > 0)) then
    V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True,
      'Lectura display con venta en curso');

  if V <> nil then
  begin
    if (Abs(Vol - V.VolDisplay) > 0.0004) or (Abs(Imp - V.Importe) > 0.004) or
       (V.VolDisplay = 0) or FPos[PosNum].EsperandoLecturaFinal then
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);

    if (Vol > 0) or (Imp > 0) or (V.VolDisplay = 0) then
    begin
      if (not FPos[PosNum].EsperandoLecturaFinal) or (Imp >= V.Importe) or (V.Importe = 0) then
      begin
        V.VolDisplay := Vol;
        V.Importe := Imp;
        if Prec > 0 then
          V.Precio := Prec;
      end;
    end;

    if FPos[PosNum].Manguera in [1..MAX_MANG_BENNETT] then
      V.Manguera := FPos[PosNum].Manguera;

    // Al recibir lectura A o 1 estando en Fin de Venta (7) o Venta Pendiente (8), cerrar la venta
    if FPos[PosNum].EsperandoLecturaFinal and (FPos[PosNum].Estatus in [7, 8]) then
    begin
      if Es8Digitos then
        CerrarVenta(PosNum, ATs, ATsStr, 'Lectura 1 Final', AResto, AArchivo, ALinea)
      else
        CerrarVenta(PosNum, ATs, ATsStr, 'Lectura A Final', AResto, AArchivo, ALinea);
    end;
  end;
end;

procedure TParserBennett.ProcesarTramaN(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, I, M: Integer;
  STot: string;
  TotLts: array[1..MAX_MANG_BENNETT] of Double;
  TieneTot: array[1..MAX_MANG_BENNETT] of Boolean;
  V: TVenta;
  Detalle: string;
begin
  // Formato payload: N + Pos(2) + Tot1(10) + Tot2(10) + Tot3(10) + Tot4(10) = 43 chars
  if Length(APayload) < 13 then
    Exit;
  PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
  if not (PosNum in [1..MAX_POS_BENNETT]) then
    Exit;

  Detalle := '';
  for I := 1 to MAX_MANG_BENNETT do
  begin
    TotLts[I] := 0;
    TieneTot[I] := False;
    if Length(APayload) >= (3 + I * 10) then
    begin
      STot := Copy(APayload, 4 + (I - 1) * 10, 10);
      if EsSoloDigitos(STot) then
      begin
        TotLts[I] := ParseFloatInv(STot, 0) / 1000.0;
        TieneTot[I] := True;
        if Detalle <> '' then
          Detalle := Detalle + ' ';
        Detalle := Detalle + Format('M%d=%.3f', [I, TotLts[I]]);
      end;
    end;
  end;

  // Asociar a la venta cerrada recientemente o activa en fin de venta
  V := FPos[PosNum].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 > 45) then
    V := nil;
  if (V = nil) and (FPos[PosNum].VentaActiva <> nil) and (FPos[PosNum].Estatus in [7, 8]) then
    V := FPos[PosNum].VentaActiva;

  if V <> nil then
  begin
    V.AgregarComando(ATs, ATsStr, 'Totalizador N', Detalle, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    M := V.Manguera;
    if (M in [1..MAX_MANG_BENNETT]) and TieneTot[M] and (not V.TieneTotalFinal) then
    begin
      V.TotalFinal := TotLts[M];
      V.TieneTotalFinal := True;
      if (not V.TieneTotalInicial) and FPos[PosNum].TieneUltTotal[M] then
      begin
        V.TotalInicial := FPos[PosNum].UltTotal[M];
        V.TieneTotalInicial := True;
      end;
      if V.TieneTotalInicial and (not V.TieneVolTotalizador) and
         (V.TotalFinal >= V.TotalInicial) and (V.TotalInicial > 0) then
      begin
        V.VolTotalizador := RoundTo(V.TotalFinal - V.TotalInicial, -3);
        V.TieneVolTotalizador := True;
      end;
    end;
  end;

  for I := 1 to MAX_MANG_BENNETT do
    if TieneTot[I] then
    begin
      FPos[PosNum].UltTotal[I] := TotLts[I];
      FPos[PosNum].TieneUltTotal[I] := True;
    end;
end;

procedure TParserBennett.ProcesarEnvioSerial(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  Payload, SCant: string;
  CmdChar: Char;
  PosNum: Integer;
  ValNum: Double;
  V: TVenta;
begin
  Payload := ExtraerPayloadTrama(Copy(AResto, 3, MaxInt));
  if Length(Payload) < 3 then
    Exit;

  CmdChar := Payload[1];
  PosNum := StrToIntDef(Copy(Payload, 2, 2), 0);
  if PosNum in [1..MAX_POS_BENNETT] then
  begin
    FUltPosEnviada := PosNum;
    FUltTsEnviado := ATs;
  end
  else
  begin
    FUltPosEnviada := 0;
    FUltTsEnviado := ATs;
    Exit;
  end;

  // Respaldo de preset si no hubo comando OCC/OCL visible en el log
  if (CmdChar = 'P') and (Length(Payload) >= 9) and (not FPos[PosNum].PresetPendiente) then
  begin
    SCant := Copy(Payload, 4, 6);
    if EsSoloDigitos(SCant) then
    begin
      ValNum := ParseFloatInv(SCant, 0) / 100.0;
      if (ValNum > 0) and (ValNum < 9999.0) then
      begin
        FPos[PosNum].PresetPendiente := True;
        FPos[PosNum].PresetTipo := tvPresetImporte;
        FPos[PosNum].PresetValor := ValNum;
        FPos[PosNum].PresetComb := 0;
        FPos[PosNum].PresetTexto := Format('$%.2f', [ValNum]);
        FPos[PosNum].PresetTs := ATs;
        FPos[PosNum].PresetTsStr := ATsStr;
        FPos[PosNum].PresetArchivo := AArchivo;
        FPos[PosNum].PresetLinea := ALinea;
        FPos[PosNum].PresetDetalle := AResto;
      end;
    end;
  end
  else if (CmdChar = '5') and (Length(Payload) >= 11) and (not FPos[PosNum].PresetPendiente) then
  begin
    SCant := Copy(Payload, 4, 8);
    if EsSoloDigitos(SCant) then
    begin
      ValNum := ParseFloatInv(SCant, 0) / 100.0;
      if (ValNum > 0) and (ValNum < 999999.0) then
      begin
        FPos[PosNum].PresetPendiente := True;
        FPos[PosNum].PresetTipo := tvPresetImporte;
        FPos[PosNum].PresetValor := ValNum;
        FPos[PosNum].PresetComb := 0;
        FPos[PosNum].PresetTexto := Format('$%.2f', [ValNum]);
        FPos[PosNum].PresetTs := ATs;
        FPos[PosNum].PresetTsStr := ATsStr;
        FPos[PosNum].PresetArchivo := AArchivo;
        FPos[PosNum].PresetLinea := ALinea;
        FPos[PosNum].PresetDetalle := AResto;
      end;
    end;
  end
  else if (CmdChar = 'F') and (Length(Payload) >= 7) and (not FPos[PosNum].PresetPendiente) then
  begin
    SCant := Copy(Payload, 4, 4);
    if EsSoloDigitos(SCant) then
    begin
      ValNum := ParseFloatInv(SCant, 0);
      if (ValNum > 0) and (ValNum < 9999.0) then
      begin
        FPos[PosNum].PresetPendiente := True;
        FPos[PosNum].PresetTipo := tvPresetLitros;
        FPos[PosNum].PresetValor := ValNum;
        FPos[PosNum].PresetComb := 0;
        FPos[PosNum].PresetTexto := Format('%.3f L', [ValNum]);
        FPos[PosNum].PresetTs := ATs;
        FPos[PosNum].PresetTsStr := ATsStr;
        FPos[PosNum].PresetArchivo := AArchivo;
        FPos[PosNum].PresetLinea := ALinea;
        FPos[PosNum].PresetDetalle := AResto;
      end;
    end;
  end
  else if CmdChar = 'J' then
  begin
    // Comando J<pos>: Fin de Venta enviado a consola Bennett
    V := FPos[PosNum].VentaActiva;
    if V = nil then
    begin
      V := FPos[PosNum].UltimaVentaCerrada;
      if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 > 45) then
        V := nil;
    end;
    if V <> nil then
    begin
      V.AgregarComando(ATs, ATsStr, 'Fin Venta (J)', Payload, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end;
  end
  else if (CmdChar = 'E') and (FPos[PosNum].VentaActiva <> nil) then
  begin
    FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, 'Desautorizar (E)',
      Payload, AArchivo, ALinea);
    FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;
end;

procedure TParserBennett.ProcesarRecepcionSerial(ATs: TDateTime; const ATsStr,
  AResto, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  Body, Payload: string;
  PosNum: Integer;
begin
  Body := Trim(Copy(AResto, 3, MaxInt));
  if Body = '' then
    Exit;

  if Pos('<NAK>', Body) > 0 then
  begin
    PosNum := 0;
    if (FUltPosEnviada in [1..MAX_POS_BENNETT]) and
       ((ATs = 0) or (FUltTsEnviado = 0) or ((ATs - FUltTsEnviado) * 86400 <= 5)) then
      PosNum := FUltPosEnviada;
    RegistrarIncidencia(ATs, ATsStr, PosNum, 'NAK Protocolo', siAdvertencia,
      'Consola Bennett respondio NAK (' + AResto + ')', AArchivo, ALinea);
    if (PosNum in [1..MAX_POS_BENNETT]) and (FPos[PosNum].VentaActiva <> nil) then
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    Exit;
  end;

  if Body = '<ACK>' then
    Exit;

  Payload := ExtraerPayloadTrama(Body);
  if Payload = '' then
    Exit;

  case Payload[1] of
    'B': ProcesarVectorB(ATs, ATsStr, Payload, AResto, AArchivo, ALinea);
    'A': ProcesarTramaDisplay(ATs, ATsStr, Payload, AResto, AArchivo, ALinea, False);
    '1': ProcesarTramaDisplay(ATs, ATsStr, Payload, AResto, AArchivo, ALinea, True);
    'N': ProcesarTramaN(ATs, ATsStr, Payload, AResto, AArchivo, ALinea);
  end;
end;

procedure TParserBennett.ProcesarGuardaVenta(ATs: TDateTime; const ATsStr,
  AResto, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  PosNum: Integer;
  V: TVenta;
begin
  // "GUARDA VENTA Pos:<xpos> Estatus:<est> - ant:<estAnt>"
  PosNum := StrToIntDef(ExtraerValorEtiqueta(AResto, 'Pos:'), 0);
  if not (PosNum in [1..MAX_POS_BENNETT]) then
    Exit;

  V := FPos[PosNum].VentaActiva;
  if V <> nil then
  begin
    V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    CerrarVenta(PosNum, ATs, ATsStr, 'Guarda Venta', AResto, AArchivo, ALinea);
  end
  else if (FPos[PosNum].UltimaVentaCerrada <> nil) and
          ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 3) then
  begin
    V := FPos[PosNum].UltimaVentaCerrada;
    V.CierreTipo := 'Guarda Venta';
    V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
  end;
end;

procedure TParserBennett.ProcesarTotalesFinVenta(ATs: TDateTime; const ATsStr,
  AResto, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  PosNum, Mang: Integer;
  Vol, TotAnt, TotNvo: Double;
  V: TVenta;
begin
  // "Totales Fin de Venta Pos:1 Mang:2 Vol:12.345 TotalAnt:100.000 TotalNvo:112.345"
  PosNum := StrToIntDef(ExtraerValorEtiqueta(AResto, 'Pos:'), 0);
  if not (PosNum in [1..MAX_POS_BENNETT]) then
    Exit;

  Mang   := StrToIntDef(ExtraerValorEtiqueta(AResto, 'Mang:'), 0);
  Vol    := ParseFloatInv(ExtraerValorEtiqueta(AResto, 'Vol:'), 0);
  TotAnt := ParseFloatInv(ExtraerValorEtiqueta(AResto, 'TotalAnt:'), 0);
  TotNvo := ParseFloatInv(ExtraerValorEtiqueta(AResto, 'TotalNvo:'), 0);

  V := FPos[PosNum].VentaActiva;
  if V = nil then
  begin
    V := FPos[PosNum].UltimaVentaCerrada;
    if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 > 45) then
      V := nil;
  end;

  if V <> nil then
  begin
    if Mang in [1..MAX_MANG_BENNETT] then
      V.Manguera := Mang;
    if (V.VolDisplay = 0) and (Vol > 0) then
      V.VolDisplay := Vol;
    if TotAnt > 0 then
    begin
      V.TotalInicial := TotAnt;
      V.TieneTotalInicial := True;
    end;
    if TotNvo > 0 then
    begin
      V.TotalFinal := TotNvo;
      V.TieneTotalFinal := True;
    end;
    if (TotAnt > 0) and (TotNvo >= TotAnt) then
    begin
      V.VolTotalizador := RoundTo(TotNvo - TotAnt, -3);
      V.TieneVolTotalizador := True;
    end;
    V.AgregarComando(ATs, ATsStr, 'Totales Fin Venta', AResto, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
  end;

  if (Mang in [1..MAX_MANG_BENNETT]) and (TotNvo > 0) then
  begin
    FPos[PosNum].UltTotal[Mang] := TotNvo;
    FPos[PosNum].TieneUltTotal[Mang] := True;
  end;
end;

procedure TParserBennett.ProcesarComandoPreset(ATs: TDateTime; const ATsStr,
  ACmd, AArchivo: string; ALinea: Integer; EsLitros: Boolean);
var
  PosNum, CombNum: Integer;
  Cant: Double;
  SComb: string;
begin
  // OCC <pos> <importe> <comb> <finventa>  o  OCL <pos> <litros> <comb> <finventa>
  PosNum := StrToIntDef(ExtraerToken(ACmd, 2), 0);
  if not (PosNum in [1..MAX_POS_BENNETT]) then
    Exit;

  // Evitar sobreescribir el timestamp inicial si el driver reintenta el mismo comando
  if FPos[PosNum].PresetPendiente and (FPos[PosNum].PresetDetalle = ACmd) then
    Exit;

  Cant := ParseFloatInv(ExtraerToken(ACmd, 3), 0);
  SComb := UpperCase(ExtraerToken(ACmd, 4));
  CombNum := 0;
  // Solo tomar Combustible si viene como codigo numerico > 0 (no '00' ni 'P1' de posicion)
  if (SComb <> '') and (SComb[1] <> 'P') then
    CombNum := StrToIntDef(SComb, 0);

  FPos[PosNum].PresetPendiente := True;
  FPos[PosNum].PresetComb := CombNum;
  FPos[PosNum].PresetTs := ATs;
  FPos[PosNum].PresetTsStr := ATsStr;
  FPos[PosNum].PresetArchivo := AArchivo;
  FPos[PosNum].PresetLinea := ALinea;
  FPos[PosNum].PresetDetalle := ACmd;

  if EsLitros then
  begin
    FPos[PosNum].PresetTipo := tvPresetLitros;
    FPos[PosNum].PresetValor := Cant;
    FPos[PosNum].PresetTexto := Format('%.3f L', [Cant]);
  end
  else
  begin
    FPos[PosNum].PresetTipo := tvPresetImporte;
    FPos[PosNum].PresetValor := Cant;
    FPos[PosNum].PresetTexto := Format('$%.2f', [Cant]);
  end;
end;

procedure TParserBennett.ProcesarComandoSimple(ATs: TDateTime; const ATsStr,
  ACmd, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  TipoCmd: string;
  PosNum: Integer;
  V: TVenta;
begin
  TipoCmd := UpperCase(ExtraerToken(ACmd, 1));
  PosNum := StrToIntDef(ExtraerToken(ACmd, 2), 0);
  if not (PosNum in [1..MAX_POS_BENNETT]) then
    Exit;

  if TipoCmd = 'TOTAL' then
  begin
    V := FPos[PosNum].UltimaVentaCerrada;
    if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 > 45) then
      V := nil;
    if (V = nil) and (FPos[PosNum].VentaActiva <> nil) and (FPos[PosNum].Estatus in [7, 8]) then
      V := FPos[PosNum].VentaActiva;
    if (V <> nil) and (FPos[PosNum].UltVentaCmdTotal <> V) then
    begin
      FPos[PosNum].UltVentaCmdTotal := V;
      V.AgregarComando(ATs, ATsStr, 'TOTAL', ACmd, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
  end
  else if TipoCmd = 'FINV' then
  begin
    if (FPos[PosNum].VentaActiva <> nil) and (FPos[PosNum].Estatus in [7, 8, 1]) then
    begin
      V := FPos[PosNum].VentaActiva;
      if FPos[PosNum].UltVentaCmdFinv <> V then
      begin
        FPos[PosNum].UltVentaCmdFinv := V;
        V.AgregarComando(ATs, ATsStr, 'FINV', ACmd, AArchivo, ALinea);
        V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
      end;
      CerrarVenta(PosNum, ATs, ATsStr, 'FINV', ACmd, AArchivo, ALinea);
    end
    else if (FPos[PosNum].UltimaVentaCerrada <> nil) and
            ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
    begin
      V := FPos[PosNum].UltimaVentaCerrada;
      if FPos[PosNum].UltVentaCmdFinv <> V then
      begin
        FPos[PosNum].UltVentaCmdFinv := V;
        V.AgregarComando(ATs, ATsStr, 'FINV', ACmd, AArchivo, ALinea);
        V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
      end;
    end;
  end;
end;

procedure TParserBennett.ProcesarRespuestaComandoC(ATs: TDateTime; const ATsStr,
  AResto, ALineaCompleta, AArchivo: string; ALinea: Integer);
var
  PResp, PosNum: Integer;
  CmdStr, RespStr, TipoCmd: string;
  V: TVenta;
begin
  // Formato: "C <comando rellenado a 40> Respuesta: <rsp>"
  PResp := Pos('Respuesta:', AResto);
  if PResp = 0 then
    Exit;

  CmdStr := Trim(Copy(AResto, 3, PResp - 3));
  RespStr := Trim(Copy(AResto, PResp + 10, MaxInt));
  TipoCmd := UpperCase(ExtraerToken(CmdStr, 1));
  PosNum := StrToIntDef(ExtraerToken(CmdStr, 2), 0);
  if not (PosNum in [1..MAX_POS_BENNETT]) then
    Exit;

  if (TipoCmd = 'OCC') or (TipoCmd = 'OCL') then
  begin
    if UpperCase(Copy(RespStr, 1, 2)) <> 'OK' then
    begin
      FPos[PosNum].PresetPendiente := False;
      RegistrarIncidencia(ATs, ATsStr, PosNum, 'Preset Rechazado',
        siAdvertencia, CmdStr + ' -> ' + RespStr, AArchivo, ALinea);
    end
    else if not FPos[PosNum].PresetPendiente then
    begin
      ProcesarComandoPreset(ATs, ATsStr, CmdStr, AArchivo, ALinea,
        TipoCmd = 'OCL');
    end;
  end
  else if TipoCmd = 'TOTAL' then
  begin
    V := FPos[PosNum].UltimaVentaCerrada;
    if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 > 45) then
      V := nil;
    if (V = nil) and (FPos[PosNum].VentaActiva <> nil) and (FPos[PosNum].Estatus in [7, 8]) then
      V := FPos[PosNum].VentaActiva;

    if (V <> nil) and (V.RespuestaTotalOpenGas = '') then
    begin
      V.RespuestaTotalOpenGas := RespStr;
      V.HoraRespuestaTotal := ATs;
      V.AgregarComando(ATs, ATsStr, 'TOTAL OpenGas',
        'TOTAL ' + IntToStr(PosNum) + ' -> ' + RespStr, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
  end
  else if TipoCmd = 'FINV' then
  begin
    if (FPos[PosNum].VentaActiva <> nil) and (FPos[PosNum].Estatus in [7, 8, 1]) then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, 'FINV',
        CmdStr + ' -> ' + RespStr, AArchivo, ALinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
      CerrarVenta(PosNum, ATs, ATsStr, 'FINV', AResto, AArchivo, ALinea);
    end
    else if (FPos[PosNum].UltimaVentaCerrada <> nil) and
            ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
    begin
      FPos[PosNum].UltimaVentaCerrada.AgregarComando(ATs, ATsStr, 'FINV',
        CmdStr + ' -> ' + RespStr, AArchivo, ALinea);
      FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
  end
  else if (TipoCmd = 'DVC') or (TipoCmd = 'PARAR') or
          (TipoCmd = 'REANUDAR') or (TipoCmd = 'EFV') then
  begin
    if (TipoCmd = 'DVC') or (TipoCmd = 'PARAR') then
    begin
      if FPos[PosNum].VentaActiva = nil then
        FPos[PosNum].PresetPendiente := False;
    end;
    if FPos[PosNum].VentaActiva <> nil then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, TipoCmd,
        CmdStr + ' -> ' + RespStr, AArchivo, ALinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
  end;
end;

procedure TParserBennett.ProcesarLinea(const AArchivo: string;
  ANumLinea: Integer; ATimestamp: TDateTime; const ATsStr, AResto,
  ALineaCompleta: string);
var
  P, PosNum: Integer;
begin
  if AResto = '' then
    Exit;

  // 1. Respuestas seriales crudas R ...
  if (Length(AResto) >= 3) and (AResto[1] = 'R') and (AResto[2] = ' ') then
  begin
    ProcesarRecepcionSerial(ATimestamp, ATsStr, AResto, ALineaCompleta,
      AArchivo, ANumLinea);
    Exit;
  end;

  // 2. Envios seriales E ...
  if (Length(AResto) >= 3) and (AResto[1] = 'E') and (AResto[2] = ' ') then
  begin
    ProcesarEnvioSerial(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 3. Respuesta de comando OpenGas: "C <comando> Respuesta: <rsp>"
  if (Length(AResto) >= 4) and (AResto[1] = 'C') and (AResto[2] = ' ') and
     (Pos('Respuesta:', AResto) > 0) then
  begin
    ProcesarRespuestaComandoC(ATimestamp, ATsStr, AResto, ALineaCompleta,
      AArchivo, ANumLinea);
    Exit;
  end;

  // 4. Eventos explicitos de venta BENNETT
  if Copy(AResto, 1, 13) = 'GUARDA VENTA ' then
  begin
    ProcesarGuardaVenta(ATimestamp, ATsStr, AResto, ALineaCompleta,
      AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 21) = 'Totales Fin de Venta ' then
  begin
    ProcesarTotalesFinVenta(ATimestamp, ATsStr, AResto, ALineaCompleta,
      AArchivo, ANumLinea);
    Exit;
  end;

  // 5. Comandos OpenGas recibidos antes de su respuesta
  if Copy(AResto, 1, 4) = 'OCC ' then
  begin
    ProcesarComandoPreset(ATimestamp, ATsStr, AResto,
      AArchivo, ANumLinea, False);
    Exit;
  end;

  if Copy(AResto, 1, 4) = 'OCL ' then
  begin
    ProcesarComandoPreset(ATimestamp, ATsStr, AResto,
      AArchivo, ANumLinea, True);
    Exit;
  end;

  if (Copy(AResto, 1, 6) = 'TOTAL ') or (Copy(AResto, 1, 5) = 'FINV ') then
  begin
    ProcesarComandoSimple(ATimestamp, ATsStr, AResto, ALineaCompleta,
      AArchivo, ANumLinea);
    Exit;
  end;

  // 6. Incidencias especificas del driver BENNETT
  if Copy(AResto, 1, 17) = 'Preset no enviado' then
  begin
    P := Pos('Pos: ', AResto);
    PosNum := 0;
    if P > 0 then
      PosNum := StrToIntDef(ExtraerToken(Copy(AResto, P + 5, 10), 1), 0);
    if PosNum in [1..MAX_POS_BENNETT] then
      FPos[PosNum].PresetPendiente := False;
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Preset Rechazado',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 22) = 'Se perdio comunicacion' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Sin Comunicacion',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 10) = 'INITIALIZE' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reset',
      siInfo, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (Copy(AResto, 1, 6) = 'Error ') or (Copy(AResto, 1, 10) = 'Excepcion ') then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Error Driver',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (AResto = 'rootObj es nulo') or (AResto = 'rootJSON is nulo') or
     (Copy(AResto, 1, 25) = 'No se encontro "PosCarga"') then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Error Driver',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    Exit;
  end;
end;

procedure TParserBennett.FinalizarAnalisis;
var
  I: Integer;
  V: TVenta;
begin
  inherited FinalizarAnalisis;
  for I := 1 to MAX_POS_BENNETT do
  begin
    V := FPos[I].VentaActiva;
    if V <> nil then
    begin
      V.IncompletaFin := True;
      V.CierreTipo := 'En curso al final del log';
      V.AgregarCambioEstado(FResultado.FechaMax, '', NombreEstadoBennett(FPos[I].Estatus),
        'Fin de log (venta abierta)', 'La venta no habia cerrado al terminar los archivos',
        V.ArchivoInicio, V.LineaInicio);
      FPos[I].VentaActiva := nil;
    end;
  end;
end;

end.
