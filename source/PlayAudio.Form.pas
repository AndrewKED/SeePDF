unit PlayAudio.Form;

interface

uses
  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.StdCtrls,
  FMX.Controls.Presentation, FMX.Media, FMX.Layouts;

type
  TState = (
    ST_STOPPED,
    ST_PAUSED,
    ST_PLAYING
  );

  TfPlayAudio = class(TForm)
    MediaPlayer1: TMediaPlayer;
    TrackBar1: TTrackBar;
    Timer1: TTimer;
    lProgressInfo: TLabel;
    GridPanelLayout1: TGridPanelLayout;
    bPlayPause: TButton;
    bStop: TButton;
    bFromStart: TButton;
    sbRepeat: TSpeedButton;
    bQuit: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure FormKeyDown(Sender: TObject; var Key: Word;
      var KeyChar: WideChar; Shift: TShiftState);
    procedure Timer1Timer(Sender: TObject);
    procedure TrackBar1Change(Sender: TObject);
    procedure bPlayPauseClick(Sender: TObject);
    procedure bStopClick(Sender: TObject);
    procedure sbRepeatClick(Sender: TObject);
    procedure bFromStartClick(Sender: TObject);
  private
    FFilePath: string;
    FDisplayTitle: string;
    FUpdatingUI: Boolean;
    FUserSeeking: Boolean;
    procedure SetButtons(state : TState);
    procedure ResetTransport;
    procedure UpdateProgressUI;
    function FormatMediaTime(const ATime: Int64): string;
    function HasMedia: Boolean;
  public
    // Load AFilePath, set caption from ADisplayTitle (or file name), and Play.
    procedure PlayFile(const AFilePath: string;
      const ADisplayTitle: string = '');
  end;

implementation

uses
  System.IOUtils,
  Character_Ops;

{$R *.fmx}

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfPlayAudio.SetButtons(state : TState);
begin
  case state of
    ST_PAUSED,
    ST_STOPPED :
    begin
      bPlayPause.Text := CHAR_FA_PLAY;
      bStop.Enabled := FALSE;
      bFromStart.Enabled := TRUE;
      bQuit.Enabled := TRUE;
    end;

    ST_PLAYING :
    begin
      bPlayPause.Text := CHAR_FA_PAUSE;
      bStop.Enabled := TRUE;
      bFromStart.Enabled := FALSE;
      bQuit.Enabled := FALSE;
    end;
  end;
end;

//***************************************************************************
//
// OPERATION : Format a media timestamp as m:ss (or h:mm:ss when needed).
//
// I/P       : ATime : Int64 - TMediaPlayer time in 100 ns units.
//
// O/P       : string - Display text.
//
//***************************************************************************
function TfPlayAudio.FormatMediaTime(const ATime: Int64): string;
var
  totalSec: Int64;
  h, m, s: Int64;

begin
  if ATime <= 0 then
  begin
    Result := '0:00';
    Exit;
  end; // if

  totalSec := ATime div MediaTimeScale;
  h := totalSec div 3600;
  m := (totalSec div 60) mod 60;
  s := totalSec mod 60;

  if h > 0 then
  begin
    Result := Format('%d:%.2d:%.2d', [h, m, s])
  end // if
  else
  begin
    Result := Format('%d:%.2d', [m, s]);
  end; // else
end; // FormatMediaTime

//***************************************************************************
//
// OPERATION : Report whether the media player has a loaded media object.
//
// I/P       : None
//
// O/P       : Boolean
//
//***************************************************************************
function TfPlayAudio.HasMedia: Boolean;
begin
  Result := (MediaPlayer1.Media <> nil);
end; // HasMedia

//***************************************************************************
//
// OPERATION : Stop playback, clear the file, and reset bars/labels.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.ResetTransport;
begin
  Timer1.Enabled := False;
  if MediaPlayer1.State = TMediaState.Playing then
  begin
    MediaPlayer1.Stop;
  end; // if

  try
    MediaPlayer1.Clear;
  except
    // Some platforms reject Clear when empty
  end; // try

  FUpdatingUI := True;
  try
    TrackBar1.Value := 0;
    TrackBar1.Max := 1;
    lProgressInfo.Text := '0:00 / 0:00';
  finally
    FUpdatingUI := False;
  end; // try
end; // ResetTransport

//***************************************************************************
//
//  OPERATION :
//
//  I/P       :
//
//  O/P       :
//
//***************************************************************************
procedure TfPlayAudio.sbRepeatClick(Sender: TObject);
begin
//  sbRepeat.Pressed := not sbRepeat.Pressed;
end;

//***************************************************************************
//
// OPERATION : Refresh the track bar, progress bar, and time label from the
//             player. Skipped while the user is dragging the track bar.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.UpdateProgressUI;
var
  cur: Int64;
  dur: Int64;

begin
  if FUserSeeking or (not HasMedia) then
  begin
    Exit;
  end; // if

  dur := MediaPlayer1.Duration;
  cur := MediaPlayer1.CurrentTime;
  if dur <= 0 then
  begin
    dur := 1;
  end; // if

  FUpdatingUI := True;
  try
    TrackBar1.Max := dur;
    TrackBar1.Value := cur;
    lProgressInfo.Text := FormatMediaTime(cur) + ' / ' + FormatMediaTime(dur);
  finally
    FUpdatingUI := False;
  end; // try

  if ((MediaPlayer1.State <> TMediaState.Playing) and
      (cur >= dur) and
      (MediaPlayer1.Duration > 0)) then
  begin
    Timer1.Enabled := FALSE;
    SetButtons(ST_STOPPED);

    if (sbRepeat.IsPressed) then
    begin
      MediaPlayer1.CurrentTime := 0;
      bPlayPauseClick(nil);
    end;
  end; // if
end; // UpdateProgressUI

//***************************************************************************
//
// OPERATION : Load an audio file into the player, configure the transport,
//             and start playback. Call before ShowModal.
//
// I/P       : AFilePath : string - Full path to the audio file.
//
//             ADisplayTitle : string = '' - Optional caption text; defaults
//             to the file name without extension.
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.PlayFile(const AFilePath: string;
  const ADisplayTitle: string = '');
begin
  ResetTransport;

  FFilePath := AFilePath;
  if Trim(ADisplayTitle) <> '' then
  begin
    FDisplayTitle := ADisplayTitle
  end // if
  else
  begin
    FDisplayTitle := TPath.GetFileNameWithoutExtension(AFilePath);
  end; // else

  Caption := FDisplayTitle;

  if not TFile.Exists(AFilePath) then
  begin
    ShowMessage('File not found: ' + AFilePath);
    Exit;
  end; // if

  MediaPlayer1.FileName := AFilePath;
  if not HasMedia then
  begin
    ShowMessage('Unable to open audio file:' + sLineBreak + AFilePath);
    Exit;
  end; // if

  FUpdatingUI := True;
  try
    TrackBar1.Min := 0;
    TrackBar1.Max := MediaPlayer1.Duration;
    if TrackBar1.Max <= 0 then
    begin
      TrackBar1.Max := 1;
    end; // if
    TrackBar1.Value := 0;
    lProgressInfo.Text := '0:00 / ' + FormatMediaTime(MediaPlayer1.Duration);
  finally
    FUpdatingUI := False;
  end; // try

  MediaPlayer1.Play;
  Timer1.Enabled := True;
  bPlayPause.Text := CHAR_FA_PAUSE;
  bStop.Enabled := TRUE;
  bQuit.Enabled := FALSE;
end; // PlayFile

//***************************************************************************
//
// OPERATION : Prepare timer and UI defaults when the form is created.
//
// I/P       : Sender : TObject - The form.
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.FormCreate(Sender: TObject);
begin
  FUpdatingUI := False;
  FUserSeeking := False;
  Timer1.Interval := 100;
  Timer1.Enabled := False;
  lProgressInfo.Text := '0:00 / 0:00';
  TrackBar1.Min := 0;
  TrackBar1.Max := 1;
  bQuit.ModalResult := mrCancel;
  bQuit.Cancel := True;
end; // FormCreate

//***************************************************************************
//
// OPERATION : Stop and unload media when the modal form closes.
//
// I/P       : Sender : TObject - The form.
//
//             Action : TCloseAction - Close action (unchanged).
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  ResetTransport;
end; // FormClose

//***************************************************************************
//
// OPERATION : Space toggles play/pause; Escape closes the form.
//
// I/P       : Sender : TObject - The form.
//
//             Key / KeyChar / Shift - Keystroke details.
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.FormKeyDown(Sender: TObject; var Key: Word;
  var KeyChar: WideChar; Shift: TShiftState);
begin
  if Key = vkEscape then
  begin
    Close;
    Key := 0;
  end // if
  else if (Key = vkSpace) or (KeyChar = ' ') then
  begin
    bPlayPauseClick(nil);
    Key := 0;
    KeyChar := #0;
  end; // else if
end; // FormKeyDown

//***************************************************************************
//
// OPERATION : While playing, keep the position controls in sync.
//
// I/P       : Sender : TObject - The timer.
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.Timer1Timer(Sender: TObject);
begin
  UpdateProgressUI;
end; // Timer1Timer

//***************************************************************************
//
// OPERATION : Seek when the user moves the track bar (not when the timer
//             updates it).
//
// I/P       : Sender : TObject - The track bar.
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.TrackBar1Change(Sender: TObject);
begin
  if FUpdatingUI or (not HasMedia) then
  begin
    Exit;
  end; // if

  MediaPlayer1.CurrentTime := Round(TrackBar1.Value);
  lProgressInfo.Text := FormatMediaTime(MediaPlayer1.CurrentTime) + ' / ' +
    FormatMediaTime(MediaPlayer1.Duration);
end; // TrackBar1Change

//***************************************************************************
//
// OPERATION : Start or resume playback from the current position.
//
// I/P       : Sender : TObject - Play button.
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.bFromStartClick(Sender: TObject);
begin
  MediaPlayer1.CurrentTime := 0;
  UpdateProgressUI;
  bPlayPause.SetFocus;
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
procedure TfPlayAudio.bPlayPauseClick(Sender: TObject);
begin
  if MediaPlayer1.State = TMediaState.Playing then
  begin
    // The Pause button was active
    MediaPlayer1.Stop;
    Timer1.Enabled := False;
    UpdateProgressUI;
    SetButtons(ST_PAUSED);
  end // if
  else
  begin
    // The Play button was active
    if (not HasMedia) then
    begin
      if FFilePath = '' then
      begin
        Exit;
      end; // if
      MediaPlayer1.FileName := FFilePath;
      if not HasMedia then
      begin
        Exit;
      end; // if
    end; // if

    if (MediaPlayer1.CurrentTime = MediaPlayer1.Duration) then
    begin
      // Restart from beginning if at the end
      MediaPlayer1.CurrentTime := 0;
    end;
    MediaPlayer1.Play;
    Timer1.Enabled := True;
    SetButtons(ST_PLAYING);
  end; // if
end; // bPlayClick

//***************************************************************************
//
// OPERATION : Pause and rewind to the start of the file.
//
// I/P       : Sender : TObject - Stop button.
//
// O/P       : None
//
//***************************************************************************
procedure TfPlayAudio.bStopClick(Sender: TObject);
begin
  if not HasMedia then
  begin
    Exit;
  end; // if

  MediaPlayer1.Stop;
  MediaPlayer1.CurrentTime := 0;
  Timer1.Enabled := False;
  SetButtons(ST_STOPPED);

  UpdateProgressUI;
end; // bStopClick

end. // PlayAudio.Form

