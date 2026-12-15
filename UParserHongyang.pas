unit UParserHongyang;

interface

uses
  SysUtils, Classes, UVentaModelo, UParserBase;

const
  MAX_POS_HY = 64;
  MAX_MANG_HY = 128;

type
  TPresetPendienteHY = record
    Pendiente: Boolean;
    Tipo: TTipoVenta;
    Valor: Double;
    Comb: Integer;
    Texto: string;
    Ts: TDateTime;
    TsStr: string;
    Archivo: string;
    Linea: Integer;
    Detalle: string;
  end;

  TEstadoPosHY = record
    Preset: TPresetPendienteHY;
    UltimaVentaCerrada: TVenta;
    HoraUltimaVentaCerrada: TDateTime;
  end;

  TEstadoMangHY = record
    PosCarga: Integer;
    PosComb: Integer;
    Address: Integer;
    Lado: Integer;
    Estatus: Integer;
    HoraCambio: TDateTime;
    UltimoPrecio: Double;
    TieneAutorizadoPrevio: Boolean;
    HoraAutorizado: TDateTime;
    TsStrAutorizado: string;
    EvidenciaAutorizado: string;
    ArchivoAutorizado: string;
    LineaAutorizado: Integer;
    UltTotal: Double;
    TieneUltTotal: Boolean;
    Preset: TPresetPendienteHY;
    VentaActiva: TVenta;
    EsperandoFinN: Boolean;
    HoraFinPendiente: TDateTime;
    UltimaVentaCerrada: TVenta;
    HoraUltimaVentaCerrada: TDateTime;
  end;

  TParserHongyang = class(TParserBase)
  private
    FPos: array[1..MAX_POS_HY] of TEstadoPosHY;
    FMang: array[1..MAX_MANG_HY] of TEstadoMangHY;
    FUltCmndChar: Char;
    FUltMang: Integer;
    FEsperandoResp: Boolean;
    FUltEnvioTs: TDateTime;
    FUltEnvioTsStr: string;
    FUltEnvioArchivo: string;
    FUltEnvioLinea: Integer;
    FUltEnvioTexto: string;
    FUltPresetPos: Integer;
    FUltPresetTs: TDateTime;
    FUltTotalPos: Integer;
    FUltTotalTs: TDateTime;
    FContadorVentas: Integer;
    function NombreEstadoHY(AEstatus: Integer): string;
    function ParseFloatInv(const S: string; ADefault: Double = 0): Double;
    function ExtraerToken(const S: string; AIndice: Integer): string;
    function HexABinario(const AByteHex: string): string;
    function DameEstatusHY(const AByteHex: string; out ASwLocked, ASwError,
      ASw47: Boolean): Integer;
    function ParsearBytesHex(const AHexStr: string;
      var ABytes: array of Byte; var ATokens: array of string): Integer;
    function ValidarBCC(const ABytes: array of Byte; ACount: Integer): Boolean;
    function ExtraeBCDTokens(const ATokens: array of string;
      AIni, AFin: Integer): Double;
    function PosDeMang(AMang: Integer): Integer;
    procedure AsociarMangPos(AMang, APosCarga, APosComb: Integer);
    procedure AplicarPresetAVenta(AVenta: TVenta; var APreset: TPresetPendienteHY;
      ATs: TDateTime);
    function IniciarVenta(AMang: Integer; ATs: TDateTime; const ATsStr,
      AArchivo: string; ALinea: Integer; AIncompletaInicio: Boolean;
      const AEvidencia: string): TVenta;
    procedure DescartarVentaVacia(AMang: Integer);
    procedure CerrarVenta(AMang: Integer; ATs: TDateTime; const ATsStr,
      ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
    procedure ProcesarEnvioE(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarRespuestaR(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarRespuestaA(AMang: Integer; const ATokens: array of string;
      ATs: TDateTime; const ATsStr, AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarRespuestaN(AMang: Integer; const ATokens: array of string;
      ATs: TDateTime; const ATsStr, AResto, AArchivo: string; ALinea: Integer);
    procedure ProcesarRespuestaV(AMang: Integer; const ATokens: array of string);
    procedure ProcesarRespuestaSimple(AMang: Integer; ACmnd: Char;
      const ATokens: array of string; ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarComandoPreset(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer; EsLitros: Boolean);
    procedure ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer);
    procedure ProcesarMensajeInterno(ATs: TDateTime; const ATsStr, AResto,
      AArchivo: string; ALinea: Integer; const ALineaCompleta: string);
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

{ TParserHongyang }

function TParserHongyang.NombreMarca: string;
begin
  Result := 'HONGYANG';
end;

procedure TParserHongyang.IniciarAnalisis;
var
  I: Integer;
begin
  inherited IniciarAnalisis;
  Finalize(FPos);
  Finalize(FMang);
  FillChar(FPos, SizeOf(FPos), 0);
  FillChar(FMang, SizeOf(FMang), 0);
  for I := 1 to MAX_MANG_HY do
    FMang[I].Estatus := -1;
  FUltCmndChar := #0;
  FUltMang := 0;
  FEsperandoResp := False;
  FUltEnvioTs := 0;
  FUltEnvioTsStr := '';
  FUltEnvioArchivo := '';
  FUltEnvioLinea := 0;
  FUltEnvioTexto := '';
  FUltPresetPos := 0;
  FUltPresetTs := 0;
  FUltTotalPos := 0;
  FUltTotalTs := 0;
  FContadorVentas := 0;
end;

function TParserHongyang.NombreEstadoHY(AEstatus: Integer): string;
begin
  case AEstatus of
    0: Result := 'Sin Comunicacion (0)';
    1: Result := 'Inactivo (1)';
    2: Result := 'Autorizado (2)';
    3: Result := 'Llamando (3)';
    4: Result := 'Llamando (4)';
    5: Result := 'Despachando (5)';
    6: Result := 'Detenido (6)';
    7: Result := 'Fin de Venta (7)';
    8: Result := 'Fin de Venta Pend. (8)';
    9: Result := 'Enllavado (9)';
  else
    Result := 'Desconocido (' + IntToStr(AEstatus) + ')';
  end;
end;

function TParserHongyang.ParseFloatInv(const S: string; ADefault: Double): Double;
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

function TParserHongyang.ExtraerToken(const S: string; AIndice: Integer): string;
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

function TParserHongyang.HexABinario(const AByteHex: string): string;
  function NibbleBin(Ch: Char): string;
  begin
    case UpCase(Ch) of
      '0': Result := '0000';
      '1': Result := '0001';
      '2': Result := '0010';
      '3': Result := '0011';
      '4': Result := '0100';
      '5': Result := '0101';
      '6': Result := '0110';
      '7': Result := '0111';
      '8': Result := '1000';
      '9': Result := '1001';
      'A': Result := '1010';
      'B': Result := '1011';
      'C': Result := '1100';
      'D': Result := '1101';
      'E': Result := '1110';
      'F': Result := '1111';
    else
      Result := '';
    end;
  end;
var
  B1, B2: string;
begin
  Result := '';
  if Length(AByteHex) < 2 then
    Exit;
  B1 := NibbleBin(AByteHex[1]);
  B2 := NibbleBin(AByteHex[2]);
  if (B1 <> '') and (B2 <> '') then
    Result := B1 + B2;
end;

function TParserHongyang.DameEstatusHY(const AByteHex: string; out ASwLocked,
  ASwError, ASw47: Boolean): Integer;
var
  SS, XSt: string;
  EE: Integer;
begin
  ASwLocked := False;
  ASwError := False;
  ASw47 := False;
  EE := 0;

  SS := UpperCase(Trim(AByteHex));
  XSt := HexABinario(SS);
  if Length(XSt) <> 8 then
  begin
    ASwError := True;
    Result := 0;
    Exit;
  end;

  if (XSt[5] = '0') and (XSt[2] = '0') then
    EE := 1
  else if (XSt[5] = '1') and (XSt[7] = '1') then
    EE := 5
  else if (XSt[5] = '1') and (XSt[2] = '1') then
    EE := 5
  else if (XSt[5] = '0') and (XSt[2] = '1') then
    EE := 1
  else if (XSt[5] = '1') and (XSt[2] = '0') then
    EE := 2
  else if (XSt[4] = '1') then
    EE := 9;

  ASwError := (XSt[3] = '1');

  if (SS = '06') or (SS = '03') or (SS = '16') or (SS = '46') or (SS[2] = '7') then
  begin
    EE := 1;
    if SS[2] = '7' then
      ASw47 := True;
  end
  else if (SS = '12') or (SS = '02') then
    EE := 1
  else if (SS = '4A') or (SS = '4B') or (SS = '0A') or (SS = '0E') or (SS = '1A') then
    EE := 5;

  if (SS = '12') or (SS = '16') or (SS = '1A') or (SS = '52') then
    ASwLocked := True;

  Result := EE;
end;

function TParserHongyang.ParsearBytesHex(const AHexStr: string;
  var ABytes: array of Byte; var ATokens: array of string): Integer;
var
  I, Len, StartPos, Val, MaxCap: Integer;
  Tok: string;
begin
  Result := 0;
  MaxCap := High(ABytes) + 1;
  if High(ATokens) + 1 < MaxCap then
    MaxCap := High(ATokens) + 1;

  Len := Length(AHexStr);
  I := 1;
  while (I <= Len) and (Result < MaxCap) do
  begin
    while (I <= Len) and (AHexStr[I] = ' ') do
      Inc(I);
    if I > Len then
      Break;
    StartPos := I;
    while (I <= Len) and (AHexStr[I] <> ' ') do
      Inc(I);
    Tok := UpperCase(Copy(AHexStr, StartPos, I - StartPos));
    if Length(Tok) <> 2 then
      Exit;
    Val := StrToIntDef('$' + Tok, -1);
    if (Val < 0) or (Val > 255) then
      Exit;
    ABytes[Result] := Byte(Val);
    ATokens[Result] := Tok;
    Inc(Result);
  end;
end;

function TParserHongyang.ValidarBCC(const ABytes: array of Byte;
  ACount: Integer): Boolean;
var
  I, Sum: Integer;
  Expected: Byte;
begin
  Result := False;
  if ACount < 2 then
    Exit;
  Sum := 0;
  for I := 0 to ACount - 2 do
    Sum := Sum + ABytes[I];
  Expected := Byte((256 - (Sum mod 256)) and $FF);
  Result := (ABytes[ACount - 1] = Expected);
end;

function TParserHongyang.ExtraeBCDTokens(const ATokens: array of string;
  AIni, AFin: Integer): Double;
var
  I: Integer;
  S: string;
begin
  // AIni y AFin son 1-based como en UIGASHONGYANG.ExtraeBCD
  S := '';
  for I := AFin downto AIni do
    if (I - 1 >= Low(ATokens)) and (I - 1 <= High(ATokens)) then
      S := S + ATokens[I - 1];
  Result := ParseFloatInv(S, 0) / 100.0;
end;

function TParserHongyang.PosDeMang(AMang: Integer): Integer;
begin
  if (AMang >= 1) and (AMang <= MAX_MANG_HY) then
    Result := FMang[AMang].PosCarga
  else
    Result := 0;
end;

procedure TParserHongyang.AplicarPresetAVenta(AVenta: TVenta;
  var APreset: TPresetPendienteHY; ATs: TDateTime);
begin
  if (AVenta = nil) or (not APreset.Pendiente) then
    Exit;
  if (ATs > 0) and (APreset.Ts > 0) and ((ATs - APreset.Ts) * 86400 > 300) then
  begin
    APreset.Pendiente := False;
    Exit;
  end;

  AVenta.TipoVenta := APreset.Tipo;
  AVenta.PresetSolicitado := APreset.Valor;
  AVenta.PresetTexto := APreset.Texto;
  // Combustible solo se llena si vino explicito en el comando OCC/OCL
  if APreset.Comb > 0 then
    AVenta.Combustible := APreset.Comb;
  AVenta.AgregarComando(APreset.Ts, APreset.TsStr, AVenta.TipoVentaTexto,
    APreset.Detalle, APreset.Archivo, APreset.Linea);
  APreset.Pendiente := False;
  APreset.Comb := 0;
end;

procedure TParserHongyang.AsociarMangPos(AMang, APosCarga, APosComb: Integer);
var
  V: TVenta;
begin
  if (AMang < 1) or (AMang > MAX_MANG_HY) then
    Exit;

  if (APosCarga >= 1) and (APosCarga <= MAX_POS_HY) then
    FMang[AMang].PosCarga := APosCarga;
  if (APosComb >= 1) and (APosComb <= 4) then
    FMang[AMang].PosComb := APosComb;

  // Actualizar retroactivamente la venta activa si inicio antes de conocerse PosCarga/PosComb
  V := FMang[AMang].VentaActiva;
  if V <> nil then
  begin
    if (FMang[AMang].PosCarga > 0) and (V.Posicion = 0) then
    begin
      V.Posicion := FMang[AMang].PosCarga;
      if (V.TipoVenta = tvDirecta) and FPos[V.Posicion].Preset.Pendiente then
        AplicarPresetAVenta(V, FPos[V.Posicion].Preset, V.HoraInicio);
    end;
    if (FMang[AMang].PosComb >= 1) and (FMang[AMang].PosComb <= 4) then
      V.Manguera := FMang[AMang].PosComb;
  end
  else if (FMang[AMang].UltimaVentaCerrada <> nil) and
          (FMang[AMang].PosCarga > 0) and
          (FMang[AMang].UltimaVentaCerrada.Posicion = 0) then
  begin
    FMang[AMang].UltimaVentaCerrada.Posicion := FMang[AMang].PosCarga;
    if (FMang[AMang].PosComb >= 1) and (FMang[AMang].PosComb <= 4) then
      FMang[AMang].UltimaVentaCerrada.Manguera := FMang[AMang].PosComb;
    FPos[FMang[AMang].PosCarga].UltimaVentaCerrada := FMang[AMang].UltimaVentaCerrada;
    FPos[FMang[AMang].PosCarga].HoraUltimaVentaCerrada := FMang[AMang].HoraUltimaVentaCerrada;
  end;
end;

function TParserHongyang.IniciarVenta(AMang: Integer; ATs: TDateTime;
  const ATsStr, AArchivo: string; ALinea: Integer;
  AIncompletaInicio: Boolean; const AEvidencia: string): TVenta;
var
  V: TVenta;
  PosNum, MangLocal: Integer;
begin
  Inc(FContadorVentas);
  V := TVenta.Create;
  V.Id := FContadorVentas;
  PosNum := FMang[AMang].PosCarga;
  V.Posicion := PosNum;
  MangLocal := FMang[AMang].PosComb;
  if (MangLocal < 1) or (MangLocal > 4) then
    MangLocal := 1;
  V.Manguera := MangLocal;
  V.HoraInicio := ATs;
  V.TieneInicio := (ATs > 0);
  V.IncompletaInicio := AIncompletaInicio;
  V.ArchivoInicio := AArchivo;
  V.LineaInicio := ALinea;
  V.TipoVenta := tvDirecta;
  V.PresetTexto := '-';

  if FMang[AMang].UltimoPrecio > 0 then
    V.Precio := FMang[AMang].UltimoPrecio;

  // Aplicar preset pendiente: primero de la manguera (S/L) y luego de la posicion (OCC/OCL)
  if FMang[AMang].Preset.Pendiente then
  begin
    AplicarPresetAVenta(V, FMang[AMang].Preset, ATs);
    if (PosNum >= 1) and (PosNum <= MAX_POS_HY) then
      FPos[PosNum].Preset.Pendiente := False;
  end
  else if (PosNum >= 1) and (PosNum <= MAX_POS_HY) and FPos[PosNum].Preset.Pendiente then
    AplicarPresetAVenta(V, FPos[PosNum].Preset, ATs);

  // Si hubo transicion previa a Autorizado (2) reciente (<= 60s), registrarla
  if FMang[AMang].TieneAutorizadoPrevio and
     ((ATs - FMang[AMang].HoraAutorizado) * 86400 <= 60) then
  begin
    V.AgregarCambioEstado(FMang[AMang].HoraAutorizado, FMang[AMang].TsStrAutorizado,
      NombreEstadoHY(1), NombreEstadoHY(2),
      FMang[AMang].EvidenciaAutorizado, FMang[AMang].ArchivoAutorizado,
      FMang[AMang].LineaAutorizado);
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoHY(2), NombreEstadoHY(5),
      AEvidencia, AArchivo, ALinea);
  end
  else if AIncompletaInicio then
    V.AgregarCambioEstado(ATs, ATsStr, 'En curso (previo)', NombreEstadoHY(5),
      AEvidencia, AArchivo, ALinea)
  else
    V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoHY(1), NombreEstadoHY(5),
      AEvidencia, AArchivo, ALinea);

  FMang[AMang].TieneAutorizadoPrevio := False;

  // Totalizador inicial conocido para esta manguera
  if FMang[AMang].TieneUltTotal then
  begin
    V.TotalInicial := FMang[AMang].UltTotal;
    V.TieneTotalInicial := True;
  end;

  FMang[AMang].VentaActiva := V;
  FMang[AMang].EsperandoFinN := False;
  FMang[AMang].HoraFinPendiente := 0;
  FResultado.Ventas.Add(V);
  Result := V;
end;

procedure TParserHongyang.DescartarVentaVacia(AMang: Integer);
var
  V: TVenta;
begin
  if (AMang < 1) or (AMang > MAX_MANG_HY) then
    Exit;
  V := FMang[AMang].VentaActiva;
  if V = nil then
    Exit;
  FMang[AMang].VentaActiva := nil;
  FMang[AMang].EsperandoFinN := False;
  FMang[AMang].HoraFinPendiente := 0;
  FResultado.Ventas.Remove(V);
end;

procedure TParserHongyang.AlDetectarBrecha(ATsAnterior, ATsNuevo: TDateTime;
  const AArchivoNuevo: string; ALinea: Integer);
var
  I: Integer;
  BrechaSeg: Double;
  V: TVenta;
begin
  inherited AlDetectarBrecha(ATsAnterior, ATsNuevo, AArchivoNuevo, ALinea);
  BrechaSeg := (ATsNuevo - ATsAnterior) * 86400.0;
  FEsperandoResp := False;
  for I := 1 to MAX_MANG_HY do
  begin
    FMang[I].TieneUltTotal := False;
    if BrechaSeg > 300.0 then
    begin
      V := FMang[I].VentaActiva;
      if V <> nil then
      begin
        V.IncompletaFin := True;
        CerrarVenta(I, ATsAnterior, '', 'Brecha en log',
          'Brecha de ' + IntToStr(Round(BrechaSeg)) + 's entre archivos de log',
          AArchivoNuevo, ALinea);
      end;
      FMang[I].Estatus := -1;
      FMang[I].EsperandoFinN := False;
      FMang[I].HoraFinPendiente := 0;
      FMang[I].TieneAutorizadoPrevio := False;
    end;
  end;
end;

procedure TParserHongyang.CerrarVenta(AMang: Integer; ATs: TDateTime;
  const ATsStr, ACierreTipo, AEvidencia, AArchivo: string; ALinea: Integer);
var
  V: TVenta;
  PosNum: Integer;
begin
  if (AMang < 1) or (AMang > MAX_MANG_HY) then
    Exit;
  V := FMang[AMang].VentaActiva;
  if V = nil then
    Exit;

  // Descartar descolgadas sin despacho (0 litros y $0.00) que no quedaron inconclusas
  if (V.VolDisplay <= 0) and (V.Importe <= 0) and (not V.IncompletaFin) and
     (ACierreTipo <> 'Brecha en log') and (ACierreTipo <> 'En curso al final del log') then
  begin
    DescartarVentaVacia(AMang);
    Exit;
  end;

  V.HoraFin := ATs;
  V.TieneFin := (ATs > 0);
  V.CierreTipo := ACierreTipo;
  V.ArchivoFin := AArchivo;
  V.LineaFin := ALinea;

  if (V.Precio <= 0) and (V.VolDisplay > 0) and (V.Importe > 0) then
    V.Precio := RoundTo(V.Importe / V.VolDisplay, -2);

  V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoHY(FMang[AMang].Estatus),
    'Cierre (' + ACierreTipo + ')', AEvidencia, AArchivo, ALinea);

  FMang[AMang].UltimaVentaCerrada := V;
  FMang[AMang].HoraUltimaVentaCerrada := ATs;
  FMang[AMang].VentaActiva := nil;
  FMang[AMang].EsperandoFinN := False;
  FMang[AMang].HoraFinPendiente := 0;

  PosNum := V.Posicion;
  if (PosNum >= 1) and (PosNum <= MAX_POS_HY) then
  begin
    FPos[PosNum].UltimaVentaCerrada := V;
    FPos[PosNum].HoraUltimaVentaCerrada := ATs;
  end;
end;

procedure TParserHongyang.ProcesarEnvioE(ATs: TDateTime; const ATsStr, AResto,
  AArchivo: string; ALinea: Integer);
var
  P, Mang, ValorInt, PosNum: Integer;
  Cmnd: string;
  Ch: Char;
  ValFloat: Double;
begin
  // Si el comando anterior no tuvo respuesta y paso >= 0.9s, el driver marco Sin Comunicacion
  if FEsperandoResp and (FUltMang >= 1) and (FUltMang <= MAX_MANG_HY) and
     (ATs > 0) and (FUltEnvioTs > 0) and ((ATs - FUltEnvioTs) * 86400 >= 0.9) then
  begin
    if FMang[FUltMang].Estatus <> 0 then
    begin
      if FMang[FUltMang].VentaActiva <> nil then
      begin
        FMang[FUltMang].VentaActiva.HuboSinCom := True;
        FMang[FUltMang].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoHY(FMang[FUltMang].Estatus), NombreEstadoHY(0),
          'Timeout sin respuesta a ' + FUltEnvioTexto, AArchivo, ALinea);
        FMang[FUltMang].VentaActiva.AgregarTrama(AArchivo, ALinea,
          ATsStr + ' Timeout en ' + FUltEnvioTexto);
      end;
      FMang[FUltMang].Estatus := 0;
      FMang[FUltMang].HoraCambio := ATs;
      RegistrarIncidencia(ATs, ATsStr, PosDeMang(FUltMang), 'Sin Comunicacion',
        siAdvertencia,
        'Sin respuesta de manguera ' + IntToStr(FUltMang) + ' (' + FUltEnvioTexto + ')',
        AArchivo, ALinea);
    end;
  end;

  // Formato: E <hex separados por espacio>  >><Cmnd>
  P := Pos('>>', AResto);
  if P = 0 then
    Exit;

  Cmnd := Trim(Copy(AResto, P + 2, MaxInt));
  if Length(Cmnd) < 3 then
    Exit;

  Ch := UpCase(Cmnd[1]);
  Mang := StrToIntDef(Copy(Cmnd, 2, 2), 0);
  if (Mang < 1) or (Mang > MAX_MANG_HY) then
    Exit;

  FUltCmndChar := Ch;
  FUltMang := Mang;
  FEsperandoResp := True;
  FUltEnvioTs := ATs;
  FUltEnvioTsStr := ATsStr;
  FUltEnvioArchivo := AArchivo;
  FUltEnvioLinea := ALinea;
  FUltEnvioTexto := Cmnd;

  // Comando U: cambio de precio U<mm><pppp>
  if (Ch = 'U') and (Length(Cmnd) >= 7) then
  begin
    ValorInt := StrToIntDef(Copy(Cmnd, 4, 4), 0);
    if ValorInt > 0 then
      FMang[Mang].UltimoPrecio := ValorInt / 100.0;
  end
  // Comando S (preset importe) o L (preset litros): S<mm><iiiiii> / L<mm><llllll>
  else if ((Ch = 'S') or (Ch = 'L')) and (Length(Cmnd) >= 9) then
  begin
    ValorInt := StrToIntDef(Copy(Cmnd, 4, 6), 0);
    ValFloat := ValorInt / 100.0;

    // Asociar con OCC/OCL reciente si aun no conocemos PosCarga de esta manguera
    PosNum := FMang[Mang].PosCarga;
    if (PosNum = 0) and (FUltPresetPos >= 1) and (FUltPresetPos <= MAX_POS_HY) and
       ((ATs - FUltPresetTs) * 86400 <= 10) then
    begin
      PosNum := FUltPresetPos;
      AsociarMangPos(Mang, PosNum, FMang[Mang].PosComb);
    end;

    // Si hay un preset OCC/OCL pendiente en esa posicion, transferirlo a esta manguera
    if (PosNum >= 1) and (PosNum <= MAX_POS_HY) and FPos[PosNum].Preset.Pendiente then
    begin
      FMang[Mang].Preset := FPos[PosNum].Preset;
      FPos[PosNum].Preset.Pendiente := False;
    end
    else if (not FMang[Mang].Preset.Pendiente) or
            ((ATs > 0) and (FMang[Mang].Preset.Ts > 0) and ((ATs - FMang[Mang].Preset.Ts) * 86400 > 15)) or
            ((Ch = 'L') <> (FMang[Mang].Preset.Tipo = tvPresetLitros)) then
    begin
      // Preset enviado directo por protocolo sin linea OCC/OCL previa en el log
      FMang[Mang].Preset.Pendiente := True;
      FMang[Mang].Preset.Comb := 0; // No adivinar combustible
      FMang[Mang].Preset.Ts := ATs;
      FMang[Mang].Preset.TsStr := ATsStr;
      FMang[Mang].Preset.Archivo := AArchivo;
      FMang[Mang].Preset.Linea := ALinea;
      FMang[Mang].Preset.Detalle := AResto;
      if Ch = 'L' then
      begin
        FMang[Mang].Preset.Tipo := tvPresetLitros;
        FMang[Mang].Preset.Valor := ValFloat;
        FMang[Mang].Preset.Texto := Format('%.2f L', [ValFloat]);
      end
      else
      begin
        FMang[Mang].Preset.Tipo := tvPresetImporte;
        FMang[Mang].Preset.Valor := ValFloat;
        FMang[Mang].Preset.Texto := Format('$%.2f', [ValFloat]);
      end;
    end;
  end
  // Comando N justo despues de TOTAL <pos>: ayuda a aprender mapeo si falta
  else if (Ch = 'N') and (FMang[Mang].PosCarga = 0) and
          (FUltTotalPos >= 1) and (FUltTotalPos <= MAX_POS_HY) and
          ((ATs - FUltTotalTs) * 86400 <= 5) then
  begin
    AsociarMangPos(Mang, FUltTotalPos, FMang[Mang].PosComb);
  end;
end;

procedure TParserHongyang.ProcesarRespuestaA(AMang: Integer;
  const ATokens: array of string; ATs: TDateTime; const ATsStr, AResto,
  AArchivo: string; ALinea: Integer);
var
  SwLocked, SwError, Sw47: Boolean;
  Est, EstAnt: Integer;
  Imp, Vol: Double;
  V: TVenta;
begin
  Est := DameEstatusHY(ATokens[1], SwLocked, SwError, Sw47);
  if SwError then
  begin
    RegistrarIncidencia(ATs, ATsStr, PosDeMang(AMang), 'Error Dispensario',
      siAdvertencia,
      'Bit de error en respuesta A de manguera ' + IntToStr(AMang) + ' (' + AResto + ')',
      AArchivo, ALinea);
    if FMang[AMang].VentaActiva <> nil then
      FMang[AMang].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    Exit;
  end;

  Imp := ExtraeBCDTokens(ATokens, 3, 5);
  Vol := ExtraeBCDTokens(ATokens, 9, 11);
  EstAnt := FMang[AMang].Estatus;

  // Primera observacion de la manguera en el log
  if EstAnt = -1 then
  begin
    FMang[AMang].Estatus := Est;
    FMang[AMang].HoraCambio := ATs;
    if Est = 5 then
    begin
      V := IniciarVenta(AMang, ATs, ATsStr, AArchivo, ALinea, True,
        'Manguera ya despachando al inicio del log (' + AResto + ')');
      V.VolDisplay := Vol;
      V.Importe := Imp;
      if (V.Precio <= 0) and (Vol > 0) and (Imp > 0) then
        V.Precio := RoundTo(Imp / Vol, -2);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end;
    Exit;
  end;

  // Detectar cambio brusco de importe en estatus 5 (venta nueva consecutiva)
  if (EstAnt = 5) and (Est = 5) and (FMang[AMang].VentaActiva <> nil) and
     (Imp < FMang[AMang].VentaActiva.Importe - 0.5) then
  begin
    CerrarVenta(AMang, ATs, ATsStr, 'Cambio Importe',
      'Importe reinicio durante despacho (' + AResto + ')', AArchivo, ALinea);
    V := IniciarVenta(AMang, ATs, ATsStr, AArchivo, ALinea, False, AResto);
    V.VolDisplay := Vol;
    V.Importe := Imp;
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    FMang[AMang].Estatus := Est;
    FMang[AMang].HoraCambio := ATs;
    Exit;
  end;

  if Est <> EstAnt then
  begin
    FMang[AMang].Estatus := Est;
    FMang[AMang].HoraCambio := ATs;

    // Transicion a Autorizado (2)
    if (Est = 2) and (FMang[AMang].VentaActiva = nil) then
    begin
      FMang[AMang].TieneAutorizadoPrevio := True;
      FMang[AMang].HoraAutorizado := ATs;
      FMang[AMang].TsStrAutorizado := ATsStr;
      FMang[AMang].EvidenciaAutorizado := AResto;
      FMang[AMang].ArchivoAutorizado := AArchivo;
      FMang[AMang].LineaAutorizado := ALinea;
    end
    // Transicion a Despachando (5)
    else if Est = 5 then
    begin
      // Si habia una venta previa esperando cierre por N, cerrarla antes de abrir la nueva
      if (FMang[AMang].VentaActiva <> nil) and FMang[AMang].EsperandoFinN then
        CerrarVenta(AMang, FMang[AMang].HoraFinPendiente, ATsStr,
          'Cambio Estado', 'Inicio nuevo despacho sin Fin de Venta N previo',
          AArchivo, ALinea);

      if FMang[AMang].VentaActiva = nil then
      begin
        V := IniciarVenta(AMang, ATs, ATsStr, AArchivo, ALinea, False, AResto);
        V.VolDisplay := Vol;
        V.Importe := Imp;
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end
      else
      begin
        V := FMang[AMang].VentaActiva;
        if ((Vol > 0) or (Imp > 0)) and
           ((Imp >= V.Importe) or (V.VolDisplay = 0)) then
        begin
          V.VolDisplay := Vol;
          V.Importe := Imp;
        end;
        V.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoHY(EstAnt), NombreEstadoHY(5), AResto, AArchivo, ALinea);
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      end;
    end
    // Salida de Despachando u otro cambio durante venta activa
    else if FMang[AMang].VentaActiva <> nil then
    begin
      V := FMang[AMang].VentaActiva;
      if (Vol > 0) or (Imp > 0) then
      begin
        if Imp >= V.Importe then
        begin
          V.VolDisplay := Vol;
          V.Importe := Imp;
        end;
      end;
      V.AgregarCambioEstado(ATs, ATsStr, NombreEstadoHY(EstAnt),
        NombreEstadoHY(Est), AResto, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      if Est in [1, 7, 8] then
      begin
        FMang[AMang].EsperandoFinN := True;
        if FMang[AMang].HoraFinPendiente = 0 then
          FMang[AMang].HoraFinPendiente := ATs;
      end;
    end;
  end
  else
  begin
    // Mismo estatus: actualizar valores si esta despachando
    if (Est = 5) and (FMang[AMang].VentaActiva <> nil) then
    begin
      V := FMang[AMang].VentaActiva;
      if (Abs(Vol - V.VolDisplay) > 0.004) or (Abs(Imp - V.Importe) > 0.004) or
         (V.VolDisplay = 0) then
        V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
      if (Vol > 0) or (Imp > 0) or (V.VolDisplay = 0) then
      begin
        V.VolDisplay := Vol;
        V.Importe := Imp;
        if (V.Precio <= 0) and (FMang[AMang].UltimoPrecio > 0) then
          V.Precio := FMang[AMang].UltimoPrecio;
      end;
    end
    // Si llego byte de fin de venta (sw47) estando en 1 y con venta activa
    else if Sw47 and (FMang[AMang].VentaActiva <> nil) and
            (not FMang[AMang].EsperandoFinN) then
    begin
      FMang[AMang].EsperandoFinN := True;
      FMang[AMang].HoraFinPendiente := ATs;
      FMang[AMang].VentaActiva.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    end
    // Si lleva > 15s esperando Fin de Venta N en estatus 1, cerrar por cambio de estado
    else if (FMang[AMang].VentaActiva <> nil) and (Est = 1) and
            FMang[AMang].EsperandoFinN and (FMang[AMang].HoraFinPendiente > 0) and
            ((ATs - FMang[AMang].HoraFinPendiente) * 86400 > 15) then
    begin
      CerrarVenta(AMang, FMang[AMang].HoraFinPendiente, ATsStr,
        'Cambio Estado', 'Regreso a Inactivo sin Fin de Venta N explicito',
        AArchivo, ALinea);
    end;
  end;
end;

procedure TParserHongyang.ProcesarRespuestaN(AMang: Integer;
  const ATokens: array of string; ATs: TDateTime; const ATsStr, AResto,
  AArchivo: string; ALinea: Integer);
var
  TotVal, Dif: Double;
  V: TVenta;
begin
  // Receiver 21 bytes: tokens 9..14 = totalizador litros BCD / 100
  TotVal := ExtraeBCDTokens(ATokens, 9, 14);

  V := FMang[AMang].VentaActiva;
  if (V <> nil) and (FMang[AMang].EsperandoFinN or (FMang[AMang].Estatus <> 5)) then
  begin
    V.AgregarComando(ATs, ATsStr, 'Totalizador N',
      Format('M%d = %.2f L (%s)', [AMang, TotVal, AResto]), AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    if not V.TieneTotalFinal then
    begin
      V.TotalFinal := TotVal;
      V.TieneTotalFinal := True;
      if (not V.TieneTotalInicial) and FMang[AMang].TieneUltTotal then
      begin
        V.TotalInicial := FMang[AMang].UltTotal;
        V.TieneTotalInicial := True;
      end;
      if V.TieneTotalInicial then
      begin
        Dif := RoundTo(Abs(V.TotalFinal - V.TotalInicial), -3);
        if Dif > 0.001 then
        begin
          V.VolTotalizador := Dif;
          V.TieneVolTotalizador := True;
        end;
      end;
    end;
  end
  else if (FMang[AMang].UltimaVentaCerrada <> nil) and
          ((ATs - FMang[AMang].HoraUltimaVentaCerrada) * 86400 <= 30) then
  begin
    V := FMang[AMang].UltimaVentaCerrada;
    V.AgregarComando(ATs, ATsStr, 'Totalizador N',
      Format('M%d = %.2f L (%s)', [AMang, TotVal, AResto]), AArchivo, ALinea);
    V.AgregarTrama(AArchivo, ALinea, ATsStr + ' ' + AResto);
    if not V.TieneTotalFinal then
    begin
      V.TotalFinal := TotVal;
      V.TieneTotalFinal := True;
      if (not V.TieneTotalInicial) and FMang[AMang].TieneUltTotal then
      begin
        V.TotalInicial := FMang[AMang].UltTotal;
        V.TieneTotalInicial := True;
      end;
      if V.TieneTotalInicial then
      begin
        Dif := RoundTo(Abs(V.TotalFinal - V.TotalInicial), -3);
        if Dif > 0.001 then
        begin
          V.VolTotalizador := Dif;
          V.TieneVolTotalizador := True;
        end;
      end;
    end;
  end;

  FMang[AMang].UltTotal := TotVal;
  FMang[AMang].TieneUltTotal := True;
end;

procedure TParserHongyang.ProcesarRespuestaV(AMang: Integer;
  const ATokens: array of string);
var
  Prec: Double;
begin
  // Receiver 7 bytes: tokens 5..6 = precio BCD / 100
  Prec := ExtraeBCDTokens(ATokens, 5, 6);
  if Prec > 0 then
    FMang[AMang].UltimoPrecio := Prec;
end;

procedure TParserHongyang.ProcesarRespuestaSimple(AMang: Integer; ACmnd: Char;
  const ATokens: array of string; ATs: TDateTime; const ATsStr, AResto,
  AArchivo: string; ALinea: Integer);
var
  SwLocked, SwError, Sw47: Boolean;
begin
  DameEstatusHY(ATokens[1], SwLocked, SwError, Sw47);
  if SwError then
  begin
    if ACmnd in ['S', 'L'] then
    begin
      FMang[AMang].Preset.Pendiente := False;
      RegistrarIncidencia(ATs, ATsStr, PosDeMang(AMang), 'Preset Rechazado',
        siAdvertencia,
        'Dispensario reporto error en preset ' + ACmnd + ' manguera ' + IntToStr(AMang) + ' (' + AResto + ')',
        AArchivo, ALinea);
    end
    else
      RegistrarIncidencia(ATs, ATsStr, PosDeMang(AMang), 'Error Dispensario',
        siAdvertencia,
        'Error en respuesta comando ' + ACmnd + ' manguera ' + IntToStr(AMang) + ' (' + AResto + ')',
        AArchivo, ALinea);
  end;
end;

procedure TParserHongyang.ProcesarRespuestaR(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  HexStr: string;
  Bytes: array[0..31] of Byte;
  Tokens: array[0..31] of string;
  Count: Integer;
begin
  FEsperandoResp := False;

  if (FUltMang < 1) or (FUltMang > MAX_MANG_HY) then
    Exit;

  HexStr := Trim(Copy(AResto, 3, MaxInt));
  Count := ParsearBytesHex(HexStr, Bytes, Tokens);
  if Count < 3 then
    Exit;

  // Si BCC no es valido, el driver emite ">> error <xdv> <xdv2>" en la linea siguiente y descarta la trama
  if not ValidarBCC(Bytes, Count) then
    Exit;

  case FUltCmndChar of
    'A': if Count = 12 then
           ProcesarRespuestaA(FUltMang, Tokens, ATs, ATsStr, AResto, AArchivo, ALinea);
    'N': if Count = 21 then
           ProcesarRespuestaN(FUltMang, Tokens, ATs, ATsStr, AResto, AArchivo, ALinea);
    'V': if Count = 7 then
           ProcesarRespuestaV(FUltMang, Tokens);
    'C', 'D', 'U', 'S', 'L':
         if Count = 3 then
           ProcesarRespuestaSimple(FUltMang, FUltCmndChar, Tokens, ATs, ATsStr, AResto, AArchivo, ALinea);
  end;
end;

procedure TParserHongyang.ProcesarComandoPreset(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer; EsLitros: Boolean);
var
  PosNum: Integer;
  Cant: Double;
begin
  // OCC <pos> <importe> <comb> ...  o  OCL <pos> <litros> <comb> ...
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if (PosNum < 1) or (PosNum > MAX_POS_HY) then
    Exit;

  if Pos('Respuesta:', AResto) > 0 then
  begin
    if Pos('Respuesta: OK', AResto) = 0 then
    begin
      FPos[PosNum].Preset.Pendiente := False;
      RegistrarIncidencia(ATs, ATsStr, PosNum, 'Preset Rechazado',
        siAdvertencia, AResto, AArchivo, ALinea);
    end;
    Exit;
  end;

  Cant := ParseFloatInv(ExtraerToken(AResto, 3), 0);
  FPos[PosNum].Preset.Pendiente := True;
  FPos[PosNum].Preset.Comb := StrToIntDef(ExtraerToken(AResto, 4), 0);
  FPos[PosNum].Preset.Ts := ATs;
  FPos[PosNum].Preset.TsStr := ATsStr;
  FPos[PosNum].Preset.Archivo := AArchivo;
  FPos[PosNum].Preset.Linea := ALinea;
  FPos[PosNum].Preset.Detalle := AResto;
  if EsLitros then
  begin
    FPos[PosNum].Preset.Tipo := tvPresetLitros;
    FPos[PosNum].Preset.Valor := Cant;
    FPos[PosNum].Preset.Texto := Format('%.2f L', [Cant]);
  end
  else
  begin
    if Cant < 1 then
      Cant := 9999.0;
    FPos[PosNum].Preset.Tipo := tvPresetImporte;
    FPos[PosNum].Preset.Valor := Cant;
    FPos[PosNum].Preset.Texto := Format('$%.2f', [Cant]);
  end;

  FUltPresetPos := PosNum;
  FUltPresetTs := ATs;
end;

procedure TParserHongyang.ProcesarTotalOpenGas(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer);
var
  PosNum, PResp: Integer;
  Resp: string;
  V: TVenta;
begin
  PosNum := StrToIntDef(ExtraerToken(AResto, 2), 0);
  if (PosNum < 1) or (PosNum > MAX_POS_HY) then
    Exit;

  PResp := Pos('Respuesta:', AResto);
  if PResp = 0 then
  begin
    FUltTotalPos := PosNum;
    FUltTotalTs := ATs;
    Exit;
  end;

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

procedure TParserHongyang.ProcesarMensajeInterno(ATs: TDateTime; const ATsStr,
  AResto, AArchivo: string; ALinea: Integer; const ALineaCompleta: string);
var
  Mang, PosNum, PosComb, Est: Integer;
  P1, P2: Integer;
  V: TVenta;
begin
  // >> error <xdv> <xdv2>  (error de BCC)
  if Copy(AResto, 1, 9) = '>> error ' then
  begin
    PosNum := PosDeMang(FUltMang);
    RegistrarIncidencia(ATs, ATsStr, PosNum, 'Error Checksum', siAdvertencia,
      'Error BCC en manguera ' + IntToStr(FUltMang) + ': ' + AResto, AArchivo, ALinea);
    if (FUltMang >= 1) and (FUltMang <= MAX_MANG_HY) and
       (FMang[FUltMang].VentaActiva <> nil) then
    begin
      FMang[FUltMang].VentaActiva.HuboChecksum := True;
      FMang[FUltMang].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
    Exit;
  end;

  // >>Fin de Venta Manguera <xmang>
  if Copy(AResto, 1, 24) = '>>Fin de Venta Manguera ' then
  begin
    Mang := StrToIntDef(Trim(Copy(AResto, 25, MaxInt)), 0);
    if (Mang >= 1) and (Mang <= MAX_MANG_HY) then
    begin
      if FMang[Mang].VentaActiva <> nil then
      begin
        FMang[Mang].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
        CerrarVenta(Mang, ATs, ATsStr, 'Fin de Venta (N)', AResto, AArchivo, ALinea);
      end
      else if (FMang[Mang].UltimaVentaCerrada <> nil) and
              ((ATs - FMang[Mang].HoraUltimaVentaCerrada) * 86400 <= 15) then
        FMang[Mang].UltimaVentaCerrada.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
    Exit;
  end;

  // >>Se asigno posicion activa <poscomb> a manguera <xmang> de posicion <xpos>
  if Copy(AResto, 1, 28) = '>>Se asigno posicion activa ' then
  begin
    P1 := Pos(' a manguera ', AResto);
    P2 := Pos(' de posicion ', AResto);
    if (P1 > 0) and (P2 > P1) then
    begin
      PosComb := StrToIntDef(Trim(Copy(AResto, 29, P1 - 29)), 0);
      Mang := StrToIntDef(Trim(Copy(AResto, P1 + 12, P2 - (P1 + 12))), 0);
      PosNum := StrToIntDef(Trim(Copy(AResto, P2 + 13, MaxInt)), 0);
      AsociarMangPos(Mang, PosNum, PosComb);
      if (Mang >= 1) and (Mang <= MAX_MANG_HY) and (FMang[Mang].VentaActiva <> nil) then
        FMang[Mang].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
    Exit;
  end;

  // >>Se ocupo posicion <xpos> con manguera <xmang>
  if Copy(AResto, 1, 20) = '>>Se ocupo posicion ' then
  begin
    P1 := Pos(' con manguera ', AResto);
    if P1 > 0 then
    begin
      PosNum := StrToIntDef(Trim(Copy(AResto, 21, P1 - 21)), 0);
      Mang := StrToIntDef(Trim(Copy(AResto, P1 + 14, MaxInt)), 0);
      AsociarMangPos(Mang, PosNum, 0);
      if (Mang >= 1) and (Mang <= MAX_MANG_HY) and (FMang[Mang].VentaActiva <> nil) then
        FMang[Mang].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
    Exit;
  end;

  // >>Se libero posicion <xpos> de manguera <xmang>
  if Copy(AResto, 1, 21) = '>>Se libero posicion ' then
  begin
    P1 := Pos(' de manguera ', AResto);
    if P1 > 0 then
    begin
      PosNum := StrToIntDef(Trim(Copy(AResto, 22, P1 - 22)), 0);
      Mang := StrToIntDef(Trim(Copy(AResto, P1 + 13, MaxInt)), 0);
      AsociarMangPos(Mang, PosNum, 0);
      if (Mang >= 1) and (Mang <= MAX_MANG_HY) and (FMang[Mang].VentaActiva <> nil) then
      begin
        if (FMang[Mang].VentaActiva.VolDisplay <= 0) and
           (FMang[Mang].VentaActiva.Importe <= 0) then
          DescartarVentaVacia(Mang)
        else
          FMang[Mang].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  // >>Estatus 8 en Manguera FINV <xmang> / >>Estatus 7 en Manguera FINV <xmang>
  if (Copy(AResto, 1, 29) = '>>Estatus 8 en Manguera FINV ') or
     (Copy(AResto, 1, 29) = '>>Estatus 7 en Manguera FINV ') then
  begin
    Est := StrToIntDef(AResto[11], 7);
    Mang := StrToIntDef(Trim(Copy(AResto, 30, MaxInt)), 0);
    if (Mang >= 1) and (Mang <= MAX_MANG_HY) then
    begin
      if FMang[Mang].VentaActiva <> nil then
      begin
        FMang[Mang].VentaActiva.AgregarCambioEstado(ATs, ATsStr,
          NombreEstadoHY(FMang[Mang].Estatus), NombreEstadoHY(Est),
          AResto, AArchivo, ALinea);
        FMang[Mang].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
      end;
      FMang[Mang].Estatus := Est;
    end;
    Exit;
  end;

  // >>Salio de FINV <xmang>
  if Copy(AResto, 1, 16) = '>>Salio de FINV ' then
  begin
    Mang := StrToIntDef(Trim(Copy(AResto, 17, MaxInt)), 0);
    if (Mang >= 1) and (Mang <= MAX_MANG_HY) then
    begin
      if FMang[Mang].VentaActiva <> nil then
      begin
        FMang[Mang].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
        CerrarVenta(Mang, ATs, ATsStr, 'Salio de FINV', AResto, AArchivo, ALinea);
      end;
      FMang[Mang].Estatus := 1;
    end;
    Exit;
  end;

  // >>Se inicio venta sin preset
  if AResto = '>>Se inicio venta sin preset' then
  begin
    if (FUltMang >= 1) and (FUltMang <= MAX_MANG_HY) and
       (FMang[FUltMang].VentaActiva <> nil) then
    begin
      V := FMang[FUltMang].VentaActiva;
      V.AgregarComando(ATs, ATsStr, 'Venta sin preset', AResto, AArchivo, ALinea);
      V.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
    end;
    Exit;
  end;

  // >>Cambio importe <xmang><impant><imp>
  if Copy(AResto, 1, 17) = '>>Cambio importe ' then
  begin
    if (FUltMang >= 1) and (FUltMang <= MAX_MANG_HY) then
    begin
      if FMang[FUltMang].VentaActiva <> nil then
      begin
        FMang[FUltMang].VentaActiva.AgregarComando(ATs, ATsStr,
          'Cambio Importe', AResto, AArchivo, ALinea);
        FMang[FUltMang].VentaActiva.AgregarTrama(AArchivo, ALinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  // >>Estatus inesperado <est> en posicion <xpos> manguera <xmang> - ...
  if Copy(AResto, 1, 21) = '>>Estatus inesperado ' then
  begin
    P1 := Pos(' en posicion ', AResto);
    P2 := Pos(' manguera ', AResto);
    PosNum := 0;
    if (P1 > 0) and (P2 > P1) then
    begin
      PosNum := StrToIntDef(Trim(Copy(AResto, P1 + 13, P2 - (P1 + 13))), 0);
      Mang := StrToIntDef(ExtraerToken(Copy(AResto, P2 + 10, MaxInt), 1), 0);
      AsociarMangPos(Mang, PosNum, 0);
    end;
    RegistrarIncidencia(ATs, ATsStr, PosNum, 'Estatus Inesperado',
      siInfo, AResto, AArchivo, ALinea);
    Exit;
  end;
end;

procedure TParserHongyang.ProcesarLinea(const AArchivo: string;
  ANumLinea: Integer; ATimestamp: TDateTime; const ATsStr, AResto,
  ALineaCompleta: string);
var
  PosNum, Mang, P, P2: Integer;
  V: TVenta;
begin
  if AResto = '' then
    Exit;

  // 1. Envios seriales E <hex>  >><Cmnd>
  if (Length(AResto) >= 4) and (AResto[1] = 'E') and (AResto[2] = ' ') then
  begin
    ProcesarEnvioE(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 2. Respuestas seriales R <hex>
  if (Length(AResto) >= 4) and (AResto[1] = 'R') and (AResto[2] = ' ') then
  begin
    ProcesarRespuestaR(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  // 3. Mensajes internos del driver con prefijo >>
  if (Length(AResto) >= 3) and (AResto[1] = '>') and (AResto[2] = '>') then
  begin
    ProcesarMensajeInterno(ATimestamp, ATsStr, AResto, AArchivo, ANumLinea, ALineaCompleta);
    Exit;
  end;

  // 4. Configuracion de mangueras al inicializar: Manguera <xmang>: Address: <xaddr>: Lado: <xlado>
  if Copy(AResto, 1, 9) = 'Manguera ' then
  begin
    P := Pos(': Address: ', AResto);
    P2 := Pos(': Lado: ', AResto);
    if (P > 0) and (P2 > P) then
    begin
      Mang := StrToIntDef(Trim(Copy(AResto, 10, P - 10)), 0);
      if (Mang >= 1) and (Mang <= MAX_MANG_HY) then
      begin
        FMang[Mang].Address := StrToIntDef(Trim(Copy(AResto, P + 11, P2 - (P + 11))), 0);
        FMang[Mang].Lado := StrToIntDef(Trim(Copy(AResto, P2 + 8, MaxInt)), 0);
      end;
    end;
    Exit;
  end;

  // 5. Diferencia de volumen reportada por ProcesoComandoN
  if Copy(AResto, 1, 28) = 'Diferencia Volumen Manguera ' then
  begin
    Mang := StrToIntDef(ExtraerToken(Copy(AResto, 29, MaxInt), 1), 0);
    PosNum := PosDeMang(Mang);
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Diferencia Volumen',
      siAdvertencia, AResto, AArchivo, ANumLinea);
    if (Mang >= 1) and (Mang <= MAX_MANG_HY) then
    begin
      V := FMang[Mang].VentaActiva;
      if V = nil then
        V := FMang[Mang].UltimaVentaCerrada;
      if V <> nil then
      begin
        V.AgregarComando(ATimestamp, ATsStr, 'Dif. Volumen', AResto, AArchivo, ANumLinea);
        V.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
      end;
    end;
    Exit;
  end;

  // 6. Comandos externos OpenGas: OCC, OCL, TOTAL, FINV, AMP, DMP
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
    if (PosNum >= 1) and (PosNum <= MAX_POS_HY) and
       (FPos[PosNum].UltimaVentaCerrada <> nil) and
       ((ATimestamp - FPos[PosNum].HoraUltimaVentaCerrada) * 86400 <= 60) then
    begin
      FPos[PosNum].UltimaVentaCerrada.AgregarComando(ATimestamp, ATsStr,
        'FINV', AResto, AArchivo, ANumLinea);
      FPos[PosNum].UltimaVentaCerrada.AgregarTrama(AArchivo, ANumLinea, ALineaCompleta);
    end;
    Exit;
  end;

  // 7. Incidencias globales: SE REINICIO PUERTO, Preset no enviado, INITIALIZE, Errores
  if AResto = 'SE REINICIO PUERTO' then
  begin
    FEsperandoResp := False;
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reset', siAdvertencia,
      'Reinicio de puerto serial (SE REINICIO PUERTO)', AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 17) = 'Preset no enviado' then
  begin
    P := Pos('Pos: ', AResto);
    PosNum := 0;
    if P > 0 then
      PosNum := StrToIntDef(ExtraerToken(Copy(AResto, P + 5, 10), 1), 0);
    if (PosNum >= 1) and (PosNum <= MAX_POS_HY) then
      FPos[PosNum].Preset.Pendiente := False;
    RegistrarIncidencia(ATimestamp, ATsStr, PosNum, 'Preset Rechazado',
      siError, AResto, AArchivo, ANumLinea);
    Exit;
  end;

  if Copy(AResto, 1, 36) = 'INITIALIZE con servicio inicializado' then
  begin
    RegistrarIncidencia(ATimestamp, ATsStr, 0, 'Reinicializacion',
      siInfo, AResto, AArchivo, ANumLinea);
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

procedure TParserHongyang.FinalizarAnalisis;
var
  I: Integer;
  V: TVenta;
begin
  inherited FinalizarAnalisis;
  for I := 1 to MAX_MANG_HY do
  begin
    V := FMang[I].VentaActiva;
    if V <> nil then
    begin
      V.IncompletaFin := True;
      V.CierreTipo := 'En curso al final del log';
      V.AgregarCambioEstado(FResultado.FechaMax, '', NombreEstadoHY(FMang[I].Estatus),
        'Fin de log (venta abierta)',
        'La venta no habia cerrado al terminar los archivos',
        V.ArchivoInicio, V.LineaInicio);
      FMang[I].VentaActiva := nil;
    end;
  end;
end;

end.
