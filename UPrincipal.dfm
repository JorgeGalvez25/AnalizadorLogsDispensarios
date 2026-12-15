object FrmPrincipal: TFrmPrincipal
  Left = 100
  Top = 80
  Width = 1360
  Height = 820
  Caption = 'Analizador de Logs de Dispensarios - IGAS'
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = False
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 13
  object PnlTop: TPanel
    Left = 0
    Top = 0
    Width = 1344
    Height = 76
    Align = alTop
    BevelOuter = bvNone
    Color = 15920366
    TabOrder = 0
    object PnlRow1: TPanel
      Left = 0
      Top = 0
      Width = 1344
      Height = 40
      Align = alTop
      BevelOuter = bvNone
      ParentColor = True
      TabOrder = 0
      object BtnCarpeta: TButton
        Left = 8
        Top = 8
        Width = 104
        Height = 25
        Caption = 'Abrir Carpeta...'
        TabOrder = 0
        OnClick = BtnCarpetaClick
      end
      object BtnComprimido: TButton
        Left = 118
        Top = 8
        Width = 114
        Height = 25
        Caption = 'Abrir Archivo(s)...'
        TabOrder = 1
        OnClick = BtnComprimidoClick
      end
      object BtnRecientes: TButton
        Left = 238
        Top = 8
        Width = 76
        Height = 25
        Caption = 'Recientes v'
        Enabled = False
        TabOrder = 2
        OnClick = BtnRecientesClick
      end
      object EdtOrigen: TEdit
        Left = 320
        Top = 10
        Width = 596
        Height = 21
        Anchors = [akLeft, akTop, akRight]
        Color = clWhite
        ReadOnly = True
        TabOrder = 3
        Text = 'Seleccione una carpeta o arrastre carpeta, comprimido o archivos .txt aqui...'
      end
      object LblMarca: TLabel
        Left = 928
        Top = 14
        Width = 33
        Height = 13
        Anchors = [akTop, akRight]
        Caption = 'Marca:'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 4802889
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object CboMarca: TComboBox
        Left = 967
        Top = 10
        Width = 148
        Height = 21
        Style = csDropDownList
        Anchors = [akTop, akRight]
        ItemHeight = 13
        TabOrder = 3
        OnChange = CboMarcaChange
      end
      object BtnExportarExcel: TButton
        Left = 1125
        Top = 8
        Width = 104
        Height = 25
        Anchors = [akTop, akRight]
        Caption = 'Exportar Excel'
        Enabled = False
        TabOrder = 4
        OnClick = BtnExportarExcelClick
      end
      object BtnExportarCSV: TButton
        Left = 1235
        Top = 8
        Width = 99
        Height = 25
        Anchors = [akTop, akRight]
        Caption = 'Exportar CSV'
        Enabled = False
        TabOrder = 5
        OnClick = BtnExportarCSVClick
      end
    end
    object PnlRow2: TPanel
      Left = 0
      Top = 40
      Width = 1344
      Height = 36
      Align = alClient
      BevelOuter = bvNone
      ParentColor = True
      TabOrder = 1
      object LblPos: TLabel
        Left = 10
        Top = 10
        Width = 48
        Height = 13
        Caption = 'Posicion:'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 4802889
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object CboPosicion: TComboBox
        Left = 64
        Top = 6
        Width = 78
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 0
        OnChange = FiltrosChange
      end
      object LblTipo: TLabel
        Left = 154
        Top = 10
        Width = 28
        Height = 13
        Caption = 'Tipo:'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 4802889
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object CboTipo: TComboBox
        Left = 188
        Top = 6
        Width = 114
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 1
        OnChange = FiltrosChange
      end
      object LblHora: TLabel
        Left = 314
        Top = 10
        Width = 44
        Height = 13
        Caption = 'Horario:'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 4802889
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object EdtHoraIni: TEdit
        Left = 364
        Top = 6
        Width = 52
        Height = 21
        TabOrder = 2
        Text = '00:00'
        OnChange = HoraFiltroChange
        OnExit = FiltrosChange
        OnKeyPress = HoraFiltroKeyPress
      end
      object LblHoraA: TLabel
        Left = 422
        Top = 10
        Width = 7
        Height = 13
        Caption = 'a'
      end
      object EdtHoraFin: TEdit
        Left = 434
        Top = 6
        Width = 52
        Height = 21
        TabOrder = 3
        Text = '23:59'
        OnChange = HoraFiltroChange
        OnExit = FiltrosChange
        OnKeyPress = HoraFiltroKeyPress
      end
      object ChkSoloAlertas: TCheckBox
        Left = 498
        Top = 8
        Width = 110
        Height = 17
        Caption = 'Solo con alertas'
        TabOrder = 4
        OnClick = FiltrosChange
      end
      object BtnLimpiarFiltros: TButton
        Left = 612
        Top = 5
        Width = 58
        Height = 23
        Caption = 'Limpiar'
        Enabled = False
        TabOrder = 5
        OnClick = BtnLimpiarFiltrosClick
      end
      object LblKPIs: TLabel
        Left = 678
        Top = 10
        Width = 656
        Height = 15
        Alignment = taRightJustify
        Anchors = [akTop, akLeft, akRight]
        AutoSize = False
        Caption = 'Ventas: 0  |  Directas: 0  |  Preset: 0  |  Alertas: 0  |  Resets: 0'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 10510366
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = [fsBold]
        ParentFont = False
      end
    end
  end
  object PnlBody: TPanel
    Left = 0
    Top = 76
    Width = 1344
    Height = 686
    Align = alClient
    BevelOuter = bvNone
    BorderWidth = 6
    TabOrder = 1
  end
  object StatusBar1: TStatusBar
    Left = 0
    Top = 762
    Width = 1344
    Height = 20
    Panels = <
      item
        Text = 'Listo'
        Width = 220
      end
      item
        Width = 340
      end
      item
        Width = 360
      end
      item
        Width = 200
      end>
  end
  object OpenDlgArchivo: TOpenDialog
    Filter = 'Logs y comprimidos (*.rar;*.zip;*.7z;*.txt)|*.rar;*.zip;*.7z;*.txt|Comprimidos (*.rar;*.zip;*.7z)|*.rar;*.zip;*.7z|Logs de texto (*.txt)|*.txt|Todos los archivos (*.*)|*.*'
    Options = [ofHideReadOnly, ofAllowMultiSelect, ofFileMustExist, ofEnableSizing]
    Title = 'Seleccionar comprimido o archivos de logs'
    Left = 1232
    Top = 12
  end
  object SaveDlgExport: TSaveDialog
    Left = 1272
    Top = 12
  end
end
