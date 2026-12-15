unit UParserBase;

interface

uses
  SysUtils, Classes, UVentaModelo;

type
  TMarcaDriver = (
    mdAuto,
    mdWayne,     // 1
    mdBennett,   // 2
    mdTeam,      // 3
    mdPam,       // 4
    mdHongyang,  // 5
    mdGilbarco,  // 6
    mdWayne2W    // 9
  );

  TProgresoAnalisisEvent = procedure(ArchivoActual, TotalArchivos: Integer;
    const NombreArchivo: string) of object;

  TParserBase = class
  protected
    FResultado: TResultadoAnalisis;
    procedure IniciarAnalisis; virtual;
    procedure AlDetectarBrecha(ATsAnterior, ATsNuevo: TDateTime;
      const AArchivoNuevo: string; ALinea: Integer); virtual;
    procedure ProcesarLinea(const AArchivo: string; ANumLinea: Integer;
      ATimestamp: TDateTime; const ATsStr, AResto, ALineaCompleta: string); virtual; abstract;
    procedure FinalizarAnalisis; virtual;
    procedure RegistrarIncidencia(ATimestamp: TDateTime; const ATsStr: string;
      APosicion: Integer; const ATipo: string; ASeveridad: TSeveridadIncidencia;
      const ADescripcion, AArchivo: string; ALinea: Integer);
  public
    function NombreMarca: string; virtual; abstract;
    procedure AnalizarArchivos(const AArchivos: TStrings;
      AResultado: TResultadoAnalisis; OnProgreso: TProgresoAnalisisEvent = nil);
  end;

function ClaveMarca(AMarca: TMarcaDriver): Integer;
function MarcaTexto(AMarca: TMarcaDriver): string;
function TextoAMarca(const ATexto: string): TMarcaDriver;
function MarcaImplementada(AMarca: TMarcaDriver): Boolean;
function CrearParserPorMarca(AMarca: TMarcaDriver): TParserBase;

implementation

uses
  Windows, UOrigenLogs,
  UParserWayne, UParserBennett, UParserTeam, UParserPam,
  UParserHongyang, UParserGilbarco, UParserWayne2W;

function ClaveMarca(AMarca: TMarcaDriver): Integer;
begin
  case AMarca of
    mdWayne: Result := 1;
    mdBennett: Result := 2;
    mdTeam: Result := 3;
    mdPam: Result := 4;
    mdHongyang: Result := 5;
    mdGilbarco: Result := 6;
    mdWayne2W: Result := 9;
  else
    Result := 0;
  end;
end;

function MarcaTexto(AMarca: TMarcaDriver): string;
begin
  case AMarca of
    mdAuto: Result := 'Autodetectar';
    mdWayne: Result := 'WAYNE';
    mdBennett: Result := 'BENNETT';
    mdTeam: Result := 'TEAM';
    mdPam: Result := 'PAM';
    mdHongyang: Result := 'HONGYANG';
    mdGilbarco: Result := 'GILBARCO2W';
    mdWayne2W: Result := 'WAYNE2W';
  else
    Result := 'Autodetectar';
  end;
end;

function TextoAMarca(const ATexto: string): TMarcaDriver;
var
  S: string;
begin
  S := UpperCase(Trim(ATexto));
  if S = 'WAYNE' then Result := mdWayne
  else if S = 'BENNETT' then Result := mdBennett
  else if S = 'TEAM' then Result := mdTeam
  else if S = 'PAM' then Result := mdPam
  else if S = 'HONGYANG' then Result := mdHongyang
  else if (S = 'GILBARCO2W') or (S = 'GILBARCO') then Result := mdGilbarco
  else if S = 'WAYNE2W' then Result := mdWayne2W
  else Result := mdAuto;
end;

function MarcaImplementada(AMarca: TMarcaDriver): Boolean;
begin
  Result := (AMarca <> mdAuto);
end;

function CrearParserPorMarca(AMarca: TMarcaDriver): TParserBase;
begin
  case AMarca of
    mdWayne: Result := TParserWayne.Create;
    mdBennett: Result := TParserBennett.Create;
    mdTeam: Result := TParserTeam.Create;
    mdPam: Result := TParserPam.Create;
    mdHongyang: Result := TParserHongyang.Create;
    mdGilbarco: Result := TParserGilbarco.Create;
    mdWayne2W: Result := TParserWayne2W.Create;
  else
    raise Exception.CreateFmt('El parser para la marca "%s" no esta disponible.',
      [MarcaTexto(AMarca)]);
  end;
end;

{ TParserBase }

procedure TParserBase.IniciarAnalisis;
begin
  // Override opcional
end;

procedure TParserBase.AlDetectarBrecha(ATsAnterior, ATsNuevo: TDateTime;
  const AArchivoNuevo: string; ALinea: Integer);
begin
  // Override opcional
end;

procedure TParserBase.FinalizarAnalisis;
begin
  // Override opcional
end;

procedure TParserBase.RegistrarIncidencia(ATimestamp: TDateTime;
  const ATsStr: string; APosicion: Integer; const ATipo: string;
  ASeveridad: TSeveridadIncidencia; const ADescripcion, AArchivo: string;
  ALinea: Integer);
var
  IncItem: TIncidencia;
begin
  IncItem := TIncidencia.Create;
  IncItem.Timestamp := ATimestamp;
  IncItem.TimestampStr := ATsStr;
  IncItem.Posicion := APosicion;
  IncItem.Tipo := ATipo;
  IncItem.Severidad := ASeveridad;
  IncItem.Descripcion := ADescripcion;
  IncItem.Archivo := AArchivo;
  IncItem.Linea := ALinea;
  FResultado.Incidencias.Add(IncItem);
end;

procedure TParserBase.AnalizarArchivos(const AArchivos: TStrings;
  AResultado: TResultadoAnalisis; OnProgreso: TProgresoAnalisisEvent);
var
  I, NumLinea: Integer;
  F: TextFile;
  Buf: array[0..65535] of Byte;
  Linea, TsStr, Resto, NombreArch, M, V: string;
  Ts, UltimoTs, CorteSolapamiento: TDateTime;
  EnSolapamiento: Boolean;
  TIni: Cardinal;
begin
  FResultado := AResultado;
  TIni := GetTickCount;
  UltimoTs := 0;

  IniciarAnalisis;

  for I := 0 to AArchivos.Count - 1 do
  begin
    NombreArch := ExtractFileName(AArchivos[I]);
    if Assigned(OnProgreso) then
      OnProgreso(I + 1, AArchivos.Count, NombreArch);

    AssignFile(F, AArchivos[I]);
    {$I-}
    Reset(F);
    {$I+}
    if IOResult <> 0 then
      Continue;

    // Los archivos LogDisp*.txt guardan un buffer rodante y se traslapan entre si:
    // al iniciar cada archivo nuevo se omiten las lineas ya cubiertas por el archivo anterior.
    CorteSolapamiento := UltimoTs;
    EnSolapamiento := (CorteSolapamiento > 0);

    try
      SetTextBuf(F, Buf);
      NumLinea := 0;
      while not Eof(F) do
      begin
        ReadLn(F, Linea);
        Inc(NumLinea);

        if ParsearTimestampLog(Linea, Ts, TsStr, Resto) then
        begin
          if EnSolapamiento then
          begin
            if Ts <= CorteSolapamiento then
              Continue
            else
            begin
              EnSolapamiento := False;
              if (Ts - CorteSolapamiento) * 86400 > 10.0 then
                AlDetectarBrecha(CorteSolapamiento, Ts, NombreArch, NumLinea);
            end;
          end;
          if Ts > UltimoTs then
            UltimoTs := Ts;
          if (FResultado.FechaMin = 0) or (Ts < FResultado.FechaMin) then
            FResultado.FechaMin := Ts;
          if Ts > FResultado.FechaMax then
            FResultado.FechaMax := Ts;
        end
        else
        begin
          if EnSolapamiento then
            Continue;
          Ts := UltimoTs;
          TsStr := '';
          Resto := Linea;
        end;

        Inc(FResultado.TotalLineas);

        if (FResultado.VersionModulo = '') and (Pos('Modulo:', Resto) > 0) then
          if DetectarMarcaDesdeModulo(Resto, M, V) then
          begin
            if FResultado.MarcaDetectada = '' then
              FResultado.MarcaDetectada := M;
            FResultado.VersionModulo := V;
          end;

        ProcesarLinea(NombreArch, NumLinea, Ts, TsStr, Resto, Linea);
      end;
      Inc(FResultado.ArchivosProcesados);
    finally
      CloseFile(F);
    end;
  end;

  FinalizarAnalisis;
  FResultado.CalcularResumenes;
  FResultado.TiempoMs := GetTickCount - TIni;
end;

end.
