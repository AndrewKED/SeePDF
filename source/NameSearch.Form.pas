{*******************************************************************************
  Unit: NameSearch.Form

  Borderless, centred incremental name finder used by Manage Sets / PDFs /
  Audio and Select PDFs. Typing moves the caller's grid selection; Accept
  keeps it, Cancel / Escape restores the row from when Search was opened.
*******************************************************************************}
unit NameSearch.Form;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Actions,
  System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.ActnList, FMX.Dialogs,
  FMX.StdCtrls, FMX.Controls.Presentation, FMX.Edit, FMX.Layouts, FMX.Objects,
  FMX.Grid;

type
  TNameSearchMatchProc = reference to procedure(const AText: string);

  TfNameSearch = class(TForm)
    panChrome: TRectangle;
    layMain: TLayout;
    eSearch: TEdit;
    pButtons: TLayout;
    bAccept: TButton;
    bCancel: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure eSearchTyping(Sender: TObject);
    procedure eSearchChange(Sender: TObject);
    procedure bAcceptClick(Sender: TObject);
    procedure bCancelClick(Sender: TObject);
  private
    FOnMatch: TNameSearchMatchProc;
    procedure SetupEscapeToCancel;
    procedure EscapeCancelExecute(Sender: TObject);
    procedure NotifyMatch;
  public
    function Execute(AOnMatch: TNameSearchMatchProc): Boolean;
  end;

function NameSearchFindRow(AGrid: TStringGrid; const AText: string;
  AFallbackRow: Integer; ANameCol: Integer = 0): Integer;

var
  fNameSearch: TfNameSearch;

implementation

uses
  System.StrUtils;

{$R *.fmx}

//***************************************************************************
//
// OPERATION : Find the first grid row whose name column contains AText
//             (case insensitive). Empty text returns AFallbackRow; no match
//             returns -1 so the caller can leave the selection unchanged.
//
// I/P       : AGrid : TStringGrid - List to search.
//
//             AText : string - Typed search fragment.
//
//             AFallbackRow : Integer - Row to use when AText is blank.
//
//             ANameCol : Integer - Column holding the display name (default 0).
//
// O/P       : Integer - Target row, AFallbackRow, or -1.
//
//***************************************************************************
function NameSearchFindRow(AGrid: TStringGrid; const AText: string;
  AFallbackRow: Integer; ANameCol: Integer): Integer;
var
  i: Integer;
  needle: string;

begin
  Result := -1;
  if AGrid = nil then
  begin
    Exit;
  end; // if

  needle := Trim(AText);
  if needle = '' then
  begin
    if (AFallbackRow >= 0) and (AFallbackRow < AGrid.RowCount) then
    begin
      Result := AFallbackRow;
    end; // if
    Exit;
  end; // if

  for i := 0 to AGrid.RowCount - 1 do
  begin
    if AnsiContainsText(AGrid.Cells[ANameCol, i], needle) then
    begin
      Result := i;
      Exit;
    end; // if
  end; // for
end; // NameSearchFindRow

//***************************************************************************
//
// OPERATION : Wire Escape so Cancel restores the prior selection.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.SetupEscapeToCancel;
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
// OPERATION : Close as Cancel when Escape is pressed.
//
// I/P       : Sender : TObject - The Escape action.
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.EscapeCancelExecute(Sender: TObject);
begin
  ModalResult := mrCancel;
end; // EscapeCancelExecute

//***************************************************************************
//
// OPERATION : Tell the caller the current search text so it can move the row.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.NotifyMatch;
begin
  if Assigned(FOnMatch) then
  begin
    FOnMatch(eSearch.Text);
  end; // if
end; // NotifyMatch

//***************************************************************************
//
// OPERATION : Prepare Escape handling for the borderless search panel.
//
// I/P       : Sender : TObject - The form being created.
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.FormCreate(Sender: TObject);
begin
  SetupEscapeToCancel;
  FOnMatch := nil;
end; // FormCreate

//***************************************************************************
//
// OPERATION : Focus the search edit when the dialog appears.
//
// I/P       : Sender : TObject - The form.
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.FormShow(Sender: TObject);
begin
  eSearch.SetFocus;
end; // FormShow

//***************************************************************************
//
// OPERATION : Live-update the caller's selection on each keystroke.
//
// I/P       : Sender : TObject - The search edit.
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.eSearchTyping(Sender: TObject);
begin
  NotifyMatch;
end; // eSearchTyping

//***************************************************************************
//
// OPERATION : Live-update after paste or programmatic text changes.
//
// I/P       : Sender : TObject - The search edit.
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.eSearchChange(Sender: TObject);
begin
  NotifyMatch;
end; // eSearchChange

//***************************************************************************
//
// OPERATION : Keep the live-matched selection and close the dialog.
//
// I/P       : Sender : TObject - The Accept button (also Default / Enter).
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.bAcceptClick(Sender: TObject);
begin
  ModalResult := mrOk;
end; // bAcceptClick

//***************************************************************************
//
// OPERATION : Close so the caller can restore the original selection.
//
// I/P       : Sender : TObject - The Cancel button.
//
// O/P       : None
//
//***************************************************************************
procedure TfNameSearch.bCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end; // bCancelClick

//***************************************************************************
//
// OPERATION : Show the centred search panel and report Accept vs Cancel.
//
// I/P       : AOnMatch : TNameSearchMatchProc - Called with the edit text
//             whenever it changes so the owner can move its grid row.
//
// O/P       : Boolean - True when Accept / Enter closed the dialog.
//
//***************************************************************************
function TfNameSearch.Execute(AOnMatch: TNameSearchMatchProc): Boolean;
begin
  FOnMatch := AOnMatch;
  eSearch.Text := '';
  Result := ShowModal = mrOk;
  FOnMatch := nil;
end; // Execute

end.