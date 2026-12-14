{*******************************************************************************
  Unit: Colour.Form

  Centred fixed-palette colour picker for markup annotations. Presents a 6x6
  matrix of standard colours (white through black, plus common hues) using the
  same 60x60 choice panels as the opacity dialog.
*******************************************************************************}
unit Colour.Form;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Actions,
  System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.ActnList, FMX.Dialogs,
  FMX.StdCtrls, FMX.Controls.Presentation, FMX.Layouts, FMX.Objects;

type
  TfColour = class(TForm)
    layButtons: TLayout;
    procedure FormCreate(Sender: TObject);
  private
    FSelectedColor: TAlphaColor;
    FSwatches: array[0..35] of TPanel;
    FFills: array[0..35] of TRectangle;
    procedure SetupEscapeToCancel;
    procedure EscapeCancelExecute(Sender: TObject);
    procedure BuildSwatches;
    procedure StyleSwatch(AIndex: Integer; ASelected: Boolean);
    procedure ApplySelection;
    procedure SwatchClick(Sender: TObject);
    function NearestPaletteIndex(AColor: TAlphaColor): Integer;
  public
    function Execute(var AColor: TAlphaColor): Boolean;
  end;

var
  fColour: TfColour;

implementation

{$R *.fmx}

const
  CCols = 6;
  CRows = 6;
  CCell = 60;
  CGap = 10;
  CPadL = 16;
  CPadT = 20;
  CPadR = 16;
  CPadB = 20;

  // Fixed 6x6 palette: greys, pastels, bright, mid, dark, extras.
  CPalette: array[0..35] of TAlphaColor = (
    $FFFFFFFF, $FFE8E8E8, $FFC0C0C0, $FF808080, $FF404040, $FF000000,
    $FFFFCCCC, $FFFFE0B3, $FFFFFFCC, $FFCCFFCC, $FFCCF2FF, $FFE0CCFF,
    $FFFF6666, $FFFF9933, $FFFFFF66, $FF66FF66, $FF66CCFF, $FF9966FF,
    $FFFF0000, $FFFF8000, $FFFFFF00, $FF00CC00, $FF0099FF, $FF6600CC,
    $FFCC0000, $FFCC6600, $FFCCCC00, $FF008000, $FF0066CC, $FF4B0082,
    $FF990000, $FF8B4513, $FF808000, $FF006666, $FF000080, $FF660033
  );

//***************************************************************************
//
// OPERATION : Wire Escape so the picker closes without changing colour.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfColour.SetupEscapeToCancel;
var
  actions: TActionList;
  act: TAction;

begin
  actions := TActionList.Create(Self);
  act := TAction.Create(Self);
  act.ActionList := actions;
  act.ShortCut := vkEscape;
  act.OnExecute := EscapeCancelExecute;
end; // SetupEscapeToCancel

//***************************************************************************
//
// OPERATION : Cancel the modal colour picker.
//
// I/P       : Sender : TObject - The Escape action.
//
// O/P       : None
//
//***************************************************************************
procedure TfColour.EscapeCancelExecute(Sender: TObject);
begin
  ModalResult := mrCancel;
end; // EscapeCancelExecute

//***************************************************************************
//
// OPERATION : Paint selection chrome on one palette swatch.
//
// I/P       : AIndex : Integer - Palette slot 0..35.
//
//             ASelected : Boolean - True for the current choice.
//
// O/P       : None
//
//***************************************************************************
procedure TfColour.StyleSwatch(AIndex: Integer; ASelected: Boolean);
begin
  if (AIndex < 0) or (AIndex > High(FFills)) then
  begin
    Exit;
  end; // if

  if ASelected then
  begin
    FFills[AIndex].Stroke.Color := TAlphaColors.Black;
    FFills[AIndex].Stroke.Thickness := 3;
    FSwatches[AIndex].Opacity := 1.0;
  end // if
  else
  begin
    FFills[AIndex].Stroke.Color := $FFB0B0B0;
    FFills[AIndex].Stroke.Thickness := 1;
    FSwatches[AIndex].Opacity := 0.95;
  end; // else
end; // StyleSwatch

//***************************************************************************
//
// OPERATION : Refresh selection borders for the current colour.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfColour.ApplySelection;
var
  i: Integer;
  selected: Integer;

begin
  selected := NearestPaletteIndex(FSelectedColor);
  FSelectedColor := CPalette[selected];
  for i := 0 to High(FSwatches) do
  begin
    StyleSwatch(i, i = selected);
  end; // for
end; // ApplySelection

//***************************************************************************
//
// OPERATION : Find the palette entry closest to a stored RGB colour.
//
// I/P       : AColor : TAlphaColor - Colour to match (alpha ignored).
//
// O/P       : Integer - Palette index 0..35.
//
//***************************************************************************
function TfColour.NearestPaletteIndex(AColor: TAlphaColor): Integer;
var
  i: Integer;
  rgb: TAlphaColorRec;
  cand: TAlphaColorRec;
  best: Integer;
  bestDist: Integer;
  dist: Integer;
  dr: Integer;
  dg: Integer;
  db: Integer;

begin
  rgb.Color := AColor;
  best := 0;
  bestDist := MaxInt;
  for i := 0 to High(CPalette) do
  begin
    cand.Color := CPalette[i];
    dr := Integer(rgb.R) - Integer(cand.R);
    dg := Integer(rgb.G) - Integer(cand.G);
    db := Integer(rgb.B) - Integer(cand.B);
    dist := dr * dr + dg * dg + db * db;
    if dist < bestDist then
    begin
      bestDist := dist;
      best := i;
    end; // if
  end; // for
  Result := best;
end; // NearestPaletteIndex

//***************************************************************************
//
// OPERATION : Build the 6x6 matrix of clickable colour panels.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfColour.BuildSwatches;
var
  i: Integer;
  col: Integer;
  row: Integer;
  panel: TPanel;
  fill: TRectangle;

begin
  for i := 0 to High(CPalette) do
  begin
    col := i mod CCols;
    row := i div CCols;

    panel := TPanel.Create(Self);
    panel.Parent := layButtons;
    panel.Tag := i;
    panel.Cursor := crHandPoint;
    panel.Position.X := CPadL + col * (CCell + CGap);
    panel.Position.Y := CPadT + row * (CCell + CGap);
    panel.Width := CCell;
    panel.Height := CCell;
    panel.OnClick := SwatchClick;

    fill := TRectangle.Create(panel);
    fill.Parent := panel;
    fill.Align := TAlignLayout.Client;
    fill.Margins.Left := 4;
    fill.Margins.Top := 4;
    fill.Margins.Right := 4;
    fill.Margins.Bottom := 4;
    fill.Fill.Kind := TBrushKind.Solid;
    fill.Fill.Color := CPalette[i];
    fill.Stroke.Kind := TBrushKind.Solid;
    fill.XRadius := 4;
    fill.YRadius := 4;
    fill.HitTest := False;

    FSwatches[i] := panel;
    FFills[i] := fill;
  end; // for

  ClientWidth := Trunc(CPadL + CCols * CCell + (CCols - 1) * CGap + CPadR);
  ClientHeight := Trunc(CPadT + CRows * CCell + (CRows - 1) * CGap + CPadB);
end; // BuildSwatches

//***************************************************************************
//
// OPERATION : Accept the clicked palette colour and close the dialog.
//
// I/P       : Sender : TObject - The panel (or child) that was clicked.
//
// O/P       : None
//
//***************************************************************************
procedure TfColour.SwatchClick(Sender: TObject);
var
  host: TFmxObject;
  idx: Integer;

begin
  host := Sender as TFmxObject;
  while (host <> nil) and not (host is TPanel) do
  begin
    host := host.Parent;
  end; // while

  if host is TPanel then
  begin
    idx := TPanel(host).Tag;
    if (idx >= 0) and (idx <= High(CPalette)) then
    begin
      FSelectedColor := CPalette[idx];
      ApplySelection;
      ModalResult := mrOk;
    end; // if
  end; // if
end; // SwatchClick

//***************************************************************************
//
// OPERATION : Create the palette matrix and Escape shortcut.
//
// I/P       : Sender : TObject - The form being created.
//
// O/P       : None
//
//***************************************************************************
procedure TfColour.FormCreate(Sender: TObject);
begin
  SetupEscapeToCancel;
  FSelectedColor := TAlphaColors.Red;
  BuildSwatches;
  ApplySelection;
end; // FormCreate

//***************************************************************************
//
// OPERATION : Show the centred colour matrix and return the chosen colour.
//
// I/P       : AColor : TAlphaColor - Incoming/outgoing RGB colour.
//
// O/P       : Boolean - True when the user picked a colour.
//
//***************************************************************************
function TfColour.Execute(var AColor: TAlphaColor): Boolean;
begin
  FSelectedColor := AColor;
  ApplySelection;
  Result := ShowModal = mrOk;
  if Result then
  begin
    AColor := FSelectedColor;
  end; // if
end; // Execute

end.