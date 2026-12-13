unit UParserTeam;

interface

uses
  SysUtils, Classes, UVentaModelo, UParserBase;

const
  MAX_POS_TEAM = 64;
  MAX_MANG_TEAM = 4;

type
  TEstadoPosTeam = record
    Estatus: Integer;
    Manguera: Integer;
    HoraCambio: TDateTime;
    TieneDescolgadoPrevio: Boolean;
    HoraDescolgado: TDateTime;
    TsStrDescolgado: string;
    EvidenciaDescolgado: string;
    ArchivoDescolgado: string;
    LineaDescolgado: Integer;
    UltTotal: array[1..MAX_MANG_TEAM] of Double;
    TieneUltTotal: array[1..MAX_MANG_TEAM] of Boolean;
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
    EsperandoA1Final: Boolean;
    HoraFinPendiente: TDateTime;
    UltimaVentaCerrada: TVenta;
    HoraUltimaVentaCerrada: TDateTime;
  end;

  TParserTeam = class(TParserBase)
  private
    FPos: array[1..MAX_POS_TEAM] of TEstadoPosTeam;
    FMaxPosDetectada: Integer;
    FUltimaPosA1: Integer;
    FUltimaPosN: Integer;
    FMapaDispLado: array[1..32, 1..4] of Integer; // [disp, lado] -> xpos
    FUltDispA1, FUltLadoA1: Integer;
    FUltDispA9, FUltLadoA9: Integer;
    FUltDispA3, FUltLadoA3: Integer;
    FUltTsA3: TDateTime;
    FUltLineaA3: string;
    FUltBinarioA3: string;
    FContadorVentas: Integer;
    function NombreEstadoTeam(AEstatus: Integer): string;
    function ParseFloatInv(const S: string; ADefault: Double = 0): Double;
    function ExtraerToken(const S: string; AIndice: Integer): string;
    function PosDesdeDispLado(ADisp, ALado: Integer): Integer;
    procedure RegistrarMapaDispLado(ADisp, ALado, APos: Integer);
    function IniciarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      AArchivo: string; ALinea: Integer; AIncompletaInicio: Boolean;
      const AEvidencia: string): TVenta;
    procedure CerrarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer;
      ACorregido: Boolean = False);
    procedure ProcesarVectorB(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarTramaA(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarTramaN(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoPreset(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer; EsLitros: Boolean);
    procedure ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarFinVentaA4(ATs: TDateTime; const ATsStr, AResto,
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

{ TParserTeam }

function TParserTeam.NombreMarca: string;
begin
  Result := 'TEAM';
end;

procedure TParserTeam.IniciarAnalisis;
var
  I, J: Integer;
begin
  inherited IniciarAnalisis;
  FillChar(FPos, SizeOf(FPos), 0);
  FillChar(FMapaDispLado, SizeOf(FMapaDispLado), 0);
  for I := 1 to MAX_POS_TEAM do
    FPos[I].Estatus := -1;
  FMaxPosDetectada := 0;
  FUltimaPosA1 := 0;
  FUltimaPosN := 0;
  FUltDispA1 := 0;
  FUltLadoA1 := 0;
  FUltDispA9 := 0;
  FUltLadoA9 := 0;
  FUltDispA3 := 0;
  FUltLadoA3 := 0;
  FUltTsA3 := 0;
  FUltLineaA3 := '';
  FUltBinarioA3 := '';
  FContadorVentas := 0;
  for I := 1 to 32 do
    for J := 1 to 4 do
      FMapaDispLado[I, J] := 0;
end;

function TParserTeam.NombreEstadoTeam(AEstatus: Integer): string;
begin
  case AEstatus of
    0: Result := 'Sin Comunicacion (0)';
    1: Result := 'Disponible (1)';
    2: Result := 'Autorizado/Descolgado (2)';
    5: Result := 'Cargando (5)';
    7: Result := 'Fin de Venta (7)';
    8: Result := 'Detenido (8)';
    9: Result := 'Bloqueado (9)';
  else
    Result := 'Desconocido (' + IntToStr(AEstatus) + ')';
  end;
end;

function TParserTeam.ParseFloatInv(const S: string; ADefault: Double): Double;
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

function TParserTeam.ExtraerToken(const S: string; AIndice: Integer): string;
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

function TParserTeam.PosDesdeDispLado(ADisp, ALado: Integer): Integer;
begin
  if (ADisp in [1..32]) and (ALado in [1..4]) then
    Result := FMapaDispLado[ADisp, ALado]
  else
    Result := 0;
end;

procedure TParserTeam.RegistrarMapaDispLado(ADisp, ALado, APos: Integer);
begin
  if (ADisp in [1..32]) and (ALado in [1..4]) and (APos in [1..MAX_POS_TEAM]) then
    FMapaDispLado[ADisp, ALado] := APos;
end;

function TParserTeam.IniciarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, AArchivo: string; ALinea: Integer;
  AIncompletaInicio: Boolean; const AEvidencia: string): TVenta;
var
  V: TVenta;
  M: Integer;
begin
  Inc(FContadorVentas);
  V := TVenta.Create;
  V.Id := FContadorVentas;
  V.Posicion := APos;
  M := FPos[APos].Manguera;
  if not (M in [1..MAX_MANG_TEAM]) then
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

  // Si hubo un cambio 1 -> 2 justo antes (en los ultimos 60s), registrarlo
  if FPos[APos].TieneDescolgadoPrevio and
     ((ATs - FPos[APos].HoraDescolgado) * 86400 <= 60) then
  begin
    V.AgregarCambioEstado(FPos[APos].HoraDescolgado, FPos[APos].TsStrDescolgado,
      NombreEstadoTeam(1), NombreEstadoTeam(2),
      FPos[APos].EvidenciaDescolgado, FPos[APos].ArchivoDescolgado,
      FPos[APos].LineaDescolgado);
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoTeam(2), NombreEstadoTeam(5),
      AEvidencia, AArchivo, ALinea);
  end
  else if AIncompletaInicio then
    V.AgregarCambioEstado(ATs, ATsStr, 'En curso (previo)', NombreEstadoTeam(5),
      AEvidencia, AArchivo, ALinea)
  else
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoTeam(1), NombreEstadoTeam(5),
      AEvidencia, AArchivo, ALinea);

  FPos[APos].TieneDescolgadoPrevio := False;

  // Totalizador inicial conocido para esa manguera
  if FPos[APos].TieneUltTotal[M] then
  begin
    V.TotalInicial := FPos[APos].UltTotal[M];
    V.TieneTotalInicial := True;
  end;

  FPos[APos].VentaActiva := V;
  FPos[APos].EsperandoA1Final := False;
  FResultado.Ventas.Add(V);
  Result := V;
end;

procedure TParserTeam.CerrarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, ACierreTipo, AEvidencia, AArchivo: string;
  ALinea: Integer; ACorregido: Boolean);
var
  V: TVenta;
begin
  if not (APos in [1..MAX_POS_TEAM]) then
    Exit;
  V := FPos[APos].VentaActiva;
  if V = nil then
    Exit;

  V.HoraFin := ATs;
  V.TieneFin := (ATs > 0);
  V.CierreTipo := ACierreTipo;
  V.ArchivoFin := AArchivo;
  V.LineaFin := ALinea;
  if ACorregido then
    V.FinVentaCorregido := True;

  V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoTeam(7),
    'Cierre (' + ACierreTipo + ')', AEvidencia, AArchivo, ALinea);

  FPos[APos].UltimaVentaCerrada := V;
  FPos[APos].HoraUltimaVentaCerrada := ATs;
  FPos[APos].VentaActiva := nil;
  FPos[APos].EsperandoA1Final := False;
end;

procedure TParserTeam.ProcesarVectorB(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  NumPos, PosIdx, Mang, Est, EstAnt: Integer;
  V: TVenta;
begin
  // Formato: B00 + pares (PosActual, Estatus) por cada posicion
  if (Length(AResto) < 5) or (Copy(AResto, 1, 3) <> 'B00') then
    Exit;

  NumPos := (Length(AResto) - 3) div 2;
  if NumPos > MAX_POS_TEAM then
    NumPos := MAX_POS_TEAM;
  if NumPos > FMaxPosDetectada then
    FMaxPosDetectada := NumPos;

  for PosIdx := 1 to NumPos do
  begin
    Mang := Ord(AResto[3 + (PosIdx - 1) * 2 + 1]) - Ord('0');
    Est  := Ord(AResto[3 + (PosIdx - 1) * 2 + 2]) - Ord('0');
    if not (Mang in [0..9]) or not (Est in [0..9]) then
      Continue;

    EstAnt := FPos[PosIdx].Estatus;
    if Mang in [1..MAX_MANG_TEAM] then
      FPos[PosIdx].Manguera := Mang;

    // Primera observacion de la posicion en el log
    if EstAnt = -1 then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;
      if Est = 5 then
      begin
        V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, True,
          'Posicion ya despachando al inicio del log (' + AResto + ')');
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end;
      Continue;
    end;

    if Est <> EstAnt then
    begin
      FPos[PosIdx].Estatus := Est;
      FPos[PosIdx].HoraCambio := ATs;

      // Registrar perdida de comunicacion
      if Est = 0 then
      begin
        if FPos[PosIdx].VentaActiva <> nil then
        begin
          FPos[PosIdx].VentaActiva.HuboSinCom := True;
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoTeam(EstAnt), NombreEstadoTeam(0),
            AResto, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
        RegistrarIncidencia(ATs, ATsStr, PosIdx, 'Sin Comunicacion',
          siAdvertencia, 'Posicion paso a Sin Comunicacion (estatus 0)', AArchivo, ALinea);
      end
      // Transicion a Descolgado/Autorizado (2)
      else if (Est = 2) and (FPos[PosIdx].VentaActiva = nil) then
      begin
        FPos[PosIdx].TieneDescolgadoPrevio := True;
        FPos[PosIdx].HoraDescolgado := ATs;
        FPos[PosIdx].TsStrDescolgado := ATsStr;
        FPos[PosIdx].EvidenciaDescolgado := AResto;
        FPos[PosIdx].ArchivoDescolgado := AArchivo;
        FPos[PosIdx].LineaDescolgado := ALinea;
      end
      // Transicion a Cargando (5)
      else if Est = 5 then
      begin
        if FPos[PosIdx].VentaActiva = nil then
        begin
          V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, False, AResto);
          V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end
        else
        begin
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoTeam(EstAnt), NombreEstadoTeam(5),
            AResto, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
      end
      // Cambio de estado durante venta activa (p.ej. 5 -> 1, 5 -> 7, 5 -> 8, 5 -> 9)
      else if FPos[PosIdx].VentaActiva <> nil then
      begin
        FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoTeam(EstAnt), NombreEstadoTeam(Est),
          AResto, AArchivo, ALinea);
        FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        if (Est in [1, 7]) and (not FPos[PosIdx].EsperandoA1Final) then
          FPos[PosIdx].HoraFinPendiente := ATs;
      end;
    end
    else
    begin
      // Si la venta salio de estatus 5 a 1 sin "TEAM: venta finalizada" y ya pasaron > 4s, cerrar
      if (FPos[PosIdx].VentaActiva <> nil) and (Est = 1) and
         (not FPos[PosIdx].EsperandoA1Final) and (FPos[PosIdx].HoraFinPendiente > 0) and
         ((ATs - FPos[PosIdx].HoraFinPendiente) * 86400 > 4) then
      begin
        CerrarVenta(PosIdx, FPos[PosIdx].HoraFinPendiente, ATsStr,
          'Cambio Estado', 'Regreso a Disponible sin A1 final explicito',
          AArchivo, ALinea, False);
      end;
    end;
  end;
end;

procedure TParserTeam.ProcesarTramaA(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum: Integer;
  Vol, Imp, Prec: Double;
  V: TVenta;
begin
  // Formato: A + Pos(2) + '0' + Vol(8, /1000) + Imp(8, /100) + Precio(4, /100) = 24 chars
  if Length(AResto) < 24 then
    Exit;
  PosNum := StrToIntDef(Copy(AResto, 2, 2), 0);
  if not (PosNum in [1..MAX_POS_TEAM]) then
    Exit;

  FUltimaPosA1 := PosNum;
  if (FUltDispA1 > 0) and (FUltLadoA1 > 0) then
    RegistrarMapaDispLado(FUltDispA1, FUltLadoA1, PosNum);

  Vol  := StrToIntDef(Copy(AResto, 5, 8), 0) / 1000.0;
  Imp  := StrToIntDef(Copy(AResto, 13, 8), 0) / 100.0;
  Prec := StrToIntDef(Copy(AResto, 21, 4), 0) / 100.0;

  V := FPos[PosNum].VentaActiva;
  // Si no habia venta activa pero llego A1 con despacho mientras esta cargando
  if (V = nil) and (FPos[PosNum].Estatus = 5) and ((Vol > 0) or (Imp > 0)) then
    V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True, 'Lectura A1 con venta en curso');

  if V <> nil then
  begin
    // Solo grabar en tramas si cambio el valor o es la primera/final lectura
    if (Abs(Vol - V.VolDisplay) > 0.0004) or (Abs(Imp - V.Importe) > 0.004) or
       (V.VolDisplay = 0) or FPos[PosNum].EsperandoA1Final then
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);

    if (Vol > 0) or (Imp > 0) or (V.VolDisplay = 0) then
    begin
      if (not FPos[PosNum].EsperandoA1Final) or (Imp >= V.Importe) then
      begin
        V.VolDisplay := Vol;
        V.Importe := Imp;
        if Prec > 0 then
          V.Precio := Prec;
      end;
    end;
    if (FPos[PosNum].Manguera in [1..MAX_MANG_TEAM]) then
      V.Manguera := FPos[PosNum].Manguera;
  end;
end;

procedure TParserTeam.ProcesarTramaN(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Mang: Integer;
  TotVal: Double;
  V: TVenta;
begin
  // Formato: N + Pos(2) + Mang(1) + Total(12) = 16 chars
  if Length(AResto) < 16 then
    Exit;
  PosNum := StrToIntDef(Copy(AResto, 2, 2), 0);
  Mang   := StrToIntDef(Copy(AResto, 4, 1), 1);
  if not (PosNum in [1..MAX_POS_TEAM]) or not (Mang in [1..MAX_MANG_TEAM]) then
    Exit;

  FUltimaPosN := PosNum;
  if (FUltDispA9 > 0) and (FUltLadoA9 > 0) then
    RegistrarMapaDispLado(FUltDispA9, FUltLadoA9, PosNum);

  TotVal := ParseFloatInv(Copy(AResto, 5, 12), 0) / 1000.0;

  // Asociar a la ultima venta cerrada recientemente en esa posicion y manguera
  V := FPos[PosNum].UltimaVentaCerrada;
  if (V <> nil) and ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 30) then
  begin
    V.AgregarComando(ATs, ATsStr, 'Totalizador A9',
      Format('M%d = %.3f L (%s)', [Mang, TotVal, AResto]), AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    if (Mang = V.Manguera) and (not V.TieneTotalFinal) then
    begin
      V.TotalFinal := TotVal;
      V.TieneTotalFinal := True;
      if (not V.TieneTotalInicial) and FPos[PosNum].TieneUltTotal[Mang] then
      begin
        V.TotalInicial := FPos[PosNum].UltTotal[Mang];
        V.TieneTotalInicial := True;
      end;
    end;
  end;

  FPos[PosNum].UltTotal[Mang] := TotVal;
  FPos[PosNum].TieneUltTotal[Mang] := True;
end;

procedure TParserTeam.ProcesarComandoPreset(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer; EsLitros: Boolean);
var
  PosNum: Integer;
  Cant: Double;
begin
  // OCC <pos> <importe> <comb> ...  o  OCL <pos> <litros> <comb> ...
  // Ignorar la linea que ya trae "Respuesta:" para no duplicar, salvo error
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_TEAM]) then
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
  else
  begin
    FPos[PosNum].PresetTipo := tvPresetImporte;
    FPos[PosNum].PresetValor := Cant;
    FPos[PosNum].PresetTexto := Format('$%.2f', [Cant]);
  end;
end;

procedure TParserTeam.ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, PResp: Integer;
  Resp: string;
  V: TVenta;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_TEAM]) then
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
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;
end;

procedure TParserTeam.ProcesarFinVentaA4(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PPos, PVol, PImp, PosNum: Integer;
  SVal: string;
  Vol, Imp: Double;
  V: TVenta;
begin
  // "TEAM A4: venta finalizada en posicion X Vol=12.345 Imp=296.28"
  PPos := Pos('posicion ', AResto);
  PVol := Pos('Vol=', AResto);
  PImp := Pos('Imp=', AResto);
  if (PPos = 0) or (PVol = 0) or (PImp = 0) then
    Exit;

  SVal := Trim(Copy(AResto, PPos + 9, PVol - (PPos + 9)));
  PosNum := StrToIntDef(SVal, 0);
  if not (PosNum in [1..MAX_POS_TEAM]) then
    Exit;

  Vol := ParseFloatInv(Trim(Copy(AResto, PVol + 4, PImp - (PVol + 4))), 0);
  Imp := ParseFloatInv(Trim(Copy(AResto, PImp + 4, MaxInt)), 0);

  V := FPos[PosNum].VentaActiva;
  if V = nil then
    V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True, AResto);

  V.VolDisplay := Vol;
  V.Importe := Imp;
  if (Vol > 0) and (Imp > 0) and (V.Precio = 0) then
    V.Precio := RoundTo(Imp / Vol, -2);
  V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  CerrarVenta(PosNum, ATs, ATsStr, 'A4', AResto, AArchivo, ALinea, False);
end;

procedure TParserTeam.ProcesarLinea(const AArchivo: string;
  ANumLinea: Integer; ATimestamp: TDateTime; const ATsStr, AResto,
  ALineaCompleta: string);
var
  PosNum, Disp, Lado, P, I: Integer;
  VolTot: Double;
  V: TVenta;
begin
  if AResto = '' then
    Exit;

  // 1. Vector consolidado de estados B00...
  if (Length(AResto) >= 5) and (AResto[1] = 'B') and (AResto[2] = '0') and (AResto[3] = '0') then
  begin
    ProcesarVectorB(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 2. Trama decodificada A<pos>... (display de venta)
  if (Length(AResto) >= 24) and (AResto[1] = 'A') and (AResto[2] in ['0'..'9']) and (AResto[3] in ['0'..'9']) then
  begin
    ProcesarTramaA(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 3. Trama decodificada N<pos><mang><total12>
  if (Length(AResto) >= 16) and (AResto[1] = 'N') and (AResto[2] in ['0'..'9']) and (AResto[3] in ['0'..'9']) then
  begin
    ProcesarTramaN(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 4. Respuestas seriales crudas R ...
  if (Length(AResto) >= 4) and (AResto[1] = 'R') and (AResto[2] = ' ') then
  begin
    if Copy(AResto, 1, 10) = 'R Binario:' then
    begin
      FUltBinarioA3 := Trim(Copy(AResto, 11, MaxInt));
      Exit;
    end;

    // Detectar Error Checksum o Error 66 66
    if Pos('Error Checksum', AResto) > 0 then
    begin
      Disp := StrToIntDef(ExtraerToken(AResto, 3), 0);
      Lado := StrToIntDef(ExtraerToken(AResto, 6), 0);
      PosNum := PosDesdeDispLado(Disp, Lado);
      RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Checksum',
        siAdvertencia, AResto, AArchivo, ANumLinea);
      if (PosNum in [1..MAX_POS_TEAM]) and (FPos[PosNum].VentaActiva <> nil) then
      begin
        FPos[PosNum].VentaActiva.HuboChecksum := True;
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
      Exit;
    end;

    if Pos('Error 66 66', AResto) > 0 then
    begin
      Disp := StrToIntDef(ExtraerToken(AResto, 3), 0);
      PosNum := PosDesdeDispLado(Disp, 1);
      RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Rechazo 66 66',
        siError, AResto, AArchivo, ANumLinea);
      Exit;
    end;

    // Guardar ultimo disp/lado de R A1 / R A9 / R A3 para mapeo
    if Copy(AResto, 3, 2) = 'A1' then
    begin
      FUltDispA1 := StrToIntDef(ExtraerToken(AResto, 3), 0);
      FUltLadoA1 := StrToIntDef(ExtraerToken(AResto, 6), 0);
    end
    else if Copy(AResto, 3, 2) = 'A9' then
    begin
      FUltDispA9 := StrToIntDef(ExtraerToken(AResto, 3), 0);
      FUltLadoA9 := StrToIntDef(ExtraerToken(AResto, 6), 0);
    end
    else if Copy(AResto, 3, 2) = 'A3' then
    begin
      FUltDispA3 := StrToIntDef(ExtraerToken(AResto, 3), 0);
      FUltLadoA3 := StrToIntDef(ExtraerToken(AResto, 6), 0);
      FUltTsA3 := ATimestamp;
      FUltLineaA3 := AResto;
    end;
    Exit;
  end;

  // 5. Envios seriales E ... (capturar A5 preset por si no hubo OCC/OCL)
  if (Length(AResto) >= 4) and (AResto[1] = 'E') and (AResto[2] = ' ') then
  begin
    if Copy(AResto, 3, 2) = 'A5' then
    begin
      Disp := StrToIntDef(ExtraerToken(AResto, 3), 0);
      Lado := StrToIntDef(ExtraerToken(AResto, 6), 0);
      PosNum := PosDesdeDispLado(Disp, Lado);
      if (PosNum in [1..MAX_POS_TEAM]) and (not FPos[PosNum].PresetPendiente) then
      begin
        FPos[PosNum].PresetPendiente := True;
        FPos[PosNum].PresetTs := ATimestamp;
        FPos[PosNum].PresetTsStr := ATsStr;
        FPos[PosNum].PresetArchivo := AArchivo;
        FPos[PosNum].PresetLinea := ANumLinea;
        FPos[PosNum].PresetDetalle := AResto;
        if ExtraerToken(AResto, 7) = '09' then
        begin
          FPos[PosNum].PresetTipo := tvPresetLitros;
          FPos[PosNum].PresetTexto := 'Preset L (A5)';
        end
        else
        begin
          FPos[PosNum].PresetTipo := tvPresetImporte;
          FPos[PosNum].PresetTexto := 'Preset $ (A5)';
        end;
      end;
    end;
    Exit;
  end;

  // 6. Eventos de fin de venta TEAM
  if Copy(AResto, 1, 56) = 'TEAM: venta finalizada, se programa A1 final en posicion' then
  begin
    PosNum := StrToIntDef(Trim(Copy(AResto, 57, MaxInt)), 0);
    if PosNum in [1..MAX_POS_TEAM] then
    begin
      if (FUltDispA3 > 0) and (FUltLadoA3 > 0) then
        RegistrarMapaDispLado(FUltDispA3, FUltLadoA3, PosNum);
      V := FPos[PosNum].VentaActiva;
      if V = nil then
        V := IniciarVenta(PosNum, ATimestamp, ATsStr, AArchivo, ANumLinea, True, AResto);
      FPos[PosNum].EsperandoA1Final := True;
      V.AgregarCambioEstado(ATimestamp, ATsStr, NombreEstadoTeam(5),
        NombreEstadoTeam(7), AResto, AArchivo, ANumLinea);
      V.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if (AResto = 'FIN DE VENTA CON A1 FINAL') or (AResto = 'FIN DE VENTA CORREGIDO') then
  begin
    PosNum := FUltimaPosA1;
    if not (PosNum in [1..MAX_POS_TEAM]) or (FPos[PosNum].VentaActiva = nil) then
    begin
      PosNum := 0;
      for I := 1 to FMaxPosDetectada do
        if (FPos[I].VentaActiva <> nil) and FPos[I].EsperandoA1Final then
        begin
          PosNum := I;
          Break;
        end;
    end;
    if PosNum in [1..MAX_POS_TEAM] then
    begin
      if FPos[PosNum].VentaActiva <> nil then
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      if AResto = 'FIN DE VENTA CORREGIDO' then
      begin
        CerrarVenta(PosNum, ATimestamp, ATsStr, 'A1 Corregido',
          AResto, AArchivo, ANumLinea, True);
        RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Fin Venta Corregido',
          siAdvertencia, 'El display final trajo un importe menor al ultimo despacho; se conservo la lectura previa.',
          AArchivo, ANumLinea);
      end
      else
        CerrarVenta(PosNum, ATimestamp, ATsStr, 'A1 Final',
          AResto, AArchivo, ANumLinea, False);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 31) = 'VOLUMEN FINAL POR TOTALIZADOR: ' then
  begin
    VolTot := ParseFloatInv(Copy(AResto, 32, MaxInt), 0);
    PosNum := FUltimaPosN;
    if (PosNum in [1..MAX_POS_TEAM]) and (FPos[PosNum].UltimaVentaCerrada <> nil) then
    begin
      V := FPos[PosNum].UltimaVentaCerrada;
      V.VolTotalizador := VolTot;
      V.TieneVolTotalizador := True;
      V.AgregarComando(ATimestamp, ATsStr, 'Vol. Totalizador',
        AResto, AArchivo, ANumLinea);
      V.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 25) = 'TEAM A4: venta finalizada' then
  begin
    ProcesarFinVentaA4(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 7. Comandos OpenGas: OCC, OCL, TOTAL, FINV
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
    PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
    if (PosNum in [1..MAX_POS_TEAM]) and (FPos[PosNum].UltimaVentaCerrada <> nil) and
       ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
    begin
      FPos[PosNum].UltimaVentaCerrada.AgregarComando(ATimestamp, ATsStr,
        'FINV', AResto, AArchivo, ANumLinea);
      FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  // 8. Incidencias globales: Reset, sin posicion configurada, Preset no enviado, Errores
  if AResto = 'Reset' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reset', siAdvertencia,
      'Reinicio de espera/comunicacion en puerto serial (Reset)', AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 14) = 'Respuesta TEAM' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Sin Posicion Configurada',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 17) = 'Preset no enviado' then
  begin
    P := Pos('Pos: ', AResto);
    PosNum := 0;
    if P > 0 then
      PosNum := StrToIntDef(ExtraerToken(Copy(AResto, P + 5, 10), 1), 0);
    if PosNum in [1..MAX_POS_TEAM] then
      FPos[PosNum].PresetPendiente := False;
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Preset Rechazado',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (Copy(AResto, 1, 6) = 'Error ') or (Copy(AResto, 1, 10) = 'Excepcion ') then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Error Driver',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;
end;

procedure TParserTeam.FinalizarAnalisis;
var
  I: Integer;
  V: TVenta;
begin
  inherited FinalizarAnalisis;
  for I := 1 to MAX_POS_TEAM do
  begin
    V := FPos[I].VentaActiva;
    if V <> nil then
    begin
      V.IncompletaFin := True;
      V.CierreTipo := 'En curso al final del log';
      V.AgregarCambioEstado(FResultado.FechaMax, '', NombreEstadoTeam(FPos[I].Estatus),
        'Fin de log (venta abierta)', 'La venta no habia cerrado al terminar los archivos',
        V.ArchivoInicio, V.LineaInicio);
      FPos[I].VentaActiva := nil;
    end;
  end;
end;

end.
