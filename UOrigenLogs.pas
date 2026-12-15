unit UOrigenLogs;

interface

uses
  Windows, SysUtils, Classes;

type
  TProgresoOrigenEvent = procedure(const AFase: string; Actual, Total: Integer;
    const Detalle: string) of object;

  TInfoArchivoLog = class
  public
    RutaCompleta: string;
    NombreArchivo: string;
    TamanoBytes: Int64;
    PrimerTimestamp: TDateTime;
    ModuloDetectado: string;
    MarcaDetectada: string;
    VersionDetectada: string;
    Analizable: Boolean;
    MotivoIgnorado: string;
  end;

  TOrigenLogs = class
  private
    FCarpetaTemporal: string;
    FArchivos: TStringList; // Objects[] = TInfoArchivoLog (solo analizables)
    FIgnorados: TStringList; // Objects[] = TInfoArchivoLog (no analizables)
    FRutaOrigen: string;
    FEsComprimido: Boolean;
    FMarcaDetectada: string;
    FVersionDetectada: string;
    FTamanoTotalBytes: Int64;
    FOnProgreso: TProgresoOrigenEvent;
    procedure NotificarProgreso(const AFase: string; Actual, Total: Integer;
      const Detalle: string);
    procedure LimpiarTemporal;
    procedure LimpiarListas;
    procedure RecolectarArchivosTxt(const ACarpeta: string);
    procedure AgregarArchivoIndividual(const ARuta: string);
    procedure AnalizarMetadatosYOrdenar;
    function ExtraerConUnrarDll(const AArchivoRar, ADestino: string;
      out AError: string): Boolean;
    function ExtraerConHerramientaExterna(const AArchivo, ADestino: string;
      out AError: string): Boolean;
    function ExtraerZipConShell(const AArchivoZip, ADestino: string;
      out AError: string): Boolean;
    function EjecutarProcesoEsperar(const ACmdLine: string;
      out AExitCode: DWORD): Boolean;
    procedure BorrarCarpetaRecursiva(const ACarpeta: string);
  public
    constructor Create;
    destructor Destroy; override;
    function CargarCarpeta(const ACarpeta: string; out AError: string): Boolean;
    function CargarComprimido(const AArchivo: string; out AError: string): Boolean;
    function CargarArchivos(const ARutas: TStrings; out AError: string): Boolean;
    function ObtenerListaRutas(const AMarcaFiltro: string = ''): TStringList;
    property Archivos: TStringList read FArchivos;
    property ArchivosIgnorados: TStringList read FIgnorados;
    property RutaOrigen: string read FRutaOrigen;
    property EsComprimido: Boolean read FEsComprimido;
    property MarcaDetectada: string read FMarcaDetectada;
    property VersionDetectada: string read FVersionDetectada;
    property TamanoTotalBytes: Int64 read FTamanoTotalBytes;
    property OnProgreso: TProgresoOrigenEvent read FOnProgreso write FOnProgreso;
  end;

function ParsearTimestampLog(const ALinea: string; out ATs: TDateTime;
  out ATsStr, AResto: string): Boolean;
function DetectarMarcaDesdeModulo(const ALinea: string;
  out AMarca, AVersion: string): Boolean;
function EsMarcaSoportada(const AMarca: string): Boolean;
function EsArchivoComprimido(const AArchivo: string): Boolean;

implementation

uses
  ShellAPI, ComObj, ActiveX, DateUtils;

{ === UnRAR.dll dynamic API definitions (32-bit) === }
const
  RAR_OM_EXTRACT = 1;
  RAR_EXTRACT    = 2;
  ERAR_END_ARCHIVE = 10;

type
  TRAROpenArchiveDataEx = packed record
    ArcName: PAnsiChar;
    ArcNameW: PWideChar;
    OpenMode: Cardinal;
    OpenResult: Cardinal;
    CmtBuf: PAnsiChar;
    CmtBufSize: Cardinal;
    CmtSize: Cardinal;
    CmtState: Cardinal;
    Flags: Cardinal;
    Callback: Pointer;
    UserData: LongInt;
    Reserved: array[0..27] of Cardinal;
  end;
  PRAROpenArchiveDataEx = ^TRAROpenArchiveDataEx;

  TRARHeaderDataEx = packed record
    ArcName: array[0..1023] of AnsiChar;
    ArcNameW: array[0..1023] of WideChar;
    FileName: array[0..1023] of AnsiChar;
    FileNameW: array[0..1023] of WideChar;
    Flags: Cardinal;
    PackSize: Cardinal;
    PackSizeHigh: Cardinal;
    UnpSize: Cardinal;
    UnpSizeHigh: Cardinal;
    HostOS: Cardinal;
    FileCRC: Cardinal;
    FileTime: Cardinal;
    UnpVer: Cardinal;
    Method: Cardinal;
    FileAttr: Cardinal;
    CmtBuf: PAnsiChar;
    CmtBufSize: Cardinal;
    CmtSize: Cardinal;
    CmtState: Cardinal;
    DictSize: Cardinal;
    HashType: Cardinal;
    Hash: array[0..31] of Byte;
    RedirType: Cardinal;
    RedirName: PWideChar;
    RedirNameSize: Cardinal;
    DirTarget: Cardinal;
    MtimeLow: Cardinal;
    MtimeHigh: Cardinal;
    CtimeLow: Cardinal;
    CtimeHigh: Cardinal;
    AtimeLow: Cardinal;
    AtimeHigh: Cardinal;
    ArcNameEx: array[0..1023] of WideChar;
    FileNameEx: array[0..1023] of WideChar;
  end;
  PRARHeaderDataEx = ^TRARHeaderDataEx;

  TRAROpenArchiveEx = function(ArchiveData: PRAROpenArchiveDataEx): THandle; stdcall;
  TRARCloseArchive  = function(hArcData: THandle): Integer; stdcall;
  TRARReadHeaderEx  = function(hArcData: THandle; HeaderData: PRARHeaderDataEx): Integer; stdcall;
  TRARProcessFile   = function(hArcData: THandle; Operation: Integer;
    DestPath, DestName: PAnsiChar): Integer; stdcall;

function MesAbreviadoANum(const AMes: string): Integer;
var
  M: string;
begin
  M := UpperCase(Trim(AMes));
  if (M = 'ENE') or (M = 'JAN') then Result := 1
  else if M = 'FEB' then Result := 2
  else if M = 'MAR' then Result := 3
  else if (M = 'ABR') or (M = 'APR') then Result := 4
  else if M = 'MAY' then Result := 5
  else if M = 'JUN' then Result := 6
  else if M = 'JUL' then Result := 7
  else if (M = 'AGO') or (M = 'AUG') then Result := 8
  else if (M = 'SEP') or (M = 'SET') then Result := 9
  else if M = 'OCT' then Result := 10
  else if M = 'NOV' then Result := 11
  else if (M = 'DIC') or (M = 'DEC') then Result := 12
  else Result := StrToIntDef(M, 0);
end;

function ParsearTimestampLog(const ALinea: string; out ATs: TDateTime;
  out ATsStr, AResto: string): Boolean;
var
  Dia, Mes, Anio, Hora, Min, Seg, MSeg: Word;
  P: Integer;
begin
  Result := False;
  ATs := 0;
  ATsStr := '';
  AResto := ALinea;

  // Formato esperado: "11/Dic/2026 04:35:05.559 ..." (minimo 24 chars)
  // o "11/12/2026 04:35:05.559 ..."
  if Length(ALinea) < 20 then
    Exit;

  if (ALinea[3] = '/') and (ALinea[7] = '/') and (ALinea[12] = ' ') and
     (ALinea[15] = ':') and (ALinea[18] = ':') then
  begin
    Dia := StrToIntDef(Copy(ALinea, 1, 2), 0);
    Mes := MesAbreviadoANum(Copy(ALinea, 4, 3));
    Anio := StrToIntDef(Copy(ALinea, 8, 4), 0);
    Hora := StrToIntDef(Copy(ALinea, 13, 2), 99);
    Min := StrToIntDef(Copy(ALinea, 16, 2), 99);
    Seg := StrToIntDef(Copy(ALinea, 19, 2), 99);
    MSeg := 0;
    P := 21;
    if (Length(ALinea) >= 24) and (ALinea[21] = '.') then
    begin
      MSeg := StrToIntDef(Copy(ALinea, 22, 3), 0);
      P := 25;
    end;
    if (Dia in [1..31]) and (Mes in [1..12]) and (Anio >= 2000) and
       (Hora <= 23) and (Min <= 59) and (Seg <= 59) then
    begin
      if TryEncodeDateTime(Anio, Mes, Dia, Hora, Min, Seg, MSeg, ATs) then
      begin
        ATsStr := Trim(Copy(ALinea, 1, P - 1));
        AResto := TrimLeft(Copy(ALinea, P, MaxInt));
        Result := True;
      end;
    end;
  end
  else if (ALinea[3] = '/') and (ALinea[6] = '/') and (ALinea[11] = ' ') and
          (ALinea[14] = ':') and (ALinea[17] = ':') then
  begin
    Dia := StrToIntDef(Copy(ALinea, 1, 2), 0);
    Mes := StrToIntDef(Copy(ALinea, 4, 2), 0);
    Anio := StrToIntDef(Copy(ALinea, 7, 4), 0);
    Hora := StrToIntDef(Copy(ALinea, 12, 2), 99);
    Min := StrToIntDef(Copy(ALinea, 15, 2), 99);
    Seg := StrToIntDef(Copy(ALinea, 18, 2), 99);
    MSeg := 0;
    P := 20;
    if (Length(ALinea) >= 23) and (ALinea[20] = '.') then
    begin
      MSeg := StrToIntDef(Copy(ALinea, 21, 3), 0);
      P := 24;
    end;
    if (Dia in [1..31]) and (Mes in [1..12]) and (Anio >= 2000) and
       (Hora <= 23) and (Min <= 59) and (Seg <= 59) then
    begin
      if TryEncodeDateTime(Anio, Mes, Dia, Hora, Min, Seg, MSeg, ATs) then
      begin
        ATsStr := Trim(Copy(ALinea, 1, P - 1));
        AResto := TrimLeft(Copy(ALinea, P, MaxInt));
        Result := True;
      end;
    end;
  end;
end;

function DetectarMarcaDesdeModulo(const ALinea: string;
  out AMarca, AVersion: string): Boolean;
var
  P, P2: Integer;
  S, ModName: string;
begin
  Result := False;
  AMarca := '';
  AVersion := '';
  P := Pos('Modulo:', ALinea);
  if P = 0 then
    Exit;

  S := Trim(Copy(ALinea, P + 7, MaxInt));
  P2 := Pos('|', S);
  if P2 > 0 then
    ModName := UpperCase(Trim(Copy(S, 1, P2 - 1)))
  else
    ModName := UpperCase(Trim(S));

  if ModName = 'UIGASTEAM' then AMarca := 'TEAM'
  else if ModName = 'UIGASWAYNE' then AMarca := 'WAYNE'
  else if ModName = 'UIGASWAYNE2W' then AMarca := 'WAYNE2W'
  else if (ModName = 'UIGASGILBARCO') or (ModName = 'UIGASGILBARCO2W') then AMarca := 'GILBARCO2W'
  else if ModName = 'UIGASBENNETT' then AMarca := 'BENNETT'
  else if ModName = 'UIGASPAM' then AMarca := 'PAM'
  else if ModName = 'UIGASHONGYANG' then AMarca := 'HONGYANG'
  else if ModName = 'UIGASKAIROS' then AMarca := 'KAIROS'
  else if ModName = 'UIGASTRITON' then AMarca := 'TRITON'
  else AMarca := ModName;

  P := Pos('Version archivo:', ALinea);
  if P > 0 then
  begin
    S := Trim(Copy(ALinea, P + 16, MaxInt));
    P2 := Pos('|', S);
    if P2 > 0 then
      AVersion := Trim(Copy(S, 1, P2 - 1))
    else
      AVersion := Trim(S);
  end;

  Result := (AMarca <> '');
end;

function EsMarcaSoportada(const AMarca: string): Boolean;
var
  S: string;
begin
  S := UpperCase(Trim(AMarca));
  Result := (S = 'WAYNE') or (S = 'BENNETT') or (S = 'TEAM') or
            (S = 'PAM') or (S = 'HONGYANG') or (S = 'GILBARCO2W') or
            (S = 'WAYNE2W');
end;

function EsArchivoComprimido(const AArchivo: string): Boolean;
var
  Ext: string;
begin
  Ext := LowerCase(ExtractFileExt(AArchivo));
  Result := (Ext = '.rar') or (Ext = '.zip') or (Ext = '.7z');
end;

function EsLineaComunicacionDriver(const AResto: string): Boolean;
var
  L: Integer;
begin
  Result := False;
  L := Length(AResto);
  if L < 2 then
    Exit;
  if ((AResto[1] = 'E') or (AResto[1] = 'R') or (AResto[1] = 'C')) and (AResto[2] = ' ') then
  begin
    Result := True;
    Exit;
  end;
  if (Copy(AResto, 1, 2) = 'E>') or (Copy(AResto, 1, 2) = 'R>') or
     (Copy(AResto, 1, 3) = 'R*>') or (Copy(AResto, 1, 2) = '>>') then
  begin
    Result := True;
    Exit;
  end;
  if (Copy(AResto, 1, 13) = 'Estatus Disp:') or
     (Copy(AResto, 1, 13) = 'GUARDA VENTA ') or
     (Copy(AResto, 1, 4) = 'OCC ') or (Copy(AResto, 1, 4) = 'OCL ') or
     (Copy(AResto, 1, 12) = 'FIN DE VENTA') or
     (Copy(AResto, 1, 8) = 'PosCiclo') then
    Result := True;
end;

function DetectarMarcaPorContenido(const AResto: string): string;
begin
  Result := '';
  if (Copy(AResto, 1, 7) = 'E <STX>') or (Copy(AResto, 1, 7) = 'R <STX>') then
    Result := 'WAYNE'
  else if (Copy(AResto, 1, 2) = 'E ') and (Pos('  >>A', AResto) > 0) then
    Result := 'HONGYANG'
  else if (Copy(AResto, 1, 24) = 'Se solicito estatus Pos:') or
          (Pos('Lee Venta Proc(6):', AResto) > 0) or
          (Pos('Lee Venta Proc(8):', AResto) > 0) or
          (Pos('FIN DE VENTA(6):', AResto) > 0) or
          (Pos('FIN DE VENTA(8):', AResto) > 0) then
    Result := 'GILBARCO2W'
  else if (Copy(AResto, 1, 10) = 'PosCiclo: ') and (Pos('NumPaso: ', AResto) > 0) then
    Result := 'WAYNE2W';
end;

{ TOrigenLogs }

constructor TOrigenLogs.Create;
begin
  inherited Create;
  FArchivos := TStringList.Create;
  FIgnorados := TStringList.Create;
end;

procedure TOrigenLogs.LimpiarListas;
var
  I: Integer;
begin
  for I := 0 to FArchivos.Count - 1 do
    FArchivos.Objects[I].Free;
  FArchivos.Clear;
  for I := 0 to FIgnorados.Count - 1 do
    FIgnorados.Objects[I].Free;
  FIgnorados.Clear;
  FTamanoTotalBytes := 0;
  FMarcaDetectada := '';
  FVersionDetectada := '';
end;

destructor TOrigenLogs.Destroy;
begin
  LimpiarTemporal;
  LimpiarListas;
  FArchivos.Free;
  FIgnorados.Free;
  inherited Destroy;
end;

procedure TOrigenLogs.BorrarCarpetaRecursiva(const ACarpeta: string);
var
  SR: TSearchRec;
  Ruta: string;
begin
  if (ACarpeta = '') or (not DirectoryExists(ACarpeta)) then
    Exit;
  Ruta := IncludeTrailingPathDelimiter(ACarpeta);
  if FindFirst(Ruta + '*.*', faAnyFile, SR) = 0 then
  begin
    try
      repeat
        if (SR.Name <> '.') and (SR.Name <> '..') then
        begin
          if (SR.Attr and faDirectory) <> 0 then
            BorrarCarpetaRecursiva(Ruta + SR.Name)
          else
          begin
            FileSetAttr(Ruta + SR.Name, 0);
            DeleteFile(Ruta + SR.Name);
          end;
        end;
      until FindNext(SR) <> 0;
    finally
      FindClose(SR);
    end;
  end;
  RemoveDir(ACarpeta);
end;

procedure TOrigenLogs.LimpiarTemporal;
begin
  if (FCarpetaTemporal <> '') and DirectoryExists(FCarpetaTemporal) then
    BorrarCarpetaRecursiva(FCarpetaTemporal);
  FCarpetaTemporal := '';
end;

procedure TOrigenLogs.NotificarProgreso(const AFase: string; Actual, Total: Integer;
  const Detalle: string);
begin
  if Assigned(FOnProgreso) then
    FOnProgreso(AFase, Actual, Total, Detalle);
end;

procedure TOrigenLogs.RecolectarArchivosTxt(const ACarpeta: string);
var
  SR: TSearchRec;
  Ruta: string;
  Info: TInfoArchivoLog;
begin
  Ruta := IncludeTrailingPathDelimiter(ACarpeta);
  if FindFirst(Ruta + '*.*', faAnyFile, SR) = 0 then
  begin
    try
      repeat
        if (SR.Name <> '.') and (SR.Name <> '..') then
        begin
          if (SR.Attr and faDirectory) <> 0 then
            RecolectarArchivosTxt(Ruta + SR.Name)
          else if SameText(ExtractFileExt(SR.Name), '.txt') then
          begin
            if FArchivos.IndexOf(Ruta + SR.Name) < 0 then
            begin
              Info := TInfoArchivoLog.Create;
              Info.RutaCompleta := Ruta + SR.Name;
              Info.NombreArchivo := SR.Name;
              Info.TamanoBytes := SR.Size;
              Info.PrimerTimestamp := 0;
              FArchivos.AddObject(Info.RutaCompleta, Info);
              Inc(FTamanoTotalBytes, SR.Size);
            end;
          end;
        end;
      until FindNext(SR) <> 0;
    finally
      FindClose(SR);
    end;
  end;
end;

procedure TOrigenLogs.AgregarArchivoIndividual(const ARuta: string);
var
  SR: TSearchRec;
  Info: TInfoArchivoLog;
  Tamano: Int64;
  Ext: string;
begin
  if not FileExists(ARuta) then
    Exit;

  Tamano := 0;
  if FindFirst(ARuta, faAnyFile, SR) = 0 then
  begin
    Tamano := SR.Size;
    FindClose(SR);
  end;

  Ext := ExtractFileExt(ARuta);
  if SameText(Ext, '.txt') then
  begin
    if FArchivos.IndexOf(ARuta) >= 0 then
      Exit;
    Info := TInfoArchivoLog.Create;
    Info.RutaCompleta := ARuta;
    Info.NombreArchivo := ExtractFileName(ARuta);
    Info.TamanoBytes := Tamano;
    Info.PrimerTimestamp := 0;
    FArchivos.AddObject(Info.RutaCompleta, Info);
    Inc(FTamanoTotalBytes, Tamano);
  end
  else
  begin
    if FIgnorados.IndexOf(ARuta) >= 0 then
      Exit;
    Info := TInfoArchivoLog.Create;
    Info.RutaCompleta := ARuta;
    Info.NombreArchivo := ExtractFileName(ARuta);
    Info.TamanoBytes := Tamano;
    Info.PrimerTimestamp := 0;
    Info.Analizable := False;
    if Ext <> '' then
      Info.MotivoIgnorado := 'Extension no analizable (' + Ext + ')'
    else
      Info.MotivoIgnorado := 'Archivo sin extension .txt';
    FIgnorados.AddObject(Info.RutaCompleta, Info);
  end;
end;

procedure TOrigenLogs.AnalizarMetadatosYOrdenar;
var
  I, J: Integer;
  Info: TInfoArchivoLog;
  F: TextFile;
  Buf: array[0..65535] of Byte;
  Linea, TsStr, Resto, M, V, NombreUp, ModRaw: string;
  Ts: TDateTime;
  PMod, P2: Integer;
  LineasConTs, LineasBridge, LineasComandos, LineasDriver: Integer;
  MarcaNoSoportada: string;
begin
  FMarcaDetectada := '';
  FVersionDetectada := '';
  MarcaNoSoportada := '';

  for I := 0 to FArchivos.Count - 1 do
  begin
    Info := TInfoArchivoLog(FArchivos.Objects[I]);
    NotificarProgreso('Preparando logs', I + 1, FArchivos.Count, Info.NombreArchivo);
    Info.ModuloDetectado := '';
    Info.MarcaDetectada := '';
    Info.VersionDetectada := '';
    Info.Analizable := False;
    Info.MotivoIgnorado := '';

    LineasConTs := 0;
    LineasBridge := 0;
    LineasComandos := 0;
    LineasDriver := 0;

    AssignFile(F, Info.RutaCompleta);
    {$I-}
    Reset(F);
    {$I+}
    if IOResult = 0 then
    begin
      try
        SetTextBuf(F, Buf);
        while not Eof(F) do
        begin
          ReadLn(F, Linea);
          if ParsearTimestampLog(Linea, Ts, TsStr, Resto) then
          begin
            Inc(LineasConTs);
            if Info.PrimerTimestamp = 0 then
              Info.PrimerTimestamp := Ts;
          end
          else
            Resto := Linea;

          PMod := Pos('Modulo:', Resto);
          if (Info.ModuloDetectado = '') and (PMod > 0) then
          begin
            ModRaw := Trim(Copy(Resto, PMod + 7, MaxInt));
            P2 := Pos('|', ModRaw);
            if P2 > 0 then
              ModRaw := UpperCase(Trim(Copy(ModRaw, 1, P2 - 1)))
            else
              ModRaw := UpperCase(Trim(ModRaw));
            Info.ModuloDetectado := ModRaw;

            if DetectarMarcaDesdeModulo(Resto, M, V) then
            begin
              Info.MarcaDetectada := M;
              Info.VersionDetectada := V;
            end;
          end;

          if LineasConTs <= 200 then
          begin
            if (Pos('DISPENSERS|', Resto) > 0) or (Pos('TANKS|', Resto) > 0) or
               (Pos('{"Estado":', Resto) > 0) then
              Inc(LineasBridge)
            else if (Pos('Folio:', Resto) > 0) and (Pos('Comando:', Resto) > 0) then
              Inc(LineasComandos)
            else if EsLineaComunicacionDriver(Resto) then
            begin
              Inc(LineasDriver);
              if Info.MarcaDetectada = '' then
              begin
                M := DetectarMarcaPorContenido(Resto);
                if M <> '' then
                  Info.MarcaDetectada := M;
              end;
            end;
          end;

          if (Info.PrimerTimestamp > 0) and (Info.ModuloDetectado <> '') and
             (LineasConTs >= 20) then
            Break;
        end;
      finally
        CloseFile(F);
      end;
    end
    else
    begin
      Info.MotivoIgnorado := 'No se pudo abrir el archivo';
      Continue;
    end;

    // Clasificar el archivo como analizable o ignorado
    NombreUp := UpperCase(Info.NombreArchivo);
    if (Pos('LOGDISPPETRES', NombreUp) = 1) or
       ((LineasBridge > 0) and (LineasDriver = 0)) then
    begin
      Info.Analizable := False;
      if Pos('LOGDISPPETRES', NombreUp) = 1 then
        Info.MotivoIgnorado := 'Log de peticiones/respuestas (PetRes, no es log serial de driver)'
      else
        Info.MotivoIgnorado := 'Log de OpenGas/Bridge (no es log de driver)';
    end
    else if (Pos('LOGDISPCOMANDOS', NombreUp) = 1) or
            ((LineasComandos > 0) and (LineasDriver = 0)) then
    begin
      Info.Analizable := False;
      Info.MotivoIgnorado := 'Log de cola de comandos (no es log de driver)';
    end
    else if Info.ModuloDetectado <> '' then
    begin
      if EsMarcaSoportada(Info.MarcaDetectada) then
      begin
        Info.Analizable := True;
        if FMarcaDetectada = '' then
        begin
          FMarcaDetectada := Info.MarcaDetectada;
          FVersionDetectada := Info.VersionDetectada;
        end;
      end
      else
      begin
        Info.Analizable := False;
        Info.MotivoIgnorado := 'Modulo no analizable (' + Info.ModuloDetectado + ')';
        if (MarcaNoSoportada = '') and
           ((Info.MarcaDetectada = 'KAIROS') or (Info.MarcaDetectada = 'TRITON')) then
          MarcaNoSoportada := Info.MarcaDetectada;
      end;
    end
    else
    begin
      if LineasConTs = 0 then
        Info.MotivoIgnorado := 'Sin formato de log con fecha/hora'
      else if (Pos('LOGOG', NombreUp) = 1) or (Pos('LOGPDISP', NombreUp) = 1) then
        Info.MotivoIgnorado := 'Log de OpenGas/Bridge (no es log de driver)'
      else if LineasDriver = 0 then
        Info.MotivoIgnorado := 'Sin tramas de comunicacion de dispensario'
      else
      begin
        Info.Analizable := True;
        if (FMarcaDetectada = '') and (Info.MarcaDetectada <> '') and
           EsMarcaSoportada(Info.MarcaDetectada) then
          FMarcaDetectada := Info.MarcaDetectada;
      end;
    end;
  end;

  // Separar archivos no analizables hacia FIgnorados y recalcular tamano total
  FTamanoTotalBytes := 0;
  for I := FArchivos.Count - 1 downto 0 do
  begin
    Info := TInfoArchivoLog(FArchivos.Objects[I]);
    if Info.Analizable then
      Inc(FTamanoTotalBytes, Info.TamanoBytes)
    else
    begin
      FIgnorados.AddObject(Info.RutaCompleta, Info);
      FArchivos.Delete(I);
    end;
  end;

  if (FMarcaDetectada = '') and (MarcaNoSoportada <> '') then
    FMarcaDetectada := MarcaNoSoportada;

  // Ordenar cronologicamente por PrimerTimestamp (y por nombre como desempate)
  for I := 0 to FArchivos.Count - 2 do
    for J := I + 1 to FArchivos.Count - 1 do
    begin
      if (TInfoArchivoLog(FArchivos.Objects[J]).PrimerTimestamp <
          TInfoArchivoLog(FArchivos.Objects[I]).PrimerTimestamp) or
         ((TInfoArchivoLog(FArchivos.Objects[J]).PrimerTimestamp =
           TInfoArchivoLog(FArchivos.Objects[I]).PrimerTimestamp) and
          (AnsiCompareText(TInfoArchivoLog(FArchivos.Objects[J]).NombreArchivo,
                           TInfoArchivoLog(FArchivos.Objects[I]).NombreArchivo) < 0)) then
        FArchivos.Exchange(I, J);
    end;
end;

function TOrigenLogs.EjecutarProcesoEsperar(const ACmdLine: string;
  out AExitCode: DWORD): Boolean;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Cmd: string;
  Paso: Integer;
begin
  Result := False;
  AExitCode := 1;
  ZeroMemory(@SI, SizeOf(SI));
  SI.cb := SizeOf(SI);
  SI.dwFlags := STARTF_USESHOWWINDOW;
  SI.wShowWindow := SW_HIDE;
  ZeroMemory(@PI, SizeOf(PI));

  Cmd := ACmdLine;
  UniqueString(Cmd);
  if CreateProcess(nil, PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW,
     nil, nil, SI, PI) then
  begin
    try
      Paso := 0;
      while WaitForSingleObject(PI.hProcess, 80) = WAIT_TIMEOUT do
      begin
        Inc(Paso);
        NotificarProgreso('Descomprimiendo archivo', Paso, 0, '');
      end;
      GetExitCodeProcess(PI.hProcess, AExitCode);
      Result := True;
    finally
      CloseHandle(PI.hProcess);
      CloseHandle(PI.hThread);
    end;
  end;
end;

function TOrigenLogs.ExtraerConUnrarDll(const AArchivoRar, ADestino: string;
  out AError: string): Boolean;
var
  DllPath: string;
  HLib: HMODULE;
  pOpen: TRAROpenArchiveEx;
  pClose: TRARCloseArchive;
  pReadHdr: TRARReadHeaderEx;
  pProc: TRARProcessFile;
  OpenData: TRAROpenArchiveDataEx;
  HdrData: TRARHeaderDataEx;
  HArc: THandle;
  RHCode, PFCode, Cont: Integer;
begin
  Result := False;
  AError := '';
  DllPath := ExtractFilePath(ParamStr(0)) + 'unrar.dll';
  if not FileExists(DllPath) then
    DllPath := 'unrar.dll';

  HLib := LoadLibrary(PChar(DllPath));
  if HLib = 0 then
  begin
    AError := 'unrar.dll no encontrada';
    Exit;
  end;

  try
    @pOpen := GetProcAddress(HLib, 'RAROpenArchiveEx');
    @pClose := GetProcAddress(HLib, 'RARCloseArchive');
    @pReadHdr := GetProcAddress(HLib, 'RARReadHeaderEx');
    @pProc := GetProcAddress(HLib, 'RARProcessFile');
    if not (Assigned(pOpen) and Assigned(pClose) and Assigned(pReadHdr) and Assigned(pProc)) then
    begin
      AError := 'unrar.dll incompatible';
      Exit;
    end;

    ZeroMemory(@OpenData, SizeOf(OpenData));
    OpenData.ArcName := PAnsiChar(AArchivoRar);
    OpenData.OpenMode := RAR_OM_EXTRACT;
    HArc := pOpen(@OpenData);
    if (HArc = 0) or (OpenData.OpenResult <> 0) then
    begin
      AError := 'No se pudo abrir el archivo RAR (codigo ' + IntToStr(OpenData.OpenResult) + ')';
      Exit;
    end;

    try
      Cont := 0;
      ZeroMemory(@HdrData, SizeOf(HdrData));
      RHCode := pReadHdr(HArc, @HdrData);
      while RHCode = 0 do
      begin
        Inc(Cont);
        NotificarProgreso('Descomprimiendo RAR', Cont, 0, ExtractFileName(StrPas(HdrData.FileName)));
        PFCode := pProc(HArc, RAR_EXTRACT, PAnsiChar(ADestino), nil);
        if PFCode <> 0 then
        begin
          AError := 'Error al extraer RAR (codigo ' + IntToStr(PFCode) + ')';
          Exit;
        end;
        ZeroMemory(@HdrData, SizeOf(HdrData));
        RHCode := pReadHdr(HArc, @HdrData);
      end;
      Result := (RHCode = ERAR_END_ARCHIVE);
      if not Result then
        AError := 'Error leyendo encabezado RAR (codigo ' + IntToStr(RHCode) + ')';
    finally
      pClose(HArc);
    end;
  finally
    FreeLibrary(HLib);
  end;
end;

function TOrigenLogs.ExtraerConHerramientaExterna(const AArchivo, ADestino: string;
  out AError: string): Boolean;
var
  ExePath, Cmd: string;
  ExitCode: DWORD;
  AppDir: string;
begin
  Result := False;
  AError := '';
  AppDir := ExtractFilePath(ParamStr(0));

  // Buscar UnRAR.exe / WinRAR.exe / 7z.exe
  if FileExists(AppDir + 'UnRAR.exe') then
    ExePath := AppDir + 'UnRAR.exe'
  else if FileExists('C:\Program Files\WinRAR\UnRAR.exe') then
    ExePath := 'C:\Program Files\WinRAR\UnRAR.exe'
  else if FileExists('C:\Program Files (x86)\WinRAR\UnRAR.exe') then
    ExePath := 'C:\Program Files (x86)\WinRAR\UnRAR.exe'
  else if FileExists('C:\Program Files\WinRAR\WinRAR.exe') then
    ExePath := 'C:\Program Files\WinRAR\WinRAR.exe'
  else if FileExists('C:\Program Files\7-Zip\7z.exe') then
    ExePath := 'C:\Program Files\7-Zip\7z.exe'
  else if FileExists('C:\Program Files (x86)\7-Zip\7z.exe') then
    ExePath := 'C:\Program Files (x86)\7-Zip\7z.exe'
  else
  begin
    AError := 'No se encontro unrar.dll junto al ejecutable ni UnRAR.exe/WinRAR/7-Zip instalado.';
    Exit;
  end;

  if Pos('7z.exe', LowerCase(ExePath)) > 0 then
    Cmd := Format('"%s" x -y -o"%s" "%s"', [ExePath, ExcludeTrailingPathDelimiter(ADestino), AArchivo])
  else
    Cmd := Format('"%s" x -y "%s" "%s"', [ExePath, AArchivo, IncludeTrailingPathDelimiter(ADestino)]);

  if EjecutarProcesoEsperar(Cmd, ExitCode) and (ExitCode = 0) then
    Result := True
  else
    AError := 'Error al descomprimir con ' + ExtractFileName(ExePath) + ' (salida ' + IntToStr(ExitCode) + ')';
end;

function TOrigenLogs.ExtraerZipConShell(const AArchivoZip, ADestino: string;
  out AError: string): Boolean;
var
  Cmd: string;
  ExitCode: DWORD;
begin
  Result := False;
  AError := '';
  // Primero intentar con WinRAR/7z si existe (mas rapido), si no PowerShell Expand-Archive
  if FileExists('C:\Program Files\WinRAR\WinRAR.exe') then
  begin
    Cmd := Format('"C:\Program Files\WinRAR\WinRAR.exe" x -y "%s" "%s"',
      [AArchivoZip, IncludeTrailingPathDelimiter(ADestino)]);
    if EjecutarProcesoEsperar(Cmd, ExitCode) and (ExitCode = 0) then
    begin
      Result := True;
      Exit;
    end;
  end;

  Cmd := Format('powershell.exe -NoProfile -Command "Expand-Archive -LiteralPath ''%s'' -DestinationPath ''%s'' -Force"',
    [AArchivoZip, ExcludeTrailingPathDelimiter(ADestino)]);
  if EjecutarProcesoEsperar(Cmd, ExitCode) and (ExitCode = 0) then
    Result := True
  else
    AError := 'No se pudo descomprimir el archivo ZIP (salida ' + IntToStr(ExitCode) + ')';
end;

function TOrigenLogs.CargarCarpeta(const ACarpeta: string; out AError: string): Boolean;
begin
  Result := False;
  AError := '';
  LimpiarTemporal;
  LimpiarListas;

  if not DirectoryExists(ACarpeta) then
  begin
    AError := 'La carpeta indicada no existe: ' + ACarpeta;
    Exit;
  end;

  FRutaOrigen := ACarpeta;
  FEsComprimido := False;
  RecolectarArchivosTxt(ACarpeta);
  if FArchivos.Count = 0 then
  begin
    AError := 'No se encontraron archivos .txt de log en la carpeta seleccionada.';
    Exit;
  end;

  AnalizarMetadatosYOrdenar;
  if FArchivos.Count = 0 then
  begin
    if FMarcaDetectada <> '' then
      AError := Format('Los logs encontrados corresponden a la marca %s, que no esta soportada (%d archivos ignorados).',
        [FMarcaDetectada, FIgnorados.Count])
    else
      AError := Format('No se encontraron logs de dispensario analizables en la carpeta (%d archivos .txt ignorados).',
        [FIgnorados.Count]);
    Exit;
  end;
  Result := True;
end;

function TOrigenLogs.CargarComprimido(const AArchivo: string; out AError: string): Boolean;
var
  TmpBuf: array[0..MAX_PATH] of Char;
  TmpDir, Ext: string;
  Ok: Boolean;
begin
  Result := False;
  AError := '';
  LimpiarTemporal;
  LimpiarListas;

  if not FileExists(AArchivo) then
  begin
    AError := 'El archivo comprimido no existe: ' + AArchivo;
    Exit;
  end;

  GetTempPath(MAX_PATH, TmpBuf);
  TmpDir := IncludeTrailingPathDelimiter(StrPas(TmpBuf)) +
    'AnalizadorLogs_' + FormatDateTime('yyyymmddhhnnsszzz', Now);
  if not ForceDirectories(TmpDir) then
  begin
    AError := 'No se pudo crear la carpeta temporal: ' + TmpDir;
    Exit;
  end;
  FCarpetaTemporal := TmpDir;

  Ext := LowerCase(ExtractFileExt(AArchivo));
  if Ext = '.rar' then
  begin
    Ok := ExtraerConUnrarDll(AArchivo, TmpDir, AError);
    if not Ok then
      Ok := ExtraerConHerramientaExterna(AArchivo, TmpDir, AError);
  end
  else if Ext = '.zip' then
    Ok := ExtraerZipConShell(AArchivo, TmpDir, AError)
  else
    Ok := ExtraerConHerramientaExterna(AArchivo, TmpDir, AError);

  if not Ok then
  begin
    LimpiarTemporal;
    Exit;
  end;

  FRutaOrigen := AArchivo;
  FEsComprimido := True;
  RecolectarArchivosTxt(TmpDir);
  if FArchivos.Count = 0 then
  begin
    AError := 'El archivo comprimido no contiene archivos .txt de log.';
    LimpiarTemporal;
    Exit;
  end;

  AnalizarMetadatosYOrdenar;
  if FArchivos.Count = 0 then
  begin
    if FMarcaDetectada <> '' then
      AError := Format('Los logs del comprimido corresponden a la marca %s, que no esta soportada (%d archivos ignorados).',
        [FMarcaDetectada, FIgnorados.Count])
    else
      AError := Format('El archivo comprimido no contiene logs de dispensario analizables (%d archivos .txt ignorados).',
        [FIgnorados.Count]);
    LimpiarTemporal;
    Exit;
  end;
  Result := True;
end;

function TOrigenLogs.CargarArchivos(const ARutas: TStrings; out AError: string): Boolean;
var
  I: Integer;
  Ruta, DirComun, DirActual: string;
  MismaCarpeta: Boolean;
begin
  Result := False;
  AError := '';
  LimpiarTemporal;
  LimpiarListas;

  if (ARutas = nil) or (ARutas.Count = 0) then
  begin
    AError := 'No se indicaron archivos para analizar.';
    Exit;
  end;

  FEsComprimido := False;
  DirComun := '';
  MismaCarpeta := True;

  for I := 0 to ARutas.Count - 1 do
  begin
    Ruta := Trim(ARutas[I]);
    if Ruta = '' then
      Continue;

    DirActual := ExtractFilePath(ExcludeTrailingPathDelimiter(Ruta));
    if DirComun = '' then
      DirComun := DirActual
    else if not SameText(DirComun, DirActual) then
      MismaCarpeta := False;

    if DirectoryExists(Ruta) then
      RecolectarArchivosTxt(Ruta)
    else if FileExists(Ruta) then
      AgregarArchivoIndividual(Ruta);
  end;

  if ARutas.Count = 1 then
    FRutaOrigen := Trim(ARutas[0])
  else if MismaCarpeta and (DirComun <> '') then
    FRutaOrigen := Format('%s [%d elementos]', [ExcludeTrailingPathDelimiter(DirComun), ARutas.Count])
  else
    FRutaOrigen := Format('Seleccion multiple (%d elementos)', [ARutas.Count]);

  if FArchivos.Count = 0 then
  begin
    if FIgnorados.Count > 0 then
      AError := Format('No se encontraron archivos .txt de log analizables (%d archivos ignorados).',
        [FIgnorados.Count])
    else
      AError := 'No se encontraron archivos .txt de log en la seleccion.';
    Exit;
  end;

  AnalizarMetadatosYOrdenar;
  if FArchivos.Count = 0 then
  begin
    if FMarcaDetectada <> '' then
      AError := Format('Los logs seleccionados corresponden a la marca %s, que no esta soportada (%d archivos ignorados).',
        [FMarcaDetectada, FIgnorados.Count])
    else
      AError := Format('No se encontraron logs de dispensario analizables en la seleccion (%d archivos ignorados).',
        [FIgnorados.Count]);
    Exit;
  end;

  Result := True;
end;

function TOrigenLogs.ObtenerListaRutas(const AMarcaFiltro: string): TStringList;
var
  I: Integer;
  Info: TInfoArchivoLog;
  FiltroUp: string;
begin
  Result := TStringList.Create;
  FiltroUp := UpperCase(Trim(AMarcaFiltro));
  for I := 0 to FArchivos.Count - 1 do
  begin
    Info := TInfoArchivoLog(FArchivos.Objects[I]);
    if (FiltroUp <> '') and (Info.MarcaDetectada <> '') and
       (UpperCase(Info.MarcaDetectada) <> FiltroUp) then
      Continue;
    Result.Add(Info.RutaCompleta);
  end;
end;

end.
