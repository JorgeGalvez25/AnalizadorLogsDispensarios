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
        Width = 106
        Height = 25
        Caption = 'Abrir Carpeta...'
        TabOrder = 0
        OnClick = BtnCarpetaClick
      end
      object BtnComprimido: TButton
        Left = 120
        Top = 8
        Width = 152
        Height = 25
        Caption = 'Abrir Comprimido (.rar/.zip)...'
        TabOrder = 1
        OnClick = BtnComprimidoClick
      end
      object EdtOrigen: TEdit
        Left = 278
        Top = 10
        Width = 420
        Height = 21
        Color = clWhite
        ReadOnly = True
        TabOrder = 2
        Text = 'Seleccione una carpeta o arrastre carpeta, comprimido o archivos .txt aqui...'
      end
      object LblMarca: TLabel
        Left = 708
        Top = 14
        Width = 33
        Height = 13
        Caption = 'Marca:'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = 4802889
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = [fsBold]
        ParentFont = False
      end
      object CboMarca: TComboBox
        Left = 747
        Top = 10
        Width = 148
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 3
        OnChange = CboMarcaChange
      end
      object BtnAnalizar: TButton
        Left = 903
        Top = 8
        Width = 86
        Height = 25
        Caption = 'Analizar'
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -11
        Font.Name = 'Tahoma'
        Font.Style = [fsBold]
        ParentFont = False
        TabOrder = 4
        OnClick = BtnAnalizarClick
      end
      object BtnExportarExcel: TButton
        Left = 1004
        Top = 8
        Width = 104
        Height = 25
        Caption = 'Exportar Excel'
        Enabled = False
        TabOrder = 5
        OnClick = BtnExportarExcelClick
      end
      object BtnExportarCSV: TButton
        Left = 1114
        Top = 8
        Width = 92
        Height = 25
        Caption = 'Exportar CSV'
        Enabled = False
        TabOrder = 6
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
        OnExit = FiltrosChange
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
        OnExit = FiltrosChange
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
      object BtnAplicarFiltro: TButton
        Left = 612
        Top = 5
        Width = 66
        Height = 23
        Caption = 'Filtrar'
        TabOrder = 5
        OnClick = FiltrosChange
      end
      object LblKPIs: TLabel
        Left = 696
        Top = 10
        Width = 636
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
    Filter = 'Archivos comprimidos (*.rar;*.zip;*.7z)|*.rar;*.zip;*.7z|Todos los archivos (*.*)|*.*'
    Title = 'Seleccionar archivo comprimido de logs'
    Left = 1232
    Top = 12
  end
  object SaveDlgExport: TSaveDialog
    Left = 1272
    Top = 12
  end
end
