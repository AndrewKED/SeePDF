{*******************************************************************************
  Unit: SelectPDFs.Form

  Modal catalogue for choosing an existing score to add to a set. Browse,
  filter, and view details; Accept returns the selected scores.id.
*******************************************************************************}
unit SelectPDFs.Form;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs,
  FMX.StdCtrls, FMX.Edit, FMX.Controls.Presentation,
  FMX.Layouts, System.Rtti, FMX.Grid.Style, FMX.Grid, FMX.ScrollBox,
  FMX.Memo.Types, FMX.Memo, FMX.ListBox,
  PDFFilter.Form;

type
  TfSelectPDF = class(TForm)
    sgFiles: TStringGrid;
    scTitle: TStringColumn;
    scGenre: TStringColumn;
    scTimeSignature: TStringColumn;
    lblListStatus: TLabel;
    pBottom: TPanel;
    pOptions: TPanel;
    bSearch: TButton;
    bPreview: TButton;
    sbFilter: TSpeedButton;
    bAccept: TButton;
    bCancel: TButton;
    gbDetails: TGroupBox;
    eName: TEdit;
    eAlternateNames: TEdit;
    memNotes: TMemo;
    Name: TLabel;
    Label1: TLabel;
    Label4: TLabel;
    Label5: TLabel;
    eTimeSignature: TEdit;
    Label3: TLabel;
    cbGenre: TComboBox;
    Label6: TLabel;
    eComposer: TEdit;
    Label7: TLabel;
    eTempo: TEdit;
    procedure FormActivate(Sender: TObject);
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure sgFilesCellClick(const Column: TColumn; const Row: Integer);
    procedure sgFilesSelChanged(Sender: TObject);
    procedure sgFilesHeaderClick(Column: TColumn);
    procedure sgFilesCellDblClick(const Column: TColumn; const Row: Integer);
    procedure bPreviewClick(Sender: TObject);
    procedure bAcceptClick(Sender: TObject);
    procedure bCancelClick(Sender: TObject);
    procedure sbFilterClick(Sender: TObject);
    procedure cbGenrePopup(Sender: TObject);
    procedure bSearchClick(Sender: TObject);
  private
    type
      TRecordDetail = record
        Id: Int64;
        AlternateTitle: string;
        Path: string;
        Notes: string;
        TimeSignature: string;
        Tempo: string;
        Genre: Integer;
        Composer: string;
      end;
    var
      recordDetails: TArray<TRecordDetail>;
      sortFwd: Boolean;
      savedId: Int64;
      FSelectedScoreId: Int64;
      FSelectedFilePath: string;
      FFilterEnabled: Boolean;
      FFilterPreviewing: Boolean;
      FFilterCriteria: TPDFFilterCriteria;
      FPreviewCriteria: TPDFFilterCriteria;
      FTotalCount: Integer;
      FPrevOnPreview: TPDFFilterCriteriaEvent;
      FPrevOnAccepted: TPDFFilterCriteriaEvent;
      FPrevOnCancelled: TNotifyEvent;
    procedure SelectGenre(const genreId: Integer);
    procedure LoadRecords(const selectId: Int64);
    procedure ShowSelectedRecord;
    procedure UpdateFilterButton;
    procedure UpdateListStatus;
    procedure UpdateAcceptEnabled;
    function EmptyFilterCriteria: TPDFFilterCriteria;
    function EffectiveFilterCriteria(out AActive: Boolean): TPDFFilterCriteria;
    procedure LoadFilterSettings;
    procedure SaveFilterSettings;
    procedure FilterPreview(Sender: TObject; const ACriteria: TPDFFilterCriteria);
    procedure FilterAccepted(Sender: TObject; const ACriteria: TPDFFilterCriteria);
    procedure FilterCancelled(Sender: TObject);
    procedure LayoutFileColumns;
    function GenreName(const genreId: Integer): string;
    function ResolveSelectedPath(out AFullPath: string): Boolean;
    procedure AcceptSelection;
  public
    property SelectedScoreId: Int64 read FSelectedScoreId;
    property SelectedFilePath: string read FSelectedFilePath;
    function Execute(out AScoreId: Int64): Boolean;
  end;

var
  fSelectPDF: TfSelectPDF;

implementation

uses
  System.IOUtils,
  FireDAC.Stan.Param, Data.DB,
  Constants, Configuration, Data,
  FMX.Grid_Ops, Str_Ops, Character_Ops,
  PdfPreview.Form, NameSearch.Form;

{$R *.fmx}

//***************************************************************************
//
// OPERATION : Select the genre combo item that matches the stored value.
//
// I/P       : genreId : Integer - Genre id from scores.genre.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.SelectGenre(const genreId: Integer);
var
  i: Integer;

begin
  cbGenre.ItemIndex := 0;
  for i := 0 to cbGenre.Items.Count - 1 do
  begin
    if NativeInt(cbGenre.Items.Objects[i]) = genreId then
    begin
      cbGenre.ItemIndex := i;
      Exit;
    end; // if
  end; // for
end; // SelectGenre

//***************************************************************************
//
// OPERATION : Show the score for the selected grid row in the details panel.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.ShowSelectedRecord;
var
  row: Integer;

begin
  row := sgFiles.Selected;
  if (row < 0) or (row >= Length(recordDetails)) then
  begin
    eName.Text := '';
    eAlternateNames.Text := '';
    eTimeSignature.Text := '';
    eTempo.Text := '';
    eComposer.Text := '';
    cbGenre.ItemIndex := 0;
    memNotes.Text := '';
    UpdateAcceptEnabled;
    Exit;
  end; // if

  eName.Text := sgFiles.Cells[0, row];
  eAlternateNames.Text := recordDetails[row].AlternateTitle;
  eTimeSignature.Text := recordDetails[row].TimeSignature;
  eTempo.Text := recordDetails[row].Tempo;
  eComposer.Text := recordDetails[row].Composer;
  memNotes.Text := recordDetails[row].Notes;
  SelectGenre(recordDetails[row].Genre);
  UpdateAcceptEnabled;
end; // ShowSelectedRecord

//***************************************************************************
//
// OPERATION : Build empty PDF filter criteria.
//
// I/P       : None
//
// O/P       : TPDFFilterCriteria - Default / cleared filter values.
//
//***************************************************************************
function TfSelectPDF.EmptyFilterCriteria: TPDFFilterCriteria;
begin
  Result.Text := '';
  Result.FilterNames := True;
  Result.FilterComposer := False;
  Result.FilterNotes := False;
  Result.TimeSignature := '';
  Result.Tempo := '';
  Result.GenreId := -1;
  Result.GenreSelected := False;
end; // EmptyFilterCriteria

//***************************************************************************
//
// OPERATION : Choose preview or committed filter criteria for the list query.
//
// I/P       : AActive : Boolean - Set True when the chosen criteria are valid.
//
// O/P       : TPDFFilterCriteria - Criteria to apply (may be empty).
//
//***************************************************************************
function TfSelectPDF.EffectiveFilterCriteria(out AActive: Boolean): TPDFFilterCriteria;
begin
  if FFilterPreviewing then
  begin
    Result := FPreviewCriteria;
  end // if
  else if FFilterEnabled then
  begin
    Result := FFilterCriteria;
  end // else if
  else
  begin
    Result := EmptyFilterCriteria;
    AActive := False;
    Exit;
  end; // else

  if fPDFFilter <> nil then
  begin
    AActive := fPDFFilter.CriteriaAreValid(Result);
  end // if
  else
  begin
    AActive := False;
  end; // else
end; // EffectiveFilterCriteria

//***************************************************************************
//
// OPERATION : Reflect filter on/off state on the filter speed button.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.UpdateFilterButton;
begin
  if FFilterEnabled then
  begin
    sbFilter.Text := CHAR_FA_FILTERED;
    sbFilter.IsPressed := True;
    sbFilter.Hint := 'Clear PDF list filter';
  end // if
  else
  begin
    sbFilter.Text := CHAR_FA_UNFILTERED;
    sbFilter.IsPressed := False;
    sbFilter.Hint := 'Filter PDF list';
  end; // else
end; // UpdateFilterButton

//***************************************************************************
//
// OPERATION : Show how many scores are listed versus the catalogue total.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.UpdateListStatus;
begin
  if lblListStatus = nil then
  begin
    Exit;
  end; // if

  if FFilterEnabled or FFilterPreviewing then
  begin
    lblListStatus.Text := Format('Showing %d of %d',
      [sgFiles.RowCount, FTotalCount]);
  end // if
  else
  begin
    lblListStatus.Text := Format('%d PDFs', [FTotalCount]);
  end; // else
end; // UpdateListStatus

//***************************************************************************
//
// OPERATION : Enable Accept only when a grid row is selected.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.UpdateAcceptEnabled;
var
  row: Integer;

begin
  row := sgFiles.Selected;
  bAccept.Enabled := (row >= 0) and (row < Length(recordDetails));
  bPreview.Enabled := bAccept.Enabled;
  bSearch.Enabled := sgFiles.RowCount > 0;
end; // UpdateAcceptEnabled

//***************************************************************************
//
// OPERATION : Load persisted Manage PDFs filter settings for this picker.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.LoadFilterSettings;
begin
  FFilterCriteria := EmptyFilterCriteria;
  FFilterCriteria.Text := progConfig.ReadString('ManagePDFs\Filter', 'Text', '');
  FFilterCriteria.FilterNames :=
    progConfig.ReadBool('ManagePDFs\Filter', 'Names', True);
  FFilterCriteria.FilterComposer :=
    progConfig.ReadBool('ManagePDFs\Filter', 'Composer', False);
  FFilterCriteria.FilterNotes :=
    progConfig.ReadBool('ManagePDFs\Filter', 'Notes', False);
  FFilterCriteria.TimeSignature :=
    progConfig.ReadString('ManagePDFs\Filter', 'TimeSignature', '');
  FFilterCriteria.Tempo :=
    progConfig.ReadString('ManagePDFs\Filter', 'Tempo', '');
  FFilterCriteria.GenreId :=
    progConfig.ReadInteger('ManagePDFs\Filter', 'GenreId', -1);
  FFilterCriteria.GenreSelected :=
    progConfig.ReadBool('ManagePDFs\Filter', 'GenreSelected', False);
  FFilterEnabled := progConfig.ReadBool('ManagePDFs\Filter', 'Enabled', False) and
    (fPDFFilter <> nil) and fPDFFilter.CriteriaAreValid(FFilterCriteria);
end; // LoadFilterSettings

//***************************************************************************
//
// OPERATION : Persist the current filter criteria (shared with Manage PDFs).
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.SaveFilterSettings;
begin
  progConfig.WriteBool('ManagePDFs\Filter', 'Enabled', FFilterEnabled);
  progConfig.WriteString('ManagePDFs\Filter', 'Text', FFilterCriteria.Text);
  progConfig.WriteBool('ManagePDFs\Filter', 'Names', FFilterCriteria.FilterNames);
  progConfig.WriteBool('ManagePDFs\Filter', 'Composer',
    FFilterCriteria.FilterComposer);
  progConfig.WriteBool('ManagePDFs\Filter', 'Notes', FFilterCriteria.FilterNotes);
  progConfig.WriteString('ManagePDFs\Filter', 'TimeSignature',
    FFilterCriteria.TimeSignature);
  progConfig.WriteString('ManagePDFs\Filter', 'Tempo', FFilterCriteria.Tempo);
  progConfig.WriteInteger('ManagePDFs\Filter', 'GenreId', FFilterCriteria.GenreId);
  progConfig.WriteBool('ManagePDFs\Filter', 'GenreSelected',
    FFilterCriteria.GenreSelected);
end; // SaveFilterSettings

//***************************************************************************
//
// OPERATION : Reload the scores grid in alphabetical order and select a row.
//
// I/P       : selectId : Int64 - Prefer this scores.id after reload.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.LoadRecords(const selectId: Int64);
var
  row: Integer;
  selectRow: Integer;
  sql: string;
  whereSql: string;
  textSql: string;
  criteria: TPDFFilterCriteria;
  filterActive: Boolean;
  pattern: string;

begin
  if sortFwd then
  begin
    scTitle.Header := 'Name (ascending alphabetically)';
  end // if
  else
  begin
    scTitle.Header := 'Name (descending alphabetically)';
  end; // else

  DataModule1.query.Close;
  DataModule1.query.SQL.Text := 'SELECT COUNT(*) AS totalCount FROM scores';
  DataModule1.query.Open;
  FTotalCount := DataModule1.query.FieldByName('totalCount').AsInteger;
  DataModule1.query.Close;

  criteria := EffectiveFilterCriteria(filterActive);
  whereSql := '';
  if filterActive then
  begin
    if (Trim(criteria.Text) <> '') and
       (criteria.FilterNames or criteria.FilterComposer or criteria.FilterNotes) then
    begin
      textSql := '';
      if criteria.FilterNames then
      begin
        textSql := textSql +
          '(title LIKE :textPattern OR alternateTitle LIKE :textPattern)';
      end; // if
      if criteria.FilterComposer then
      begin
        if textSql <> '' then
        begin
          textSql := textSql + ' OR ';
        end; // if
        textSql := textSql + '(composer LIKE :textPattern)';
      end; // if
      if criteria.FilterNotes then
      begin
        if textSql <> '' then
        begin
          textSql := textSql + ' OR ';
        end; // if
        textSql := textSql + '(notes LIKE :textPattern)';
      end; // if
      whereSql := '(' + textSql + ')';
    end; // if
    if Trim(criteria.TimeSignature) <> '' then
    begin
      if whereSql <> '' then
      begin
        whereSql := whereSql + ' AND ';
      end; // if
      whereSql := whereSql + '(timeSignature LIKE :timeSignature)';
    end; // if
    if Trim(criteria.Tempo) <> '' then
    begin
      if whereSql <> '' then
      begin
        whereSql := whereSql + ' AND ';
      end; // if
      whereSql := whereSql + '(tempo LIKE :tempo)';
    end; // if
    if criteria.GenreSelected then
    begin
      if whereSql <> '' then
      begin
        whereSql := whereSql + ' AND ';
      end; // if
      whereSql := whereSql + '(genre = :genre)';
    end; // if
  end; // if

  sql :=
    'SELECT id, title, path, alternateTitle, notes, ' +
    'timeSignature, tempo, genre, composer ' +
    'FROM scores';
  if whereSql <> '' then
  begin
    sql := sql + ' WHERE ' + whereSql;
  end; // if
  sql := sql + ' ' + IfThenS(sortFwd,
    'ORDER BY title COLLATE NOCASE',
    'ORDER BY title COLLATE NOCASE DESC');

  selectRow := 0;
  sgFiles.BeginUpdate;
  try
    sgFiles.RowCount := 0;
    SetLength(recordDetails, 0);
    DataModule1.query.Close;
    DataModule1.query.SQL.Text := sql;
    if filterActive and (Trim(criteria.Text) <> '') and
       (criteria.FilterNames or criteria.FilterComposer or criteria.FilterNotes) then
    begin
      pattern := '%' + criteria.Text + '%';
      DataModule1.query.ParamByName('textPattern').AsString := pattern;
    end; // if
    if filterActive and (Trim(criteria.TimeSignature) <> '') then
    begin
      DataModule1.query.ParamByName('timeSignature').AsString :=
        '%' + criteria.TimeSignature + '%';
    end; // if
    if filterActive and (Trim(criteria.Tempo) <> '') then
    begin
      DataModule1.query.ParamByName('tempo').AsString := '%' + criteria.Tempo + '%';
    end; // if
    if filterActive and criteria.GenreSelected then
    begin
      DataModule1.query.ParamByName('genre').AsInteger := criteria.GenreId;
    end; // if
    DataModule1.query.Open;

    row := 0;
    while not DataModule1.query.Eof do
    begin
      SetLength(recordDetails, row + 1);
      sgFiles.RowCount := row + 1;
      recordDetails[row].Id :=
        DataModule1.query.FieldByName('id').AsLargeInt;
      recordDetails[row].AlternateTitle :=
        DataModule1.query.FieldByName('alternateTitle').AsString;
      recordDetails[row].Path :=
        DataModule1.query.FieldByName('path').AsString;
      recordDetails[row].Notes :=
        DataModule1.query.FieldByName('notes').AsString;
      recordDetails[row].TimeSignature :=
        DataModule1.query.FieldByName('timeSignature').AsString;
      recordDetails[row].Tempo :=
        DataModule1.query.FieldByName('tempo').AsString;
      recordDetails[row].Genre :=
        DataModule1.query.FieldByName('genre').AsInteger;
      recordDetails[row].Composer :=
        DataModule1.query.FieldByName('composer').AsString;
      sgFiles.Cells[0, row] :=
        DataModule1.query.FieldByName('title').AsString;
      sgFiles.Cells[1, row] := GenreName(recordDetails[row].Genre);
      sgFiles.Cells[2, row] := recordDetails[row].TimeSignature;
      if recordDetails[row].Id = selectId then
      begin
        selectRow := row;
      end; // if
      Inc(row);
      DataModule1.query.Next;
    end; // while
    DataModule1.query.Close;
  finally
    sgFiles.EndUpdate;
  end; // try

  if sgFiles.RowCount > 0 then
  begin
    sgFiles.Selected := selectRow;
    savedId := recordDetails[selectRow].Id;
  end // if
  else
  begin
    sgFiles.Selected := -1;
    savedId := 0;
  end; // else
  ShowSelectedRecord;
  UpdateListStatus;
end; // LoadRecords

//***************************************************************************
//
// OPERATION : Resolve the selected score path to an absolute filesystem path.
//
// I/P       : AFullPath : string - Receives the resolved path when True.
//
// O/P       : Boolean - True when a path is present and the file exists.
//
//***************************************************************************
function TfSelectPDF.ResolveSelectedPath(out AFullPath: string): Boolean;
var
  row: Integer;
  rootDir: string;
  storedPath: string;

begin
  Result := False;
  AFullPath := '';
  row := sgFiles.Selected;
  if (row < 0) or (row >= Length(recordDetails)) then
  begin
    Exit;
  end; // if

  storedPath := Trim(recordDetails[row].Path);
  if storedPath = '' then
  begin
    FMX.Dialogs.ShowMessage('This score has no file path.');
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

  if not TFile.Exists(AFullPath) then
  begin
    FMX.Dialogs.ShowMessage('File not found: ' + AFullPath);
    AFullPath := '';
    Exit;
  end; // if

  Result := True;
end; // ResolveSelectedPath

//***************************************************************************
//
// OPERATION : Close the dialog accepting the currently selected score.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.AcceptSelection;
var
  row: Integer;
  rootDir: string;
  storedPath: string;

begin
  row := sgFiles.Selected;
  if (row < 0) or (row >= Length(recordDetails)) then
  begin
    Exit;
  end; // if

  FSelectedScoreId := recordDetails[row].Id;
  FSelectedFilePath := '';
  storedPath := Trim(recordDetails[row].Path);
  if storedPath <> '' then
  begin
    rootDir := progConfig.ReadString('Files', 'PDF Dir', TPath.GetDocumentsPath);
    if TPath.IsRelativePath(storedPath) then
    begin
      FSelectedFilePath := TPath.Combine(rootDir, storedPath);
    end // if
    else
    begin
      FSelectedFilePath := storedPath;
    end; // else
  end; // if

  ModalResult := mrOk;
end; // AcceptSelection

//***************************************************************************
//
// OPERATION : Show this form modally and return the chosen scores.id.
//
// I/P       : AScoreId : Int64 - Receives the selected id when Result is True.
//
// O/P       : Boolean - True when the user accepted a row.
//
//***************************************************************************
function TfSelectPDF.Execute(out AScoreId: Int64): Boolean;
begin
  FSelectedScoreId := 0;
  FSelectedFilePath := '';
  AScoreId := 0;
  Result := ShowModal = mrOk;
  if Result then
  begin
    AScoreId := FSelectedScoreId;
    Result := AScoreId <> 0;
  end; // if
end; // Execute

//***************************************************************************
//
// OPERATION : Resolve a stored genre id to its display name.
//
// I/P       : genreId : Integer - Genre id from the scores table.
//
// O/P       : string - Matching TUNE_TYPES name, or blank when unknown.
//
//***************************************************************************
function TfSelectPDF.GenreName(const genreId: Integer): string;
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
// OPERATION : Size the three list columns for the current grid width.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.LayoutFileColumns;
begin
  ResizeGridColumns(sgFiles, [7, 2, 2]);
end; // LayoutFileColumns

//***************************************************************************
//
// OPERATION : Refresh columns and focus the list when the form activates.
//
// I/P       : Sender : TObject - The form.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.FormActivate(Sender: TObject);
begin
  LayoutFileColumns;
  sgFiles.SetFocus;
end; // FormActivate

//***************************************************************************
//
// OPERATION : Keep list columns proportional on resize.
//
// I/P       : Sender : TObject - The form.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.FormResize(Sender: TObject);
begin
  LayoutFileColumns;
end; // FormResize

//***************************************************************************
//
// OPERATION : Initialise read-only details, filter hooks, and the score list.
//
// I/P       : Sender : TObject - The form being created.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.FormCreate(Sender: TObject);
var
  n: Integer;

begin
  FSelectedScoreId := 0;
  FSelectedFilePath := '';
  FFilterEnabled := False;
  FFilterPreviewing := False;
  FFilterCriteria := EmptyFilterCriteria;
  FPreviewCriteria := EmptyFilterCriteria;
  FTotalCount := 0;
  sortFwd := True;
  savedId := 0;

  eName.ReadOnly := True;
  eAlternateNames.ReadOnly := True;
  eTimeSignature.ReadOnly := True;
  eTempo.ReadOnly := True;
  eComposer.ReadOnly := True;
  memNotes.ReadOnly := True;
  cbGenre.Enabled := False;

  bSearch.Enabled := True;
  bCancel.Hint := 'Cancel';

  cbGenre.Items.Clear;
  for n := Low(TUNE_TYPES) to High(TUNE_TYPES) do
  begin
    cbGenre.Items.AddObject(TUNE_TYPES[n].name, TObject(TUNE_TYPES[n].id));
  end; // for

  if fPDFFilter <> nil then
  begin
    FPrevOnPreview := fPDFFilter.OnPreview;
    FPrevOnAccepted := fPDFFilter.OnAccepted;
    FPrevOnCancelled := fPDFFilter.OnCancelled;
    fPDFFilter.OnPreview := FilterPreview;
    fPDFFilter.OnAccepted := FilterAccepted;
    fPDFFilter.OnCancelled := FilterCancelled;
  end // if
  else
  begin
    FPrevOnPreview := nil;
    FPrevOnAccepted := nil;
    FPrevOnCancelled := nil;
  end; // else

  LoadFilterSettings;
  UpdateFilterButton;
  LoadRecords(-1);
end; // FormCreate

//***************************************************************************
//
// OPERATION : Hide the filter editor and restore prior filter event handlers.
//
// I/P       : Sender : TObject - The form being destroyed.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.FormDestroy(Sender: TObject);
begin
  if (fPDFFilter <> nil) and fPDFFilter.Visible then
  begin
    fPDFFilter.Hide;
  end; // if
  if fPDFFilter <> nil then
  begin
    fPDFFilter.OnPreview := FPrevOnPreview;
    fPDFFilter.OnAccepted := FPrevOnAccepted;
    fPDFFilter.OnCancelled := FPrevOnCancelled;
  end; // if
end; // FormDestroy

//***************************************************************************
//
// OPERATION : Toggle PDF list filtering, or open the filter editor.
//
// I/P       : Sender : TObject - The filter speed button.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.sbFilterClick(Sender: TObject);
begin
  if FFilterEnabled and not FFilterPreviewing then
  begin
    FFilterEnabled := False;
    FFilterPreviewing := False;
    SaveFilterSettings;
    UpdateFilterButton;
    LoadRecords(savedId);
    Exit;
  end; // if

  if fPDFFilter = nil then
  begin
    Exit;
  end; // if

  FFilterPreviewing := True;
  FPreviewCriteria := FFilterCriteria;
  fPDFFilter.ShowFilter(FFilterCriteria);
end; // sbFilterClick

//***************************************************************************
//
// OPERATION : Live-update the PDF grid while filter criteria are edited.
//
// I/P       : Sender : TObject - The filter form.
//
//             ACriteria : TPDFFilterCriteria - Current editor values.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.FilterPreview(Sender: TObject;
  const ACriteria: TPDFFilterCriteria);
begin
  FFilterPreviewing := True;
  FPreviewCriteria := ACriteria;
  LoadRecords(savedId);
end; // FilterPreview

//***************************************************************************
//
// OPERATION : Commit filter criteria from the editor and keep filtering on.
//
// I/P       : Sender : TObject - The filter form.
//
//             ACriteria : TPDFFilterCriteria - Accepted values.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.FilterAccepted(Sender: TObject;
  const ACriteria: TPDFFilterCriteria);
begin
  FFilterCriteria := ACriteria;
  FFilterEnabled := True;
  FFilterPreviewing := False;
  SaveFilterSettings;
  UpdateFilterButton;
  LoadRecords(savedId);
end; // FilterAccepted

//***************************************************************************
//
// OPERATION : Discard in-progress filter edits and restore the prior list.
//
// I/P       : Sender : TObject - The filter form.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.FilterCancelled(Sender: TObject);
begin
  FFilterPreviewing := False;
  UpdateFilterButton;
  LoadRecords(savedId);
end; // FilterCancelled

//***************************************************************************
//
// OPERATION : Refresh details when a grid cell is clicked.
//
// I/P       : Column, Row - Grid location clicked.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.sgFilesCellClick(const Column: TColumn;
  const Row: Integer);
begin
  ShowSelectedRecord;
end; // sgFilesCellClick

//***************************************************************************
//
// OPERATION : Accept the double-clicked score and close the dialog.
//
// I/P       : Column, Row - Grid location double-clicked.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.sgFilesCellDblClick(const Column: TColumn;
  const Row: Integer);
begin
  if (Row < 0) or (Row >= Length(recordDetails)) then
  begin
    Exit;
  end; // if
  AcceptSelection;
end; // sgFilesCellDblClick

//***************************************************************************
//
// OPERATION : Toggle alphabetical sort order of the score list.
//
// I/P       : Column : TColumn - Header that was clicked.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.sgFilesHeaderClick(Column: TColumn);
begin
  if Column = scTitle then
  begin
    sortFwd := not sortFwd;
    LoadRecords(savedId);
  end; // if
end; // sgFilesHeaderClick

//***************************************************************************
//
// OPERATION : Keep details in sync when the list selection changes.
//
// I/P       : Sender : TObject - The scores grid.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.sgFilesSelChanged(Sender: TObject);
begin
  if (sgFiles.Selected >= 0) and
     (sgFiles.Selected < Length(recordDetails)) then
  begin
    savedId := recordDetails[sgFiles.Selected].Id;
  end; // if
  ShowSelectedRecord;
end; // sgFilesSelChanged

//***************************************************************************
//
// OPERATION : Preview the selected PDF in a small centred in-app viewer.
//
// I/P       : Sender : TObject - The Preview button.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.bPreviewClick(Sender: TObject);
var
  fullPath: string;
  dlg: TfPdfPreview;

begin
  if not ResolveSelectedPath(fullPath) then
  begin
    Exit;
  end; // if

  dlg := TfPdfPreview.Create(Self);
  try
    dlg.Execute(fullPath);
  finally
    FreeAndNil(dlg);
  end; // try
end; // bPreviewClick

//***************************************************************************
//
// OPERATION : Open the centred name search panel and move the picker grid
//             selection as the user types (case insensitive).
//
// I/P       : Sender : TObject - The Search button.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.bSearchClick(Sender: TObject);
var
  startRow: Integer;
  dlg: TfNameSearch;

begin
  if sgFiles.RowCount <= 0 then
  begin
    Exit;
  end; // if

  startRow := sgFiles.Selected;
  dlg := TfNameSearch.Create(Self);
  try
    if not dlg.Execute(
      procedure(const AText: string)
      var
        row: Integer;
      begin
        row := NameSearchFindRow(sgFiles, AText, startRow);
        if row >= 0 then
        begin
          sgFiles.Selected := row;
        end; // if
      end) then
    begin
      if (startRow >= 0) and (startRow < sgFiles.RowCount) then
      begin
        sgFiles.Selected := startRow;
      end; // if
    end; // if
  finally
    FreeAndNil(dlg);
  end; // try
  ShowSelectedRecord;
end; // bSearchClick

//***************************************************************************
//
// OPERATION : Accept the highlighted score for the caller.
//
// I/P       : Sender : TObject - The Accept button.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.bAcceptClick(Sender: TObject);
begin
  AcceptSelection;
end; // bAcceptClick

//***************************************************************************
//
// OPERATION : Cancel selection without returning a score.
//
// I/P       : Sender : TObject - The Cancel button.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.bCancelClick(Sender: TObject);
begin
  FSelectedScoreId := 0;
  FSelectedFilePath := '';
  ModalResult := mrCancel;
end; // bCancelClick

//***************************************************************************
//
// OPERATION : Genre combo is display-only; ignore popup attempts.
//
// I/P       : Sender : TObject - The genre combo.
//
// O/P       : None
//
//***************************************************************************
procedure TfSelectPDF.cbGenrePopup(Sender: TObject);
begin
  // Read-only display of the selected score's genre.
end; // cbGenrePopup

end.
