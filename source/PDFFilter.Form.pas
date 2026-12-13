unit PDFFilter.Form;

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
  FMX.StdCtrls,
  FMX.ListBox,
  FMX.Edit,
  FMX.Controls.Presentation;

type
  TPDFFilterCriteria = record
    Text: string;
    FilterNames: Boolean;
    FilterComposer: Boolean;
    FilterNotes: Boolean;
    TimeSignature: string;
    Tempo: string;
    GenreId: Integer;
    GenreSelected: Boolean;
  end;

  TPDFFilterCriteriaEvent = procedure(Sender: TObject;
    const ACriteria: TPDFFilterCriteria) of object;

  TfPDFFilter = class(TForm)
    gbDetails: TGroupBox;
    eName: TEdit;
    Name: TLabel;
    Label5: TLabel;
    eTimeSignature: TEdit;
    Label3: TLabel;
    cbGenre: TComboBox;
    Label7: TLabel;
    eTempo: TEdit;
    cbFilterNames: TCheckBox;
    cbFilterComposer: TCheckBox;
    cbFilterNotes: TCheckBox;
    Panel1: TPanel;
    bDone: TButton;
    bCancel: TButton;
    timPreview: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure bDoneClick(Sender: TObject);
    procedure bCancelClick(Sender: TObject);
    procedure CriteriaChanged(Sender: TObject);
    procedure timPreviewTimer(Sender: TObject);
  private
    FOnPreview: TPDFFilterCriteriaEvent;
    FOnAccepted: TPDFFilterCriteriaEvent;
    FOnCancelled: TNotifyEvent;
    FClosing: Boolean;
    procedure PopulateGenres;
    procedure UpdateDoneEnabled;
    procedure QueuePreview;
    function ReadCriteria: TPDFFilterCriteria;
    procedure WriteCriteria(const ACriteria: TPDFFilterCriteria);
  public
    procedure ShowFilter(const ACriteria: TPDFFilterCriteria);
    function CriteriaAreValid(const ACriteria: TPDFFilterCriteria): Boolean;
    property OnPreview: TPDFFilterCriteriaEvent read FOnPreview write FOnPreview;
    property OnAccepted: TPDFFilterCriteriaEvent read FOnAccepted write FOnAccepted;
    property OnCancelled: TNotifyEvent read FOnCancelled write FOnCancelled;
  end;

var
  fPDFFilter: TfPDFFilter;

implementation

uses
  Constants;

{$R *.fmx}

//***************************************************************************
//
// OPERATION : True when the criteria would restrict the PDF list.
//
// I/P       : ACriteria : TPDFFilterCriteria - Candidate filter values.
//
// O/P       : Boolean - True when Done may accept the filter.
//
//***************************************************************************
function TfPDFFilter.CriteriaAreValid(const ACriteria: TPDFFilterCriteria): Boolean;
var
  hasText: Boolean;

begin
  hasText := Trim(ACriteria.Text) <> '';
  Result :=
    (hasText and (ACriteria.FilterNames or ACriteria.FilterComposer or
      ACriteria.FilterNotes)) or
    (Trim(ACriteria.TimeSignature) <> '') or
    (Trim(ACriteria.Tempo) <> '') or
    ACriteria.GenreSelected;
end; // CriteriaAreValid

function TfPDFFilter.ReadCriteria: TPDFFilterCriteria;
begin
  Result.Text := Trim(eName.Text);
  Result.FilterNames := cbFilterNames.IsChecked;
  Result.FilterComposer := cbFilterComposer.IsChecked;
  Result.FilterNotes := cbFilterNotes.IsChecked;
  Result.TimeSignature := Trim(eTimeSignature.Text);
  Result.Tempo := Trim(eTempo.Text);
  Result.GenreSelected := cbGenre.ItemIndex > 0;
  if Result.GenreSelected then
  begin
    Result.GenreId := NativeInt(cbGenre.Items.Objects[cbGenre.ItemIndex]);
  end // if
  else
  begin
    Result.GenreId := -1;
  end; // else
end; // ReadCriteria

procedure TfPDFFilter.WriteCriteria(const ACriteria: TPDFFilterCriteria);
var
  i: Integer;

begin
  eName.Text := ACriteria.Text;
  cbFilterNames.IsChecked := ACriteria.FilterNames;
  cbFilterComposer.IsChecked := ACriteria.FilterComposer;
  cbFilterNotes.IsChecked := ACriteria.FilterNotes;
  eTimeSignature.Text := ACriteria.TimeSignature;
  eTempo.Text := ACriteria.Tempo;
  cbGenre.ItemIndex := 0;
  if ACriteria.GenreSelected then
  begin
    for i := 1 to cbGenre.Items.Count - 1 do
    begin
      if NativeInt(cbGenre.Items.Objects[i]) = ACriteria.GenreId then
      begin
        cbGenre.ItemIndex := i;
        Break;
      end; // if
    end; // for
  end; // if
  UpdateDoneEnabled;
end; // WriteCriteria

procedure TfPDFFilter.PopulateGenres;
var
  n: Integer;

begin
  cbGenre.Items.Clear;
  cbGenre.Items.AddObject('(any)', TObject(NativeInt(-1)));
  for n := Low(TUNE_TYPES) to High(TUNE_TYPES) do
  begin
    cbGenre.Items.AddObject(TUNE_TYPES[n].name, TObject(TUNE_TYPES[n].id));
  end; // for
  cbGenre.ItemIndex := 0;
end; // PopulateGenres

procedure TfPDFFilter.UpdateDoneEnabled;
begin
  bDone.Enabled := CriteriaAreValid(ReadCriteria);
end; // UpdateDoneEnabled

procedure TfPDFFilter.QueuePreview;
begin
  if FClosing then
  begin
    Exit;
  end; // if
  timPreview.Enabled := False;
  timPreview.Enabled := True;
end; // QueuePreview

procedure TfPDFFilter.FormCreate(Sender: TObject);
begin
  FClosing := False;
  timPreview.Interval := 200;
  timPreview.Enabled := False;
  PopulateGenres;
  eName.ReadOnly := False;
  eTimeSignature.ReadOnly := False;
  eTempo.ReadOnly := False;
  eName.OnChangeTracking := CriteriaChanged;
  eTimeSignature.OnChangeTracking := CriteriaChanged;
  eTempo.OnChangeTracking := CriteriaChanged;
  cbFilterNames.OnChange := CriteriaChanged;
  cbFilterComposer.OnChange := CriteriaChanged;
  cbFilterNotes.OnChange := CriteriaChanged;
  cbGenre.OnChange := CriteriaChanged;
  UpdateDoneEnabled;
end; // FormCreate

procedure TfPDFFilter.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  timPreview.Enabled := False;
  Action := TCloseAction.caHide;
end; // FormClose

procedure TfPDFFilter.ShowFilter(const ACriteria: TPDFFilterCriteria);
begin
  FClosing := False;
  if cbGenre.Items.Count = 0 then
  begin
    PopulateGenres;
  end; // if
  WriteCriteria(ACriteria);
  Show;
  BringToFront;
  eName.SetFocus;
  QueuePreview;
end; // ShowFilter

procedure TfPDFFilter.CriteriaChanged(Sender: TObject);
begin
  UpdateDoneEnabled;
  QueuePreview;
end; // CriteriaChanged

procedure TfPDFFilter.timPreviewTimer(Sender: TObject);
begin
  timPreview.Enabled := False;
  if Assigned(FOnPreview) then
  begin
    FOnPreview(Self, ReadCriteria);
  end; // if
end; // timPreviewTimer

procedure TfPDFFilter.bDoneClick(Sender: TObject);
var
  criteria: TPDFFilterCriteria;

begin
  criteria := ReadCriteria;
  if not CriteriaAreValid(criteria) then
  begin
    Exit;
  end; // if

  FClosing := True;
  timPreview.Enabled := False;
  if Assigned(FOnAccepted) then
  begin
    FOnAccepted(Self, criteria);
  end; // if
  Hide;
end; // bDoneClick

procedure TfPDFFilter.bCancelClick(Sender: TObject);
begin
  FClosing := True;
  timPreview.Enabled := False;
  if Assigned(FOnCancelled) then
  begin
    FOnCancelled(Self);
  end; // if
  Hide;
end; // bCancelClick

end.
