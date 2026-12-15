unit UParserWayne;

interface

uses
  SysUtils, Classes, UVentaModelo, UParserBase;

const
  MAX_POS_WAYNE = 64;
  MAX_MANG_WAYNE = 4;

type
  TEstadoPosWayne = record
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
    UltTotal: array[1..MAX_MANG_WAYNE] of Double;
    TieneUltTotal: array[1..MAX_MANG_WAYNE] of Boolean;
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
    HuboBrechaEnVenta: Boolean;
    HoraFinPendiente: TDateTime;
    UltimaVentaCerrada: TVenta;
    HoraUltimaVentaCerrada: TDateTime;
  end;

  TParserWayne = class(TParserBase)
  private
    FPos: array[1..MAX_POS_WAYNE] of TEstadoPosWayne;
    FMaxPosDetectada: Integer;
    FUltimaPosA: Integer;
    FUltimaPosCmd: Integer;
    FContadorVentas: Integer;
    function NombreEstadoWayne(AEstatus: Integer): string;
    function ParseFloatInv(const S: string; ADefault: Double = 0): Double;
    function ExtraerToken(const S: string; AIndice: Integer): string;
    function ExtraerTramaSTX(const AResto: string;
      out APayload, ABccPart: string): Boolean;
    function ValidarBCC(const APayload, ABccPart: string): Boolean;
    function IniciarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      AArchivo: string; ALinea: Integer; AIncompletaInicio: Boolean;
      const AEvidencia: string): TVenta;
    procedure DescartarVentaVacia(APos: Integer);
    procedure CerrarVenta(APos: Integer; ATs: TDateTime; const ATsStr,
      ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
    procedure ProcesarVectorB(ATs: TDateTime; const ATsStr, APayload, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarTramaA(ATs: TDateTime; const ATsStr, APayload, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarTramaC(ATs: TDateTime; const ATsStr, APayload, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarEnvioSerial(ATs: TDateTime; const ATsStr, APayload, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoPreset(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer; EsLitros: Boolean);
    procedure ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarFinvOpenGas(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoVenta(ATs: TDateTime; const ATsStr, ATipo, AResto,
      AArchivo: string; ALinea: Integer);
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

{ TParserWayne }

function TParserWayne.NombreMarca: string;
begin
  Result := 'WAYNE';
end;

procedure TParserWayne.IniciarAnalisis;
var
  I, J: Integer;
begin
  inherited IniciarAnalisis;
  for I := 1 to MAX_POS_WAYNE do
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
    for J := 1 to MAX_MANG_WAYNE do
    begin
      FPos[I].UltTotal[J] := 0;
      FPos[I].TieneUltTotal[J] := False;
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
    FPos[I].EsperandoAFinal := False;
    FPos[I].HuboBrechaEnVenta := False;
    FPos[I].HoraFinPendiente := 0;
    FPos[I].UltimaVentaCerrada := nil;
    FPos[I].HoraUltimaVentaCerrada := 0;
  end;
  FMaxPosDetectada := 0;
  FUltimaPosA := 0;
  FUltimaPosCmd := 0;
  FContadorVentas := 0;
end;

function TParserWayne.NombreEstadoWayne(AEstatus: Integer): string;
begin
  case AEstatus of
    0: Result := 'Sin Comunicacion (0)';
    1: Result := 'Disponible (1)';
    2: Result := 'Cargando (2)';
    3: Result := 'Fin de Venta (3)';
    5: Result := 'Llamando (5)';
    8: Result := 'Detenido (8)';
    9: Result := 'Autorizado (9)';
  else
    Result := 'Desconocido (' + IntToStr(AEstatus) + ')';
  end;
end;

function TParserWayne.ParseFloatInv(const S: string; ADefault: Double): Double;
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

function TParserWayne.ExtraerToken(const S: string; AIndice: Integer): string;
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

function TParserWayne.ExtraerTramaSTX(const AResto: string;
  out APayload, ABccPart: string): Boolean;
var
  PStx, PEtx: Integer;
begin
  Result := False;
  APayload := '';
  ABccPart := '';
  PStx := Pos('<STX>', AResto);
  if PStx = 0 then
    Exit;
  PEtx := Pos('<ETX>', AResto);
  if PEtx <= PStx + 4 then
    Exit;
  APayload := Copy(AResto, PStx + 5, PEtx - (PStx + 5));
  ABccPart := Copy(AResto, PEtx + 5, MaxInt);
  Result := (APayload <> '');
end;

function TParserWayne.ValidarBCC(const APayload, ABccPart: string): Boolean;
var
  I: Integer;
  X, ActualBcc: Byte;
  HasActual: Boolean;
begin
  Result := True;
  if (APayload = '') or (ABccPart = '') or (Pos('<', APayload) > 0) then
    Exit;

  // BCC = XOR de todos los bytes del payload y del ETX (#3)
  X := Ord(APayload[1]);
  for I := 2 to Length(APayload) do
    X := X xor Ord(APayload[I]);
  X := X xor 3;

  // Omitir validacion si el BCC esperado puede perderse al leer lineas de texto
  if X in [0, 10, 13, 26] then
    Exit;

  HasActual := False;
  ActualBcc := 0;
  if ABccPart = '<SOH>' then begin ActualBcc := 1; HasActual := True; end
  else if ABccPart = '<STX>' then begin ActualBcc := 2; HasActual := True; end
  else if ABccPart = '<ETX>' then begin ActualBcc := 3; HasActual := True; end
  else if ABccPart = '<ACK>' then begin ActualBcc := 6; HasActual := True; end
  else if ABccPart = '<NAK>' then begin ActualBcc := 21; HasActual := True; end
  else if ABccPart = '<ETB>' then begin ActualBcc := 23; HasActual := True; end
  else if Length(ABccPart) = 1 then
  begin
    ActualBcc := Ord(ABccPart[1]);
    HasActual := True;
  end;

  if HasActual then
    Result := (ActualBcc = X);
end;

function TParserWayne.IniciarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, AArchivo: string; ALinea: Integer;
  AIncompletaInicio: Boolean; const AEvidencia: string): TVenta;
var
  V: TVenta;
  M: Integer;
  TieneLlam, TieneAut: Boolean;
  EstPrevio: string;
begin
  Inc(FContadorVentas);
  V := TVenta.Create;
  V.Id := FContadorVentas;
  V.Posicion := APos;
  M := FPos[APos].Manguera;
  if not (M in [1..MAX_MANG_WAYNE]) then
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
    // Combustible solo si vino explicito en el comando OCC/OCL
    if FPos[APos].PresetComb > 0 then
      V.Combustible := FPos[APos].PresetComb;
    V.AgregarComando(FPos[APos].PresetTs, FPos[APos].PresetTsStr,
      V.TipoVentaTexto, FPos[APos].PresetDetalle,
      FPos[APos].PresetArchivo, FPos[APos].PresetLinea);
    FPos[APos].PresetPendiente := False;
    FPos[APos].PresetValor := 0;
    FPos[APos].PresetComb := 0;
  end
  else
  begin
    FPos[APos].PresetPendiente := False;
    FPos[APos].PresetValor := 0;
    FPos[APos].PresetComb := 0;
    V.TipoVenta := tvDirecta;
    V.PresetTexto := '-';
  end;

  // Registrar transiciones previas recientes (Llamando 5 y/o Autorizado 9)
  TieneLlam := FPos[APos].TieneLlamandoPrevio and
    ((ATs = 0) or ((ATs - FPos[APos].HoraLlamando) * 86400 <= 120));
  TieneAut := FPos[APos].TieneAutorizadoPrevio and
    ((ATs = 0) or ((ATs - FPos[APos].HoraAutorizado) * 86400 <= 300));

  if AIncompletaInicio then
  begin
    V.AgregarCambioEstado(ATs, ATsStr, 'En curso (previo)', NombreEstadoWayne(2),
      AEvidencia, AArchivo, ALinea);
  end
  else if TieneLlam and TieneAut then
  begin
    if FPos[APos].HoraLlamando <= FPos[APos].HoraAutorizado then
    begin
      V.AgregarCambioEstado(FPos[APos].HoraLlamando, FPos[APos].TsStrLlamando,
        NombreEstadoWayne(1), NombreEstadoWayne(5),
        FPos[APos].EvidenciaLlamando, FPos[APos].ArchivoLlamando,
        FPos[APos].LineaLlamando);
      V.AgregarCambioEstado(FPos[APos].HoraAutorizado, FPos[APos].TsStrAutorizado,
        NombreEstadoWayne(5), NombreEstadoWayne(9),
        FPos[APos].EvidenciaAutorizado, FPos[APos].ArchivoAutorizado,
        FPos[APos].LineaAutorizado);
      EstPrevio := NombreEstadoWayne(9);
    end
    else
    begin
      V.AgregarCambioEstado(FPos[APos].HoraAutorizado, FPos[APos].TsStrAutorizado,
        NombreEstadoWayne(1), NombreEstadoWayne(9),
        FPos[APos].EvidenciaAutorizado, FPos[APos].ArchivoAutorizado,
        FPos[APos].LineaAutorizado);
      V.AgregarCambioEstado(FPos[APos].HoraLlamando, FPos[APos].TsStrLlamando,
        NombreEstadoWayne(9), NombreEstadoWayne(5),
        FPos[APos].EvidenciaLlamando, FPos[APos].ArchivoLlamando,
        FPos[APos].LineaLlamando);
      EstPrevio := NombreEstadoWayne(5);
    end;
    V.AgregarCambioEstado(ATs, ATsStr, EstPrevio, NombreEstadoWayne(2),
      AEvidencia, AArchivo, ALinea);
  end
  else if TieneLlam then
  begin
    V.AgregarCambioEstado(FPos[APos].HoraLlamando, FPos[APos].TsStrLlamando,
      NombreEstadoWayne(1), NombreEstadoWayne(5),
      FPos[APos].EvidenciaLlamando, FPos[APos].ArchivoLlamando,
      FPos[APos].LineaLlamando);
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoWayne(5), NombreEstadoWayne(2),
      AEvidencia, AArchivo, ALinea);
  end
  else if TieneAut then
  begin
    V.AgregarCambioEstado(FPos[APos].HoraAutorizado, FPos[APos].TsStrAutorizado,
      NombreEstadoWayne(1), NombreEstadoWayne(9),
      FPos[APos].EvidenciaAutorizado, FPos[APos].ArchivoAutorizado,
      FPos[APos].LineaAutorizado);
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoWayne(9), NombreEstadoWayne(2),
      AEvidencia, AArchivo, ALinea);
  end
  else
  begin
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoWayne(1), NombreEstadoWayne(2),
      AEvidencia, AArchivo, ALinea);
  end;

  FPos[APos].TieneLlamandoPrevio := False;
  FPos[APos].TieneAutorizadoPrevio := False;

  // Totalizador inicial conocido para esa manguera
  if FPos[APos].TieneUltTotal[M] then
  begin
    V.TotalInicial := FPos[APos].UltTotal[M];
    V.TieneTotalInicial := True;
  end;

  FPos[APos].VentaActiva := V;
  FPos[APos].EsperandoAFinal := False;
  FPos[APos].HuboBrechaEnVenta := False;
  FPos[APos].HoraFinPendiente := 0;
  FResultado.Ventas.Add(V);
  Result := V;
end;

procedure TParserWayne.DescartarVentaVacia(APos: Integer);
var
  V: TVenta;
begin
  if not (APos in [1..MAX_POS_WAYNE]) then
    Exit;
  V := FPos[APos].VentaActiva;
  if V = nil then
    Exit;
  FPos[APos].VentaActiva := nil;
  FPos[APos].EsperandoAFinal := False;
  FPos[APos].HuboBrechaEnVenta := False;
  FPos[APos].HoraFinPendiente := 0;
  FResultado.Ventas.Remove(V);
end;

procedure TParserWayne.AlDetectarBrecha(ATsAnterior, ATsNuevo: TDateTime;
  const AArchivoNuevo: string; ALinea: Integer);
var
  I, J: Integer;
  BrechaSeg: Double;
  V: TVenta;
begin
  inherited AlDetectarBrecha(ATsAnterior, ATsNuevo, AArchivoNuevo, ALinea);
  BrechaSeg := (ATsNuevo - ATsAnterior) * 86400.0;
  for I := 1 to MAX_POS_WAYNE do
  begin
    // Invalidar totalizadores previos tras hueco en los logs
    for J := 1 to MAX_MANG_WAYNE do
      FPos[I].TieneUltTotal[J] := False;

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
      FPos[I].EsperandoAFinal := False;
      FPos[I].HuboBrechaEnVenta := False;
      FPos[I].HoraFinPendiente := 0;
      FPos[I].TieneLlamandoPrevio := False;
      FPos[I].TieneAutorizadoPrevio := False;
    end
    else if FPos[I].VentaActiva <> nil then
      FPos[I].HuboBrechaEnVenta := True;
  end;
end;

procedure TParserWayne.CerrarVenta(APos: Integer; ATs: TDateTime;
  const ATsStr, ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
var
  V: TVenta;
  EstOrigen: Integer;
begin
  if not (APos in [1..MAX_POS_WAYNE]) then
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

  EstOrigen := FPos[APos].Estatus;
  if not (EstOrigen in [0, 1, 2, 3, 5, 8, 9]) then
    EstOrigen := 3;

  V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoWayne(EstOrigen),
    'Cierre (' + ACierreTipo + ')', AEvidencia, AArchivo, ALinea);

  if (ACierreTipo = 'Cambio Estado') and (V.Manguera in [1..MAX_MANG_WAYNE]) then
    FPos[APos].TieneUltTotal[V.Manguera] := False;

  FPos[APos].UltimaVentaCerrada := V;
  FPos[APos].HoraUltimaVentaCerrada := ATs;
  FPos[APos].VentaActiva := nil;
  FPos[APos].EsperandoAFinal := False;
  FPos[APos].HuboBrechaEnVenta := False;
  FPos[APos].HoraFinPendiente := 0;
end;

procedure TParserWayne.ProcesarVectorB(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  Estados: string;
  NumPos, PosIdx, Est, EstAnt: Integer;
  V: TVenta;
begin
  // Formato WAYNE: B + 2 chars cabecera + 1 digito de estatus por posicion
  if Length(APayload) < 4 then
    Exit;

  Estados := Copy(APayload, 4, Length(APayload) - 3);
  NumPos := Length(Estados);
  if NumPos > MAX_POS_WAYNE then
    NumPos := MAX_POS_WAYNE;
  if NumPos > FMaxPosDetectada then
    FMaxPosDetectada := NumPos;

  for PosIdx := 1 to NumPos do
  begin
    if not (Estados[PosIdx] in ['0'..'9']) then
      Continue;
    Est := Ord(Estados[PosIdx]) - Ord('0');
    // En UIGASWAYNE estado 7 se trata como inactivo/sin comunicacion (0)
    if Est = 7 then
      Est := 0;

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
            NombreEstadoWayne(EstAnt), NombreEstadoWayne(0),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
        RegistrarIncidencia(ATs, ATsStr, PosIdx, 'Sin Comunicacion',
          siAdvertencia, 'Posicion paso a Sin Comunicacion (estatus 0)', AArchivo, ALinea);
      end
      // Llamando / Descolgado (5)
      else if Est = 5 then
      begin
        if (FPos[PosIdx].VentaActiva <> nil) and FPos[PosIdx].EsperandoAFinal then
          CerrarVenta(PosIdx, ATs, ATsStr, 'Cambio Estado',
            'Nueva llamada (5) antes de lectura A final', AArchivo, ALinea);

        if FPos[PosIdx].VentaActiva = nil then
        begin
          FPos[PosIdx].TieneLlamandoPrevio := True;
          FPos[PosIdx].HoraLlamando := ATs;
          FPos[PosIdx].TsStrLlamando := ATsStr;
          FPos[PosIdx].EvidenciaLlamando := APayload;
          FPos[PosIdx].ArchivoLlamando := AArchivo;
          FPos[PosIdx].LineaLlamando := ALinea;
        end
        else
        begin
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoWayne(EstAnt), NombreEstadoWayne(5),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
      end
      // Autorizado (9)
      else if Est = 9 then
      begin
        if (FPos[PosIdx].VentaActiva <> nil) and FPos[PosIdx].EsperandoAFinal then
          CerrarVenta(PosIdx, ATs, ATsStr, 'Cambio Estado',
            'Nueva autorizacion (9) antes de lectura A final', AArchivo, ALinea);

        if FPos[PosIdx].VentaActiva = nil then
        begin
          FPos[PosIdx].TieneAutorizadoPrevio := True;
          FPos[PosIdx].HoraAutorizado := ATs;
          FPos[PosIdx].TsStrAutorizado := ATsStr;
          FPos[PosIdx].EvidenciaAutorizado := APayload;
          FPos[PosIdx].ArchivoAutorizado := AArchivo;
          FPos[PosIdx].LineaAutorizado := ALinea;
        end
        else
        begin
          // En UIGASWAYNE paso 2 -> 9 detiene el despacho con E<pos>
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoWayne(EstAnt), NombreEstadoWayne(9),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
      end
      // Cargando / Despachando (2)
      else if Est = 2 then
      begin
        if (FPos[PosIdx].VentaActiva <> nil) and FPos[PosIdx].EsperandoAFinal then
          CerrarVenta(PosIdx, ATs, ATsStr, 'Cambio Estado',
            'Nuevo despacho iniciado antes de lectura A final', AArchivo, ALinea);

        if FPos[PosIdx].VentaActiva = nil then
        begin
          V := IniciarVenta(PosIdx, ATs, ATsStr, AArchivo, ALinea, False, APayload);
          V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end
        else
        begin
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoWayne(EstAnt), NombreEstadoWayne(2),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
      end
      // Fin de Venta (3)
      else if Est = 3 then
      begin
        if FPos[PosIdx].VentaActiva <> nil then
        begin
          FPos[PosIdx].EsperandoAFinal := True;
          FPos[PosIdx].HoraFinPendiente := ATs;
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoWayne(EstAnt), NombreEstadoWayne(3),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
        end;
      end
      // Disponible (1)
      else if Est = 1 then
      begin
        if FPos[PosIdx].VentaActiva <> nil then
        begin
          FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
            NombreEstadoWayne(EstAnt), NombreEstadoWayne(1),
            APayload, AArchivo, ALinea);
          FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
          if EstAnt = 3 then
            CerrarVenta(PosIdx, ATs, ATsStr, 'Fin de Venta (3->1)',
              APayload, AArchivo, ALinea)
          else
          begin
            // Esperar posible trama A final al regresar a Disponible desde otro estado
            FPos[PosIdx].EsperandoAFinal := True;
            FPos[PosIdx].HoraFinPendiente := ATs;
          end;
        end
        else
        begin
          FPos[PosIdx].TieneLlamandoPrevio := False;
          FPos[PosIdx].TieneAutorizadoPrevio := False;
        end;
      end
      // Detenido (8) u otro estado durante venta activa
      else if FPos[PosIdx].VentaActiva <> nil then
      begin
        FPos[PosIdx].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoWayne(EstAnt), NombreEstadoWayne(Est),
          APayload, AArchivo, ALinea);
        FPos[PosIdx].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end;
    end
    else
    begin
      // Si quedo esperando lectura A final en estado 1 o 3 por mas de 5s, cerrar la venta
      if (FPos[PosIdx].VentaActiva <> nil) and FPos[PosIdx].EsperandoAFinal and
         (Est in [1, 3]) and (FPos[PosIdx].HoraFinPendiente > 0) and
         ((ATs - FPos[PosIdx].HoraFinPendiente) * 86400 > 5) then
      begin
        if Est = 3 then
          CerrarVenta(PosIdx, FPos[PosIdx].HoraFinPendiente, ATsStr,
            'Fin de Venta (3)', 'Cierre por estatus 3 sin lectura A final',
            AArchivo, ALinea)
        else
          CerrarVenta(PosIdx, FPos[PosIdx].HoraFinPendiente, ATsStr,
            'Cambio Estado', 'Regreso a Disponible sin lectura A final',
            AArchivo, ALinea);
      end;
    end;
  end;
end;

procedure TParserWayne.ProcesarTramaA(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Mang, I: Integer;
  Vol, ImpRaw, Imp, Imp2, Imp4, Prec, EstImp: Double;
  SPre: string;
  V: TVenta;
begin
  // Formato WAYNE: A + Pos(2) + Mang(1) + Flag(1) + Vol(8,/1000) + Imp(8) + Precio(5 o 6,/1000)
  if Length(APayload) < 26 then
    Exit;

  PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
  if not (PosNum in [1..MAX_POS_WAYNE]) then
    Exit;

  FUltimaPosA := PosNum;
  if PosNum > FMaxPosDetectada then
    FMaxPosDetectada := PosNum;

  Mang := StrToIntDef(Copy(APayload, 4, 1), 0);
  if Mang in [1..MAX_MANG_WAYNE] then
    FPos[PosNum].Manguera := Mang;

  Vol := ParseFloatInv(Copy(APayload, 6, 8), 0) / 1000.0;
  ImpRaw := ParseFloatInv(Copy(APayload, 14, 8), 0);

  SPre := '';
  for I := 22 to Length(APayload) do
  begin
    if (APayload[I] in ['0'..'9']) and (Length(SPre) < 6) then
      SPre := SPre + APayload[I]
    else
      Break;
  end;
  if Length(SPre) >= 6 then
    Prec := ParseFloatInv(SPre, 0) / 10000.0
  else if Length(SPre) = 5 then
    Prec := ParseFloatInv(SPre, 0) / 1000.0
  else
    Prec := ParseFloatInv(SPre, 0) / 100.0;

  // Escala de importe: estandar /1000, Fusion V3 o AjusteImporte /100, ajuste /10000
  Imp := ImpRaw / 1000.0;
  if (Vol > 0) and (Prec > 0) and (ImpRaw > 0) then
  begin
    EstImp := Vol * Prec;
    Imp2 := ImpRaw / 100.0;
    Imp4 := ImpRaw / 10000.0;
    if Abs(Imp2 - EstImp) < Abs(Imp - EstImp) then
      Imp := Imp2;
    if Abs(Imp4 - EstImp) < Abs(Imp - EstImp) then
      Imp := Imp4;
  end;

  V := FPos[PosNum].VentaActiva;
  // Si hubo brecha en el log y el volumen/importe retrocedio, la venta previa cerro en la brecha
  if (V <> nil) and FPos[PosNum].HuboBrechaEnVenta then
  begin
    FPos[PosNum].HuboBrechaEnVenta := False;
    if ((V.VolDisplay > 0) and (Vol < V.VolDisplay - 0.05)) or
       ((V.Importe > 0) and (Imp < V.Importe - 0.5)) then
    begin
      V.IncompletaFin := True;
      CerrarVenta(PosNum, ATs, ATsStr, 'Brecha en log',
        'Lectura A reiniciada tras brecha en log (' + APayload + ')', AArchivo, ALinea);
      V := nil;
    end;
  end;

  if (V = nil) and (FPos[PosNum].Estatus = 2) and ((Vol > 0) or (Imp > 0)) then
    V := IniciarVenta(PosNum, ATs, ATsStr, AArchivo, ALinea, True,
      'Lectura A con venta en curso');

  if V <> nil then
  begin
    if (Abs(Vol - V.VolDisplay) > 0.0004) or (Abs(Imp - V.Importe) > 0.004) or
       (V.VolDisplay = 0) or FPos[PosNum].EsperandoAFinal then
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);

    if (Vol > 0) or (Imp > 0) or (V.VolDisplay = 0) then
    begin
      if (not FPos[PosNum].EsperandoAFinal) or (Imp >= V.Importe - 0.5) then
      begin
        V.VolDisplay := Vol;
        V.Importe := Imp;
        if Prec > 0 then
          V.Precio := Prec;
      end;
    end;

    if Mang in [1..MAX_MANG_WAYNE] then
    begin
      if (V.Manguera <> Mang) and (not V.TieneTotalFinal) then
      begin
        V.Manguera := Mang;
        if FPos[PosNum].TieneUltTotal[Mang] then
        begin
          V.TotalInicial := FPos[PosNum].UltTotal[Mang];
          V.TieneTotalInicial := True;
        end
        else
        begin
          V.TotalInicial := 0;
          V.TieneTotalInicial := False;
        end;
      end
      else
      begin
        V.Manguera := Mang;
        if (not V.TieneTotalInicial) and FPos[PosNum].TieneUltTotal[Mang] then
        begin
          V.TotalInicial := FPos[PosNum].UltTotal[Mang];
          V.TieneTotalInicial := True;
        end;
      end;
    end;

    // Si estaba esperando la lectura A final tras pasar a estado 3 o 1, cerrar venta
    if FPos[PosNum].EsperandoAFinal and (FPos[PosNum].Estatus in [1, 3]) then
    begin
      if FPos[PosNum].Estatus = 3 then
        CerrarVenta(PosNum, ATs, ATsStr, 'Fin de Venta (A)',
          APayload, AArchivo, ALinea)
      else
        CerrarVenta(PosNum, ATs, ATsStr, 'Disponible (A)',
          APayload, AArchivo, ALinea);
    end;
  end;
end;

procedure TParserWayne.ProcesarTramaC(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, Mang: Integer;
  TotVal: Double;
  V: TVenta;
begin
  // Formato WAYNE: C + Pos(2) + Mang(1) + Flag(1) + Total(9, /100)
  if Length(APayload) < 14 then
    Exit;

  PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
  Mang := StrToIntDef(Copy(APayload, 4, 1), 0);
  if not (PosNum in [1..MAX_POS_WAYNE]) or not (Mang in [1..MAX_MANG_WAYNE]) then
    Exit;

  if PosNum > FMaxPosDetectada then
    FMaxPosDetectada := PosNum;

  TotVal := ParseFloatInv(Copy(APayload, 6, 9), 0) / 100.0;

  // Asociar a la ultima venta cerrada recientemente o a la venta activa si aun no cerro
  V := FPos[PosNum].UltimaVentaCerrada;
  if (V = nil) or ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 > 45) then
    V := FPos[PosNum].VentaActiva;

  if V <> nil then
  begin
    V.AgregarComando(ATs, ATsStr, 'Totalizador C',
      Format('M%d = %.3f L (%s)', [Mang, TotVal, APayload]), AArchivo, ALinea);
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
      if V.TieneTotalInicial and (V.TotalFinal >= V.TotalInicial) then
      begin
        V.VolTotalizador := RoundTo(V.TotalFinal - V.TotalInicial, -3);
        V.TieneVolTotalizador := True;
      end;
    end;
  end;

  FPos[PosNum].UltTotal[Mang] := TotVal;
  FPos[PosNum].TieneUltTotal[Mang] := True;
end;

procedure TParserWayne.ProcesarEnvioSerial(ATs: TDateTime; const ATsStr,
  APayload, AResto, AArchivo: string; ALinea: Integer);
var
  CmdChar: Char;
  PosNum: Integer;
  V: TVenta;
begin
  if APayload = '' then
    Exit;

  CmdChar := APayload[1];
  PosNum := 0;
  if CmdChar in ['A', 'C', 'P', 'E', 'G', 'R', 'S', 'h', 'k', 'g', 's'] then
  begin
    if Length(APayload) >= 3 then
    begin
      PosNum := StrToIntDef(Copy(APayload, 2, 2), 0);
      if PosNum in [1..MAX_POS_WAYNE] then
        FUltimaPosCmd := PosNum;
    end;
  end
  else if CmdChar in ['B', 'N', 'a', 'l'] then
    FUltimaPosCmd := 0;

  // P<pos2><0=imp|1=lit><nivel><val8><mang>: Preset enviado a consola (respaldo si no hubo OCC/OCL)
  if (CmdChar = 'P') and (Length(APayload) >= 13) and (PosNum in [1..MAX_POS_WAYNE]) then
  begin
    if not FPos[PosNum].PresetPendiente then
    begin
      FPos[PosNum].PresetPendiente := True;
      FPos[PosNum].PresetValor := ParseFloatInv(Copy(APayload, 6, 8), 0) / 100.0;
      FPos[PosNum].PresetComb := 0;
      FPos[PosNum].PresetTs := ATs;
      FPos[PosNum].PresetTsStr := ATsStr;
      FPos[PosNum].PresetArchivo := AArchivo;
      FPos[PosNum].PresetLinea := ALinea;
      FPos[PosNum].PresetDetalle := AResto;
      if APayload[4] = '1' then
      begin
        FPos[PosNum].PresetTipo := tvPresetLitros;
        if FPos[PosNum].PresetValor > 0 then
          FPos[PosNum].PresetTexto := Format('%.2f L', [FPos[PosNum].PresetValor])
        else
          FPos[PosNum].PresetTexto := 'Preset L (P)';
      end
      else
      begin
        FPos[PosNum].PresetTipo := tvPresetImporte;
        if FPos[PosNum].PresetValor > 0 then
          FPos[PosNum].PresetTexto := Format('$%.2f', [FPos[PosNum].PresetValor])
        else
          FPos[PosNum].PresetTexto := 'Preset $ (P)';
      end;
    end;
    Exit;
  end;

  // E<pos2>: Detener despacho (STOP)
  if (CmdChar = 'E') and (PosNum in [1..MAX_POS_WAYNE]) then
  begin
    V := FPos[PosNum].VentaActiva;
    if V <> nil then
    begin
      V.AgregarComando(ATs, ATsStr, 'Detener (E)', APayload, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end;
    Exit;
  end;

  // G<pos2>: Reanudar despacho (GO)
  if (CmdChar = 'G') and (PosNum in [1..MAX_POS_WAYNE]) then
  begin
    V := FPos[PosNum].VentaActiva;
    if V <> nil then
    begin
      V.AgregarComando(ATs, ATsStr, 'Reanudar (G)', APayload, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end;
    Exit;
  end;

  // R<pos2>0: Liberar fin de venta (FINV / Reset venta)
  if (CmdChar = 'R') and (PosNum in [1..MAX_POS_WAYNE]) then
  begin
    V := FPos[PosNum].VentaActiva;
    if (V = nil) and (FPos[PosNum].UltimaVentaCerrada <> nil) and
       ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
      V := FPos[PosNum].UltimaVentaCerrada;
    if V <> nil then
    begin
      V.AgregarComando(ATs, ATsStr, 'Liberar (R)', APayload, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end;
    Exit;
  end;

  // S<pos2>00: Autorizacion directa sin limite
  if (CmdChar = 'S') and (PosNum in [1..MAX_POS_WAYNE]) then
  begin
    if FPos[PosNum].VentaActiva <> nil then
    begin
      FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr,
        'Autorizar (S)', APayload, AArchivo, ALinea);
      FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end
    else if not FPos[PosNum].PresetPendiente then
    begin
      FPos[PosNum].PresetPendiente := True;
      FPos[PosNum].PresetTipo := tvDirecta;
      FPos[PosNum].PresetValor := 0;
      FPos[PosNum].PresetComb := 0;
      FPos[PosNum].PresetTexto := '-';
      FPos[PosNum].PresetTs := ATs;
      FPos[PosNum].PresetTsStr := ATsStr;
      FPos[PosNum].PresetArchivo := AArchivo;
      FPos[PosNum].PresetLinea := ALinea;
      FPos[PosNum].PresetDetalle := AResto;
    end;
    Exit;
  end;
end;

procedure TParserWayne.ProcesarComandoPreset(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer; EsLitros: Boolean);
var
  PosNum, PResp: Integer;
  Cant: Double;
  Resp: string;
begin
  // OCC <pos> <importe> <comb> ...  o  OCL <pos> <litros> <comb> ...
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_WAYNE]) then
    Exit;

  PResp := Pos('Respuesta:', AResto);
  if PResp > 0 then
  begin
    Resp := Trim(Copy(AResto, PResp + 10, MaxInt));
    if not SameText(Resp, 'OK') then
    begin
      FPos[PosNum].PresetPendiente := False;
      FPos[PosNum].PresetValor := 0;
      FPos[PosNum].PresetComb := 0;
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
  else if Cant > 0 then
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

procedure TParserWayne.ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, PResp, I, MangIdx, PBar: Integer;
  Resp, Payload, Tok: string;
  Vol: Double;
  V: TVenta;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_WAYNE]) then
    Exit;

  PResp := Pos('Respuesta:', AResto);
  if PResp = 0 then
    Exit;

  Resp := Trim(Copy(AResto, PResp + 10, MaxInt));
  V := FPos[PosNum].UltimaVentaCerrada;
  if (V = nil) or ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 > 60) then
    V := FPos[PosNum].VentaActiva;

  if (V <> nil) and (V.RespuestaTotalOpenGas = '') then
  begin
    V.RespuestaTotalOpenGas := Resp;
    V.HoraRespuestaTotal := ATs;
    V.AgregarComando(ATs, ATsStr, 'TOTAL OpenGas',
      'TOTAL ' + IntToStr(PosNum) + ' -> ' + Resp, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;

  // Sembrar totalizadores de mangueras que aun no tengan valor tras inicio o brecha
  if (Copy(Resp, 1, 2) = 'OK') and (Pos('|', Resp) > 0) then
  begin
    Payload := Copy(Resp, 3, MaxInt);
    I := 0;
    while (Payload <> '') and (I < MAX_MANG_WAYNE * 2) do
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
        if (MangIdx in [1..MAX_MANG_WAYNE]) and (Vol > 0) and
           (not FPos[PosNum].TieneUltTotal[MangIdx]) then
        begin
          FPos[PosNum].UltTotal[MangIdx] := Vol;
          FPos[PosNum].TieneUltTotal[MangIdx] := True;
        end;
      end;
      Inc(I);
    end;
  end;
end;

procedure TParserWayne.ProcesarFinvOpenGas(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, PResp: Integer;
  Resp: string;
  V: TVenta;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_WAYNE]) then
    Exit;

  PResp := Pos('Respuesta:', AResto);
  Resp := '';
  if PResp > 0 then
    Resp := Trim(Copy(AResto, PResp + 10, MaxInt));

  // Si la venta seguia abierta en estatus 3 y FINV respondio OK, cerrarla
  if (FPos[PosNum].VentaActiva <> nil) and (PResp > 0) and SameText(Resp, 'OK') and
     (FPos[PosNum].Estatus in [1, 3]) then
  begin
    FPos[PosNum].VentaActiva.AgregarComando(ATs, ATsStr, 'FINV',
      AResto, AArchivo, ALinea);
    FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    CerrarVenta(PosNum, ATs, ATsStr, 'FINV', AResto, AArchivo, ALinea);
    Exit;
  end;

  V := FPos[PosNum].UltimaVentaCerrada;
  if (V = nil) or ((ATs - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 > 60) then
    V := FPos[PosNum].VentaActiva;

  if (V <> nil) and (PResp > 0) then
  begin
    V.AgregarComando(ATs, ATsStr, 'FINV', AResto, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;
end;

procedure TParserWayne.ProcesarComandoVenta(ATs: TDateTime; const ATsStr,
  ATipo, AResto, AArchivo: string; ALinea: Integer);
var
  PosNum: Integer;
  V: TVenta;
begin
  // Ignorar duplicado sin Respuesta si solo queremos registrar la ejecucion o viceversa
  if Pos('Respuesta:', AResto) = 0 then
    Exit;
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if not (PosNum in [1..MAX_POS_WAYNE]) then
    Exit;
  V := FPos[PosNum].VentaActiva;
  if V <> nil then
  begin
    V.AgregarComando(ATs, ATsStr, ATipo, AResto, AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
  end;
end;

procedure TParserWayne.ProcesarLinea(const AArchivo: string;
  ANumLinea: Integer; ATimestamp: TDateTime; const ATsStr, AResto,
  ALineaCompleta: string);
var
  Payload, BccPart: string;
  PosNum, P, I: Integer;
begin
  if AResto = '' then
    Exit;

  // 1. Tramas seriales recibidas de consola WAYNE: R <STX>...<ETX><BCC>, R <ACK>, R <NAK>
  if (Length(AResto) >= 3) and (AResto[1] = 'R') and (AResto[2] = ' ') then
  begin
    if AResto = 'R <ACK>' then
      Exit;

    if AResto = 'R <NAK>' then
    begin
      PosNum := FUltimaPosCmd;
      RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'NAK Consola',
        siAdvertencia, 'Consola WAYNE respondio NAK', AArchivo, ANumLinea);
      if (PosNum in [1..MAX_POS_WAYNE]) and (FPos[PosNum].VentaActiva <> nil) then
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      Exit;
    end;

    if ExtraerTramaSTX(AResto, Payload, BccPart) then
    begin
      if not ValidarBCC(Payload, BccPart) then
      begin
        PosNum := 0;
        if (Length(Payload) >= 3) and (Payload[1] in ['A', 'C']) then
          PosNum := StrToIntDef(Copy(Payload, 2, 2), 0)
        else if (Length(Payload) >= 1) and not (Payload[1] in ['B', 'l', 'N', 'a']) then
          PosNum := FUltimaPosCmd;
        RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Error Checksum',
          siAdvertencia, 'BCC invalido en trama recibida: ' + AResto, AArchivo, ANumLinea);
        if (PosNum in [1..MAX_POS_WAYNE]) and (FPos[PosNum].VentaActiva <> nil) then
        begin
          FPos[PosNum].VentaActiva.HuboChecksum := True;
          FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
        end;
        Exit;
      end;

      case Payload[1] of
        'B': ProcesarVectorB(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
        'A': ProcesarTramaA(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
        'C': ProcesarTramaC(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
        'l':
          if (Length(Payload) >= 2) and (Payload[2] <> '1') then
            RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Sin Comunicacion',
              siError, 'Error en comunicacion con CONSOLA (' + Payload + ')',
              AArchivo, ANumLinea);
      end;
    end;
    Exit;
  end;

  // 2. Tramas seriales enviadas a consola WAYNE: E <STX>...<ETX><BCC>
  if (Length(AResto) >= 3) and (AResto[1] = 'E') and (AResto[2] = ' ') then
  begin
    if ExtraerTramaSTX(AResto, Payload, BccPart) then
      ProcesarEnvioSerial(ATimestamp, ATsStr, Payload, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 3. Comandos OpenGas: OCC, OCL, TOTAL, FINV, DVC, PARAR, REANUDAR, EFV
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
    ProcesarFinvOpenGas(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if (Copy(AResto, 1, 4) = 'DVC ') or (Copy(AResto, 1, 6) = 'PARAR ') then
  begin
    ProcesarComandoVenta(ATimestamp, ATsStr, 'Detener', AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 9) = 'REANUDAR ' then
  begin
    ProcesarComandoVenta(ATimestamp, ATsStr, 'Reanudar', AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 4) = 'EFV ' then
  begin
    ProcesarComandoVenta(ATimestamp, ATsStr, 'EFV', AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 4. Diagnostico de avance de venta del driver WAYNE
  if Copy(AResto, 1, 14) = 'swAvanzoVenta ' then
  begin
    if (FUltimaPosA in [1..MAX_POS_WAYNE]) and (FPos[FUltimaPosA].VentaActiva <> nil) then
      FPos[FUltimaPosA].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    Exit;
  end;

  // 5. Incidencias de comunicacion, reinicio, preset y errores del driver
  if Copy(AResto, 1, 26) = 'Desconexion de Dispositivo' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Sin Comunicacion',
      siError, AResto, AArchivo, ANumLinea);
    for I := 1 to FMaxPosDetectada do
      if FPos[I].VentaActiva <> nil then
      begin
        FPos[I].VentaActiva.HuboSinCom := True;
        FPos[I].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    Exit;
  end;

  if Copy(AResto, 1, 33) = 'Desconexion de Manguera Pos Carga' then
  begin
    // Solo registrar si no se registro ya al transicionar a estatus 0 en vector B
    P := Pos('Pos Carga ', AResto);
    PosNum := 0;
    if P > 0 then
      PosNum := StrToIntDef(ExtraerToken(Copy(AResto, P + 10, 10), 1), 0);
    if (PosNum in [1..MAX_POS_WAYNE]) and (FPos[PosNum].Estatus <> 0) then
    begin
      FPos[PosNum].Estatus := 0;
      if FPos[PosNum].VentaActiva <> nil then
      begin
        FPos[PosNum].VentaActiva.HuboSinCom := True;
        FPos[PosNum].VentaActiva.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
      RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Sin Comunicacion',
        siAdvertencia, AResto, AArchivo, ANumLinea);
    end;
    Exit;
  end;

  if Copy(AResto, 1, 17) = 'Preset no enviado' then
  begin
    P := Pos('Pos: ', AResto);
    PosNum := 0;
    if P > 0 then
      PosNum := StrToIntDef(ExtraerToken(Copy(AResto, P + 5, 10), 1), 0);
    if PosNum in [1..MAX_POS_WAYNE] then
    begin
      FPos[PosNum].PresetPendiente := False;
      FPos[PosNum].PresetValor := 0;
      FPos[PosNum].PresetComb := 0;
    end;
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Preset Rechazado',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 10) = 'INITIALIZE' then
  begin
    // Reinicializacion global del servicio: no marcar HuboReset en ventas activas
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reset',
      siAdvertencia, AResto, AArchivo, ANumLinea);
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

procedure TParserWayne.FinalizarAnalisis;
var
  I: Integer;
  V: TVenta;
begin
  inherited FinalizarAnalisis;
  for I := 1 to MAX_POS_WAYNE do
  begin
    V := FPos[I].VentaActiva;
    if V <> nil then
    begin
      V.IncompletaFin := True;
      V.CierreTipo := 'En curso al final del log';
      V.AgregarCambioEstado(FResultado.FechaMax, '', NombreEstadoWayne(FPos[I].Estatus),
        'Fin de log (venta abierta)', 'La venta no habia cerrado al terminar los archivos',
        V.ArchivoInicio, V.LineaInicio);
      FPos[I].VentaActiva := nil;
    end;
  end;
end;

end.
