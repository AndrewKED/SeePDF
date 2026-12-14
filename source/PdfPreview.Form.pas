{*******************************************************************************
  Unit: PdfPreview.Form

  Small, centred, read-only PDF preview used when picking scores for a set.
  About half the screen size so it is distinct from the main viewer.
*******************************************************************************}
unit PdfPreview.Form;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Actions,
  System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.ActnList, FMX.Dialogs,
  DX.Pdf.Viewer.FMX, DX.Pdf.Document;

type
  TfPdfPreview = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
  private
    FPdfViewer: TPdfViewer;
    FFilePath: string;
    procedure ApplyHalfScreenSize;
    procedure SetupEscapeToClose;
    procedure EscapeCloseExecute(Sender: TObject);
  public
    function Execute(const AFilePath: string): Boolean;
  end;

var
  fPdfPreview: TfPdfPreview;

implementation

uses
  System.IOUtils;

{$R *.fmx}

//***************************************************************************
//
// OPERATION : Size this form to roughly half the primary screen area.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfPdfPreview.ApplyHalfScreenSize;
var
  screenW: Single;
  screenH: Single;

begin
  screenW := Screen.Size.Width;
  screenH := Screen.Size.Height;
  if screenW < 100 then
  begin
    screenW := 1280;
  end; // if
  if screenH < 100 then
  begin
    screenH := 800;
  end; // if

  Width := Trunc(screenW * 0.5);
  Height := Trunc(screenH * 0.5);
end; // ApplyHalfScreenSize

//***************************************************************************
//
// OPERATION : Wire Escape so the preview dialog closes without Accept.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfPdfPreview.SetupEscapeToClose;
var
  actions: TActionList;
  act: TAction;

begin
  actions := TActionList.Create(Self);
  act := TAction.Create(Self);
  act.ActionList := actions;
  act.ShortCut := vkEscape;
  act.OnExecute := EscapeCloseExecute;
end; // SetupEscapeToClose

//***************************************************************************
//
// OPERATION : Close the modal preview when Escape is pressed.
//
// I/P       : Sender : TObject - The Escape action.
//
// O/P       : None
//
//***************************************************************************
procedure TfPdfPreview.EscapeCloseExecute(Sender: TObject);
begin
  ModalResult := mrCancel;
end; // EscapeCloseExecute

//***************************************************************************
//
// OPERATION : Create the embedded Pdfium viewer control.
//
// I/P       : Sender : TObject - The form being created.
//
// O/P       : None
//
//***************************************************************************
procedure TfPdfPreview.FormCreate(Sender: TObject);
begin
  SetupEscapeToClose;
  FFilePath := '';
  FPdfViewer := TPdfViewer.Create(Self);
  FPdfViewer.Parent := Self;
  FPdfViewer.Align := TAlignLayout.Client;
  FPdfViewer.BackgroundColor := TAlphaColors.White;
end; // FormCreate

//***************************************************************************
//
// OPERATION : Release the viewer before the form is destroyed.
//
// I/P       : Sender : TObject - The form being destroyed.
//
// O/P       : None
//
//***************************************************************************
procedure TfPdfPreview.FormDestroy(Sender: TObject);
begin
  FreeAndNil(FPdfViewer);
end; // FormDestroy

//***************************************************************************
//
// OPERATION : Apply half-screen size once the form is about to appear.
//
// I/P       : Sender : TObject - The form.
//
// O/P       : None
//
//***************************************************************************
procedure TfPdfPreview.FormShow(Sender: TObject);
begin
  ApplyHalfScreenSize;
  if FPdfViewer <> nil then
  begin
    FPdfViewer.SetFocus;
  end; // if
end; // FormShow

//***************************************************************************
//
// OPERATION : Show a centred half-screen preview of the given PDF file.
//
// I/P       : AFilePath : string - Absolute path of the PDF to display.
//
// O/P       : Boolean - True when the file loaded and the dialog was shown.
//
//***************************************************************************
function TfPdfPreview.Execute(const AFilePath: string): Boolean;
begin
  Result := False;
  FFilePath := Trim(AFilePath);
  if (FFilePath = '') or (not TFile.Exists(FFilePath)) then
  begin
    FMX.Dialogs.ShowMessage('File not found: ' + FFilePath);
    Exit;
  end; // if

  Caption := TPath.GetFileName(FFilePath);
  try
    FPdfViewer.LoadFromFile(FFilePath);
  except
    on E: EPdfException do
    begin
      FMX.Dialogs.ShowMessage('Error loading PDF: ' + E.Message);
      Exit;
    end; // on
  end; // try

  ApplyHalfScreenSize;
  ShowModal;
  Result := True;
end; // Execute

end.