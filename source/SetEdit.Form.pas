{*******************************************************************************
  Unit: SetEdit.Form

  Modal editor for a set's name and notes. Extra fields can be added later
  without crowding the Manage Sets list layout.
*******************************************************************************}
unit SetEdit.Form;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls,
  FMX.Controls.Presentation, FMX.Edit, FMX.Memo.Types, FMX.ScrollBox, FMX.Memo,
  FMX.Layouts;

type
  TfSetEdit = class(TForm)
    pButtons: TPanel;
    bDone: TButton;
    bCancel: TButton;
    pFields: TPanel;
    lblName: TLabel;
    eName: TEdit;
    lblNotes: TLabel;
    memNotes: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure bDoneClick(Sender: TObject);
    procedure bCancelClick(Sender: TObject);
    procedure eNameTyping(Sender: TObject);
  private
    procedure UpdateDoneEnabled;
  public
    function Execute(const ATitle: string; var AName, ANotes: string): Boolean;
  end;

var
  fSetEdit: TfSetEdit;

implementation

{$R *.fmx}

//***************************************************************************
//
// OPERATION : Enable Done only when the set name is non-blank.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSetEdit.UpdateDoneEnabled;
begin
  bDone.Enabled := Trim(eName.Text) <> '';
end; // UpdateDoneEnabled

//***************************************************************************
//
// OPERATION : Initialise control state for a centred set-details editor.
//
// I/P       : Sender : TObject - The form being created.
//
// O/P       : None
//
//***************************************************************************
procedure TfSetEdit.FormCreate(Sender: TObject);
begin
  UpdateDoneEnabled;
end; // FormCreate

//***************************************************************************
//
// OPERATION : Refresh Done enablement on each keystroke in the name edit.
//
// I/P       : Sender : TObject - The name edit (OnTyping).
//
// O/P       : None
//
//***************************************************************************
procedure TfSetEdit.eNameTyping(Sender: TObject);
begin
  UpdateDoneEnabled;
end; // eNameTyping

//***************************************************************************
//
// OPERATION : Accept the dialog when a valid name is present.
//
// I/P       : Sender : TObject - The Done button.
//
// O/P       : None
//
//***************************************************************************
procedure TfSetEdit.bDoneClick(Sender: TObject);
begin
  if Trim(eName.Text) = '' then
  begin
    eName.SetFocus;
    Exit;
  end; // if

  ModalResult := mrOk;
end; // bDoneClick

//***************************************************************************
//
// OPERATION : Cancel the dialog without saving.
//
// I/P       : Sender : TObject - The Cancel button.
//
// O/P       : None
//
//***************************************************************************
procedure TfSetEdit.bCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end; // bCancelClick

//***************************************************************************
//
// OPERATION : Show a modal set name/notes editor and return the result.
//
// I/P       : ATitle : string - Caption for the dialog (Add set / Edit set).
//
//             AName : string - Incoming name; updated on OK.
//
//             ANotes : string - Incoming notes; updated on OK.
//
// O/P       : Boolean - True when the user accepted a non-blank name.
//
//***************************************************************************
function TfSetEdit.Execute(const ATitle: string; var AName, ANotes: string): Boolean;
begin
  Caption := ATitle;
  eName.Text := AName;
  memNotes.Text := ANotes;
  UpdateDoneEnabled;
  eName.SetFocus;
  eName.SelectAll;

  Result := ShowModal = mrOk;
  if Result then
  begin
    AName := Trim(eName.Text);
    ANotes := memNotes.Text;
  end; // if
end; // Execute

end.
