unit UVentaModelo;

interface

uses
  SysUtils, Classes, Contnrs;

type
  TTipoVenta = (tvDirecta, tvPresetImporte, tvPresetLitros);
  TSeveridadIncidencia = (siInfo, siAdvertencia, siError);

  TCambioEstado = class
  public
    Timestamp: TDateTime;
    TimestampStr: string;
    EstadoAnterior: string;
    EstadoNuevo: string;
    Evidencia: string;
    Archivo: string;
    Linea: Integer;
  end;

  TEventoComando = class
  public
    Timestamp: TDateTime;
    TimestampStr: string;
    Tipo: string;
    Detalle: string;
    Archivo: string;
    Linea: Integer;
  end;

  TLineaLogRef = class
  public
    Archivo: string;
    Linea: Integer;
    Texto: string;
  end;

  TVenta = class
  public
    Id: Integer;
    Posicion: Integer;
    Manguera: Integer;
    Combustible: Integer;
    CombustibleTexto: string;
    TipoVenta: TTipoVenta;
    PresetSolicitado: Double;
    PresetTexto: string;
    HoraInicio: TDateTime;
    HoraFin: TDateTime;
    TieneInicio: Boolean;
    TieneFin: Boolean;
    VolDisplay: Double;
    Importe: Double;
    Precio: Double;
    VolTotalizador: Double;
    TieneVolTotalizador: Boolean;
    TotalInicial: Double;
    TotalFinal: Double;
    TieneTotalInicial: Boolean;
    TieneTotalFinal: Boolean;
    RespuestaTotalOpenGas: string;
    HoraRespuestaTotal: TDateTime;
    FinVentaCorregido: Boolean;
    HuboChecksum: Boolean;
    HuboReset: Boolean;
    HuboSinCom: Boolean;
    IncompletaInicio: Boolean;
    IncompletaFin: Boolean;
    CierreTipo: string;
    ArchivoInicio: string;
    LineaInicio: Integer;
    ArchivoFin: string;
    LineaFin: Integer;
    CambiosEstado: TObjectList;
    Comandos: TObjectList;
    Tramas: TObjectList;
    constructor Create;
    destructor Destroy; override;
    function DuracionSegundos: Integer;
    function DuracionTexto: string;
    function DifVolumen: Double;
    function TipoVentaTexto: string;
    function CombustibleMostrar: string;
    function TieneAlertas: Boolean;
    function AlertasTexto: string;
    procedure AgregarCambioEstado(ATimestamp: TDateTime; const ATsStr,
      AEstadoAnt, AEstadoNvo, AEvidencia, AArchivo: string; ALinea: Integer);
    procedure AgregarComando(ATimestamp: TDateTime; const ATsStr,
      ATipo, ADetalle, AArchivo: string; ALinea: Integer);
    procedure AgregarTrama(const AArchivo: string; ALinea: Integer;
      const ATexto: string);
  end;

  TIncidencia = class
  public
    Timestamp: TDateTime;
    TimestampStr: string;
    Posicion: Integer;
    Tipo: string;
    Severidad: TSeveridadIncidencia;
    Descripcion: string;
    Archivo: string;
    Linea: Integer;
    function SeveridadTexto: string;
  end;

  TResumenPosicion = class
  public
    Posicion: Integer;
    TotalVentas: Integer;
    Directas: Integer;
    PresetImporte: Integer;
    PresetLitros: Integer;
    VolumenTotal: Double;
    ImporteTotal: Double;
    VentasConAlerta: Integer;
    CantResets: Integer;
    CantChecksum: Integer;
    CantSinCom: Integer;
  end;

  TResultadoAnalisis = class
  public
    MarcaDetectada: string;
    VersionModulo: string;
    RutaOrigen: string;
    ArchivosProcesados: Integer;
    TotalLineas: Integer;
    TamanoTotalBytes: Int64;
    FechaMin: TDateTime;
    FechaMax: TDateTime;
    TiempoMs: Cardinal;
    Ventas: TObjectList;
    Incidencias: TObjectList;
    ResumenPosiciones: TObjectList;
    constructor Create;
    destructor Destroy; override;
    procedure Limpiar;
    procedure CalcularResumenes;
    function ContarPorTipo(ATipo: TTipoVenta): Integer;
    function ContarVentasConAlerta: Integer;
    function ContarIncidenciasTipo(const ATipo: string): Integer;
  end;

implementation

uses
  Math;

{ TVenta }

constructor TVenta.Create;
begin
  inherited Create;
  CambiosEstado := TObjectList.Create(True);
  Comandos := TObjectList.Create(True);
  Tramas := TObjectList.Create(True);
  TipoVenta := tvDirecta;
end;

destructor TVenta.Destroy;
begin
  Tramas.Free;
  Comandos.Free;
  CambiosEstado.Free;
  inherited Destroy;
end;

function TVenta.DuracionSegundos: Integer;
begin
  if TieneInicio and TieneFin and (HoraFin >= HoraInicio) then
    Result := Round((HoraFin - HoraInicio) * 86400)
  else
    Result := 0;
end;

function TVenta.DuracionTexto: string;
var
  Seg, Min, Hrs: Integer;
begin
  if not (TieneInicio and TieneFin) then
  begin
    Result := '--:--';
    Exit;
  end;
  Seg := DuracionSegundos;
  if Seg < 0 then
    Seg := 0;
  Hrs := Seg div 3600;
  Min := (Seg mod 3600) div 60;
  Seg := Seg mod 60;
  if Hrs > 0 then
    Result := Format('%.2d:%.2d:%.2d', [Hrs, Min, Seg])
  else
    Result := Format('%.2d:%.2d', [Min, Seg]);
end;

function TVenta.DifVolumen: Double;
begin
  if TieneVolTotalizador then
    Result := RoundTo(VolTotalizador - VolDisplay, -3)
  else
    Result := 0;
end;

function TVenta.TipoVentaTexto: string;
begin
  case TipoVenta of
    tvDirecta: Result := 'Directa';
    tvPresetImporte: Result := 'Preset $';
    tvPresetLitros: Result := 'Preset L';
  else
    Result := 'Directa';
  end;
end;

function TVenta.CombustibleMostrar: string;
begin
  if CombustibleTexto <> '' then
    Result := CombustibleTexto
  else if Combustible > 0 then
    Result := IntToStr(Combustible)
  else
    Result := '-';
end;

function TVenta.TieneAlertas: Boolean;
begin
  Result := FinVentaCorregido or HuboChecksum or HuboReset or HuboSinCom or
            IncompletaInicio or IncompletaFin or
            (TieneVolTotalizador and (Abs(DifVolumen) > 0.015));
end;

function TVenta.AlertasTexto: string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    if FinVentaCorregido then SL.Add('A1 Corregido');
    if TieneVolTotalizador and (Abs(DifVolumen) > 0.015) then SL.Add('Dif. Tot.');
    if HuboChecksum then SL.Add('Checksum');
    if HuboReset then SL.Add('Reset');
    if HuboSinCom then SL.Add('Sin Com.');
    if IncompletaInicio then SL.Add('Inic. previo');
    if IncompletaFin then SL.Add('En curso');

    if SL.Count = 0 then
    begin
      if CierreTipo <> '' then
        Result := 'OK - ' + CierreTipo
      else
        Result := 'OK';
    end
    else
    begin
      SL.Delimiter := '|';
      Result := StringReplace(SL.DelimitedText, '"', '', [rfReplaceAll]);
      Result := StringReplace(Result, '|', ' / ', [rfReplaceAll]);
    end;
  finally
    SL.Free;
  end;
end;

procedure TVenta.AgregarCambioEstado(ATimestamp: TDateTime; const ATsStr,
  AEstadoAnt, AEstadoNvo, AEvidencia, AArchivo: string; ALinea: Integer);
var
  C: TCambioEstado;
begin
  C := TCambioEstado.Create;
  C.Timestamp := ATimestamp;
  C.TimestampStr := ATsStr;
  C.EstadoAnterior := AEstadoAnt;
  C.EstadoNuevo := AEstadoNvo;
  C.Evidencia := AEvidencia;
  C.Archivo := AArchivo;
  C.Linea := ALinea;
  CambiosEstado.Add(C);
end;

procedure TVenta.AgregarComando(ATimestamp: TDateTime; const ATsStr,
  ATipo, ADetalle, AArchivo: string; ALinea: Integer);
var
  E: TEventoComando;
begin
  E := TEventoComando.Create;
  E.Timestamp := ATimestamp;
  E.TimestampStr := ATsStr;
  E.Tipo := ATipo;
  E.Detalle := ADetalle;
  E.Archivo := AArchivo;
  E.Linea := ALinea;
  Comandos.Add(E);
end;

procedure TVenta.AgregarTrama(const AArchivo: string; ALinea: Integer;
  const ATexto: string);
var
  L: TLineaLogRef;
begin
  // Limite prudente por venta para evitar consumo excesivo si una venta dura horas
  if Tramas.Count >= 2000 then
    Exit;
  L := TLineaLogRef.Create;
  L.Archivo := AArchivo;
  L.Linea := ALinea;
  L.Texto := ATexto;
  Tramas.Add(L);
end;

{ TIncidencia }

function TIncidencia.SeveridadTexto: string;
begin
  case Severidad of
    siInfo: Result := 'Info';
    siAdvertencia: Result := 'Advertencia';
    siError: Result := 'Error';
  else
    Result := 'Info';
  end;
end;

{ TResultadoAnalisis }

constructor TResultadoAnalisis.Create;
begin
  inherited Create;
  Ventas := TObjectList.Create(True);
  Incidencias := TObjectList.Create(True);
  ResumenPosiciones := TObjectList.Create(True);
end;

destructor TResultadoAnalisis.Destroy;
begin
  ResumenPosiciones.Free;
  Incidencias.Free;
  Ventas.Free;
  inherited Destroy;
end;

procedure TResultadoAnalisis.Limpiar;
begin
  MarcaDetectada := '';
  VersionModulo := '';
  RutaOrigen := '';
  ArchivosProcesados := 0;
  TotalLineas := 0;
  TamanoTotalBytes := 0;
  FechaMin := 0;
  FechaMax := 0;
  TiempoMs := 0;
  Ventas.Clear;
  Incidencias.Clear;
  ResumenPosiciones.Clear;
end;

procedure TResultadoAnalisis.CalcularResumenes;
var
  I, J, PosNum: Integer;
  V: TVenta;
  IncItem: TIncidencia;
  R: TResumenPosicion;

  function BuscarOCrearPos(APos: Integer): TResumenPosicion;
  var
    K: Integer;
  begin
    for K := 0 to ResumenPosiciones.Count - 1 do
    begin
      Result := TResumenPosicion(ResumenPosiciones[K]);
      if Result.Posicion = APos then
        Exit;
    end;
    Result := TResumenPosicion.Create;
    Result.Posicion := APos;
    ResumenPosiciones.Add(Result);
  end;

begin
  ResumenPosiciones.Clear;

  for I := 0 to Ventas.Count - 1 do
  begin
    V := TVenta(Ventas[I]);
    R := BuscarOCrearPos(V.Posicion);
    Inc(R.TotalVentas);
    case V.TipoVenta of
      tvDirecta: Inc(R.Directas);
      tvPresetImporte: Inc(R.PresetImporte);
      tvPresetLitros: Inc(R.PresetLitros);
    end;
    if V.TieneVolTotalizador and (V.VolTotalizador > 0) then
      R.VolumenTotal := R.VolumenTotal + V.VolTotalizador
    else
      R.VolumenTotal := R.VolumenTotal + V.VolDisplay;
    R.ImporteTotal := R.ImporteTotal + V.Importe;
    if V.TieneAlertas then
      Inc(R.VentasConAlerta);
  end;

  for I := 0 to Incidencias.Count - 1 do
  begin
    IncItem := TIncidencia(Incidencias[I]);
    PosNum := IncItem.Posicion;
    if PosNum > 0 then
    begin
      R := BuscarOCrearPos(PosNum);
      if SameText(IncItem.Tipo, 'Reset') then
        Inc(R.CantResets)
      else if SameText(IncItem.Tipo, 'Error Checksum') then
        Inc(R.CantChecksum)
      else if SameText(IncItem.Tipo, 'Sin Comunicacion') then
        Inc(R.CantSinCom);
    end;
  end;

  // Ordenar por numero de posicion
  for I := 0 to ResumenPosiciones.Count - 2 do
    for J := I + 1 to ResumenPosiciones.Count - 1 do
      if TResumenPosicion(ResumenPosiciones[J]).Posicion <
         TResumenPosicion(ResumenPosiciones[I]).Posicion then
        ResumenPosiciones.Exchange(I, J);
end;

function TResultadoAnalisis.ContarPorTipo(ATipo: TTipoVenta): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Ventas.Count - 1 do
    if TVenta(Ventas[I]).TipoVenta = ATipo then
      Inc(Result);
end;

function TResultadoAnalisis.ContarVentasConAlerta: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Ventas.Count - 1 do
    if TVenta(Ventas[I]).TieneAlertas then
      Inc(Result);
end;

function TResultadoAnalisis.ContarIncidenciasTipo(const ATipo: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Incidencias.Count - 1 do
    if SameText(TIncidencia(Incidencias[I]).Tipo, ATipo) then
      Inc(Result);
end;

end.
