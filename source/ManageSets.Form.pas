{*******************************************************************************
  Unit: ManageSets.Form

  Catalogue and editor for performance sets: ordered sequences of scores.
  Set name/notes are edited in TfSetEdit; the right-hand list shows items.

*******************************************************************************}
unit ManageSets.Form;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Actions,
  System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.ActnList, FMX.Dialogs,
  FMX.DialogService.Sync, FMX.StdCtrls, FMX.Edit, FMX.Controls.Presentation,
  FMX.Layouts, System.Rtti, FMX.Grid.Style, FMX.Grid, FMX.ScrollBox,
  FMX.Memo.Types, FMX.Memo, FMX.ListBox;

type
  TfManageSets = class(TForm)
    OpenDialog: TOpenDialog;
    lblListStatus: TLabel;
    pSets: TPanel;
    pBottom: TPanel;
    pSetOptions: TPanel;
    bAdd: TButton;
    bEdit: TButton;
    bDelete: TButton;
    bSearch: TButton;
    bView: TButton;
    sbFilter: TSpeedButton;
    pEdit: TPanel;
    bAccept: TButton;
    bCancel: TButton;
    sgSets: TStringGrid;
    scSetName: TStringColumn;
    gbSetNotes: TGroupBox;
    memSetNotes: TMemo;
    Splitter1: TSplitter;
    pPDFs: TPanel;
    pPDFOptions: TPanel;
    bAddPDF: TButton;
    bMoveUp: TButton;
    bPreviewPDF: TButton;
    Panel4: TPanel;
    Button6: TButton;
    Button7: TButton;
    bMoveDown: TButton;
    bRemovePDF: TButton;
    gbPDFNotes: TGroupBox;
    memPDFNotes: TMemo;
    sgPDFs: TStringGrid;
    scPDFName: TStringColumn;
    scGenre: TStringColumn;  scTimeSignature: TStringColumn;
    procedure bAddClick(Sender: TObject);
    procedure bEditClick(Sender: TObject);
    procedure bAcceptClick(Sender: TObject);
    procedure bCancelClick(Sender: TObject);
    procedure FormActivate(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure sgSetsCellClick(const Column: TColumn; const Row: Integer);
    procedure sgSetsSelChanged(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure sgSetsHeaderClick(Column: TColumn);
    procedure sgSetsCellDblClick(const Column: TColumn; const Row: Integer);
    procedure bViewClick(Sender: TObject);
    procedure bDeleteClick(Sender: TObject);
    procedure sbFilterClick(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure bPreviewPDFClick(Sender: TObject);
    procedure bAddPDFClick(Sender: TObject);
    procedure Splitter1Resize(Sender: TObject);
    procedure bMoveUpClick(Sender: TObject);
    procedure bMoveDownClick(Sender: TObject);
    procedure bRemovePDFClick(Sender: TObject);
    procedure sgPDFsSelChanged(Sender: TObject);
    procedure sgSetsResize(Sender: TObject);
    procedure sgPDFsResize(Sender: TObject);
    procedure bSearchClick(Sender: TObject);
  private
    type
      TSetDetail = record
        Id: Int64;
        Notes: string;
      end;

      TItemDetail = record
        Id: Int64;
        ScoreId: Int64;
        ItemOrder: Integer;
        Notes: string;
      end;
    var
      setDetails: TArray<TSetDetail>;
      itemDetails: TArray<TItemDetail>;
      sortFwd: Boolean;
      savedSetId: Int64;
      FSelectedSetId: Int64;
      FSplitterRatio: Double;
      FApplyingSplitter: Boolean;
      FSplitterReady: Boolean;
    procedure LoadSets(const selectId: Int64);
    procedure LoadSetItems(const setId: Int64);
    procedure ShowSelectedSet;
    procedure ShowSelectedItem;
    procedure UpdateListStatus;
    procedure UpdateSetButtons;
    procedure UpdateItemButtons;
    procedure LayoutColumns;
    function OptionsBarWidth(ABar: TControl): Single;
    procedure ApplySplitterConstraints;
    procedure ApplySplitterRatio(ARatio: Double);
    procedure LoadSplitterSettings;
    procedure SaveSplitterSettings;
    function GenreName(const genreId: Integer): string;
    function CurrentSetId: Int64;
    function CurrentItemId: Int64;
    procedure SelectSetItemById(const itemId: Int64);
    procedure SwapAdjacentSetItems(const row, otherRow: Integer);
    function EditSetDetails(const ATitle: string; var AName, ANotes: string): Boolean;
    procedure SetupEscapeToCancel;
    procedure EscapeCancelExecute(Sender: TObject);
  public
    property SelectedSetId: Int64 read FSelectedSetId;
  end;

var
  fManageSets: TfManageSets;

implementation

uses
  System.IOUtils,
  Data.DB,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  FMX.Grid_Ops,
  Constants, Configuration, Data,
  SetEdit.Form, SelectPDFs.Form, PdfPreview.Form, NameSearch.Form;

{$R *.fmx}

//***************************************************************************
//
// OPERATION : Map a stored genre id to its display name.
//
// I/P       : genreId : Integer - Value from scores.genre.
//
// O/P       : string - Matching TUNE_TYPES name, or blank when unknown.
//
//***************************************************************************
function TfManageSets.GenreName(const genreId: Integer): string;
var
  n: Integer;

begin
  Result := '';
  for n := Low(TUNE_TYPES) to High(TUNE_TYPES) do
  begin
    if TUNE_TYPES[n].id = TTuneType(genreId) then
    begin
      Result := TUNE_TYPES[n].name;
      Exit;
    end; // if
  end; // for
end; // GenreName

//***************************************************************************
//
// OPERATION : Return the database id of the highlighted set, or 0.
//
// I/P       : None
//
// O/P       : Int64 - sets.id for the selected row.
//
//***************************************************************************
function TfManageSets.CurrentSetId: Int64;
var
  row: Integer;

begin
  Result := 0;
  row := sgSets.Selected;
  if (row >= 0) and (row < Length(setDetails)) then
  begin
    Result := setDetails[row].Id;
  end; // if
end; // CurrentSetId

//***************************************************************************
//
// OPERATION : Return the database id of the highlighted set item, or 0.
//
// I/P       : None
//
// O/P       : Int64 - set_items.id for the selected row.
//
//***************************************************************************
function TfManageSets.CurrentItemId: Int64;
var
  row: Integer;

begin
  Result := 0;
  row := sgPDFs.Selected;
  if (row >= 0) and (row < Length(itemDetails)) then
  begin
    Result := itemDetails[row].Id;
  end; // if
end; // CurrentItemId

//***************************************************************************
//
// OPERATION : Select the set-item grid row that matches a set_items.id.
//
// I/P       : itemId : Int64 - Target set_items.id; clears selection when 0
//             or not found.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.SelectSetItemById(const itemId: Int64);
var
  row: Integer;

begin
  if itemId = 0 then
  begin
    sgPDFs.Selected := -1;
    ShowSelectedItem;
    Exit;
  end; // if

  for row := 0 to High(itemDetails) do
  begin
    if itemDetails[row].Id = itemId then
    begin
      sgPDFs.Selected := row;
      ShowSelectedItem;
      Exit;
    end; // if
  end; // for

  if sgPDFs.RowCount > 0 then
  begin
    sgPDFs.Selected := 0;
  end // if
  else
  begin
    sgPDFs.Selected := -1;
  end; // else
  ShowSelectedItem;
end; // SelectSetItemById

//***************************************************************************
//
// OPERATION : Swap itemOrder for two adjacent set items, avoiding the
//             UNIQUE (idSet, itemOrder) conflict via a temporary order.
//
// I/P       : row, otherRow : Integer - Indexes into itemDetails / sgPDFs.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.SwapAdjacentSetItems(const row, otherRow: Integer);
var
  setId: Int64;
  idA: Int64;
  idB: Int64;
  orderA: Integer;
  orderB: Integer;
  tempOrder: Integer;

begin
  setId := CurrentSetId;
  if (setId = 0) or
     (row < 0) or (row > High(itemDetails)) or
     (otherRow < 0) or (otherRow > High(itemDetails)) then
  begin
    Exit;
  end; // if

  idA := itemDetails[row].Id;
  idB := itemDetails[otherRow].Id;
  orderA := itemDetails[row].ItemOrder;
  orderB := itemDetails[otherRow].ItemOrder;

  DataModule1.query.Close;
  DataModule1.query.SQL.Text :=
    'SELECT COALESCE(MAX(itemOrder), 0) + 1 AS tempOrder ' +
    'FROM set_items WHERE idSet = :idSet';
  DataModule1.query.ParamByName('idSet').AsLargeInt := setId;
  DataModule1.query.Open;
  try
    tempOrder := DataModule1.query.FieldByName('tempOrder').AsInteger;
  finally
    DataModule1.query.Close;
  end; // try

  DataModule1.query.SQL.Text :=
    'UPDATE set_items SET itemOrder = :itemOrder WHERE id = :id';
  DataModule1.query.ParamByName('itemOrder').AsInteger := tempOrder;
  DataModule1.query.ParamByName('id').AsLargeInt := idA;
  DataModule1.query.ExecSQL;

  DataModule1.query.ParamByName('itemOrder').AsInteger := orderA;
  DataModule1.query.ParamByName('id').AsLargeInt := idB;
  DataModule1.query.ExecSQL;

  DataModule1.query.ParamByName('itemOrder').AsInteger := orderB;
  DataModule1.query.ParamByName('id').AsLargeInt := idA;
  DataModule1.query.ExecSQL;

  LoadSetItems(setId);
  SelectSetItemById(idA);
end; // SwapAdjacentSetItems

//***************************************************************************
//
// OPERATION : Run the centred set name/notes editor and return acceptance.
//
// I/P       : ATitle : string - Dialog caption.
//
//             AName, ANotes : string - Values edited in place on OK.
//
// O/P       : Boolean - True when the user accepted a non-blank name.
//
//***************************************************************************
function TfManageSets.EditSetDetails(const ATitle: string;
  var AName, ANotes: string): Boolean;
var
  dlg: TfSetEdit;

begin
  dlg := TfSetEdit.Create(Self);
  try
    Result := dlg.Execute(ATitle, AName, ANotes);
  finally
    FreeAndNil(dlg);
  end; // try
end; // EditSetDetails

//***************************************************************************
//
// OPERATION : Size the set and item grid columns for the current client area.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.LayoutColumns;
begin
  // Parent panes may have a new width before the Align=Client grids report it.
  if pSets <> nil then
  begin
    pSets.Repaint;
  end; // if

  if pPDFs <> nil then
  begin
    pPDFs.Repaint;
  end; // if

  ResizeGridColumns(sgSets, [1]);
  ResizeGridColumns(sgPDFs, [7, 2, 2]);
end; // LayoutColumns

//***************************************************************************
//
// OPERATION : Total width occupied by visible left-aligned controls on a
//             options toolbar (buttons + margins).
//
// I/P       : ABar : TControl - pSetOptions or pPDFOptions.
//
// O/P       : Single - Minimum pane width that keeps those controls visible.
//
//***************************************************************************
function TfManageSets.OptionsBarWidth(ABar: TControl): Single;
var
  i: Integer;
  child: TControl;

begin
  Result := 0;
  if ABar = nil then
  begin
    Exit;
  end; // if

  for i := 0 to ABar.ControlsCount - 1 do
  begin
    if not (ABar.Controls[i] is TControl) then
    begin
      Continue;
    end; // if
    child := TControl(ABar.Controls[i]);
    // Disabled buttons must stay Visible so they still reserve width here.
    if not child.Visible then
    begin
      Continue;
    end; // if
    if child.Align in [TAlignLayout.Left, TAlignLayout.MostLeft] then
    begin
      Result := Result + child.Margins.Left + child.Width + child.Margins.Right;
    end; // if
  end; // for

  // Small trailing pad so the last button is not flush to the splitter.
  Result := Result + 10;
end; // OptionsBarWidth

//***************************************************************************
//
// OPERATION : Keep the sets pane between the two option-bar minimum widths.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.ApplySplitterConstraints;
var
  minLeft: Single;
  minRight: Single;
  splitterW: Single;
  maxLeft: Single;

begin
  if FApplyingSplitter or (not FSplitterReady) then
  begin
    Exit;
  end; // if

  FApplyingSplitter := True;
  try
    minLeft := OptionsBarWidth(pSetOptions);
    minRight := OptionsBarWidth(pPDFOptions);
    splitterW := Splitter1.Width;
    if splitterW <= 0 then
    begin
      splitterW := 21;
    end; // if

    // FMX applies MinSize to BOTH sides. Max(left,right) stops either pane
    // being crushed; pSets clamp below still honours each toolbar width.
    if minLeft > minRight then
    begin
      Splitter1.MinSize := minLeft;
    end // if
    else
    begin
      Splitter1.MinSize := minRight;
    end; // else

    maxLeft := ClientWidth - splitterW - minRight;
    if maxLeft < minLeft then
    begin
      maxLeft := minLeft;
    end; // if

    if pSets.Width < minLeft then
    begin
      pSets.Width := minLeft;
    end // if
    else if pSets.Width > maxLeft then
    begin
      pSets.Width := maxLeft;
    end; // else if
  finally
    FApplyingSplitter := False;
  end; // try
end; // ApplySplitterConstraints

//***************************************************************************
//
// OPERATION : Apply a stored sets-pane ratio of the width beside the splitter.
//
// I/P       : ARatio : Double - Fraction of (client width - splitter) for pSets.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.ApplySplitterRatio(ARatio: Double);
var
  splitterW: Single;
  avail: Single;

begin
  if ARatio < 0.15 then
  begin
    ARatio := 0.15;
  end // if
  else if ARatio > 0.85 then
  begin
    ARatio := 0.85;
  end; // else if

  FSplitterRatio := ARatio;
  splitterW := Splitter1.Width;
  if splitterW <= 0 then
  begin
    splitterW := 21;
  end; // if
  avail := ClientWidth - splitterW;
  if avail < 1 then
  begin
    Exit;
  end; // if

  FApplyingSplitter := True;
  try
    pSets.Width := avail * ARatio;
  finally
    FApplyingSplitter := False;
  end; // try

  ApplySplitterConstraints;
end; // ApplySplitterRatio

//***************************************************************************
//
// OPERATION : Read the saved sets/PDF splitter ratio from config.ini.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.LoadSplitterSettings;
begin
  FSplitterRatio := progConfig.ReadFloat('ManageSets', 'SplitterRatio', 0.55);
  if FSplitterRatio < 0.15 then
  begin
    FSplitterRatio := 0.15;
  end // if
  else if FSplitterRatio > 0.85 then
  begin
    FSplitterRatio := 0.85;
  end; // else if
end; // LoadSplitterSettings

//***************************************************************************
//
// OPERATION : Persist the current sets/PDF splitter ratio to config.ini.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.SaveSplitterSettings;
var
  splitterW: Single;
  avail: Single;

begin
  if not FSplitterReady then
  begin
    Exit;
  end; // if

  splitterW := Splitter1.Width;
  if splitterW <= 0 then
  begin
    splitterW := 21;
  end; // if
  avail := ClientWidth - splitterW;
  if avail < 1 then
  begin
    Exit;
  end; // if

  FSplitterRatio := pSets.Width / avail;
  progConfig.WriteFloat('ManageSets', 'SplitterRatio', FSplitterRatio);
end; // SaveSplitterSettings

//***************************************************************************
//
// OPERATION : Refresh the status label with set and item counts.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.UpdateListStatus;
begin
  lblListStatus.Text := Format('%d set(s)  |  %d item(s) in selection',
    [Length(setDetails), Length(itemDetails)]);
end; // UpdateListStatus

//***************************************************************************
//
// OPERATION : Enable set toolbar actions according to selection.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.UpdateSetButtons;
var
  hasSet: Boolean;

begin
  hasSet := CurrentSetId <> 0;
  bAdd.Enabled := True;
  bEdit.Enabled := hasSet;
  bDelete.Enabled := hasSet;
  bView.Enabled := hasSet and (Length(itemDetails) > 0);
  bAddPDF.Enabled := hasSet;
  bSearch.Enabled := sgSets.RowCount > 0;
  // Filter remains visible but disabled until implemented.
  sbFilter.Enabled := False;
end; // UpdateSetButtons

//***************************************************************************
//
// OPERATION : Enable item toolbar actions according to selection.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.UpdateItemButtons;
var
  row: Integer;
  hasItem: Boolean;
  hasSet: Boolean;

begin
  hasSet := CurrentSetId <> 0;
  row := sgPDFs.Selected;
  hasItem := (row >= 0) and (row < Length(itemDetails));

  bAddPDF.Enabled := hasSet;
  bPreviewPDF.Enabled := hasItem;
  bRemovePDF.Enabled := hasItem;
  bMoveUp.Enabled := hasItem and (row > 0);
  bMoveDown.Enabled := hasItem and (row < Length(itemDetails) - 1);
end; // UpdateItemButtons

//***************************************************************************
//
// OPERATION : Show notes for the highlighted set in the read-only memo.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.ShowSelectedSet;
var
  row: Integer;
  setId: Int64;

begin
  row := sgSets.Selected;
  if (row < 0) or (row >= Length(setDetails)) then
  begin
    memSetNotes.Text := '';
    LoadSetItems(0);
    UpdateSetButtons;
    Exit;
  end; // if

  memSetNotes.Text := setDetails[row].Notes;
  setId := setDetails[row].Id;
  savedSetId := setId;
  LoadSetItems(setId);
  UpdateSetButtons;
end; // ShowSelectedSet

//***************************************************************************
//
// OPERATION : Show per-item notes for the highlighted PDF in the set.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.ShowSelectedItem;
var
  row: Integer;

begin
  row := sgPDFs.Selected;
  if (row < 0) or (row >= Length(itemDetails)) then
  begin
    memPDFNotes.Text := '';
  end // if
  else
  begin
    memPDFNotes.Text := itemDetails[row].Notes;
  end; // else
  UpdateItemButtons;
end; // ShowSelectedItem

//***************************************************************************
//
// OPERATION : Load ordered items for a set into the right-hand grid.
//
// I/P       : setId : Int64 - Parent sets.id; clears the grid when 0.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.LoadSetItems(const setId: Int64);
var
  row: Integer;
  genreId: Integer;

begin
  SetLength(itemDetails, 0);
  sgPDFs.RowCount := 0;
  memPDFNotes.Text := '';

  if setId = 0 then
  begin
    UpdateListStatus;
    UpdateItemButtons;
    Exit;
  end; // if

  DataModule1.query.Close;
  DataModule1.query.SQL.Text :=
    'SELECT si.id, si.idScore, si.itemOrder, si.notes, ' +
    's.title, s.genre, s.timeSignature ' +
    'FROM set_items si ' +
    'LEFT JOIN scores s ON s.id = si.idScore ' +
    'WHERE si.idSet = :idSet ' +
    'ORDER BY si.itemOrder';
  DataModule1.query.ParamByName('idSet').AsLargeInt := setId;
  DataModule1.query.Open;
  try
    while not DataModule1.query.Eof do
    begin
      row := Length(itemDetails);
      SetLength(itemDetails, row + 1);
      itemDetails[row].Id := DataModule1.query.FieldByName('id').AsLargeInt;
      itemDetails[row].ScoreId :=
        DataModule1.query.FieldByName('idScore').AsLargeInt;
      itemDetails[row].ItemOrder :=
        DataModule1.query.FieldByName('itemOrder').AsInteger;
      itemDetails[row].Notes := DataModule1.query.FieldByName('notes').AsString;

      sgPDFs.RowCount := row + 1;
      sgPDFs.Cells[0, row] := DataModule1.query.FieldByName('title').AsString;
      if DataModule1.query.FieldByName('genre').IsNull then
      begin
        sgPDFs.Cells[1, row] := '';
      end // if
      else
      begin
        genreId := DataModule1.query.FieldByName('genre').AsInteger;
        sgPDFs.Cells[1, row] := GenreName(genreId);
      end; // else
      sgPDFs.Cells[2, row] :=
        DataModule1.query.FieldByName('timeSignature').AsString;

      DataModule1.query.Next;
    end; // while
  finally
    DataModule1.query.Close;
  end; // try

  if sgPDFs.RowCount > 0 then
  begin
    sgPDFs.SelectRow(0);
  end; // if
  ShowSelectedItem;
  UpdateListStatus;
  LayoutColumns;
end; // LoadSetItems

//***************************************************************************
//
// OPERATION : Load all sets into the left-hand grid and select one row.
//
// I/P       : selectId : Int64 - Prefer this sets.id after reload; first row
//             when 0 or not found.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.LoadSets(const selectId: Int64);
var
  row: Integer;
  selectRow: Integer;
  q: TFDQuery;
  nameField: TField;
  orderSql: string;

begin
  if sortFwd then
  begin
    scSetName.Header := 'Name (ascending alphabetically)';
    orderSql := 'ORDER BY setName COLLATE NOCASE';
  end // if
  else
  begin
    scSetName.Header := 'Name (descending alphabetically)';
    orderSql := 'ORDER BY setName COLLATE NOCASE DESC';
  end; // else

  SetLength(setDetails, 0);
  selectRow := -1;

  q := TFDQuery.Create(nil);
  try
    q.Connection := DataModule1.connection;
    // Alias avoids FireDAC/SQLite quirks with the reserved word "name".
    q.SQL.Text :=
      'SELECT id, name AS setName, notes FROM sets ' + orderSql;
    q.Open;

    sgSets.BeginUpdate;
    try
      sgSets.RowCount := 0;
      while not q.Eof do
      begin
        row := Length(setDetails);
        SetLength(setDetails, row + 1);
        setDetails[row].Id := q.FieldByName('id').AsLargeInt;
        setDetails[row].Notes := q.FieldByName('notes').AsString;

        nameField := q.FindField('setName');
        if nameField = nil then
        begin
          nameField := q.FindField('SETNAME');
        end; // if
        if nameField = nil then
        begin
          raise EDatabaseError.CreateFmt(
            'sets.name column missing (fields: %d)', [q.FieldCount]);
        end; // if

        sgSets.RowCount := row + 1;
        sgSets.Cells[0, row] := nameField.AsString;

        if setDetails[row].Id = selectId then
        begin
          selectRow := row;
        end; // if

        q.Next;
      end; // while
    finally
      sgSets.EndUpdate;
    end; // try
  finally
    q.Free;
  end; // try

  if (selectRow < 0) and (sgSets.RowCount > 0) then
  begin
    selectRow := 0;
  end; // if

  if selectRow >= 0 then
  begin
    sgSets.SelectRow(selectRow);
  end; // if

  ShowSelectedSet;
  UpdateListStatus;
  LayoutColumns;
end; // LoadSets

//***************************************************************************
//
// OPERATION : Create a new set via the name/notes dialog and persist it.
//
// I/P       : Sender : TObject - The Add button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bAddClick(Sender: TObject);
var
  setName: string;
  setNotes: string;
  newId: Int64;

begin
  setName := '';
  setNotes := '';
  if not EditSetDetails('Add set', setName, setNotes) then
  begin
    Exit;
  end; // if

  DataModule1.query.Close;
  DataModule1.query.Params.Clear;
  DataModule1.connection.ExecSQL(
    'INSERT INTO sets (name, notes) VALUES (:pName, :pNotes)',
    [setName, setNotes]);
  newId := Int64(DataModule1.connection.GetLastAutoGenValue(''));
  LoadSets(newId);
end; // bAddClick

//***************************************************************************
//
// OPERATION : Edit the selected set's name and notes via the popup dialog.
//
// I/P       : Sender : TObject - The Edit button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bEditClick(Sender: TObject);
var
  row: Integer;
  setId: Int64;
  setName: string;
  setNotes: string;

begin
  row := sgSets.Selected;
  if (row < 0) or (row >= Length(setDetails)) then
  begin
    Exit;
  end; // if

  setId := setDetails[row].Id;
  setName := sgSets.Cells[0, row];
  setNotes := setDetails[row].Notes;
  if not EditSetDetails('Edit set', setName, setNotes) then
  begin
    Exit;
  end; // if

  DataModule1.query.Close;
  DataModule1.query.Params.Clear;
  DataModule1.connection.ExecSQL(
    'UPDATE sets SET name = :pName, notes = :pNotes WHERE id = :pId',
    [setName, setNotes, setId]);
  LoadSets(setId);
end; // bEditClick

//***************************************************************************
//
// OPERATION : Delete the selected set after confirmation (items cascade).
//
// I/P       : Sender : TObject - The Delete button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bDeleteClick(Sender: TObject);
var
  row: Integer;
  setId: Int64;
  setName: string;

begin
  row := sgSets.Selected;
  if (row < 0) or (row >= Length(setDetails)) then
  begin
    Exit;
  end; // if

  setId := setDetails[row].Id;
  setName := sgSets.Cells[0, row];
  if TDialogServiceSync.MessageDialog(
       Format('Delete set "%s"?%sIts PDF list will be removed.',
         [setName, sLineBreak]),
       TMsgDlgType.mtConfirmation,
       [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo],
       TMsgDlgBtn.mbNo, 0) <> mrYes then
  begin
    Exit;
  end; // if

  DataModule1.query.Close;
  DataModule1.query.SQL.Text := 'DELETE FROM sets WHERE id = :id';
  DataModule1.query.ParamByName('id').AsLargeInt := setId;
  DataModule1.query.ExecSQL;

  LoadSets(0);
end; // bDeleteClick

//***************************************************************************
//
// OPERATION : Placeholder for in-form Accept (set editing uses SetEdit).
//
// I/P       : Sender : TObject - Accept button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bAcceptClick(Sender: TObject);
begin
  // Reserved for item-notes accept when Panel4 edit mode is wired.
end; // bAcceptClick

//***************************************************************************
//
// OPERATION : Placeholder for in-form Cancel (set editing uses SetEdit).
//
// I/P       : Sender : TObject - Cancel button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bCancelClick(Sender: TObject);
begin
  // Reserved for item-notes cancel when Panel4 edit mode is wired.
end; // bCancelClick

//***************************************************************************
//
// OPERATION : Close with the selected set id so Main can open its playlist.
//
// I/P       : Sender : TObject - The View/Open button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bViewClick(Sender: TObject);
begin
  FSelectedSetId := CurrentSetId;
  if FSelectedSetId = 0 then
  begin
    Exit;
  end; // if

  if Length(itemDetails) = 0 then
  begin
    FMX.Dialogs.ShowMessage('Add at least one PDF to this set before viewing.');
    Exit;
  end; // if

  ModalResult := mrOk;
end; // bViewClick

//***************************************************************************
//
// OPERATION : Filter is not implemented for sets yet.
//
// I/P       : Sender : TObject - The filter button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.sbFilterClick(Sender: TObject);
begin
  sbFilter.IsPressed := False;
end; // sbFilterClick

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
//***************************************************************************
//
// OPERATION : Open the centred name search panel and move the sets grid
//             selection as the user types (case insensitive).
//
// I/P       : Sender : TObject - The Search button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bSearchClick(Sender: TObject);
var
  startRow: Integer;
  dlg: TfNameSearch;

begin
  if sgSets.RowCount <= 0 then
  begin
    Exit;
  end; // if

  startRow := sgSets.Selected;
  dlg := TfNameSearch.Create(Self);
  try
    if not dlg.Execute(
      procedure(const AText: string)
      var
        row: Integer;
      begin
        row := NameSearchFindRow(sgSets, AText, startRow);
        if row >= 0 then
        begin
          sgSets.Selected := row;
        end; // if
      end) then
    begin
      if (startRow >= 0) and (startRow < sgSets.RowCount) then
      begin
        sgSets.Selected := startRow;
      end; // if
    end; // if
  finally
    FreeAndNil(dlg);
  end; // try
  ShowSelectedSet;
end; // bSearchClick

//***************************************************************************
//
// OPERATION : Pick a catalogue score and append it to the current set.
//
// I/P       :
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bAddPDFClick(Sender: TObject);
var
  setId: Int64;
  scoreId: Int64;
  nextOrder: Integer;
  newItemId: Int64;
  dlg: TfSelectPDF;
  row: Integer;

begin
  setId := CurrentSetId;
  if setId = 0 then
  begin
    Exit;
  end; // if

  dlg := TfSelectPDF.Create(Self);
  try
    if not dlg.Execute(scoreId) then
    begin
      Exit;
    end; // if
  finally
    FreeAndNil(dlg);
  end; // try

  DataModule1.query.Close;
  DataModule1.query.SQL.Text :=
    'SELECT COALESCE(MAX(itemOrder), -1) AS maxOrder ' +
    'FROM set_items WHERE idSet = :idSet';
  DataModule1.query.ParamByName('idSet').AsLargeInt := setId;
  DataModule1.query.Open;
  try
    nextOrder := DataModule1.query.FieldByName('maxOrder').AsInteger + 1;
  finally
    DataModule1.query.Close;
  end; // try

  DataModule1.query.SQL.Text :=
    'INSERT INTO set_items (idSet, idScore, idLinking, itemOrder, notes) ' +
    'VALUES (:idSet, :idScore, NULL, :itemOrder, :notes)';
  DataModule1.query.ParamByName('idSet').AsLargeInt := setId;
  DataModule1.query.ParamByName('idScore').AsLargeInt := scoreId;
  DataModule1.query.ParamByName('itemOrder').AsInteger := nextOrder;
  DataModule1.query.ParamByName('notes').AsString := '';
  DataModule1.query.ExecSQL;
  newItemId := Int64(DataModule1.connection.GetLastAutoGenValue(''));

  LoadSetItems(setId);
  for row := 0 to High(itemDetails) do
  begin
    if itemDetails[row].Id = newItemId then
    begin
      sgPDFs.Selected := row;
      Break;
    end; // if
  end; // for
  ShowSelectedItem;
end; // bAddPDFClick

//***************************************************************************
//
// OPERATION : Move the selected set item one place earlier in the list.
//
// I/P       : Sender : TObject - The Move Up button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bMoveUpClick(Sender: TObject);
var
  row: Integer;

begin
  row := sgPDFs.Selected;
  if (row <= 0) or (row >= Length(itemDetails)) then
  begin
    Exit;
  end; // if

  SwapAdjacentSetItems(row, row - 1);
end; // bMoveUpClick

//***************************************************************************
//
// OPERATION : Move the selected set item one place later in the list.
//
// I/P       : Sender : TObject - The Move Down button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bMoveDownClick(Sender: TObject);
var
  row: Integer;

begin
  row := sgPDFs.Selected;
  if (row < 0) or (row >= Length(itemDetails) - 1) then
  begin
    Exit;
  end; // if

  SwapAdjacentSetItems(row, row + 1);
end; // bMoveDownClick

//***************************************************************************
//
// OPERATION : Remove the selected PDF from the current set (not from disk).
//
// I/P       : Sender : TObject - The Remove PDF button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bRemovePDFClick(Sender: TObject);
var
  row: Integer;
  setId: Int64;
  itemId: Int64;
  title: string;
  selectAfter: Int64;

begin
  row := sgPDFs.Selected;
  setId := CurrentSetId;
  if (setId = 0) or (row < 0) or (row >= Length(itemDetails)) then
  begin
    Exit;
  end; // if

  itemId := itemDetails[row].Id;
  title := Trim(sgPDFs.Cells[0, row]);
  if title = '' then
  begin
    title := 'this PDF';
  end; // if

  if TDialogServiceSync.MessageDialog(
       Format('Remove "%s" from this set?', [title]),
       TMsgDlgType.mtConfirmation,
       [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo],
       TMsgDlgBtn.mbNo, 0) <> mrYes then
  begin
    Exit;
  end; // if

  if row + 1 <= High(itemDetails) then
  begin
    selectAfter := itemDetails[row + 1].Id;
  end // if
  else if row > 0 then
  begin
    selectAfter := itemDetails[row - 1].Id;
  end // else if
  else
  begin
    selectAfter := 0;
  end; // else

  DataModule1.query.Close;
  DataModule1.query.SQL.Text := 'DELETE FROM set_items WHERE id = :id';
  DataModule1.query.ParamByName('id').AsLargeInt := itemId;
  DataModule1.query.ExecSQL;

  LoadSetItems(setId);
  SelectSetItemById(selectAfter);
  UpdateSetButtons;
end; // bRemovePDFClick

//***************************************************************************
//
// OPERATION : Preview the selected set item in the small centred PDF viewer.
//
// I/P       : Sender : TObject - The Preview button.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.bPreviewPDFClick(Sender: TObject);
var
  row: Integer;
  scoreId: Int64;
  rootDir: string;
  storedPath: string;
  fullPath: string;
  dlg: TfPdfPreview;

begin
  row := sgPDFs.Selected;
  if (row < 0) or (row >= Length(itemDetails)) then
  begin
    Exit;
  end; // if

  scoreId := itemDetails[row].ScoreId;
  if scoreId = 0 then
  begin
    FMX.Dialogs.ShowMessage('This set item has no linked score.');
    Exit;
  end; // if

  DataModule1.query.Close;
  DataModule1.query.SQL.Text :=
    'SELECT path FROM scores WHERE id = :id';
  DataModule1.query.ParamByName('id').AsLargeInt := scoreId;
  DataModule1.query.Open;
  try
    if DataModule1.query.IsEmpty then
    begin
      FMX.Dialogs.ShowMessage('The linked score could not be found.');
      Exit;
    end; // if
    storedPath := Trim(DataModule1.query.FieldByName('path').AsString);
  finally
    DataModule1.query.Close;
  end; // try

  if storedPath = '' then
  begin
    FMX.Dialogs.ShowMessage('This score has no file path.');
    Exit;
  end; // if

  rootDir := progConfig.ReadString('Files', 'PDF Dir', TPath.GetDocumentsPath);
  if TPath.IsRelativePath(storedPath) then
  begin
    fullPath := TPath.Combine(rootDir, storedPath);
  end // if
  else
  begin
    fullPath := storedPath;
  end; // else

  if not TFile.Exists(fullPath) then
  begin
    FMX.Dialogs.ShowMessage('File not found: ' + fullPath);
    Exit;
  end; // if

  dlg := TfPdfPreview.Create(Self);
  try
    dlg.Execute(fullPath);
  finally
    FreeAndNil(dlg);
  end; // try
end; // bPreviewPDFClick

//***************************************************************************
//
// OPERATION : Keep the notes pane in sync when the set selection changes.
//
// I/P       : Sender : TObject - The sets grid.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.sgSetsSelChanged(Sender: TObject);
begin
  ShowSelectedSet;
end; // sgSetsSelChanged
//***************************************************************************
//
// OPERATION : Keep item notes and toolbar state in sync with PDF selection.
//
// I/P       : Sender : TObject - The items grid.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.sgPDFsSelChanged(Sender: TObject);
begin
  ShowSelectedItem;
end; // sgPDFsSelChanged

//***************************************************************************
//
// OPERATION : Keep notes in sync on explicit cell click.
//
// I/P       : Column, Row - Grid location clicked.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.sgSetsCellClick(const Column: TColumn; const Row: Integer);
begin
  ShowSelectedSet;
end; // sgSetsCellClick

//***************************************************************************
//
// OPERATION : Double-click a set to open it in Main (same as View).
//
// I/P       : Column, Row - Grid location double-clicked.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.sgSetsCellDblClick(const Column: TColumn;
  const Row: Integer);
begin
  if (Row >= 0) and (Row < Length(setDetails)) then
  begin
    bViewClick(bView);
  end; // if
end; // sgSetsCellDblClick

//***************************************************************************
//
// OPERATION : Toggle alphabetical sort order of the sets list.
//
// I/P       : Column : TColumn - Header that was clicked.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.sgSetsHeaderClick(Column: TColumn);
begin
  if Column <> scSetName then
  begin
    Exit;
  end; // if

  sortFwd := not sortFwd;
  progConfig.WriteBool('ManageSets', 'SortAscending', sortFwd);
  LoadSets(savedSetId);
end; // sgSetsHeaderClick

//***************************************************************************
//
// OPERATION : Initialise sort state and load the sets catalogue.
//
// I/P       : Sender : TObject - The form being created.
//
// O/P       : None
//
//***************************************************************************

//***************************************************************************
//
// OPERATION : Wire Escape to cancel the modal dialog without accepting.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.SetupEscapeToCancel;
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
// OPERATION : Close the form as Cancel so Main does not open the set.
//
// I/P       : Sender : TObject - The Escape action.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.EscapeCancelExecute(Sender: TObject);
begin
  FSelectedSetId := 0;
  ModalResult := mrCancel;
end; // EscapeCancelExecute
procedure TfManageSets.FormCreate(Sender: TObject);
begin
  SetupEscapeToCancel;
  sortFwd := progConfig.ReadBool('ManageSets', 'SortAscending', True);
  savedSetId := 0;
  FSelectedSetId := 0;
  FApplyingSplitter := False;
  FSplitterReady := False;
  memSetNotes.ReadOnly := True;
  memPDFNotes.ReadOnly := True;

  // Keep toolbar chrome visible so splitter min-widths stay stable; disable
  // actions that are unused or not yet implemented.
  bSearch.Visible := True;
  bSearch.Enabled := False;
  sbFilter.Visible := True;
  sbFilter.Enabled := False;
  bView.Visible := True;
  bAdd.Visible := True;
  bEdit.Visible := True;
  bDelete.Visible := True;
  bPreviewPDF.Visible := True;
  bAddPDF.Visible := True;
  bMoveUp.Visible := True;
  bMoveDown.Visible := True;
  bRemovePDF.Visible := True;

  pEdit.Visible := False;
  Panel4.Visible := False;
  LoadSplitterSettings;
  UpdateSetButtons;
  UpdateItemButtons;
end; // FormCreate

//***************************************************************************
//
// OPERATION : Placeholder destroy hook.
//
// I/P       : Sender : TObject - The form being destroyed.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.FormDestroy(Sender: TObject);
begin
  SaveSplitterSettings;
end; // FormDestroy

//***************************************************************************
//
// OPERATION : Reload the catalogue when the form becomes active,
//             preserving the selected set-item row after modal dialogs.
//
// I/P       : Sender : TObject - The form.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.FormActivate(Sender: TObject);
var
  keepItemId: Int64;

begin
  keepItemId := CurrentItemId;

  if not FSplitterReady then
  begin
    FSplitterReady := True;
    ApplySplitterRatio(FSplitterRatio);
  end // if
  else
  begin
    ApplySplitterConstraints;
  end; // else
  LayoutColumns;
  LoadSets(savedSetId);

  // Closing a modal (e.g. PDF preview) re-activates this form and reloads the
  // catalogue; keep the set-item row that was selected before the reload.
  if keepItemId <> 0 then
  begin
    SelectSetItemById(keepItemId);
  end; // if
end; // FormActivate

//***************************************************************************
//
// OPERATION : Keep grid columns proportional on resize.
//
// I/P       : Sender : TObject - The form.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.FormResize(Sender: TObject);
begin
  ApplySplitterConstraints;
  LayoutColumns;
end; // FormResize

//***************************************************************************
//
// OPERATION : After the splitter moves, clamp pane widths, refresh grid
//             columns, and persist the sets/PDF width ratio.
//
// I/P       : Sender : TObject - The splitter.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.Splitter1Resize(Sender: TObject);
var
  splitterW: Single;
  avail: Single;

begin
  if FApplyingSplitter or (not FSplitterReady) then
  begin
    Exit;
  end; // if

  ApplySplitterConstraints;

  splitterW := Splitter1.Width;
  if splitterW <= 0 then
  begin
    splitterW := 21;
  end; // if
  avail := ClientWidth - splitterW;
  if avail >= 1 then
  begin
    FSplitterRatio := pSets.Width / avail;
  end; // if

  // After the splitter finishes its own width write, clamp again and
  // layout columns (grid.Width is often stale inside this event).
  TThread.ForceQueue(nil,
    procedure
    begin
      if csDestroying in ComponentState then
      begin
        Exit;
      end; // if
      ApplySplitterConstraints;
      LayoutColumns;
    end);

  SaveSplitterSettings;
end; // Splitter1Resize

//***************************************************************************
//
// OPERATION : Recalc set-grid columns when the sets pane width changes.
//
// I/P       : Sender : TObject - sgSets.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.sgSetsResize(Sender: TObject);
begin
  if not FSplitterReady then
  begin
    Exit;
  end; // if
  ResizeGridColumns(sgSets, [1]);
end; // sgSetsResize

//***************************************************************************
//
// OPERATION : Recalc item-grid columns when the PDF pane width changes.
//
// I/P       : Sender : TObject - sgPDFs.
//
// O/P       : None
//
//***************************************************************************
procedure TfManageSets.sgPDFsResize(Sender: TObject);
begin
  if not FSplitterReady then
  begin
    Exit;
  end; // if
  ResizeGridColumns(sgPDFs, [7, 2, 2]);
end; // sgPDFsResize

end.
