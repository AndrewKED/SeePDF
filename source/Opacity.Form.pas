{*******************************************************************************
  Unit: Opacity.Form

  Centred three-choice opacity picker for markup annotations. Each option
  shows a Font Awesome note glyph at 100%, 50%, or 25% of the current colour.
*******************************************************************************}
unit Opacity.Form;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls,
  FMX.Controls.Presentation, FMX.Layouts;

type
  TfOpacity = class(TForm)
    layButtons: TLayout;
    pOpacity100: TPanel;
    pOpacity50: TPanel;
    pOpacity25: TPanel;
    lblOpacity100: TLabel;
    lblOpacity50: TLabel;
    lblOpacity25: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure OpacityChoiceClick(Sender: TObject);
  private
    FSelectedLevel: Integer;
    procedure StyleChoice(APanel: TPanel; ALabel: TLabel; AColor: TAlphaColor;
      AAlpha: Byte; ASelected: Boolean);
    procedure ApplyChoices(AColor: TAlphaColor; ALevel: Integer);
  public
    function Execute(AColor: TAlphaColor; var ALevel: Integer): Boolean;
  end;

var
  fOpacity: TfOpacity;

implementation

{$R *.fmx}

const
  CNoteGlyph = #$F8CF;

//***************************************************************************
//
// OPERATION : Paint one opacity choice panel and its note glyph.
//
// I/P       : APanel : TPanel - Clickable choice surface.
//
//             ALabel : TLabel - Note glyph label.
//
//             AColor : TAlphaColor - Current annotation RGB (alpha ignored).
//
//             AAlpha : Byte - Opacity to preview on the glyph.
//
//             ASelected : Boolean - True to emphasise the current level.
//
// O/P       : None
//
//***************************************************************************
procedure TfOpacity.StyleChoice(APanel: TPanel; ALabel: TLabel;
  AColor: TAlphaColor; AAlpha: Byte; ASelected: Boolean);
var
  rgb: TAlphaColorRec;
  note: TAlphaColorRec;

begin
  rgb.Color := AColor;
  note.R := rgb.R;
  note.G := rgb.G;
  note.B := rgb.B;
  note.A := AAlpha;

  ALabel.Text := CNoteGlyph;
  ALabel.StyledSettings := ALabel.StyledSettings -
    [TStyledSetting.Family, TStyledSetting.Size, TStyledSetting.FontColor];
  ALabel.TextSettings.Font.Family := 'Font Awesome 6 Pro Solid';
  ALabel.TextSettings.Font.Size := 28;
  ALabel.TextSettings.FontColor := note.Color;
  ALabel.FontColor := note.Color;

  if ASelected then
  begin
    APanel.Opacity := 1.0;
  end // if
  else
  begin
    APanel.Opacity := 0.85;
  end; // else
end; // StyleChoice

//***************************************************************************
//
// OPERATION : Refresh all three choices for the given colour and level.
//
// I/P       : AColor : TAlphaColor - Annotation colour.
//
//             ALevel : Integer - 0=100%, 1=50%, 2=25%.
//
// O/P       : None
//
//***************************************************************************
procedure TfOpacity.ApplyChoices(AColor: TAlphaColor; ALevel: Integer);
begin
  StyleChoice(pOpacity100, lblOpacity100, AColor, $FF, ALevel = 0);
  StyleChoice(pOpacity50, lblOpacity50, AColor, $80, ALevel = 1);
  StyleChoice(pOpacity25, lblOpacity25, AColor, $40, ALevel = 2);
end; // ApplyChoices

//***************************************************************************
//
// OPERATION : Tag the three choice panels for click handling.
//
// I/P       : Sender : TObject - The form being created.
//
// O/P       : None
//
//***************************************************************************
procedure TfOpacity.FormCreate(Sender: TObject);
begin
  pOpacity100.Tag := 0;
  pOpacity50.Tag := 1;
  pOpacity25.Tag := 2;
  FSelectedLevel := 0;
end; // FormCreate

//***************************************************************************
//
// OPERATION : Accept the clicked opacity level and close the dialog.
//
// I/P       : Sender : TObject - The panel (or child) that was clicked.
//
// O/P       : None
//
//***************************************************************************
procedure TfOpacity.OpacityChoiceClick(Sender: TObject);
var
  host: TFmxObject;

begin
  host := Sender as TFmxObject;
  while (host <> nil) and not (host is TPanel) do
  begin
    host := host.Parent;
  end; // while

  if host is TPanel then
  begin
    FSelectedLevel := TPanel(host).Tag;
    ModalResult := mrOk;
  end; // if
end; // OpacityChoiceClick

//***************************************************************************
//
// OPERATION : Show the centred opacity picker and return the chosen level.
//
// I/P       : AColor : TAlphaColor - Current markup colour for the glyphs.
//
//             ALevel : Integer - Incoming/outgoing level (0/1/2).
//
// O/P       : Boolean - True when the user picked a level.
//
//***************************************************************************
function TfOpacity.Execute(AColor: TAlphaColor; var ALevel: Integer): Boolean;
begin
  if ALevel < 0 then
  begin
    ALevel := 0;
  end // if
  else if ALevel > 2 then
  begin
    ALevel := 2;
  end; // else if

  FSelectedLevel := ALevel;
  ApplyChoices(AColor, FSelectedLevel);
  Result := ShowModal = mrOk;
  if Result then
  begin
    ALevel := FSelectedLevel;
  end; // if
end; // Execute

end.
