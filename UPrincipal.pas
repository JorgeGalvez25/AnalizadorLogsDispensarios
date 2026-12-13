unit UPrincipal;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls, ComCtrls, DB, ShellAPI, FileCtrl,
  dxmdaset,
  cxStyles, cxCustomData, cxGraphics, cxFilter, cxData, cxDataStorage,
  cxEdit, cxDBData, cxGridLevel, cxClasses, cxControls, cxGridCustomView,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGrid,
  cxPC, cxGridExportLink,
  UVentaModelo, UOrigenLogs, UParserBase;

type
  TFrmPrincipal = class(TForm)
    PnlTop: TPanel;
    PnlRow1: TPanel;
    BtnCarpeta: TButton;
    BtnComprimido: TButton;
    EdtOrigen: TEdit;
    LblMarca: TLabel;
    CboMarca: TComboBox;
    BtnAnalizar: TButton;
    BtnExportarExcel: TButton;
    BtnExportarCSV: TButton;
    PnlRow2: TPanel;
    LblPos: TLabel;
    CboPosicion: TComboBox;
    LblTipo: TLabel;
    CboTipo: TComboBox;
    LblHora: TLabel;
    EdtHoraIni: TEdit;
    LblHoraA: TLabel;
    EdtHoraFin: TEdit;
    ChkSoloAlertas: TCheckBox;
    BtnAplicarFiltro: TButton;
    LblKPIs: TLabel;
    PnlBody: TPanel;
    StatusBar1: TStatusBar;
    OpenDlgArchivo: TOpenDialog;
    SaveDlgExport: TSaveDialog;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnCarpetaClick(Sender: TObject);
    procedure BtnComprimidoClick(Sender: TObject);
    procedure BtnAnalizarClick(Sender: TObject);
    procedure BtnExportarExcelClick(Sender: TObject);
    procedure BtnExportarCSVClick(Sender: TObject);
    procedure FiltrosChange(Sender: TObject);
    procedure CboMarcaChange(Sender: TObject);
  private
    FOrigen: TOrigenLogs;
    FResultado: TResultadoAnalisis;
    FCargandoUI: Boolean;
    FMarcaAutoSeleccionada: Boolean;

    // DevExpress PageControl principal
    FPageMain: TcxPageControl;
    FTabVentas: TcxTabSheet;
    FTabResumen: TcxTabSheet;
    FTabIncidencias: TcxTabSheet;

    // Maestro-Detalle de Ventas
    FPnlMaster: TPanel;
    FSplitterVentas: TSplitter;
    FPnlDetail: TPanel;
    FPnlDetailLeft: TPanel;
    FPnlFicha: TPanel;
    FPnlFichaHdr: TPanel;
    FMemoFicha: TMemo;

    // Grid principal de ventas
    FMemVentas: TdxMemData;
    FDsVentas: TDataSource;
    FGridVentas: TcxGrid;
    FViewVentas: TcxGridDBTableView;
    FLevelVentas: TcxGridLevel;
    FColCombustible: TcxGridDBColumn;

    // Sub-tabs de detalle
    FPageDetail: TcxPageControl;
    FTabCambios: TcxTabSheet;
    FTabComandos: TcxTabSheet;
    FTabTramas: TcxTabSheet;

    // Grid Cambios de Estado
    FMemCambios: TdxMemData;
    FDsCambios: TDataSource;
    FGridCambios: TcxGrid;
    FViewCambios: TcxGridDBTableView;
    FLevelCambios: TcxGridLevel;

    // Grid Comandos y Totales
    FMemComandos: TdxMemData;
    FDsComandos: TDataSource;
    FGridComandos: TcxGrid;
    FViewComandos: TcxGridDBTableView;
    FLevelComandos: TcxGridLevel;

    // Memo Tramas del Log
    FMemoTramas: TMemo;

    // Grid Resumen por Posicion
    FMemResumen: TdxMemData;
    FDsResumen: TDataSource;
    FGridResumen: TcxGrid;
    FViewResumen: TcxGridDBTableView;
    FLevelResumen: TcxGridLevel;

    // Grid Incidencias
    FMemIncidencias: TdxMemData;
    FDsIncidencias: TDataSource;
    FGridIncidencias: TcxGrid;
    FViewIncidencias: TcxGridDBTableView;
    FLevelIncidencias: TcxGridLevel;

    procedure ConstruirControlesDevExpress;
    procedure ConfigurarGridVentas;
    procedure ConfigurarGridCambios;
    procedure ConfigurarGridComandos;
    procedure ConfigurarGridResumen;
    procedure ConfigurarGridIncidencias;
    function AgregarColumna(AView: TcxGridDBTableView; const AFieldName, ACaption: string;
      AWidth: Integer; AAlign: TAlignment = taLeftJustify;
      const AFormat: string = ''): TcxGridDBColumn;
    procedure AgregarCampoFloat(AMem: TdxMemData; const AName: string);
    procedure AgregarCampoInt(AMem: TdxMemData; const AName: string);
    procedure AgregarCampoStr(AMem: TdxMemData; const AName: string; ASize: Integer);
    procedure AgregarCampoBool(AMem: TdxMemData; const AName: string);

    procedure OnProgresoAnalisis(ArchivoActual, TotalArchivos: Integer;
      const NombreArchivo: string);
    procedure ActualizarTextoOrigen;
    procedure SeleccionarMarcaCombo(AMarca: TMarcaDriver; AEsAuto: Boolean);
    procedure PrepararMarcaNuevoOrigen;
    procedure AjustarAnchoVentana;
    procedure EjecutarAnalisis;
    procedure PoblarFiltroPosiciones;
    procedure PoblarGrids;
    procedure PoblarGridVentas;
    procedure PoblarGridResumen;
    procedure PoblarGridIncidencias;
    procedure MostrarDetalleVenta(AVentaId: Integer);
    procedure ActualizarKPIsYStatus;
    function ParseHoraFiltro(const S: string; out AMinutos: Integer): Boolean;
    function VentaPasaFiltro(V: TVenta): Boolean;
    function ObtenerGridActivo: TcxGrid;

    procedure VentasFocusedRecordChanged(Sender: TcxCustomGridTableView;
      APrevFocusedRecord, AFocusedRecord: TcxCustomGridRecord;
      ANewItemRecordFocusingChanged: Boolean);
    procedure VentasCustomDrawCell(Sender: TcxCustomGridTableView;
      ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo;
      var ADone: Boolean);
    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;
    procedure WMCargarInicial(var Msg: TMessage); message WM_APP + 1;
    procedure CargarListaRutas(ARutas: TStrings; AMostrarDialogo: Boolean);
  end;

var
  FrmPrincipal: TFrmPrincipal;

implementation

uses
  Math;

{$R *.dfm}

{ TFrmPrincipal }

procedure TFrmPrincipal.FormCreate(Sender: TObject);
var
  M: TMarcaDriver;
begin
  FOrigen := TOrigenLogs.Create;
  FResultado := TResultadoAnalisis.Create;

  CboMarca.Items.Clear;
  for M := Low(TMarcaDriver) to High(TMarcaDriver) do
  begin
    if M = mdAuto then
      CboMarca.Items.Add(MarcaTexto(M))
    else
      CboMarca.Items.Add(Format('%d - %s', [ClaveMarca(M), MarcaTexto(M)]));
  end;
  CboMarca.ItemIndex := 0;

  CboPosicion.Items.Clear;
  CboPosicion.Items.Add('Todas');
  CboPosicion.ItemIndex := 0;

  CboTipo.Items.Clear;
  CboTipo.Items.Add('Todas');
  CboTipo.Items.Add('Directa');
  CboTipo.Items.Add('Preset $');
  CboTipo.Items.Add('Preset L');
  CboTipo.ItemIndex := 0;

  ConstruirControlesDevExpress;
  AjustarAnchoVentana;
  DragAcceptFiles(Handle, True);
  if ParamCount >= 1 then
    PostMessage(Handle, WM_APP + 1, 0, 0);
end;

procedure TFrmPrincipal.WMCargarInicial(var Msg: TMessage);
var
  I: Integer;
  Lista: TStringList;
begin
  if ParamCount < 1 then
    Exit;
  Lista := TStringList.Create;
  try
    for I := 1 to ParamCount do
      if Trim(ParamStr(I)) <> '' then
        Lista.Add(ParamStr(I));
    CargarListaRutas(Lista, False);
  finally
    Lista.Free;
  end;
end;

procedure TFrmPrincipal.CargarListaRutas(ARutas: TStrings; AMostrarDialogo: Boolean);
var
  Ruta, Err: string;
  Ok: Boolean;
begin
  if (ARutas = nil) or (ARutas.Count = 0) then
    Exit;

  Screen.Cursor := crHourGlass;
  try
    if ARutas.Count = 1 then
    begin
      Ruta := ARutas[0];
      if DirectoryExists(Ruta) then
        Ok := FOrigen.CargarCarpeta(Ruta, Err)
      else if EsArchivoComprimido(Ruta) then
        Ok := FOrigen.CargarComprimido(Ruta, Err)
      else
        Ok := FOrigen.CargarArchivos(ARutas, Err);
    end
    else
      Ok := FOrigen.CargarArchivos(ARutas, Err);
  finally
    Screen.Cursor := crDefault;
  end;

  if not Ok then
  begin
    StatusBar1.Panels[0].Text := Err;
    if AMostrarDialogo then
      MessageDlg(Err, mtError, [mbOK], 0);
    Exit;
  end;

  ActualizarTextoOrigen;
  PrepararMarcaNuevoOrigen;
  EjecutarAnalisis;
end;

procedure TFrmPrincipal.SeleccionarMarcaCombo(AMarca: TMarcaDriver; AEsAuto: Boolean);
begin
  FCargandoUI := True;
  try
    CboMarca.ItemIndex := Ord(AMarca);
    FMarcaAutoSeleccionada := AEsAuto;
  finally
    FCargandoUI := False;
  end;
end;

procedure TFrmPrincipal.PrepararMarcaNuevoOrigen;
begin
  if (FOrigen.MarcaDetectada <> '') or FMarcaAutoSeleccionada then
    SeleccionarMarcaCombo(mdAuto, False);
end;

procedure TFrmPrincipal.CboMarcaChange(Sender: TObject);
begin
  if not FCargandoUI then
    FMarcaAutoSeleccionada := False;
end;

procedure TFrmPrincipal.AjustarAnchoVentana;
var
  I, AnchoCols, AnchoNecesario, MaxAncho, AnchoMarco: Integer;
  WorkArea: TRect;
begin
  if WindowState = wsMaximized then
    Exit;

  AnchoCols := 0;
  for I := 0 to FViewVentas.VisibleColumnCount - 1 do
    Inc(AnchoCols, FViewVentas.VisibleColumns[I].Width);

  AnchoMarco := Width - ClientWidth;
  if AnchoMarco <= 0 then
    AnchoMarco := GetSystemMetrics(SM_CXFRAME) * 2;
  // Indicador + scrollbar vertical + margenes de PnlBody/PageControl/Grid
  AnchoNecesario := AnchoCols + 16 + GetSystemMetrics(SM_CXVSCROLL) + 36 + AnchoMarco;

  WorkArea := Monitor.WorkAreaRect;
  MaxAncho := WorkArea.Right - WorkArea.Left;
  if AnchoNecesario > MaxAncho then
    AnchoNecesario := MaxAncho;
  if AnchoNecesario < 1220 then
    AnchoNecesario := 1220;

  if Width <> AnchoNecesario then
  begin
    Width := AnchoNecesario;
    if Left + Width > WorkArea.Right then
      Left := WorkArea.Right - Width;
    if Left < WorkArea.Left then
      Left := WorkArea.Left;
  end;
end;

procedure TFrmPrincipal.ActualizarTextoOrigen;
begin
  if FOrigen.ArchivosIgnorados.Count > 0 then
    EdtOrigen.Text := Format('%s  (%d analizables, %d ignorados - %.2f MB)',
      [FOrigen.RutaOrigen, FOrigen.Archivos.Count, FOrigen.ArchivosIgnorados.Count,
       FOrigen.TamanoTotalBytes / (1024 * 1024)])
  else
    EdtOrigen.Text := Format('%s  (%d archivos - %.2f MB)',
      [FOrigen.RutaOrigen, FOrigen.Archivos.Count,
       FOrigen.TamanoTotalBytes / (1024 * 1024)]);
end;

procedure TFrmPrincipal.FormDestroy(Sender: TObject);
begin
  DragAcceptFiles(Handle, False);
  FResultado.Free;
  FOrigen.Free;
end;

procedure TFrmPrincipal.AgregarCampoFloat(AMem: TdxMemData; const AName: string);
var
  F: TFloatField;
begin
  F := TFloatField.Create(AMem);
  F.FieldName := AName;
  F.DataSet := AMem;
end;

procedure TFrmPrincipal.AgregarCampoInt(AMem: TdxMemData; const AName: string);
var
  F: TIntegerField;
begin
  F := TIntegerField.Create(AMem);
  F.FieldName := AName;
  F.DataSet := AMem;
end;

procedure TFrmPrincipal.AgregarCampoStr(AMem: TdxMemData; const AName: string;
  ASize: Integer);
var
  F: TStringField;
begin
  F := TStringField.Create(AMem);
  F.FieldName := AName;
  F.Size := ASize;
  F.DataSet := AMem;
end;

procedure TFrmPrincipal.AgregarCampoBool(AMem: TdxMemData; const AName: string);
var
  F: TBooleanField;
begin
  F := TBooleanField.Create(AMem);
  F.FieldName := AName;
  F.DataSet := AMem;
end;

function TFrmPrincipal.AgregarColumna(AView: TcxGridDBTableView;
  const AFieldName, ACaption: string; AWidth: Integer; AAlign: TAlignment;
  const AFormat: string): TcxGridDBColumn;
begin
  Result := AView.CreateColumn;
  Result.DataBinding.FieldName := AFieldName;
  Result.Caption := ACaption;
  Result.Width := AWidth;
  Result.HeaderAlignmentHorz := AAlign;
  if AFormat <> '' then
  begin
    if AView.DataController.DataSource.DataSet.FindField(AFieldName) is TFloatField then
      TFloatField(AView.DataController.DataSource.DataSet.FieldByName(AFieldName)).DisplayFormat := AFormat;
  end;
end;

procedure TFrmPrincipal.ConstruirControlesDevExpress;
begin
  // PageControl principal
  FPageMain := TcxPageControl.Create(Self);
  FPageMain.Parent := PnlBody;
  FPageMain.Align := alClient;

  FTabVentas := TcxTabSheet.Create(FPageMain);
  FTabVentas.PageControl := FPageMain;
  FTabVentas.Caption := 'Ventas Detectadas (0)';

  FTabResumen := TcxTabSheet.Create(FPageMain);
  FTabResumen.PageControl := FPageMain;
  FTabResumen.Caption := 'Resumen por Posicion (0)';

  FTabIncidencias := TcxTabSheet.Create(FPageMain);
  FTabIncidencias.PageControl := FPageMain;
  FTabIncidencias.Caption := 'Incidencias y Diagnostico (0)';

  FPageMain.ActivePage := FTabVentas;

  // === Tab Ventas: Maestro + Splitter + Detalle ===
  FPnlMaster := TPanel.Create(Self);
  FPnlMaster.Parent := FTabVentas;
  FPnlMaster.Align := alClient;
  FPnlMaster.BevelOuter := bvNone;

  FSplitterVentas := TSplitter.Create(Self);
  FSplitterVentas.Parent := FTabVentas;
  FSplitterVentas.Align := alBottom;
  FSplitterVentas.Height := 5;

  FPnlDetail := TPanel.Create(Self);
  FPnlDetail.Parent := FTabVentas;
  FPnlDetail.Align := alBottom;
  FPnlDetail.Height := 270;
  FPnlDetail.BevelOuter := bvNone;

  // Panel derecho: Ficha de la venta
  FPnlFicha := TPanel.Create(Self);
  FPnlFicha.Parent := FPnlDetail;
  FPnlFicha.Align := alRight;
  FPnlFicha.Width := 340;
  FPnlFicha.BevelOuter := bvNone;
  FPnlFicha.BorderStyle := bsSingle;
  FPnlFicha.Color := $00FBF8F5;

  FPnlFichaHdr := TPanel.Create(Self);
  FPnlFichaHdr.Parent := FPnlFicha;
  FPnlFichaHdr.Align := alTop;
  FPnlFichaHdr.Height := 26;
  FPnlFichaHdr.Alignment := taLeftJustify;
  FPnlFichaHdr.Caption := '  Ficha de Venta';
  FPnlFichaHdr.Font.Style := [fsBold];
  FPnlFichaHdr.Font.Color := $005F3A1E;
  FPnlFichaHdr.Color := $00F4E3D5;
  FPnlFichaHdr.BevelOuter := bvNone;

  FMemoFicha := TMemo.Create(Self);
  FMemoFicha.Parent := FPnlFicha;
  FMemoFicha.Align := alClient;
  FMemoFicha.BorderStyle := bsNone;
  FMemoFicha.Color := $00FBF8F5;
  FMemoFicha.ReadOnly := True;
  FMemoFicha.ScrollBars := ssVertical;
  FMemoFicha.Font.Name := 'Consolas';
  FMemoFicha.Font.Size := 9;

  // Panel izquierdo del detalle: sub-tabs
  FPnlDetailLeft := TPanel.Create(Self);
  FPnlDetailLeft.Parent := FPnlDetail;
  FPnlDetailLeft.Align := alClient;
  FPnlDetailLeft.BevelOuter := bvNone;

  FPageDetail := TcxPageControl.Create(Self);
  FPageDetail.Parent := FPnlDetailLeft;
  FPageDetail.Align := alClient;

  FTabCambios := TcxTabSheet.Create(FPageDetail);
  FTabCambios.PageControl := FPageDetail;
  FTabCambios.Caption := 'Cambios de Estado (0)';

  FTabComandos := TcxTabSheet.Create(FPageDetail);
  FTabComandos.PageControl := FPageDetail;
  FTabComandos.Caption := 'Totales y Comandos (0)';

  FTabTramas := TcxTabSheet.Create(FPageDetail);
  FTabTramas.PageControl := FPageDetail;
  FTabTramas.Caption := 'Tramas del Log (0)';

  FMemoTramas := TMemo.Create(Self);
  FMemoTramas.Parent := FTabTramas;
  FMemoTramas.Align := alClient;
  FMemoTramas.ReadOnly := True;
  FMemoTramas.ScrollBars := ssBoth;
  FMemoTramas.WordWrap := False;
  FMemoTramas.Font.Name := 'Consolas';
  FMemoTramas.Font.Size := 9;

  FPageDetail.ActivePage := FTabCambios;

  ConfigurarGridVentas;
  ConfigurarGridCambios;
  ConfigurarGridComandos;
  ConfigurarGridResumen;
  ConfigurarGridIncidencias;
end;

procedure TFrmPrincipal.ConfigurarGridVentas;
var
  ColVol, ColImp, ColVolTot, ColId: TcxGridDBColumn;
  SumItem: TcxGridDBTableSummaryItem;
begin
  FMemVentas := TdxMemData.Create(Self);
  AgregarCampoInt(FMemVentas, 'Id');
  AgregarCampoInt(FMemVentas, 'Posicion');
  AgregarCampoStr(FMemVentas, 'Manguera', 8);
  AgregarCampoStr(FMemVentas, 'Combustible', 20);
  AgregarCampoStr(FMemVentas, 'Tipo', 16);
  AgregarCampoStr(FMemVentas, 'Preset', 24);
  AgregarCampoStr(FMemVentas, 'HoraInicio', 26);
  AgregarCampoStr(FMemVentas, 'HoraFin', 26);
  AgregarCampoStr(FMemVentas, 'Duracion', 12);
  AgregarCampoFloat(FMemVentas, 'VolDisplay');
  AgregarCampoFloat(FMemVentas, 'Importe');
  AgregarCampoFloat(FMemVentas, 'Precio');
  AgregarCampoFloat(FMemVentas, 'VolTotaliz');
  AgregarCampoFloat(FMemVentas, 'DifVol');
  AgregarCampoFloat(FMemVentas, 'TotalIni');
  AgregarCampoFloat(FMemVentas, 'TotalFin');
  AgregarCampoStr(FMemVentas, 'Alertas', 60);
  AgregarCampoBool(FMemVentas, 'TieneAlerta');
  FMemVentas.Open;

  FDsVentas := TDataSource.Create(Self);
  FDsVentas.DataSet := FMemVentas;

  FGridVentas := TcxGrid.Create(Self);
  FGridVentas.Parent := FPnlMaster;
  FGridVentas.Align := alClient;

  FViewVentas := FGridVentas.CreateView(TcxGridDBTableView) as TcxGridDBTableView;
  FLevelVentas := FGridVentas.Levels.Add;
  FLevelVentas.GridView := FViewVentas;

  FViewVentas.DataController.DataSource := FDsVentas;
  FViewVentas.DataController.Summary.SummaryGroups.Clear;
  FViewVentas.OptionsData.Editing := False;
  FViewVentas.OptionsData.Inserting := False;
  FViewVentas.OptionsData.Deleting := False;
  FViewVentas.OptionsSelection.CellSelect := False;
  FViewVentas.OptionsBehavior.IncSearch := True;
  FViewVentas.OptionsView.GroupByBox := True;
  FViewVentas.OptionsView.Footer := True;
  FViewVentas.OptionsView.GroupFooters := gfVisibleWhenExpanded;
  FViewVentas.OptionsView.Indicator := True;
  FViewVentas.OptionsCustomize.ColumnFiltering := True;
  FViewVentas.OptionsCustomize.ColumnGrouping := True;
  FViewVentas.OptionsCustomize.ColumnSorting := True;

  ColId := AgregarColumna(FViewVentas, 'Id', '#', 66, taRightJustify);
  AgregarColumna(FViewVentas, 'Posicion', 'Pos', 42, taCenter);
  AgregarColumna(FViewVentas, 'Manguera', 'Mang.', 48, taCenter);
  FColCombustible := AgregarColumna(FViewVentas, 'Combustible', 'Comb.', 68, taCenter);
  FColCombustible.Visible := False;
  AgregarColumna(FViewVentas, 'Tipo', 'Tipo', 68, taCenter);
  AgregarColumna(FViewVentas, 'Preset', 'Preset', 72, taRightJustify);
  AgregarColumna(FViewVentas, 'HoraInicio', 'Hora Inicio', 132);
  AgregarColumna(FViewVentas, 'HoraFin', 'Hora Fin', 132);
  AgregarColumna(FViewVentas, 'Duracion', 'Duracion', 58, taCenter);
  ColVol := AgregarColumna(FViewVentas, 'VolDisplay', 'Vol. Display (L)', 88, taRightJustify, '#,##0.000');
  ColImp := AgregarColumna(FViewVentas, 'Importe', 'Importe ($)', 84, taRightJustify, '#,##0.00');
  AgregarColumna(FViewVentas, 'Precio', 'Precio', 58, taRightJustify, '#,##0.00');
  ColVolTot := AgregarColumna(FViewVentas, 'VolTotaliz', 'Vol. Totaliz.', 84, taRightJustify, '#,##0.000');
  AgregarColumna(FViewVentas, 'DifVol', 'Dif. (L)', 58, taRightJustify, '0.000');
  AgregarColumna(FViewVentas, 'TotalIni', 'Total Inicial', 92, taRightJustify, '#,##0.000');
  AgregarColumna(FViewVentas, 'TotalFin', 'Total Final', 92, taRightJustify, '#,##0.000');
  AgregarColumna(FViewVentas, 'Alertas', 'Estado / Alertas', 135);

  // Pie de totales (Footer) y totales por grupo
  SumItem := FViewVentas.DataController.Summary.FooterSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColId;
  SumItem.Kind := skCount;
  SumItem.Format := '0 ventas';

  SumItem := FViewVentas.DataController.Summary.FooterSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColVol;
  SumItem.Kind := skSum;
  SumItem.Format := '#,##0.000 L';

  SumItem := FViewVentas.DataController.Summary.FooterSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColImp;
  SumItem.Kind := skSum;
  SumItem.Format := '$#,##0.00';

  SumItem := FViewVentas.DataController.Summary.FooterSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColVolTot;
  SumItem.Kind := skSum;
  SumItem.Format := '#,##0.000 L';

  // Totales por grupo al arrastrar columnas al GroupByBox
  SumItem := FViewVentas.DataController.Summary.DefaultGroupSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColId;
  SumItem.Kind := skCount;
  SumItem.Position := spFooter;
  SumItem.Format := '0';

  SumItem := FViewVentas.DataController.Summary.DefaultGroupSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColVol;
  SumItem.Kind := skSum;
  SumItem.Position := spFooter;
  SumItem.Format := '#,##0.000';

  SumItem := FViewVentas.DataController.Summary.DefaultGroupSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColImp;
  SumItem.Kind := skSum;
  SumItem.Position := spFooter;
  SumItem.Format := '$#,##0.00';

  FViewVentas.OnFocusedRecordChanged := VentasFocusedRecordChanged;
  FViewVentas.OnCustomDrawCell := VentasCustomDrawCell;
end;

procedure TFrmPrincipal.ConfigurarGridCambios;
begin
  FMemCambios := TdxMemData.Create(Self);
  AgregarCampoStr(FMemCambios, 'Timestamp', 26);
  AgregarCampoStr(FMemCambios, 'EstadoAnt', 28);
  AgregarCampoStr(FMemCambios, 'EstadoNvo', 28);
  AgregarCampoStr(FMemCambios, 'Evidencia', 200);
  AgregarCampoStr(FMemCambios, 'Origen', 60);
  FMemCambios.Open;

  FDsCambios := TDataSource.Create(Self);
  FDsCambios.DataSet := FMemCambios;

  FGridCambios := TcxGrid.Create(Self);
  FGridCambios.Parent := FTabCambios;
  FGridCambios.Align := alClient;

  FViewCambios := FGridCambios.CreateView(TcxGridDBTableView) as TcxGridDBTableView;
  FLevelCambios := FGridCambios.Levels.Add;
  FLevelCambios.GridView := FViewCambios;

  FViewCambios.DataController.DataSource := FDsCambios;
  FViewCambios.OptionsData.Editing := False;
  FViewCambios.OptionsSelection.CellSelect := False;
  FViewCambios.OptionsView.GroupByBox := False;

  AgregarColumna(FViewCambios, 'Timestamp', 'Timestamp', 150);
  AgregarColumna(FViewCambios, 'EstadoAnt', 'Estado Anterior', 145);
  AgregarColumna(FViewCambios, 'EstadoNvo', 'Estado Nuevo', 160);
  AgregarColumna(FViewCambios, 'Evidencia', 'Evidencia / Trama', 340);
  AgregarColumna(FViewCambios, 'Origen', 'Archivo : Linea', 180);
end;

procedure TFrmPrincipal.ConfigurarGridComandos;
begin
  FMemComandos := TdxMemData.Create(Self);
  AgregarCampoStr(FMemComandos, 'Timestamp', 26);
  AgregarCampoStr(FMemComandos, 'Tipo', 24);
  AgregarCampoStr(FMemComandos, 'Detalle', 240);
  AgregarCampoStr(FMemComandos, 'Origen', 60);
  FMemComandos.Open;

  FDsComandos := TDataSource.Create(Self);
  FDsComandos.DataSet := FMemComandos;

  FGridComandos := TcxGrid.Create(Self);
  FGridComandos.Parent := FTabComandos;
  FGridComandos.Align := alClient;

  FViewComandos := FGridComandos.CreateView(TcxGridDBTableView) as TcxGridDBTableView;
  FLevelComandos := FGridComandos.Levels.Add;
  FLevelComandos.GridView := FViewComandos;

  FViewComandos.DataController.DataSource := FDsComandos;
  FViewComandos.OptionsData.Editing := False;
  FViewComandos.OptionsSelection.CellSelect := False;
  FViewComandos.OptionsView.GroupByBox := False;

  AgregarColumna(FViewComandos, 'Timestamp', 'Timestamp', 150);
  AgregarColumna(FViewComandos, 'Tipo', 'Tipo', 120);
  AgregarColumna(FViewComandos, 'Detalle', 'Detalle / Respuesta', 480);
  AgregarColumna(FViewComandos, 'Origen', 'Archivo : Linea', 180);
end;

procedure TFrmPrincipal.ConfigurarGridResumen;
var
  ColVentas, ColVol, ColImp: TcxGridDBColumn;
  SumItem: TcxGridDBTableSummaryItem;
begin
  FMemResumen := TdxMemData.Create(Self);
  AgregarCampoInt(FMemResumen, 'Posicion');
  AgregarCampoInt(FMemResumen, 'TotalVentas');
  AgregarCampoInt(FMemResumen, 'Directas');
  AgregarCampoInt(FMemResumen, 'PresetImp');
  AgregarCampoInt(FMemResumen, 'PresetLit');
  AgregarCampoFloat(FMemResumen, 'VolumenTotal');
  AgregarCampoFloat(FMemResumen, 'ImporteTotal');
  AgregarCampoInt(FMemResumen, 'ConAlerta');
  AgregarCampoInt(FMemResumen, 'Checksum');
  AgregarCampoInt(FMemResumen, 'SinCom');
  FMemResumen.Open;

  FDsResumen := TDataSource.Create(Self);
  FDsResumen.DataSet := FMemResumen;

  FGridResumen := TcxGrid.Create(Self);
  FGridResumen.Parent := FTabResumen;
  FGridResumen.Align := alClient;

  FViewResumen := FGridResumen.CreateView(TcxGridDBTableView) as TcxGridDBTableView;
  FLevelResumen := FGridResumen.Levels.Add;
  FLevelResumen.GridView := FViewResumen;

  FViewResumen.DataController.DataSource := FDsResumen;
  FViewResumen.OptionsData.Editing := False;
  FViewResumen.OptionsSelection.CellSelect := False;
  FViewResumen.OptionsView.GroupByBox := True;
  FViewResumen.OptionsView.Footer := True;

  AgregarColumna(FViewResumen, 'Posicion', 'Posicion', 80, taCenter);
  ColVentas := AgregarColumna(FViewResumen, 'TotalVentas', 'Total Ventas', 95, taRightJustify);
  AgregarColumna(FViewResumen, 'Directas', 'Directas', 85, taRightJustify);
  AgregarColumna(FViewResumen, 'PresetImp', 'Preset $', 85, taRightJustify);
  AgregarColumna(FViewResumen, 'PresetLit', 'Preset L', 85, taRightJustify);
  ColVol := AgregarColumna(FViewResumen, 'VolumenTotal', 'Volumen Total (L)', 130, taRightJustify, '#,##0.000');
  ColImp := AgregarColumna(FViewResumen, 'ImporteTotal', 'Importe Total ($)', 130, taRightJustify, '#,##0.00');
  AgregarColumna(FViewResumen, 'ConAlerta', 'Ventas c/Alerta', 110, taRightJustify);
  AgregarColumna(FViewResumen, 'Checksum', 'Err. Checksum', 105, taRightJustify);
  AgregarColumna(FViewResumen, 'SinCom', 'Sin Com.', 90, taRightJustify);

  SumItem := FViewResumen.DataController.Summary.FooterSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColVentas;
  SumItem.Kind := skSum;
  SumItem.Format := '0';

  SumItem := FViewResumen.DataController.Summary.FooterSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColVol;
  SumItem.Kind := skSum;
  SumItem.Format := '#,##0.000 L';

  SumItem := FViewResumen.DataController.Summary.FooterSummaryItems.Add as TcxGridDBTableSummaryItem;
  SumItem.Column := ColImp;
  SumItem.Kind := skSum;
  SumItem.Format := '$#,##0.00';
end;

procedure TFrmPrincipal.ConfigurarGridIncidencias;
begin
  FMemIncidencias := TdxMemData.Create(Self);
  AgregarCampoStr(FMemIncidencias, 'Timestamp', 26);
  AgregarCampoStr(FMemIncidencias, 'Severidad', 14);
  AgregarCampoStr(FMemIncidencias, 'Tipo', 28);
  AgregarCampoInt(FMemIncidencias, 'Posicion');
  AgregarCampoStr(FMemIncidencias, 'Descripcion', 250);
  AgregarCampoStr(FMemIncidencias, 'Origen', 60);
  FMemIncidencias.Open;

  FDsIncidencias := TDataSource.Create(Self);
  FDsIncidencias.DataSet := FMemIncidencias;

  FGridIncidencias := TcxGrid.Create(Self);
  FGridIncidencias.Parent := FTabIncidencias;
  FGridIncidencias.Align := alClient;

  FViewIncidencias := FGridIncidencias.CreateView(TcxGridDBTableView) as TcxGridDBTableView;
  FLevelIncidencias := FGridIncidencias.Levels.Add;
  FLevelIncidencias.GridView := FViewIncidencias;

  FViewIncidencias.DataController.DataSource := FDsIncidencias;
  FViewIncidencias.OptionsData.Editing := False;
  FViewIncidencias.OptionsSelection.CellSelect := False;
  FViewIncidencias.OptionsView.GroupByBox := True;
  FViewIncidencias.OptionsView.Footer := True;

  AgregarColumna(FViewIncidencias, 'Timestamp', 'Timestamp', 150);
  AgregarColumna(FViewIncidencias, 'Severidad', 'Severidad', 90, taCenter);
  AgregarColumna(FViewIncidencias, 'Tipo', 'Tipo', 150);
  AgregarColumna(FViewIncidencias, 'Posicion', 'Pos', 55, taCenter);
  AgregarColumna(FViewIncidencias, 'Descripcion', 'Descripcion', 520);
  AgregarColumna(FViewIncidencias, 'Origen', 'Archivo : Linea', 180);
end;

procedure TFrmPrincipal.WMDropFiles(var Msg: TWMDropFiles);
var
  Count, I, Len: Cardinal;
  Ruta: string;
  Lista: TStringList;
begin
  Lista := TStringList.Create;
  try
    try
      Count := DragQueryFile(Msg.Drop, $FFFFFFFF, nil, 0);
      if Count > 0 then
      begin
        for I := 0 to Count - 1 do
        begin
          Len := DragQueryFile(Msg.Drop, I, nil, 0);
          if Len > 0 then
          begin
            SetLength(Ruta, Len);
            DragQueryFile(Msg.Drop, I, PChar(Ruta), Len + 1);
            Lista.Add(Ruta);
          end;
        end;
      end;
    finally
      DragFinish(Msg.Drop);
    end;

    if Lista.Count > 0 then
      CargarListaRutas(Lista, True);
  finally
    Lista.Free;
  end;
end;

procedure TFrmPrincipal.BtnCarpetaClick(Sender: TObject);
var
  Dir, Err: string;
begin
  Dir := '';
  if SelectDirectory('Seleccione la carpeta con los logs de comunicacion:', '', Dir) then
  begin
    Screen.Cursor := crHourGlass;
    try
      if not FOrigen.CargarCarpeta(Dir, Err) then
      begin
        MessageDlg(Err, mtError, [mbOK], 0);
        Exit;
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    ActualizarTextoOrigen;
    PrepararMarcaNuevoOrigen;
    EjecutarAnalisis;
  end;
end;

procedure TFrmPrincipal.BtnComprimidoClick(Sender: TObject);
var
  Err: string;
begin
  if OpenDlgArchivo.Execute then
  begin
    StatusBar1.Panels[0].Text := 'Descomprimiendo archivo...';
    Application.ProcessMessages;
    Screen.Cursor := crHourGlass;
    try
      if not FOrigen.CargarComprimido(OpenDlgArchivo.FileName, Err) then
      begin
        StatusBar1.Panels[0].Text := 'Error al abrir comprimido';
        MessageDlg(Err, mtError, [mbOK], 0);
        Exit;
      end;
    finally
      Screen.Cursor := crDefault;
    end;
    ActualizarTextoOrigen;
    PrepararMarcaNuevoOrigen;
    EjecutarAnalisis;
  end;
end;

procedure TFrmPrincipal.BtnAnalizarClick(Sender: TObject);
begin
  if FOrigen.Archivos.Count = 0 then
  begin
    MessageDlg('Primero seleccione o arrastre una carpeta, un comprimido o archivos de logs.', mtInformation, [mbOK], 0);
    Exit;
  end;
  EjecutarAnalisis;
end;

procedure TFrmPrincipal.OnProgresoAnalisis(ArchivoActual, TotalArchivos: Integer;
  const NombreArchivo: string);
begin
  StatusBar1.Panels[0].Text := Format('Analizando %d / %d: %s',
    [ArchivoActual, TotalArchivos, NombreArchivo]);
  Application.ProcessMessages;
end;

procedure TFrmPrincipal.EjecutarAnalisis;
var
  MarcaSel: TMarcaDriver;
  Parser: TParserBase;
  Rutas: TStringList;
  I: Integer;
  InfoIgn: TInfoArchivoLog;
  IncItem: TIncidencia;
  TieneComb: Boolean;
begin
  if FOrigen.Archivos.Count = 0 then
    Exit;

  MarcaSel := TMarcaDriver(CboMarca.ItemIndex);
  if MarcaSel = mdAuto then
  begin
    if FOrigen.MarcaDetectada <> '' then
    begin
      MarcaSel := TextoAMarca(FOrigen.MarcaDetectada);
      if MarcaSel = mdAuto then
      begin
        MessageDlg('La marca detectada (' + FOrigen.MarcaDetectada +
          ') no esta soportada en esta version.', mtInformation, [mbOK], 0);
        Exit;
      end;
      SeleccionarMarcaCombo(MarcaSel, True);
    end
    else
    begin
      MessageDlg('No se pudo autodetectar la marca en los logs. Seleccione la marca manualmente en la lista.',
        mtInformation, [mbOK], 0);
      Exit;
    end;
  end;

  if not MarcaImplementada(MarcaSel) then
  begin
    MessageDlg('El analizador para la marca ' + MarcaTexto(MarcaSel) +
      ' no esta disponible.', mtInformation, [mbOK], 0);
    Exit;
  end;

  FResultado.Limpiar;
  FResultado.RutaOrigen := FOrigen.RutaOrigen;
  FResultado.MarcaDetectada := MarcaTexto(MarcaSel);
  FResultado.VersionModulo := FOrigen.VersionDetectada;
  FResultado.TamanoTotalBytes := FOrigen.TamanoTotalBytes;

  for I := 0 to FOrigen.ArchivosIgnorados.Count - 1 do
  begin
    InfoIgn := TInfoArchivoLog(FOrigen.ArchivosIgnorados.Objects[I]);
    IncItem := TIncidencia.Create;
    IncItem.Timestamp := InfoIgn.PrimerTimestamp;
    if InfoIgn.PrimerTimestamp > 0 then
      IncItem.TimestampStr := FormatDateTime('dd/mmm/yyyy hh:nn:ss', InfoIgn.PrimerTimestamp)
    else
      IncItem.TimestampStr := '';
    IncItem.Posicion := 0;
    IncItem.Tipo := 'Archivo Ignorado';
    IncItem.Severidad := siInfo;
    IncItem.Descripcion := InfoIgn.MotivoIgnorado;
    IncItem.Archivo := InfoIgn.NombreArchivo;
    IncItem.Linea := 0;
    FResultado.Incidencias.Add(IncItem);
  end;

  Parser := CrearParserPorMarca(MarcaSel);
  Rutas := FOrigen.ObtenerListaRutas(MarcaTexto(MarcaSel));
  Screen.Cursor := crHourGlass;
  try
    Parser.AnalizarArchivos(Rutas, FResultado, OnProgresoAnalisis);
  finally
    Screen.Cursor := crDefault;
    Rutas.Free;
    Parser.Free;
  end;

  Caption := Format('Analizador de Logs de Dispensarios - IGAS  [%s - %s]',
    [FResultado.MarcaDetectada, ExtractFileName(FResultado.RutaOrigen)]);

  TieneComb := False;
  for I := 0 to FResultado.Ventas.Count - 1 do
    if TVenta(FResultado.Ventas[I]).Combustible > 0 then
    begin
      TieneComb := True;
      Break;
    end;
  FColCombustible.Visible := TieneComb;
  AjustarAnchoVentana;

  PoblarFiltroPosiciones;
  PoblarGrids;
  ActualizarKPIsYStatus;

  BtnExportarExcel.Enabled := (FResultado.Ventas.Count > 0);
  BtnExportarCSV.Enabled := (FResultado.Ventas.Count > 0);
end;

procedure TFrmPrincipal.PoblarFiltroPosiciones;
var
  I: Integer;
  R: TResumenPosicion;
begin
  FCargandoUI := True;
  try
    CboPosicion.Items.Clear;
    CboPosicion.Items.Add('Todas');
    for I := 0 to FResultado.ResumenPosiciones.Count - 1 do
    begin
      R := TResumenPosicion(FResultado.ResumenPosiciones[I]);
      CboPosicion.Items.Add(Format('%.2d', [R.Posicion]));
    end;
    CboPosicion.ItemIndex := 0;

    if FResultado.FechaMin > 0 then
      EdtHoraIni.Text := FormatDateTime('hh:nn', FResultado.FechaMin)
    else
      EdtHoraIni.Text := '00:00';
    if FResultado.FechaMax > 0 then
      EdtHoraFin.Text := FormatDateTime('hh:nn', FResultado.FechaMax)
    else
      EdtHoraFin.Text := '23:59';
  finally
    FCargandoUI := False;
  end;
end;

function TFrmPrincipal.ParseHoraFiltro(const S: string; out AMinutos: Integer): Boolean;
var
  P, H, M: Integer;
begin
  Result := False;
  AMinutos := 0;
  P := Pos(':', S);
  if P = 0 then
    Exit;
  H := StrToIntDef(Trim(Copy(S, 1, P - 1)), -1);
  M := StrToIntDef(Trim(Copy(S, P + 1, MaxInt)), -1);
  if (H in [0..23]) and (M in [0..59]) then
  begin
    AMinutos := H * 60 + M;
    Result := True;
  end;
end;

function TFrmPrincipal.VentaPasaFiltro(V: TVenta): Boolean;
var
  PosFiltro, MinIni, MinFin, MinVenta: Integer;
  H, M, S, MS: Word;
begin
  Result := True;

  if CboPosicion.ItemIndex > 0 then
  begin
    PosFiltro := StrToIntDef(CboPosicion.Text, 0);
    if V.Posicion <> PosFiltro then
    begin
      Result := False;
      Exit;
    end;
  end;

  case CboTipo.ItemIndex of
    1: if V.TipoVenta <> tvDirecta then begin Result := False; Exit; end;
    2: if V.TipoVenta <> tvPresetImporte then begin Result := False; Exit; end;
    3: if V.TipoVenta <> tvPresetLitros then begin Result := False; Exit; end;
  end;

  if ChkSoloAlertas.Checked and (not V.TieneAlertas) then
  begin
    Result := False;
    Exit;
  end;

  if V.TieneInicio and ParseHoraFiltro(EdtHoraIni.Text, MinIni) and
     ParseHoraFiltro(EdtHoraFin.Text, MinFin) then
  begin
    DecodeTime(V.HoraInicio, H, M, S, MS);
    MinVenta := H * 60 + M;
    if (MinIni <= MinFin) and ((MinVenta < MinIni) or (MinVenta > MinFin)) then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

procedure TFrmPrincipal.PoblarGrids;
begin
  PoblarGridVentas;
  PoblarGridResumen;
  PoblarGridIncidencias;
end;

procedure TFrmPrincipal.PoblarGridVentas;
var
  I, Cont: Integer;
  V: TVenta;
begin
  FViewVentas.BeginUpdate;
  FMemVentas.DisableControls;
  try
    FMemVentas.Close;
    FMemVentas.Open;
    Cont := 0;

    for I := 0 to FResultado.Ventas.Count - 1 do
    begin
      V := TVenta(FResultado.Ventas[I]);
      if not VentaPasaFiltro(V) then
        Continue;

      Inc(Cont);
      FMemVentas.Append;
      FMemVentas.FieldByName('Id').AsInteger := V.Id;
      FMemVentas.FieldByName('Posicion').AsInteger := V.Posicion;
      FMemVentas.FieldByName('Manguera').AsString := 'M' + IntToStr(V.Manguera);
      FMemVentas.FieldByName('Combustible').AsString := V.CombustibleMostrar;
      FMemVentas.FieldByName('Tipo').AsString := V.TipoVentaTexto;
      FMemVentas.FieldByName('Preset').AsString := V.PresetTexto;
      if V.TieneInicio then
        FMemVentas.FieldByName('HoraInicio').AsString := FormatDateTime('dd/mmm hh:nn:ss.zzz', V.HoraInicio)
      else
        FMemVentas.FieldByName('HoraInicio').AsString := '-';
      if V.TieneFin then
        FMemVentas.FieldByName('HoraFin').AsString := FormatDateTime('dd/mmm hh:nn:ss.zzz', V.HoraFin)
      else
        FMemVentas.FieldByName('HoraFin').AsString := '-';
      FMemVentas.FieldByName('Duracion').AsString := V.DuracionTexto;
      FMemVentas.FieldByName('VolDisplay').AsFloat := V.VolDisplay;
      FMemVentas.FieldByName('Importe').AsFloat := V.Importe;
      FMemVentas.FieldByName('Precio').AsFloat := V.Precio;
      if V.TieneVolTotalizador then
        FMemVentas.FieldByName('VolTotaliz').AsFloat := V.VolTotalizador
      else
        FMemVentas.FieldByName('VolTotaliz').Clear;
      if V.TieneVolTotalizador then
        FMemVentas.FieldByName('DifVol').AsFloat := V.DifVolumen
      else
        FMemVentas.FieldByName('DifVol').Clear;
      if V.TieneTotalInicial then
        FMemVentas.FieldByName('TotalIni').AsFloat := V.TotalInicial
      else
        FMemVentas.FieldByName('TotalIni').Clear;
      if V.TieneTotalFinal then
        FMemVentas.FieldByName('TotalFin').AsFloat := V.TotalFinal
      else
        FMemVentas.FieldByName('TotalFin').Clear;
      FMemVentas.FieldByName('Alertas').AsString := V.AlertasTexto;
      FMemVentas.FieldByName('TieneAlerta').AsBoolean := V.TieneAlertas;
      FMemVentas.Post;
    end;

    FTabVentas.Caption := Format('Ventas Detectadas (%d)', [Cont]);
    if not FMemVentas.IsEmpty then
      FMemVentas.First;
  finally
    FMemVentas.EnableControls;
    FViewVentas.EndUpdate;
  end;

  if not FMemVentas.IsEmpty then
    MostrarDetalleVenta(FMemVentas.FieldByName('Id').AsInteger)
  else
    MostrarDetalleVenta(0);
end;

procedure TFrmPrincipal.PoblarGridResumen;
var
  I: Integer;
  R: TResumenPosicion;
begin
  FViewResumen.BeginUpdate;
  FMemResumen.DisableControls;
  try
    FMemResumen.Close;
    FMemResumen.Open;
    for I := 0 to FResultado.ResumenPosiciones.Count - 1 do
    begin
      R := TResumenPosicion(FResultado.ResumenPosiciones[I]);
      FMemResumen.Append;
      FMemResumen.FieldByName('Posicion').AsInteger := R.Posicion;
      FMemResumen.FieldByName('TotalVentas').AsInteger := R.TotalVentas;
      FMemResumen.FieldByName('Directas').AsInteger := R.Directas;
      FMemResumen.FieldByName('PresetImp').AsInteger := R.PresetImporte;
      FMemResumen.FieldByName('PresetLit').AsInteger := R.PresetLitros;
      FMemResumen.FieldByName('VolumenTotal').AsFloat := R.VolumenTotal;
      FMemResumen.FieldByName('ImporteTotal').AsFloat := R.ImporteTotal;
      FMemResumen.FieldByName('ConAlerta').AsInteger := R.VentasConAlerta;
      FMemResumen.FieldByName('Checksum').AsInteger := R.CantChecksum;
      FMemResumen.FieldByName('SinCom').AsInteger := R.CantSinCom;
      FMemResumen.Post;
    end;
    FTabResumen.Caption := Format('Resumen por Posicion (%d)', [FResultado.ResumenPosiciones.Count]);
  finally
    FMemResumen.EnableControls;
    FViewResumen.EndUpdate;
  end;
end;

procedure TFrmPrincipal.PoblarGridIncidencias;
var
  I: Integer;
  IncItem: TIncidencia;
begin
  FViewIncidencias.BeginUpdate;
  FMemIncidencias.DisableControls;
  try
    FMemIncidencias.Close;
    FMemIncidencias.Open;
    for I := 0 to FResultado.Incidencias.Count - 1 do
    begin
      IncItem := TIncidencia(FResultado.Incidencias[I]);
      FMemIncidencias.Append;
      FMemIncidencias.FieldByName('Timestamp').AsString := IncItem.TimestampStr;
      FMemIncidencias.FieldByName('Severidad').AsString := IncItem.SeveridadTexto;
      FMemIncidencias.FieldByName('Tipo').AsString := IncItem.Tipo;
      FMemIncidencias.FieldByName('Posicion').AsInteger := IncItem.Posicion;
      FMemIncidencias.FieldByName('Descripcion').AsString := Copy(IncItem.Descripcion, 1, 250);
      FMemIncidencias.FieldByName('Origen').AsString := Format('%s:%d', [IncItem.Archivo, IncItem.Linea]);
      FMemIncidencias.Post;
    end;
    FTabIncidencias.Caption := Format('Incidencias y Diagnostico (%d)', [FResultado.Incidencias.Count]);
  finally
    FMemIncidencias.EnableControls;
    FViewIncidencias.EndUpdate;
  end;
end;

procedure TFrmPrincipal.MostrarDetalleVenta(AVentaId: Integer);
var
  I: Integer;
  V: TVenta;
  C: TCambioEstado;
  E: TEventoComando;
  L: TLineaLogRef;
begin
  V := nil;
  if AVentaId > 0 then
  begin
    for I := 0 to FResultado.Ventas.Count - 1 do
      if TVenta(FResultado.Ventas[I]).Id = AVentaId then
      begin
        V := TVenta(FResultado.Ventas[I]);
        Break;
      end;
  end;

  // Cambios de estado
  FViewCambios.BeginUpdate;
  FMemCambios.DisableControls;
  try
    FMemCambios.Close;
    FMemCambios.Open;
    if V <> nil then
    begin
      for I := 0 to V.CambiosEstado.Count - 1 do
      begin
        C := TCambioEstado(V.CambiosEstado[I]);
        FMemCambios.Append;
        FMemCambios.FieldByName('Timestamp').AsString := C.TimestampStr;
        FMemCambios.FieldByName('EstadoAnt').AsString := C.EstadoAnterior;
        FMemCambios.FieldByName('EstadoNvo').AsString := C.EstadoNuevo;
        FMemCambios.FieldByName('Evidencia').AsString := Copy(C.Evidencia, 1, 200);
        FMemCambios.FieldByName('Origen').AsString := Format('%s:%d', [C.Archivo, C.Linea]);
        FMemCambios.Post;
      end;
      FTabCambios.Caption := Format('Cambios de Estado (%d)', [V.CambiosEstado.Count]);
    end
    else
      FTabCambios.Caption := 'Cambios de Estado (0)';
  finally
    FMemCambios.EnableControls;
    FViewCambios.EndUpdate;
  end;

  // Comandos y totales
  FViewComandos.BeginUpdate;
  FMemComandos.DisableControls;
  try
    FMemComandos.Close;
    FMemComandos.Open;
    if V <> nil then
    begin
      for I := 0 to V.Comandos.Count - 1 do
      begin
        E := TEventoComando(V.Comandos[I]);
        FMemComandos.Append;
        FMemComandos.FieldByName('Timestamp').AsString := E.TimestampStr;
        FMemComandos.FieldByName('Tipo').AsString := E.Tipo;
        FMemComandos.FieldByName('Detalle').AsString := Copy(E.Detalle, 1, 240);
        FMemComandos.FieldByName('Origen').AsString := Format('%s:%d', [E.Archivo, E.Linea]);
        FMemComandos.Post;
      end;
      FTabComandos.Caption := Format('Totales y Comandos (%d)', [V.Comandos.Count]);
    end
    else
      FTabComandos.Caption := 'Totales y Comandos (0)';
  finally
    FMemComandos.EnableControls;
    FViewComandos.EndUpdate;
  end;

  // Tramas del log
  FMemoTramas.Lines.BeginUpdate;
  try
    FMemoTramas.Lines.Clear;
    if V <> nil then
    begin
      for I := 0 to V.Tramas.Count - 1 do
      begin
        L := TLineaLogRef(V.Tramas[I]);
        FMemoTramas.Lines.Add(Format('[%s:%d] %s', [L.Archivo, L.Linea, L.Texto]));
      end;
      FTabTramas.Caption := Format('Tramas del Log (%d)', [V.Tramas.Count]);
    end
    else
      FTabTramas.Caption := 'Tramas del Log (0)';
  finally
    FMemoTramas.Lines.EndUpdate;
  end;

  // Ficha lateral
  FMemoFicha.Lines.BeginUpdate;
  try
    FMemoFicha.Lines.Clear;
    if V = nil then
    begin
      FPnlFichaHdr.Caption := '  Ficha de Venta';
      Exit;
    end;

    FPnlFichaHdr.Caption := Format('  Ficha de Venta #%d - Posicion %.2d (%s)',
      [V.Id, V.Posicion, V.TipoVentaTexto]);

    FMemoFicha.Lines.Add(Format('Posicion / Mang.: %.2d / M%d', [V.Posicion, V.Manguera]));
    if V.CombustibleMostrar <> '-' then
      FMemoFicha.Lines.Add(Format('Combustible     : %s', [V.CombustibleMostrar]));
    FMemoFicha.Lines.Add(Format('Tipo de Venta   : %s', [V.TipoVentaTexto]));
    if V.TipoVenta <> tvDirecta then
      FMemoFicha.Lines.Add(Format('Preset Solicit. : %s', [V.PresetTexto]));
    if V.TieneInicio then
      FMemoFicha.Lines.Add(Format('Hora Inicio     : %s', [FormatDateTime('dd/mmm/yyyy hh:nn:ss.zzz', V.HoraInicio)]));
    if V.TieneFin then
      FMemoFicha.Lines.Add(Format('Hora Fin        : %s', [FormatDateTime('dd/mmm/yyyy hh:nn:ss.zzz', V.HoraFin)]));
    FMemoFicha.Lines.Add(Format('Duracion        : %s', [V.DuracionTexto]));
    FMemoFicha.Lines.Add('---------------------------------------');
    FMemoFicha.Lines.Add(Format('Volumen Display : %.3f L', [V.VolDisplay]));
    if V.TieneVolTotalizador then
      FMemoFicha.Lines.Add(Format('Vol. Totaliz.   : %.3f L (Dif: %.3f)', [V.VolTotalizador, V.DifVolumen]))
    else
      FMemoFicha.Lines.Add('Vol. Totaliz.   : (sin lectura A9)');
    FMemoFicha.Lines.Add(Format('Importe / Prec. : $%.2f ($%.2f / L)', [V.Importe, V.Precio]));
    if V.TieneTotalInicial and V.TieneTotalFinal then
      FMemoFicha.Lines.Add(Format('Totalizador M%d  : %.3f -> %.3f', [V.Manguera, V.TotalInicial, V.TotalFinal]))
    else if V.TieneTotalFinal then
      FMemoFicha.Lines.Add(Format('Total Final M%d  : %.3f', [V.Manguera, V.TotalFinal]));
    FMemoFicha.Lines.Add('---------------------------------------');
    FMemoFicha.Lines.Add(Format('Estado / Alerta : %s', [V.AlertasTexto]));
    FMemoFicha.Lines.Add(Format('Origen          : %s:%d', [V.ArchivoInicio, V.LineaInicio]));
    if V.RespuestaTotalOpenGas <> '' then
    begin
      FMemoFicha.Lines.Add('');
      FMemoFicha.Lines.Add('Respuesta TOTAL a OpenGas:');
      FMemoFicha.Lines.Add(V.RespuestaTotalOpenGas);
    end;
  finally
    FMemoFicha.Lines.EndUpdate;
  end;
end;

procedure TFrmPrincipal.ActualizarKPIsYStatus;
var
  Dir, Pres, Alert, Resets: Integer;
begin
  Dir := FResultado.ContarPorTipo(tvDirecta);
  Pres := FResultado.ContarPorTipo(tvPresetImporte) + FResultado.ContarPorTipo(tvPresetLitros);
  Alert := FResultado.ContarVentasConAlerta;
  Resets := FResultado.ContarIncidenciasTipo('Reset');

  LblKPIs.Caption := Format('Ventas: %d  |  Directas: %d  |  Preset: %d  |  Alertas: %d  |  Resets: %d',
    [FResultado.Ventas.Count, Dir, Pres, Alert, Resets]);

  StatusBar1.Panels[0].Text := 'Listo';
  if FOrigen.ArchivosIgnorados.Count > 0 then
    StatusBar1.Panels[1].Text := Format('%d archivos (%d ignorados, %d lineas) en %.2f s',
      [FResultado.ArchivosProcesados, FOrigen.ArchivosIgnorados.Count,
       FResultado.TotalLineas, FResultado.TiempoMs / 1000.0])
  else
    StatusBar1.Panels[1].Text := Format('%d archivos (%d lineas) en %.2f s',
      [FResultado.ArchivosProcesados, FResultado.TotalLineas, FResultado.TiempoMs / 1000.0]);
  if (FResultado.FechaMin > 0) and (FResultado.FechaMax > 0) then
    StatusBar1.Panels[2].Text := Format('Rango: %s - %s',
      [FormatDateTime('dd/mmm/yyyy hh:nn:ss', FResultado.FechaMin),
       FormatDateTime('hh:nn:ss', FResultado.FechaMax)])
  else
    StatusBar1.Panels[2].Text := '';
  if FResultado.VersionModulo <> '' then
    StatusBar1.Panels[3].Text := Format('%s v%s', [FResultado.MarcaDetectada, FResultado.VersionModulo])
  else
    StatusBar1.Panels[3].Text := FResultado.MarcaDetectada;
end;

procedure TFrmPrincipal.FiltrosChange(Sender: TObject);
begin
  if FCargandoUI or (FResultado.Ventas.Count = 0) then
    Exit;
  PoblarGridVentas;
end;

procedure TFrmPrincipal.VentasFocusedRecordChanged(
  Sender: TcxCustomGridTableView; APrevFocusedRecord,
  AFocusedRecord: TcxCustomGridRecord;
  ANewItemRecordFocusingChanged: Boolean);
var
  VId: Variant;
begin
  if (AFocusedRecord = nil) or (not AFocusedRecord.IsData) then
  begin
    MostrarDetalleVenta(0);
    Exit;
  end;
  VId := AFocusedRecord.Values[0];
  if not VarIsNull(VId) then
    MostrarDetalleVenta(Integer(VId))
  else
    MostrarDetalleVenta(0);
end;

procedure TFrmPrincipal.VentasCustomDrawCell(
  Sender: TcxCustomGridTableView; ACanvas: TcxCanvas;
  AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);
var
  ValAlerta: Variant;
begin
  if AViewInfo.Selected then
    Exit;
  if AViewInfo.GridRecord.IsData then
  begin
    ValAlerta := AViewInfo.GridRecord.Values[FViewVentas.ColumnCount - 1];
    if not VarIsNull(ValAlerta) then
    begin
      if Pos('OK', VarToStr(ValAlerta)) <> 1 then
        ACanvas.Brush.Color := $00DDF4FF; // Amarillo suave para filas con alerta
    end;
  end;
end;

function TFrmPrincipal.ObtenerGridActivo: TcxGrid;
begin
  if FPageMain.ActivePage = FTabResumen then
    Result := FGridResumen
  else if FPageMain.ActivePage = FTabIncidencias then
    Result := FGridIncidencias
  else
    Result := FGridVentas;
end;

procedure TFrmPrincipal.BtnExportarExcelClick(Sender: TObject);
begin
  SaveDlgExport.Filter := 'Archivo Excel (*.xls)|*.xls';
  SaveDlgExport.DefaultExt := 'xls';
  SaveDlgExport.FileName := 'Analisis_' + FResultado.MarcaDetectada + '_' +
    FormatDateTime('yyyymmdd_hhnn', Now) + '.xls';
  if SaveDlgExport.Execute then
  begin
    ExportGridToExcel(SaveDlgExport.FileName, ObtenerGridActivo, True, True, True, 'xls');
    MessageDlg('Exportacion a Excel completada:' + #13#10 + SaveDlgExport.FileName,
      mtInformation, [mbOK], 0);
  end;
end;

procedure TFrmPrincipal.BtnExportarCSVClick(Sender: TObject);
begin
  SaveDlgExport.Filter := 'Archivo CSV (*.csv)|*.csv';
  SaveDlgExport.DefaultExt := 'csv';
  SaveDlgExport.FileName := 'Analisis_' + FResultado.MarcaDetectada + '_' +
    FormatDateTime('yyyymmdd_hhnn', Now) + '.csv';
  if SaveDlgExport.Execute then
  begin
    ExportGridToText(SaveDlgExport.FileName, ObtenerGridActivo, True, True, ',', '"', '"', 'csv');
    MessageDlg('Exportacion a CSV completada:' + #13#10 + SaveDlgExport.FileName,
      mtInformation, [mbOK], 0);
  end;
end;

end.
