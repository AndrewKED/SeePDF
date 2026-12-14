{*******************************************************************************
  Unit: Main.Form

  FMX port of the VCL score viewer shell.
  Shows one PDF page, a menu button, and a status line.
*******************************************************************************}
unit Main.Form;

interface

uses
  System.SysUtils,
  Winapi.Windows,
  System.Types,
  System.UITypes,
  System.Classes,
  FMX.Types,
  FMX.Controls,
  FMX.Forms,
  FMX.Dialogs,
  FMX.DialogService.Sync,
  FMX.Controls.Presentation,
  FMX.StdCtrls,
  FMX.Colors,
  DX.Pdf.Viewer.FMX,
  DX.Pdf.Document,
  Pdf.PageTurn.Touch,
  Pdf.Markup.Overlay,
  Score.Annotations,
  CPDrv,
  Footswitch.Serial,
  FMX.Media, FMX.ListBox;

type
  TSetSessionItem = record
    ScoreId: Int64;
    PdfPath: string;
    Title: string;
  end;

  TfMain = class(TForm)
    StatusBar: TStatusBar;
    StatusLabel: TLabel;
    bMenu: TButton;
    OpenDialog: TOpenDialog;
    cpDrv: TCommPortDriver;
    timEvents: TTimer;
    MediaPlayer1: TMediaPlayer;
    tbAnnotations: TToolBar;
    bCloseTools: TButton;
    bEraseAll: TButton;
    sbPen: TSpeedButton; sbErase: TSpeedButton;
    bAnnotate: TButton;
    ColorPicker1: TColorPicker;
    bUndo: TButton;
    bRedo: TButton;
    sbText: TSpeedButton;
    sbMove: TSpeedButton;
    sbShape: TSpeedButton;
    ccbColour: TComboColorBox;
    sbOpacity: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure bMenuClick(Sender: TObject);
    procedure cpDrvReceiveData(Sender: TObject; DataPtr: Pointer;
      DataSize: DWORD);
    procedure sbPenClick(Sender: TObject);
    procedure sbEraseClick(Sender: TObject);
    procedure sbTextClick(Sender: TObject);
    procedure bEraseAllClick(Sender: TObject);
    procedure bCloseToolsClick(Sender: TObject);
    procedure bAnnotateClick(Sender: TObject);
    procedure bUndoClick(Sender: TObject);
    procedure bRedoClick(Sender: TObject);
    procedure sbMoveClick(Sender: TObject);
    procedure sbShapeClick(Sender: TObject);
    procedure ComboColorBoxChange(Sender: TObject);
    procedure sbOpacityClick(Sender: TObject);
  private
    annotating : Boolean;
    FPdfViewer: TPdfViewer;
    FCurrentPdfPath: string;
    FPageTurn: TPdfPageTurnTouch;
    FFoot: TFootswitchSerial;
    FAnnotations: TScoreAnnotations;
    FMarkupOverlay: TPdfMarkupOverlay;
    FScoreId: Int64;
    FColourPopup: TPopup;
    FLastColourClickTick: UInt64;
    FOpacityLevel: Integer;
    FSetId: Int64;
    FSetName: string;
    FSetItems: TArray<TSetSessionItem>;
    FSetItemIndex: Integer;
    FStartupReady: Boolean;
    FLoadingPdf: Boolean;
    procedure SetAnnotating;
    procedure CreatePdfViewer;
    procedure CreateMarkupOverlay;
    procedure MarkupTextPlace(Sender: TObject;
      const APagePt: TAnnotationPoint; APageHeightPx: Single);
    procedure LoadAnnotationsForCurrentPdf;
    procedure SyncMarkupOverlayPage;
    procedure SaveAnnotationsIfNeeded;
    procedure UpdateUndoRedoButtons;
    procedure AnnotationsChanged(Sender: TObject);
    procedure ApplyAnnotationColour(AColor: TAlphaColor);
    function CurrentOpacityAlpha: Byte;
    procedure SetupColourCombo;
    procedure SetupOpacityButton;
    procedure UpdateOpacityButton;
    procedure LoadAnnotationSettings;
    procedure SaveAnnotationSettings;
    procedure ApplyAnnotationToolButtons;
    procedure AcceptAnnotationColourAndClose;
    procedure ColourPopupAcceptClick(Sender: TObject);
    procedure ColourQuadMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure WireColourComboCloseHandlers;
    procedure UpdateStatusBar;
    procedure OnPdfViewerPageChanged(Sender: TObject);
    procedure OpenSettings;
    procedure AboutInfo;
    procedure ManagePDFs;
    procedure ManageAudio;
    procedure ManageSets;
    procedure FootPedal(Sender: TObject; Pedal: TFootswitchPedal);
    procedure FootStatusChanged(Sender: TObject);
    function FootswitchStatusText: string;
    procedure ClearSetSession;
    function InSetSession: Boolean;
    procedure OpenStandalonePdf(const AFilePath: string);
    procedure OpenSetSession(const ASetId: Int64);
    procedure LoadSetItemAt(AIndex: Integer; AGoToLastPage: Boolean);
    procedure TurnPerformancePage(ADelta: Integer);
    procedure GoToSetBoundary(AToEnd: Boolean);
    procedure PageTurnForward(Sender: TObject);
    procedure PageTurnBack(Sender: TObject);
    procedure PdfViewerKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: WideChar; Shift: TShiftState);
    function ResolveScorePdfPath(const AStoredPath: string;
      out AFullPath: string): Boolean;
  protected
    procedure LoadPdfFile(const AFilePath: string);
    procedure ProcessCommandLineParams;
  public
    procedure DragOver(const Data: TDragObject; const Point: TPointF;
      var Operation: TDragOperation); override;
    procedure DragDrop(const Data: TDragObject; const Point: TPointF); override;
  end;

var
  fMain: TfMain;

implementation

uses
  System.IOUtils,
  Configuration, Data,
  Menu.Form, Settings.Form,
  ManagePDFs.Form, ManageAudio.Form, ManageSets.Form,
  About.Form, TextAnnotation.Form, Opacity.Form,
  Font_Ops, Form_Ops;

{$R *.fmx}

//***************************************************************************
//
// OPERATION : Prepare the viewer, status line, and any PDF passed on the
//             command line.
//
// I/P       : Sender : TObject - The form being created.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.FormCreate(Sender: TObject);
begin
  Caption := 'KED PDF Viewer';

//  LoadResourceFont('FA_6_PRO_SOLID');

  LoadFormSizePosition(self, progConfig, 'Main\Form');

  FCurrentPdfPath := '';
  FScoreId := -1;
  ClearSetSession;
  FAnnotations := TScoreAnnotations.Create;
  FAnnotations.OnChanged := AnnotationsChanged;

  CreatePdfViewer;
  CreateMarkupOverlay;
  UpdateStatusBar;
  FStartupReady := False;
  FLoadingPdf := False;

  FFoot := TFootswitchSerial.Create(cpDrv, timEvents);
  FFoot.OnPedal := FootPedal;
  FFoot.OnStatusChanged := FootStatusChanged;
  FFoot.Start;

  sbPen.GroupName := 'MarkupTools';
  sbErase.GroupName := 'MarkupTools';
  sbText.GroupName := 'MarkupTools';
  sbMove.GroupName := 'MarkupTools';
  sbShape.GroupName := 'MarkupTools';
  SetupColourCombo;
  SetupOpacityButton;
  LoadAnnotationSettings;

  annotating := FALSE;
  SetAnnotating;
end; // FormCreate

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.SetAnnotating;
begin
  tbAnnotations.Visible := annotating;
  bAnnotate.Visible := (not annotating) and
    (FPdfViewer <> nil) and FPdfViewer.IsDocumentLoaded;
  bMenu.Visible := not annotating;

  if FMarkupOverlay <> nil then
  begin
    FMarkupOverlay.CaptureEnabled := annotating;
    if annotating then
    begin
      ApplyAnnotationToolButtons;
      if ccbColour <> nil then
      begin
        ApplyAnnotationColour(ccbColour.Color);
      end; // if
      UpdateOpacityButton;
    end // if
    else
    begin
      FMarkupOverlay.Tool := pmtNone;
      SaveAnnotationSettings;
    end; // else
  end; // if

  if FPageTurn <> nil then
  begin
    FPageTurn.Enabled := not annotating;
  end; // if
  UpdateUndoRedoButtons;
end; // SetAnnotating

//***************************************************************************
//
// OPERATION : Enable or disable undo/redo according to history and mode.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.UpdateUndoRedoButtons;
begin
  bUndo.Enabled := annotating and (FAnnotations <> nil) and FAnnotations.CanUndo;
  bRedo.Enabled := annotating and (FAnnotations <> nil) and FAnnotations.CanRedo;
end; // UpdateUndoRedoButtons

//***************************************************************************
//
// OPERATION : Refresh undo/redo buttons when the annotation model changes.
//
// I/P       : Sender : TObject - The annotations model.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.AnnotationsChanged(Sender: TObject);
begin
  UpdateUndoRedoButtons;
end; // AnnotationsChanged

//***************************************************************************
//
// OPERATION : Release the page-turn hook and the viewer.
//
// I/P       : Sender : TObject - The form being destroyed.
//
// O/P       : None
//
//***************************************************************************

//***************************************************************************
//
// OPERATION : Finish startup once the form has a real client size, then open
//             any PDF passed on the command line.
//
// I/P       : Sender : TObject - The form.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.FormShow(Sender: TObject);
begin
  if FStartupReady then
  begin
    Exit;
  end; // if

  FStartupReady := True;
  // Defer so the first layout/resize finishes before Pdfium starts rendering.
  TThread.ForceQueue(nil,
    procedure
    begin
      if csDestroying in ComponentState then
      begin
        Exit;
      end; // if
      ProcessCommandLineParams;
    end);
end; // FormShow
procedure TfMain.FormDestroy(Sender: TObject);
begin
  SaveFormSizePosition(self, progConfig, 'Main\Form');
  SaveAnnotationSettings;

  SaveAnnotationsIfNeeded;

  FreeAndNil(FMarkupOverlay);
  FreeAndNil(FPageTurn);
  FreeAndNil(FFoot);
  FreeAndNil(FPdfViewer);
  FreeAndNil(FAnnotations);
end; // FormDestroy

//***************************************************************************
//
// OPERATION :
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ManagePDFs;
var
  fManagePDFs : TfManagePDFs;

begin
  fManagePDFs := TfManagePDFs.Create(Self);
  try
    if ((fManagePDFs.ShowModal = mrOk) and
        (fManagePDFs.SelectedFilePath <> '')) then
    begin
      OpenStandalonePdf(fManagePDFs.SelectedFilePath);
    end; // if
  finally
    FreeAndNil(fManagePDFs);
  end; // try
end; // ManagePDFs

//***************************************************************************
//
// OPERATION :
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ManageAudio;
var
  fManageAudio : TfManageAudio;

begin
  fManageAudio := TfManageAudio.Create(Self);
  try
    if ((fManageAudio.ShowModal = mrOk) and
        (fManageAudio.SelectedFilePath <> '')) then
    begin
      OpenStandalonePdf(fManageAudio.SelectedFilePath);
    end; // if
  finally
    FreeAndNil(fManageAudio);
  end; // try
end; // ManageAudio

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.ManageSets;
var
  fManageSets : TfManageSets;

begin
  fManageSets := TfManageSets.Create(Self);
  try
    if (fManageSets.ShowModal = mrOk) and (fManageSets.SelectedSetId <> 0) then
    begin
      OpenSetSession(fManageSets.SelectedSetId);
      if (FPdfViewer <> nil) and FPdfViewer.IsDocumentLoaded then
      begin
        BringToFront;
        Activate;
        FPdfViewer.SetFocus;
      end; // if
    end; // if
  finally
    FreeAndNil(fManageSets);
  end; // try
end; // ManageSets

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.OpenSettings;
begin
  if (not Assigned(fSettings)) then
  begin
    fSettings := TfSettings.Create(Self);
  end; // if
  try
    fSettings.ShowModal;
  finally
    FreeAndNil(fSettings);
  end; // try
end;

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.AboutInfo;
begin
  if (not Assigned(fAbout)) then
  begin
    fAbout := TfAbout.Create(Self);
  end; // if
  try
    fAbout.ShowModal;
  finally
    FreeAndNil(fAbout);
  end; // try
end;

//***************************************************************************
//
// OPERATION :
//
// I/P       :
//
// O/P       :
//
//***************************************************************************
procedure TfMain.bAnnotateClick(Sender: TObject);
begin
  if (FPdfViewer = nil) or (not FPdfViewer.IsDocumentLoaded) then
  begin
    ShowMessage('Open a PDF before annotating.');
    Exit;
  end; // if

  if FScoreId < 0 then
  begin
    FScoreId := FindScoreIdByPdfPath(FCurrentPdfPath);
  end; // if

  if FScoreId < 0 then
  begin
    ShowMessage('This PDF is not in the catalog. Annotations will not be saved until it is added under Manage PDFs.');
  end; // if

  annotating := TRUE;
  SetAnnotating;
end;

//***************************************************************************
//
//  OPERATION : Save all annotations (if any were added) and close the toolbar
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.bCloseToolsClick(Sender: TObject);
begin
  SaveAnnotationsIfNeeded;
  annotating := FALSE;
  SetAnnotating;
end;

//***************************************************************************
//
//  OPERATION : Following a prompt, allow erasure of all annotations on the
//              current page
//
//              A button to clear all annotations on a multi-page document
//              (only visible if the PDF is actually a multi-page document)
//              can be added later.
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.bEraseAllClick(Sender: TObject);
begin
  if (FAnnotations = nil) or (FMarkupOverlay = nil) then
  begin
    Exit;
  end; // if

  if FMarkupOverlay.PageIndex < 0 then
  begin
    Exit;
  end; // if

  if TDialogServiceSync.MessageDialog(
       'Clear all annotations on this page?',
       TMsgDlgType.mtConfirmation,
       [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo],
       TMsgDlgBtn.mbNo, 0) <> mrYes then
  begin
    Exit;
  end; // if

  FAnnotations.ClearPage(FMarkupOverlay.PageIndex);
  FMarkupOverlay.Refresh;
end;

//***************************************************************************
//
// OPERATION : Show the operation menu and run the chosen command.
//
// I/P       : Sender : TObject - The menu button.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.bMenuClick(Sender: TObject);
begin
  if (not Assigned(fMenu)) then
  begin
    fMenu := TfMenu.Create(Self);
  end; // if
  try
    fMenu.ShowModal;
    case fMenu.idOperation of
      OP_PDFS :
        ManagePDFs;
      OP_AUDIO :
        ManageAudio;
      OP_SETS :
        ManageSets;
      OP_SETTINGS :
        OpenSettings;
      OP_EXIT :
        Close;
      OP_ABOUT :
        AboutInfo;
    end; // case
  finally
    FreeAndNil(fMenu);
  end; // try
end; // bMenuClick

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
//
// OPERATION : Redo the last undone annotation edit and refresh the overlay.
//
// I/P       : Sender : TObject - The redo button.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.bRedoClick(Sender: TObject);
begin
  if (FAnnotations = nil) or (not FAnnotations.CanRedo) then
  begin
    Exit;
  end; // if

  FAnnotations.Redo;
  if FMarkupOverlay <> nil then
  begin
    FMarkupOverlay.Refresh;
  end; // if
end; // bRedoClick

//***************************************************************************
//
// OPERATION : Apply a chosen colour to new pen strokes and the colour box.
//
// I/P       : AColor : TAlphaColor - Colour for subsequent strokes.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ApplyAnnotationColour(AColor: TAlphaColor);
var
  rgb: TAlphaColorRec;
  pen: TAlphaColorRec;

begin
  rgb.Color := AColor;
  rgb.A := $FF;

  if (ccbColour <> nil) and (ccbColour.Color <> rgb.Color) then
  begin
    ccbColour.Color := rgb.Color;
  end; // if

  if FMarkupOverlay <> nil then
  begin
    pen.Color := rgb.Color;
    pen.A := CurrentOpacityAlpha;
    FMarkupOverlay.PenColor := pen.Color;
  end; // if

  UpdateOpacityButton;
end; // ApplyAnnotationColour

//***************************************************************************
//
// OPERATION : Map the opacity combo selection to an alpha byte.
//
// I/P       : None
//
// O/P       : Byte - 255 (100%), 128 (50%), or 64 (25%).
//
//***************************************************************************
function TfMain.CurrentOpacityAlpha: Byte;
begin
  case FOpacityLevel of
    1:
      begin
        Result := 128;
      end; // 50%
    2:
      begin
        Result := 64;
      end; // 25%
  else
    begin
      Result := $FF;
    end; // else = 100%
  end; // case
end; // CurrentOpacityAlpha

//***************************************************************************
//
// OPERATION : Finish wiring the design-time colour combo for pen colour.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.SetupColourCombo;
begin
  if ColorPicker1 <> nil then
  begin
    ColorPicker1.Visible := False;
    ColorPicker1.HitTest := False;
  end; // if

  if ccbColour = nil then
  begin
    Exit;
  end; // if

  ccbColour.UseAlpha := False;
  ccbColour.Hint := 'Annotation colour';
  ccbColour.ShowHint := True;
  ccbColour.OnChange := ComboColorBoxChange;
  if (ccbColour.Color = TAlphaColors.Null) or
     (ccbColour.Color = TAlphaColors.White) then
  begin
    // Designer defaults; LoadAnnotationSettings may replace this.
    ccbColour.Color := TAlphaColors.Red;
  end; // if

  WireColourComboCloseHandlers;
end; // SetupColourCombo

//***************************************************************************
//
// OPERATION : Initialise the opacity toolbar button for new pen / shape / text marks.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.UpdateOpacityButton;
var
  note: TAlphaColorRec;
  rgb: TAlphaColorRec;

begin
  if sbOpacity = nil then
  begin
    Exit;
  end; // if

  sbOpacity.Text := #$F8CF;
  sbOpacity.StyledSettings := sbOpacity.StyledSettings -
    [TStyledSetting.Family, TStyledSetting.Size, TStyledSetting.FontColor];
  sbOpacity.TextSettings.Font.Family := 'Font Awesome 6 Pro Solid';
  sbOpacity.TextSettings.Font.Size := 18;

  if ccbColour <> nil then
  begin
    rgb.Color := ccbColour.Color;
  end // if
  else
  begin
    rgb.Color := TAlphaColors.Red;
  end; // else
  note.R := rgb.R;
  note.G := rgb.G;
  note.B := rgb.B;
  note.A := CurrentOpacityAlpha;
  sbOpacity.TextSettings.FontColor := note.Color;
  sbOpacity.FontColor := note.Color;
end; // UpdateOpacityButton

//***************************************************************************
//
// OPERATION : Initialise the opacity toolbar button and default level.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.SetupOpacityButton;
begin
  if sbOpacity <> nil then
  begin
    sbOpacity.Hint := 'Annotation opacity';
    sbOpacity.ShowHint := True;
    sbOpacity.OnClick := sbOpacityClick;
  end; // if

  UpdateOpacityButton;
end; // SetupOpacityButton
//***************************************************************************
//
// OPERATION : Press the markup tool buttons for the saved/current tool and
//             push that tool into the overlay when capturing.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ApplyAnnotationToolButtons;
begin
  if FMarkupOverlay = nil then
  begin
    Exit;
  end; // if

  if sbErase.IsPressed then
  begin
    FMarkupOverlay.Tool := pmtErase;
  end // if
  else if sbText.IsPressed then
  begin
    FMarkupOverlay.Tool := pmtText;
  end // else if
  else if sbMove.IsPressed then
  begin
    FMarkupOverlay.Tool := pmtMove;
  end // else if
  else if sbShape.IsPressed then
  begin
    FMarkupOverlay.Tool := pmtShape;
  end // else if
  else
  begin
    sbPen.IsPressed := True;
    sbErase.IsPressed := False;
    sbText.IsPressed := False;
    sbMove.IsPressed := False;
    sbShape.IsPressed := False;
    if FMarkupOverlay <> nil then
    begin
      FMarkupOverlay.Tool := pmtPen;
    end; // if
  end; // else
end; // ApplyAnnotationToolButtons

//***************************************************************************
//
// OPERATION : Restore last-used annotation colour, opacity, and tool.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.LoadAnnotationSettings;
var
  colour: Integer;
  tool: Integer;

begin
  FOpacityLevel := progConfig.ReadInteger('Annotations', 'OpacityLevel', 0);
  if (FOpacityLevel < 0) or (FOpacityLevel > 2) then
  begin
    FOpacityLevel := 0;
  end; // if

  colour := progConfig.ReadInteger('Annotations', 'Colour', Integer(TAlphaColors.Red));
  if ccbColour <> nil then
  begin
    ccbColour.OnChange := nil;
    try
      ccbColour.Color := TAlphaColor(colour);
      if (ccbColour.Color = TAlphaColors.Null) or
         (ccbColour.Color = 0) then
      begin
        ccbColour.Color := TAlphaColors.Red;
      end; // if
    finally
      ccbColour.OnChange := ComboColorBoxChange;
    end; // try
  end; // if

  sbPen.IsPressed := False;
  sbErase.IsPressed := False;
  sbText.IsPressed := False;
  sbMove.IsPressed := False;
  sbShape.IsPressed := False;

  tool := progConfig.ReadInteger('Annotations', 'Tool', Integer(pmtPen));
  case TPdfMarkupTool(tool) of
    pmtErase:
      begin
        sbErase.IsPressed := True;
      end; // pmtErase
    pmtText:
      begin
        sbText.IsPressed := True;
      end; // pmtText
    pmtMove:
      begin
        sbMove.IsPressed := True;
      end; // pmtMove
    pmtShape:
      begin
        sbShape.IsPressed := True;
      end; // pmtShape
  else
    begin
      sbPen.IsPressed := True;
    end; // else
  end; // case

  if ccbColour <> nil then
  begin
    ApplyAnnotationColour(ccbColour.Color);
  end; // if
  UpdateOpacityButton;
end; // LoadAnnotationSettings

//***************************************************************************
//
// OPERATION : Persist the current annotation colour, opacity, and tool.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.SaveAnnotationSettings;
var
  tool: Integer;

begin
  progConfig.WriteInteger('Annotations', 'OpacityLevel', FOpacityLevel);
  if ccbColour <> nil then
  begin
    progConfig.WriteInteger('Annotations', 'Colour', Integer(ccbColour.Color));
  end; // if

  if sbErase.IsPressed then
  begin
    tool := Integer(pmtErase);
  end // if
  else if sbText.IsPressed then
  begin
    tool := Integer(pmtText);
  end // else if
  else if sbMove.IsPressed then
  begin
    tool := Integer(pmtMove);
  end // else if
  else if sbShape.IsPressed then
  begin
    tool := Integer(pmtShape);
  end // else if
  else
  begin
    tool := Integer(pmtPen);
  end; // else
  progConfig.WriteInteger('Annotations', 'Tool', tool);
end; // SaveAnnotationSettings

//***************************************************************************
//
// OPERATION : Open the centred opacity picker and apply the chosen level.
//
// I/P       : Sender : TObject - The opacity toolbar button.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.sbOpacityClick(Sender: TObject);
var
  dlg: TfOpacity;
  level: Integer;
  colour: TAlphaColor;

begin
  if ccbColour <> nil then
  begin
    colour := ccbColour.Color;
  end // if
  else
  begin
    colour := TAlphaColors.Red;
  end; // else

  level := FOpacityLevel;
  dlg := TfOpacity.Create(Self);
  try
    if dlg.Execute(colour, level) then
    begin
      FOpacityLevel := level;
      ApplyAnnotationColour(colour);
      UpdateOpacityButton;
      SaveAnnotationSettings;
    end; // if
  finally
    FreeAndNil(dlg);
  end; // try
end; // sbOpacityClick

//***************************************************************************
//
// OPERATION : Accept the current combo colour and close the colour dropdown,
//             leaving the active markup tool unchanged.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.AcceptAnnotationColourAndClose;
begin
  if ccbColour = nil then
  begin
    Exit;
  end; // if

  ApplyAnnotationColour(ccbColour.Color);
  SaveAnnotationSettings;

  if FColourPopup <> nil then
  begin
    FColourPopup.IsOpen := False;
  end // if
  else
  begin
    ccbColour.DropDown;
  end; // else
end; // AcceptAnnotationColourAndClose

//***************************************************************************
//
// OPERATION : Accept and close when the preview swatch is clicked.
//
// I/P       : Sender : TObject - The preview colour swatch.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ColourPopupAcceptClick(Sender: TObject);
begin
  AcceptAnnotationColourAndClose;
end; // ColourPopupAcceptClick

//***************************************************************************
//
// OPERATION : Detect a second quick release on the colour quad as a
//             double-click / confirm, then accept and close. FMX OnDblClick
//             is unreliable here because the quad uses mouse capture for drag.
//
// I/P       : Sender, Button, Shift, X, Y - Standard FMX mouse-up arguments.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ColourQuadMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
var
  nowTick: UInt64;
  interval: UInt64;

begin
  if Button <> TMouseButton.mbLeft then
  begin
    Exit;
  end; // if

  nowTick := TThread.GetTickCount64;
  interval := GetDoubleClickTime;

  if (FLastColourClickTick <> 0) and
     ((nowTick - FLastColourClickTick) <= interval) then
  begin
    FLastColourClickTick := 0;
    AcceptAnnotationColourAndClose;
  end // if
  else
  begin
    FLastColourClickTick := nowTick;
  end; // else
end; // ColourQuadMouseUp

//***************************************************************************
//
// OPERATION : Hook colour-quad mouse-up and preview-swatch click so the
//             dropdown can be dismissed by clicking the swatch or by a
//             quick second release on the colour quad.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.WireColourComboCloseHandlers;
var
  i: Integer;
  j: Integer;
  child: TFmxObject;
  nested: TFmxObject;
  panel: TColorPanel;
  quad: TColorQuad;
  box: TColorBox;
  k: Integer;
  panelChild: TFmxObject;

begin
  FColourPopup := nil;
  FLastColourClickTick := 0;
  if ccbColour = nil then
  begin
    Exit;
  end; // if

  for i := 0 to ccbColour.ChildrenCount - 1 do
  begin
    child := ccbColour.Children[i];
    if not (child is TPopup) then
    begin
      Continue;
    end; // if

    FColourPopup := TPopup(child);

    for j := 0 to FColourPopup.ChildrenCount - 1 do
    begin
      nested := FColourPopup.Children[j];

      if nested is TColorBox then
      begin
        box := TColorBox(nested);
        box.OnClick := ColourPopupAcceptClick;
        box.Hint := 'Click to accept colour';
        box.ShowHint := True;
      end; // if

      if nested is TColorPanel then
      begin
        panel := TColorPanel(nested);
        for k := 0 to panel.ChildrenCount - 1 do
        begin
          panelChild := panel.Children[k];
          if panelChild is TColorQuad then
          begin
            quad := TColorQuad(panelChild);
            quad.OnMouseUp := ColourQuadMouseUp;
          end; // if
        end; // for
      end; // if
    end; // for
  end; // for
end; // WireColourComboCloseHandlers

//***************************************************************************
//
// OPERATION : Update the pen colour when the combo colour box changes.
//
// I/P       : Sender : TObject - The combo colour box.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ComboColorBoxChange(Sender: TObject);
begin
  if ccbColour = nil then
  begin
    Exit;
  end; // if

  // Colour only — do not switch away from text / shape / move / pen / erase.
  ApplyAnnotationColour(ccbColour.Color);
  SaveAnnotationSettings;
end; // ComboColorBoxChange

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
//
// OPERATION : Undo the last annotation edit and refresh the overlay.
//
// I/P       : Sender : TObject - The undo button.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.bUndoClick(Sender: TObject);
begin
  if (FAnnotations = nil) or (not FAnnotations.CanUndo) then
  begin
    Exit;
  end; // if

  FAnnotations.Undo;
  if FMarkupOverlay <> nil then
  begin
    FMarkupOverlay.Refresh;
  end; // if
end; // bUndoClick

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.cpDrvReceiveData(Sender: TObject; DataPtr: Pointer;
  DataSize: DWORD);
begin
  if Assigned(FFoot) then
  begin
    FFoot.FeedData(DataPtr, DataSize);
  end; // if
end; // cpDrvReceiveData

//***************************************************************************
//
// OPERATION : Create the FMX PDF viewer and the tap/swipe page-turn hook.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.CreatePdfViewer;
begin
  FPdfViewer := TPdfViewer.Create(Self);
  FPdfViewer.Parent := Self;
  FPdfViewer.Align := TAlignLayout.Client;
  FPdfViewer.BackgroundColor := TAlphaColors.White;
  FPdfViewer.OnPageChanged := OnPdfViewerPageChanged;
  FPdfViewer.OnClick := OnPdfViewerPageChanged;
  FPdfViewer.SendToBack;
  bMenu.BringToFront;
  bAnnotate.BringToFront;
  tbAnnotations.BringToFront;

  FPageTurn := TPdfPageTurnTouch.Create(FPdfViewer);
  FPageTurn.OnTurnForward := PageTurnForward;
  FPageTurn.OnTurnBack := PageTurnBack;
  FPdfViewer.OnKeyDown := PdfViewerKeyDown;
end; // CreatePdfViewer

//***************************************************************************
//
// OPERATION : Create the transparent markup overlay above the PDF page.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.CreateMarkupOverlay;
begin
  FMarkupOverlay := TPdfMarkupOverlay.Create(Self);
  FMarkupOverlay.Parent := FPdfViewer;
  FMarkupOverlay.Align := TAlignLayout.Client;
  FMarkupOverlay.HitTest := False;
  FMarkupOverlay.Viewer := FPdfViewer;
  FMarkupOverlay.Annotations := FAnnotations;
  FMarkupOverlay.OnTextPlace := MarkupTextPlace;
  FMarkupOverlay.PageIndex := -1;
  FMarkupOverlay.BringToFront;
end; // CreateMarkupOverlay

//***************************************************************************
//
// OPERATION : Resolve the catalog score and load its annotations JSON into
//             the in-memory model for the open PDF.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.LoadAnnotationsForCurrentPdf;
begin
  FScoreId := -1;
  FAnnotations.Clear;

  if FCurrentPdfPath <> '' then
  begin
    FScoreId := FindScoreIdByPdfPath(FCurrentPdfPath);
    if FScoreId >= 0 then
    begin
      LoadScoreAnnotations(FScoreId, FAnnotations);
    end; // if
  end; // if

  SyncMarkupOverlayPage;
end; // LoadAnnotationsForCurrentPdf

//***************************************************************************
//
// OPERATION : Point the markup overlay at the viewer's current page and
//             repaint strokes.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.SyncMarkupOverlayPage;
begin
  if FMarkupOverlay = nil then
  begin
    Exit;
  end; // if

  if (FPdfViewer <> nil) and FPdfViewer.IsDocumentLoaded then
  begin
    FMarkupOverlay.PageIndex := FPdfViewer.CurrentPageIndex;
  end // if
  else
  begin
    FMarkupOverlay.PageIndex := -1;
  end; // else

  FMarkupOverlay.Refresh;
end; // SyncMarkupOverlayPage

//***************************************************************************
//
// OPERATION : Persist dirty annotations JSON for the current catalog score.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.SaveAnnotationsIfNeeded;
begin
  if (FAnnotations = nil) or (not FAnnotations.Dirty) then
  begin
    Exit;
  end; // if

  if FScoreId < 0 then
  begin
    FScoreId := FindScoreIdByPdfPath(FCurrentPdfPath);
  end; // if

  if FScoreId < 0 then
  begin
    ShowMessage('Annotations were not saved because this PDF is not in the catalog.');
    Exit;
  end; // if

  SaveScoreAnnotations(FScoreId, FAnnotations);
end; // SaveAnnotationsIfNeeded

//***************************************************************************
//
// OPERATION : Load a PDF when one is passed as the first command-line
//             parameter.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ProcessCommandLineParams;
var
  LFilePath: string;

begin
  if ParamCount > 0 then
  begin
    LFilePath := ParamStr(1);

    if TFile.Exists(LFilePath) and
      (TPath.GetExtension(LFilePath).ToLower = '.pdf') then
    begin
      OpenStandalonePdf(LFilePath);
    end; // if
  end; // if
end; // ProcessCommandLineParams

//***************************************************************************
//
//  OPERATION : Enable pen drawing on the overlay (sticky mode)
//
//              While IsPressed, mouse down and drag in the overlay area will
//              produce lines (in segments?)
//
//              Width and colour of lines may be added with additional draw buttons later
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.sbPenClick(Sender: TObject);
begin
  if FMarkupOverlay = nil then
  begin
    Exit;
  end; // if

  sbPen.IsPressed := True;
  sbErase.IsPressed := False;
  sbText.IsPressed := False;
  sbMove.IsPressed := False;
  sbShape.IsPressed := False;
  FMarkupOverlay.Tool := pmtPen;
  SaveAnnotationSettings;
end; // sbPenClick

//***************************************************************************
//
// OPERATION : Switch to filled-rectangle shape mode (sticky mode).
//
// I/P       : Sender : TObject - The shape speed button.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.sbShapeClick(Sender: TObject);
begin
  if FMarkupOverlay = nil then
  begin
    Exit;
  end; // if

  sbShape.IsPressed := True;
  sbPen.IsPressed := False;
  sbErase.IsPressed := False;
  sbText.IsPressed := False;
  sbMove.IsPressed := False;
  FMarkupOverlay.Tool := pmtShape;
  SaveAnnotationSettings;
end; // sbShapeClick

//***************************************************************************
//
//  OPERATION : Switch to overlay erase mode (sticky mode).
//
//              Erase the nearest item (or an item whose X and Y span contain
//              the mouse/touch point on click.
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.sbEraseClick(Sender: TObject);
begin
  if FMarkupOverlay = nil then
  begin
    Exit;
  end; // if

  sbErase.IsPressed := True;
  sbPen.IsPressed := False;
  sbText.IsPressed := False;
  sbMove.IsPressed := False;
  sbShape.IsPressed := False;
  FMarkupOverlay.Tool := pmtErase;
  SaveAnnotationSettings;
end; // sbEraseClick

//***************************************************************************
//
// OPERATION : Switch to overlay move mode (select and drag annotations).
//
// I/P       : Sender : TObject - The move speed button.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.sbMoveClick(Sender: TObject);
begin
  if FMarkupOverlay = nil then
  begin
    Exit;
  end; // if

  sbMove.IsPressed := True;
  sbPen.IsPressed := False;
  sbErase.IsPressed := False;
  sbText.IsPressed := False;
  sbShape.IsPressed := False;
  FMarkupOverlay.Tool := pmtMove;
  SaveAnnotationSettings;
end; // sbMoveClick

//***************************************************************************
//
// OPERATION : Switch to overlay text-placement mode (sticky mode).
//
// I/P       : Sender : TObject - The text speed button.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.sbTextClick(Sender: TObject);
begin
  if FMarkupOverlay = nil then
  begin
    Exit;
  end; // if

  sbText.IsPressed := True;
  sbPen.IsPressed := False;
  sbErase.IsPressed := False;
  sbMove.IsPressed := False;
  sbShape.IsPressed := False;
  FMarkupOverlay.Tool := pmtText;
  SaveAnnotationSettings;
end; // sbTextClick

//***************************************************************************
//
// OPERATION : Prompt for annotation text at a page point and store it.
//
// I/P       : Sender : TObject - The markup overlay.
//
//             APagePt : TAnnotationPoint - Normalised click position.
//
//             APageHeightPx : Single - Current page display height in pixels.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.MarkupTextPlace(Sender: TObject;
  const APagePt: TAnnotationPoint; APageHeightPx: Single);
var
  textItem: TAnnotationText;
  sizeNorm: Single;

begin
  if (FAnnotations = nil) or (FMarkupOverlay = nil) then
  begin
    Exit;
  end; // if

  if (fTextAnnotation = nil) or (not fTextAnnotation.Execute(FMarkupOverlay.PenColor)) then
  begin
    Exit;
  end; // if

  if APageHeightPx > 0 then
  begin
    sizeNorm := fTextAnnotation.FontSize / APageHeightPx;
  end // if
  else
  begin
    sizeNorm := 0.03;
  end; // else

  textItem := TAnnotationText.Create;
  textItem.Text := fTextAnnotation.EnteredText;
  textItem.Color := FMarkupOverlay.PenColor;
  textItem.Size := sizeNorm;
  textItem.Bold := fTextAnnotation.IsBold;
  textItem.Italic := fTextAnnotation.IsItalic;
  textItem.Underline := fTextAnnotation.IsUnderline;
  textItem.Strikeout := fTextAnnotation.IsStrikeout;
  textItem.X := APagePt.X;
  textItem.Y := APagePt.Y;
  FAnnotations.AddText(FMarkupOverlay.PageIndex, textItem);
  FMarkupOverlay.Refresh;
end; // MarkupTextPlace

//***************************************************************************
//
// OPERATION : Open a PDF file in the viewer and refresh the window title
//             and status line.
//
// I/P       : AFilePath : string - Full path of the PDF to open.
//
// O/P       : None
//

//***************************************************************************
//
// OPERATION : Leave set-playlist mode so a lone PDF uses single-document turns.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.ClearSetSession;
begin
  FSetId := 0;
  FSetName := '';
  SetLength(FSetItems, 0);
  FSetItemIndex := -1;
end; // ClearSetSession

//***************************************************************************
//
// OPERATION : Report whether Main is navigating an open set playlist.
//
// I/P       : None
//
// O/P       : Boolean - True when one or more set items are loaded.
//
//***************************************************************************
function TfMain.InSetSession: Boolean;
begin
  Result := Length(FSetItems) > 0;
end; // InSetSession

//***************************************************************************
//
// OPERATION : Resolve a stored score path against the configured PDF folder.
//
// I/P       : AStoredPath : string - Relative or absolute path from scores.path.
//
//             AFullPath : string - Receives the absolute path when Result is True.
//
// O/P       : Boolean - True when the resolved file exists.
//
//***************************************************************************
function TfMain.ResolveScorePdfPath(const AStoredPath: string;
  out AFullPath: string): Boolean;
var
  rootDir: string;
  storedPath: string;

begin
  Result := False;
  AFullPath := '';
  storedPath := Trim(AStoredPath);
  if storedPath = '' then
  begin
    Exit;
  end; // if

  rootDir := progConfig.ReadString('Files', 'PDF Dir', TPath.GetDocumentsPath);
  if TPath.IsRelativePath(storedPath) then
  begin
    AFullPath := TPath.Combine(rootDir, storedPath);
  end // if
  else
  begin
    AFullPath := storedPath;
  end; // else

  Result := TFile.Exists(AFullPath);
  if not Result then
  begin
    AFullPath := '';
  end; // if
end; // ResolveScorePdfPath

//***************************************************************************
//
// OPERATION : Open a single PDF and clear any active set playlist.
//
// I/P       : AFilePath : string - Absolute path of the PDF.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.OpenStandalonePdf(const AFilePath: string);
begin
  ClearSetSession;
  LoadPdfFile(AFilePath);
end; // OpenStandalonePdf

//***************************************************************************
//
// OPERATION : Build a set playlist and load its first available PDF.
//
// I/P       : ASetId : Int64 - sets.id chosen in Manage Sets.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.OpenSetSession(const ASetId: Int64);
var
  storedPath: string;
  fullPath: string;
  title: string;
  scoreId: Int64;
  n: Integer;
  skipped: Integer;

begin
  ClearSetSession;
  if ASetId = 0 then
  begin
    Exit;
  end; // if

  DataModule1.query.Close;
  DataModule1.query.SQL.Text :=
    'SELECT name FROM sets WHERE id = :id';
  DataModule1.query.ParamByName('id').AsLargeInt := ASetId;
  DataModule1.query.Open;
  try
    if DataModule1.query.IsEmpty then
    begin
      ShowMessage('The selected set could not be found.');
      Exit;
    end; // if
    FSetName := DataModule1.query.FieldByName('name').AsString;
  finally
    DataModule1.query.Close;
  end; // try

  skipped := 0;
  DataModule1.query.SQL.Text :=
    'SELECT si.idScore, s.title, s.path ' +
    'FROM set_items si ' +
    'LEFT JOIN scores s ON s.id = si.idScore ' +
    'WHERE si.idSet = :idSet ' +
    'ORDER BY si.itemOrder';
  DataModule1.query.ParamByName('idSet').AsLargeInt := ASetId;
  DataModule1.query.Open;
  try
    while not DataModule1.query.Eof do
    begin
      scoreId := DataModule1.query.FieldByName('idScore').AsLargeInt;
      title := DataModule1.query.FieldByName('title').AsString;
      storedPath := Trim(DataModule1.query.FieldByName('path').AsString);
      if ResolveScorePdfPath(storedPath, fullPath) then
      begin
        n := Length(FSetItems);
        SetLength(FSetItems, n + 1);
        FSetItems[n].ScoreId := scoreId;
        FSetItems[n].PdfPath := fullPath;
        if title <> '' then
        begin
          FSetItems[n].Title := title;
        end // if
        else
        begin
          FSetItems[n].Title := TPath.GetFileNameWithoutExtension(fullPath);
        end; // else
      end // if
      else
      begin
        Inc(skipped);
      end; // else
      DataModule1.query.Next;
    end; // while
  finally
    DataModule1.query.Close;
  end; // try

  if Length(FSetItems) = 0 then
  begin
    ClearSetSession;
    if skipped > 0 then
    begin
      ShowMessage('None of the PDFs in this set could be found on disk.');
    end // if
    else
    begin
      ShowMessage('This set has no PDFs to open.');
    end; // else
    Exit;
  end; // if

  FSetId := ASetId;
  if skipped > 0 then
  begin
    ShowMessage(Format(
      '%d set item(s) were skipped because their PDF files were missing.',
      [skipped]));
  end; // if

  LoadSetItemAt(0, False);
end; // OpenSetSession

//***************************************************************************
//
// OPERATION : Load one playlist item, optionally landing on its last page.
//
// I/P       : AIndex : Integer - Index into FSetItems.
//
//             AGoToLastPage : Boolean - True when turning back into this PDF.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.LoadSetItemAt(AIndex: Integer; AGoToLastPage: Boolean);
begin
  if (AIndex < 0) or (AIndex >= Length(FSetItems)) then
  begin
    Exit;
  end; // if

  FSetItemIndex := AIndex;
  LoadPdfFile(FSetItems[AIndex].PdfPath);
  if AGoToLastPage and (FPdfViewer <> nil) and FPdfViewer.IsDocumentLoaded then
  begin
    FPdfViewer.LastPage;
  end; // if
  UpdateStatusBar;
end; // LoadSetItemAt

//***************************************************************************
//
// OPERATION : Move one page through the current PDF, or across set items when
//             at a document edge while a set session is active.
//
// I/P       : ADelta : Integer - +1 forward, -1 back.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.TurnPerformancePage(ADelta: Integer);
begin
  if (FPdfViewer = nil) or (not FPdfViewer.IsDocumentLoaded) then
  begin
    Exit;
  end; // if

  if not InSetSession then
  begin
    if ADelta > 0 then
    begin
      FPdfViewer.NextPage;
    end // if
    else if ADelta < 0 then
    begin
      FPdfViewer.PreviousPage;
    end; // else if
    Exit;
  end; // if

  if ADelta > 0 then
  begin
    if FPdfViewer.CurrentPageIndex < (FPdfViewer.PageCount - 1) then
    begin
      FPdfViewer.NextPage;
    end // if
    else if FSetItemIndex < High(FSetItems) then
    begin
      LoadSetItemAt(FSetItemIndex + 1, False);
    end; // else if
  end // if
  else if ADelta < 0 then
  begin
    if FPdfViewer.CurrentPageIndex > 0 then
    begin
      FPdfViewer.PreviousPage;
    end // if
    else if FSetItemIndex > 0 then
    begin
      LoadSetItemAt(FSetItemIndex - 1, True);
    end; // else if
  end; // else if
end; // TurnPerformancePage

//***************************************************************************
//
// OPERATION : Jump to the first page of the first set item, or the last page
//             of the last set item (long foot-pedal while in a set).
//
// I/P       : AToEnd : Boolean - False = start of set; True = end of set.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.GoToSetBoundary(AToEnd: Boolean);
begin
  if not InSetSession then
  begin
    Exit;
  end; // if

  if AToEnd then
  begin
    LoadSetItemAt(High(FSetItems), True);
  end // if
  else
  begin
    LoadSetItemAt(0, False);
  end; // else
end; // GoToSetBoundary

//***************************************************************************
//
// OPERATION : Touch/swipe forward handler — set-aware page turn.
//
// I/P       : Sender : TObject - The page-turn helper.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.PageTurnForward(Sender: TObject);
begin
  TurnPerformancePage(1);
end; // PageTurnForward

//***************************************************************************
//
// OPERATION : Touch/swipe back handler — set-aware page turn.
//
// I/P       : Sender : TObject - The page-turn helper.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.PageTurnBack(Sender: TObject);
begin
  TurnPerformancePage(-1);
end; // PageTurnBack

//***************************************************************************
//
// OPERATION : Route viewer cursor / page keys through set-aware navigation.
//             Clearing Key stops TPdfViewer.KeyDown from also calling
//             NextPage / PreviousPage on the current document only.
//
// I/P       : Sender : TObject - The PDF viewer.
//
//             Key, KeyChar, Shift - Standard FMX key event arguments.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.PdfViewerKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState);
begin
  if (ssCtrl in Shift) or (ssCommand in Shift) or (ssAlt in Shift) then
  begin
    Exit;
  end; // if

  case Key of
    vkUp, vkLeft, vkPrior:
    begin
      TurnPerformancePage(-1);
      Key := 0;
    end;
    vkDown, vkRight, vkNext:
    begin
      TurnPerformancePage(1);
      Key := 0;
    end;
    vkHome:
    begin
      if InSetSession then
      begin
        GoToSetBoundary(False);
      end // if
      else if (FPdfViewer <> nil) and FPdfViewer.IsDocumentLoaded then
      begin
        FPdfViewer.FirstPage;
      end; // else if
      Key := 0;
    end;
    vkEnd:
    begin
      if InSetSession then
      begin
        GoToSetBoundary(True);
      end // if
      else if (FPdfViewer <> nil) and FPdfViewer.IsDocumentLoaded then
      begin
        FPdfViewer.LastPage;
      end; // else if
      Key := 0;
    end;
  end; // case
end; // PdfViewerKeyDown
//***************************************************************************
procedure TfMain.LoadPdfFile(const AFilePath: string);
begin
  if FLoadingPdf then
  begin
    Exit;
  end; // if

  if (FPdfViewer = nil) or (csDestroying in ComponentState) then
  begin
    Exit;
  end; // if

  FLoadingPdf := True;
  try
    if annotating then
    begin
      SaveAnnotationsIfNeeded;
      annotating := FALSE;
      SetAnnotating;
    end // if
    else
    begin
      SaveAnnotationsIfNeeded;
    end; // else

    if not TFile.Exists(AFilePath) then
    begin
      ShowMessage('File not found: ' + AFilePath);
      Exit;
    end; // if

    try
      FPdfViewer.LoadFromFile(AFilePath);

      FCurrentPdfPath := AFilePath;
      Caption := 'KED PDF Viewer - ' + TPath.GetFileName(AFilePath);
      LoadAnnotationsForCurrentPdf;
      UpdateStatusBar;
      SetAnnotating;
      if FStartupReady then
      begin
        FPdfViewer.SetFocus;
      end; // if
    except
      on E: EPdfException do
      begin
        ShowMessage('Error loading PDF: ' + E.Message);
        FAnnotations.Clear;
        FScoreId := -1;
        SyncMarkupOverlayPage;
        UpdateStatusBar;
        SetAnnotating;
      end; // on
    end; // try
  finally
    FLoadingPdf := False;
  end; // try
end; // LoadPdfFile

//***************************************************************************
//
// OPERATION : Refresh the status line after the visible page changes.
//
// I/P       : Sender : TObject - The viewer that changed page.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.OnPdfViewerPageChanged(Sender: TObject);
begin
  if FLoadingPdf or (csDestroying in ComponentState) then
  begin
    Exit;
  end; // if

  SaveAnnotationsIfNeeded;
  SyncMarkupOverlayPage;
  UpdateStatusBar;
end; // OnPdfViewerPageChanged

//***************************************************************************
//
// OPERATION : Accept a drag from Explorer when the first file is a PDF.
//             This replaces the VCL WM_DROPFILES handler.
//
// I/P       : Data : TDragObject - Drag payload, including file paths.
//
//             Point : TPointF - Pointer position over the form.
//
//             Operation : TDragOperation - Set to copy for a PDF, otherwise
//             none.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.DragOver(const Data: TDragObject; const Point: TPointF;
  var Operation: TDragOperation);
begin
  if (Length(Data.Files) > 0) and
    (TPath.GetExtension(Data.Files[0]).ToLower = '.pdf') then
  begin
    Operation := TDragOperation.Copy;
  end // if
  else
  begin
    Operation := TDragOperation.None;
  end; // else
end; // DragOver

//***************************************************************************
//
// OPERATION : Load a PDF dropped onto the form.
//
// I/P       : Data : TDragObject - Drag payload, including file paths.
//
//             Point : TPointF - Drop position over the form.
//
// O/P       : None
//
//***************************************************************************
procedure TfMain.DragDrop(const Data: TDragObject; const Point: TPointF);
begin
  if Length(Data.Files) > 0 then
  begin
    if TPath.GetExtension(Data.Files[0]).ToLower = '.pdf' then
    begin
      OpenStandalonePdf(Data.Files[0]);
    end // if
    else
    begin
      ShowMessage('Please drop PDF files only.');
    end; // else
  end; // if
end; // DragDrop

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.FootPedal(Sender: TObject; Pedal: TFootswitchPedal);
begin
  if (FPdfViewer = nil) or (FPdfViewer.Document = nil) or
     (not FPdfViewer.Document.IsLoaded) then
  begin
    Exit;
  end; // if

  case Pedal of
    fpPrevShort:
      TurnPerformancePage(-1);
    fpNextShort:
      TurnPerformancePage(1);
    fpPrevLong:
      begin
        if InSetSession then
        begin
          GoToSetBoundary(False);
        end // if
        else
        begin
          FPdfViewer.FirstPage;
        end; // else
      end;
    fpNextLong:
      begin
        if InSetSession then
        begin
          GoToSetBoundary(True);
        end // if
        else
        begin
          FPdfViewer.LastPage;
        end; // else
      end;
  end; // case
end; // FootPedal

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.FootStatusChanged(Sender: TObject);
begin
  UpdateStatusBar;
end; // FootStatusChanged

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
function TfMain.FootswitchStatusText: string;
begin
  if (FFoot <> nil) and FFoot.Linked then
  begin
    Result := Format('Footswitch: %s  fw %s',
      [FFoot.ActivePort, FFoot.FirmwareVersion])
  end // if
  else
  begin
    Result := 'Footswitch: searching...';
  end; // else
end; // FootswitchStatusText

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfMain.UpdateStatusBar;
var
  LFileName: string;
  LPdfVersion: string;
  LPdfAInfo: string;
  LStatusText: string;

begin
  if ((FCurrentPdfPath = '') or
      (FPdfViewer.Document = nil) or
      (not FPdfViewer.Document.IsLoaded)) then
  begin
    StatusLabel.Text := FootswitchStatusText;
    Exit;
  end; // if

  LFileName := TPath.GetFileName(FCurrentPdfPath);
  LPdfVersion := FPdfViewer.Document.GetFileVersionString;
  LPdfAInfo := FPdfViewer.Document.GetPdfAInfo;

  if InSetSession then
  begin
    LStatusText := Format('Set: %s - %d/%d | %s',
      [FSetName, FSetItemIndex + 1, Length(FSetItems), LFileName]);
  end // if
  else
  begin
    LStatusText := Format('File: %s', [LFileName]);
  end; // else

  LStatusText := LStatusText + Format('  |  PDF Version: %s', [LPdfVersion]);

  if LPdfAInfo <> '' then
  begin
    LStatusText := LStatusText + '  |  ' + LPdfAInfo;
  end; // if

  LStatusText := LStatusText + Format('  |  Page %d/%d  |  %s',
    [FPdfViewer.CurrentPageIndex + 1, FPdfViewer.PageCount,
     FootswitchStatusText]);

  StatusLabel.Text := LStatusText;
end; // UpdateStatusBar
end. // Main.Form
