{*******************************************************************************
  Unit: TextAnnotation.Form

  Modal editor for a free-text score annotation. Font size and style toggles
  apply to the whole memo; colour follows the active markup pen colour.
*******************************************************************************}
unit TextAnnotation.Form;

interface

uses
  System.SysUtils,
  System.Types,
  System.UITypes,
  System.Classes,
  FMX.Types,
  FMX.Controls,
  FMX.Forms,
  FMX.Graphics,
  FMX.Dialogs,
  FMX.Memo.Types,
  FMX.ScrollBox,
  FMX.Memo,
  FMX.StdCtrls,
  FMX.Controls.Presentation;

type
  TfTextAnnotation = class(TForm)
    Panel1: TPanel;
    bDone: TButton;
    Panel2: TPanel;
    memEntry: TMemo;
    Panel4: TPanel;
    bEnlargeFont: TButton;
    bDecreaseFont: TButton;
    sbBold: TSpeedButton;
    sbItalic: TSpeedButton;
    sbUnderline: TSpeedButton;
    sbStrikethrough: TSpeedButton;
    bCancel: TButton;
    procedure bEnlargeFontClick(Sender: TObject);
    procedure bDecreaseFontClick(Sender: TObject);
    procedure sbBoldClick(Sender: TObject);
    procedure sbItalicClick(Sender: TObject);
    procedure sbUnderlineClick(Sender: TObject);
    procedure sbStrikethroughClick(Sender: TObject);
    procedure bDoneClick(Sender: TObject);
    procedure bCancelClick(Sender: TObject);
    procedure FormCreate(Sender: TObject);
  private
    FTextColor: TAlphaColor;
    procedure ApplyMemoStyle;
    procedure ApplyChromeColour;
    procedure AdjustFontSize(ADelta: Single);
  public
    function Execute(AColor: TAlphaColor): Boolean;
    function EnteredText: string;
    function FontSize: Single;
    function IsBold: Boolean;
    function IsItalic: Boolean;
    function IsUnderline: Boolean;
    function IsStrikeout: Boolean;
  end;

var
  fTextAnnotation: TfTextAnnotation;

implementation

{$R *.fmx}

const
  CMinFontSize = 8.0;
  CMaxFontSize = 72.0;
  CDefaultFontSize = 18.0;
  CFontSizeStep = 2.0;

procedure TfTextAnnotation.FormCreate(Sender: TObject);
begin
  sbBold.StaysPressed := True;
  sbItalic.StaysPressed := True;
  sbUnderline.StaysPressed := True;
  sbStrikethrough.StaysPressed := True;

  bEnlargeFont.StyledSettings := bEnlargeFont.StyledSettings - [TStyledSetting.FontColor];
  bDecreaseFont.StyledSettings := bDecreaseFont.StyledSettings - [TStyledSetting.FontColor];
  sbBold.StyledSettings := sbBold.StyledSettings - [TStyledSetting.FontColor];
  sbItalic.StyledSettings := sbItalic.StyledSettings - [TStyledSetting.FontColor];
  sbUnderline.StyledSettings := sbUnderline.StyledSettings - [TStyledSetting.FontColor];
  sbStrikethrough.StyledSettings := sbStrikethrough.StyledSettings -
    [TStyledSetting.FontColor];
  memEntry.StyledSettings := memEntry.StyledSettings - [TStyledSetting.FontColor] -
    [TStyledSetting.Size] - [TStyledSetting.Style];
end; // FormCreate

procedure TfTextAnnotation.ApplyMemoStyle;
var
  styles: TFontStyles;

begin
  styles := [];
  if sbBold.IsPressed then
  begin
    Include(styles, TFontStyle.fsBold);
  end; // if
  if sbItalic.IsPressed then
  begin
    Include(styles, TFontStyle.fsItalic);
  end; // if
  if sbUnderline.IsPressed then
  begin
    Include(styles, TFontStyle.fsUnderline);
  end; // if
  if sbStrikethrough.IsPressed then
  begin
    Include(styles, TFontStyle.fsStrikeOut);
  end; // if

  memEntry.TextSettings.Font.Style := styles;
  memEntry.Font.Style := styles;
  memEntry.FontColor := FTextColor;
  memEntry.TextSettings.FontColor := FTextColor;
end; // ApplyMemoStyle

procedure TfTextAnnotation.ApplyChromeColour;
begin
  bEnlargeFont.FontColor := FTextColor;
  bDecreaseFont.FontColor := FTextColor;
  sbBold.FontColor := FTextColor;
  sbItalic.FontColor := FTextColor;
  sbUnderline.FontColor := FTextColor;
  sbStrikethrough.FontColor := FTextColor;
end; // ApplyChromeColour

procedure TfTextAnnotation.AdjustFontSize(ADelta: Single);
var
  size: Single;

begin
  size := memEntry.Font.Size + ADelta;
  if size < CMinFontSize then
  begin
    size := CMinFontSize;
  end; // if
  if size > CMaxFontSize then
  begin
    size := CMaxFontSize;
  end; // if

  memEntry.Font.Size := size;
  memEntry.TextSettings.Font.Size := size;
end; // AdjustFontSize

function TfTextAnnotation.Execute(AColor: TAlphaColor): Boolean;
begin
  FTextColor := AColor;
  memEntry.Text := '';
  memEntry.Font.Size := CDefaultFontSize;
  memEntry.TextSettings.Font.Size := CDefaultFontSize;
  sbBold.IsPressed := False;
  sbItalic.IsPressed := False;
  sbUnderline.IsPressed := False;
  sbStrikethrough.IsPressed := False;
  ApplyChromeColour;
  ApplyMemoStyle;
  memEntry.SetFocus;

  Result := (ShowModal = mrOk) and (Trim(memEntry.Text) <> '');
end; // Execute

function TfTextAnnotation.EnteredText: string;
begin
  Result := memEntry.Text;
end; // EnteredText

function TfTextAnnotation.FontSize: Single;
begin
  Result := memEntry.Font.Size;
end; // FontSize

function TfTextAnnotation.IsBold: Boolean;
begin
  Result := sbBold.IsPressed;
end; // IsBold

function TfTextAnnotation.IsItalic: Boolean;
begin
  Result := sbItalic.IsPressed;
end; // IsItalic

function TfTextAnnotation.IsUnderline: Boolean;
begin
  Result := sbUnderline.IsPressed;
end; // IsUnderline

function TfTextAnnotation.IsStrikeout: Boolean;
begin
  Result := sbStrikethrough.IsPressed;
end; // IsStrikeout

procedure TfTextAnnotation.bCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end; // bCancelClick

procedure TfTextAnnotation.bDoneClick(Sender: TObject);
begin
  if Trim(memEntry.Text) = '' then
  begin
    ShowMessage('Enter some text before accepting the annotation.');
    ModalResult := mrNone;
    Exit;
  end; // if

  ModalResult := mrOk;
end; // bDoneClick

procedure TfTextAnnotation.bDecreaseFontClick(Sender: TObject);
begin
  AdjustFontSize(-CFontSizeStep);
end; // bDecreaseFontClick

procedure TfTextAnnotation.bEnlargeFontClick(Sender: TObject);
begin
  AdjustFontSize(CFontSizeStep);
end; // bEnlargeFontClick

procedure TfTextAnnotation.sbBoldClick(Sender: TObject);
begin
  ApplyMemoStyle;
end; // sbBoldClick

procedure TfTextAnnotation.sbItalicClick(Sender: TObject);
begin
  ApplyMemoStyle;
end; // sbItalicClick

procedure TfTextAnnotation.sbStrikethroughClick(Sender: TObject);
begin
  ApplyMemoStyle;
end; // sbStrikethroughClick

procedure TfTextAnnotation.sbUnderlineClick(Sender: TObject);
begin
  ApplyMemoStyle;
end; // sbUnderlineClick

end. // TextAnnotation.Form