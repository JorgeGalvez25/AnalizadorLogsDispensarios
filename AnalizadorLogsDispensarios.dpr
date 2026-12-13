program AnalizadorLogsDispensarios;

uses
  Forms,
  UPrincipal in 'UPrincipal.pas' {FrmPrincipal},
  UVentaModelo in 'UVentaModelo.pas',
  UOrigenLogs in 'UOrigenLogs.pas',
  UParserBase in 'UParserBase.pas',
  UParserWayne in 'UParserWayne.pas',
  UParserBennett in 'UParserBennett.pas',
  UParserTeam in 'UParserTeam.pas',
  UParserPam in 'UParserPam.pas',
  UParserHongyang in 'UParserHongyang.pas',
  UParserGilbarco in 'UParserGilbarco.pas',
  UParserWayne2W in 'UParserWayne2W.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'Analizador de Logs de Dispensarios - IGAS';
  Application.CreateForm(TFrmPrincipal, FrmPrincipal);
  Application.Run;
end.
