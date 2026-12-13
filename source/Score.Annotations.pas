{*******************************************************************************
  Unit: Score.Annotations

  Vector score markup (freehand strokes) stored as JSON in scores.annotations.
  Coordinates are normalized page space (0..1). The PDF file is never modified.
*******************************************************************************}
unit Score.Annotations;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes,
  System.Generics.Collections,
  System.UITypes;

type
  TAnnotationPoint = record
    X: Single;
    Y: Single;
  end;

  TAnnotationStroke = class
  private
    FId: string;
    FColor: TAlphaColor;
    FWidth: Single;
    FPoints: TList<TAnnotationPoint>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddPoint(const AX, AY: Single);
    function Clone: TAnnotationStroke;
    function Bounds: TRectF;
    procedure OffsetBy(const ADX, ADY: Single);
    property Id: string read FId write FId;
    property Color: TAlphaColor read FColor write FColor;
    property Width: Single read FWidth write FWidth;
    property Points: TList<TAnnotationPoint> read FPoints;
  end;

  TAnnotationText = class
  private
    FId: string;
    FText: string;
    FColor: TAlphaColor;
    FSize: Single;
    FBold: Boolean;
    FItalic: Boolean;
    FUnderline: Boolean;
    FStrikeout: Boolean;
    FX: Single;
    FY: Single;
  public
    constructor Create;
    function Clone: TAnnotationText;
    function Bounds: TRectF;
    procedure OffsetBy(const ADX, ADY: Single);
    property Id: string read FId write FId;
    property Text: string read FText write FText;
    property Color: TAlphaColor read FColor write FColor;
    property Size: Single read FSize write FSize;
    property Bold: Boolean read FBold write FBold;
    property Italic: Boolean read FItalic write FItalic;
    property Underline: Boolean read FUnderline write FUnderline;
    property Strikeout: Boolean read FStrikeout write FStrikeout;
    property X: Single read FX write FX;
    property Y: Single read FY write FY;
  end;

  TAnnotationShape = class
  private
    FId: string;
    FColor: TAlphaColor;
    FX1: Single;
    FY1: Single;
    FX2: Single;
    FY2: Single;
  public
    constructor Create;
    function Clone: TAnnotationShape;
    function Bounds: TRectF;
    procedure OffsetBy(const ADX, ADY: Single);
    property Id: string read FId write FId;
    property Color: TAlphaColor read FColor write FColor;
    property X1: Single read FX1 write FX1;
    property Y1: Single read FY1 write FY1;
    property X2: Single read FX2 write FX2;
    property Y2: Single read FY2 write FY2;
  end;

  TAnnotationPage = class
  private
    FStrokes: TObjectList<TAnnotationStroke>;
    FTexts: TObjectList<TAnnotationText>;
    FShapes: TObjectList<TAnnotationShape>;
  public
    constructor Create;
    destructor Destroy; override;
    property Strokes: TObjectList<TAnnotationStroke> read FStrokes;
    property Texts: TObjectList<TAnnotationText> read FTexts;
    property Shapes: TObjectList<TAnnotationShape> read FShapes;
  end;

  TAnnotationEditKind = (aekAddStroke, aekDeleteStroke, aekAddText,
    aekDeleteText, aekAddShape, aekDeleteShape, aekClearPage,
    aekMoveStroke, aekMoveText, aekMoveShape);

  TAnnotationEdit = class
  private
    FKind: TAnnotationEditKind;
    FPageIndex: Integer;
    FStroke: TAnnotationStroke;
    FStrokes: TObjectList<TAnnotationStroke>;
    FText: TAnnotationText;
    FTexts: TObjectList<TAnnotationText>;
    FShape: TAnnotationShape;
    FShapes: TObjectList<TAnnotationShape>;
    FDX: Single;
    FDY: Single;
  public
    constructor CreateAdd(APageIndex: Integer; AStroke: TAnnotationStroke);
    constructor CreateDelete(APageIndex: Integer; AStroke: TAnnotationStroke);
    constructor CreateAddText(APageIndex: Integer; AText: TAnnotationText);
    constructor CreateDeleteText(APageIndex: Integer; AText: TAnnotationText);
    constructor CreateAddShape(APageIndex: Integer; AShape: TAnnotationShape);
    constructor CreateDeleteShape(APageIndex: Integer; AShape: TAnnotationShape);
    constructor CreateClear(APageIndex: Integer;
      AStrokes: TObjectList<TAnnotationStroke>;
      ATexts: TObjectList<TAnnotationText>;
      AShapes: TObjectList<TAnnotationShape>);
    constructor CreateMoveStroke(APageIndex: Integer; AStroke: TAnnotationStroke;
      ADX, ADY: Single);
    constructor CreateMoveText(APageIndex: Integer; AText: TAnnotationText;
      ADX, ADY: Single);
    constructor CreateMoveShape(APageIndex: Integer; AShape: TAnnotationShape;
      ADX, ADY: Single);
    destructor Destroy; override;
    property Kind: TAnnotationEditKind read FKind;
    property PageIndex: Integer read FPageIndex;
    property Stroke: TAnnotationStroke read FStroke;
    property Strokes: TObjectList<TAnnotationStroke> read FStrokes;
    property TextItem: TAnnotationText read FText;
    property Texts: TObjectList<TAnnotationText> read FTexts;
    property Shape: TAnnotationShape read FShape;
    property Shapes: TObjectList<TAnnotationShape> read FShapes;
    property DX: Single read FDX;
    property DY: Single read FDY;
  end;

  TAnnotationHistory = class
  private
    FUndo: TObjectList<TAnnotationEdit>;
    FRedo: TObjectList<TAnnotationEdit>;
    FMaxDepth: Integer;
    procedure PushUndo(AEdit: TAnnotationEdit);
  public
    constructor Create(AMaxDepth: Integer = 100);
    destructor Destroy; override;
    procedure Clear;
    function CanUndo: Boolean;
    function CanRedo: Boolean;
    function PopUndo: TAnnotationEdit;
    function PopRedo: TAnnotationEdit;
    procedure PushRedo(AEdit: TAnnotationEdit);
    procedure AddEdit(AEdit: TAnnotationEdit);
  end;

  TScoreAnnotations = class
  private
    FVersion: Integer;
    FPages: TObjectDictionary<Integer, TAnnotationPage>;
    FDirty: Boolean;
    FHistory: TAnnotationHistory;
    FSuspendHistory: Boolean;
    FOnChanged: TNotifyEvent;
    procedure DoChanged;
    procedure RecordEdit(AEdit: TAnnotationEdit);
    procedure AddStrokeCopy(APageIndex: Integer; AStroke: TAnnotationStroke);
    procedure RemoveStrokeById(APageIndex: Integer; const AStrokeId: string);
    function GetPage(APageIndex: Integer; ACreate: Boolean): TAnnotationPage;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure LoadFromJson(const AJson: string);
    function SaveToJson: string;
    function PageStrokeCount(APageIndex: Integer): Integer;
    function EnsurePage(APageIndex: Integer): TAnnotationPage;
    function FindStrokeById(APageIndex: Integer;
      const AStrokeId: string): TAnnotationStroke;
    function FindStrokeNear(APageIndex: Integer; const AX, AY,
      AHitRadius: Single): TAnnotationStroke;
    procedure DeleteStroke(APageIndex: Integer; AStroke: TAnnotationStroke);
    procedure ClearPage(APageIndex: Integer);
    procedure RecordStrokeAdded(APageIndex: Integer; AStroke: TAnnotationStroke);
    procedure RecordTextAdded(APageIndex: Integer; AText: TAnnotationText);
    function AddText(APageIndex: Integer; AText: TAnnotationText): TAnnotationText;
    procedure DeleteText(APageIndex: Integer; AText: TAnnotationText);
    function FindTextNear(APageIndex: Integer; const AX, AY,
      AHitRadius: Single): TAnnotationText;
    function FindTextById(APageIndex: Integer;
      const ATextId: string): TAnnotationText;
    procedure AddTextCopy(APageIndex: Integer; AText: TAnnotationText);
    procedure RemoveTextById(APageIndex: Integer; const ATextId: string);
    procedure MoveStroke(APageIndex: Integer; AStroke: TAnnotationStroke;
      ADX, ADY: Single);
    procedure MoveText(APageIndex: Integer; AText: TAnnotationText;
      ADX, ADY: Single);
    function AddShape(APageIndex: Integer;
      AShape: TAnnotationShape): TAnnotationShape;
    procedure DeleteShape(APageIndex: Integer; AShape: TAnnotationShape);
    function FindShapeById(APageIndex: Integer;
      const AShapeId: string): TAnnotationShape;
    function FindShapeNear(APageIndex: Integer; const AX, AY,
      AHitRadius: Single): TAnnotationShape;
    procedure AddShapeCopy(APageIndex: Integer; AShape: TAnnotationShape);
    procedure RemoveShapeById(APageIndex: Integer; const AShapeId: string);
    procedure MoveShape(APageIndex: Integer; AShape: TAnnotationShape;
      ADX, ADY: Single);
    procedure RecordShapeAdded(APageIndex: Integer; AShape: TAnnotationShape);
    function CanUndo: Boolean;
    function CanRedo: Boolean;
    procedure Undo;
    procedure Redo;
    procedure ClearHistory;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    property Version: Integer read FVersion write FVersion;
    property Dirty: Boolean read FDirty write FDirty;
    property Pages: TObjectDictionary<Integer, TAnnotationPage> read FPages;
  end;

function ColorToHtml(AColor: TAlphaColor): string;
function HtmlToColor(const AHtml: string;
  ADefault: TAlphaColor = TAlphaColors.Red): TAlphaColor;
function NewStrokeId: string;

function FindScoreIdByPdfPath(const AFullPdfPath: string): Int64;
function LoadScoreAnnotations(AScoreId: Int64;
  AAnnotations: TScoreAnnotations): Boolean;
procedure SaveScoreAnnotations(AScoreId: Int64;
  AAnnotations: TScoreAnnotations);

implementation

uses
  System.JSON, System.IOUtils, System.StrUtils, System.Hash, System.Math,
  FireDAC.Stan.Param,
  Data,
  Configuration,
  Hash_Ops;

const
  CAnnotationsVersion = 1;
  CDefaultStrokeWidth = 0.004;

//***************************************************************************
//
// OPERATION : Convert an alpha colour to #RRGGBB HTML form.
//
// I/P       : AColor : TAlphaColor - Source colour.
//
// O/P       : string - HTML hex without alpha.
//
//***************************************************************************
function ColorToHtml(AColor: TAlphaColor): string;
var
  rec: TAlphaColorRec;

begin
  rec.Color := AColor;
  if rec.A = $FF then
  begin
    Result := Format('#%.2x%.2x%.2x', [rec.R, rec.G, rec.B]);
  end // if
  else
  begin
    Result := Format('#%.2x%.2x%.2x%.2x', [rec.R, rec.G, rec.B, rec.A]);
  end; // else
end; // ColorToHtml

//***************************************************************************
//
// OPERATION : Parse #RGB / #RRGGBB into a TAlphaColor.
//
// I/P       : AHtml : string - HTML colour text.
//
//             ADefault : TAlphaColor - Fallback when parsing fails.
//
// O/P       : TAlphaColor
//
//***************************************************************************
function HtmlToColor(const AHtml: string;
  ADefault: TAlphaColor = TAlphaColors.Red): TAlphaColor;
var
  s: string;
  r, g, b, a: Integer;
  rec: TAlphaColorRec;

begin
  Result := ADefault;
  s := Trim(AHtml);
  if s.StartsWith('#') then
  begin
    s := Copy(s, 2, MaxInt);
  end; // if

  if Length(s) = 3 then
  begin
    s := s[1] + s[1] + s[2] + s[2] + s[3] + s[3];
  end; // if

  if (Length(s) <> 6) and (Length(s) <> 8) then
  begin
    Exit;
  end; // if

  if not TryStrToInt('$' + Copy(s, 1, 2), r) then
  begin
    Exit;
  end; // if
  if not TryStrToInt('$' + Copy(s, 3, 2), g) then
  begin
    Exit;
  end; // if
  if not TryStrToInt('$' + Copy(s, 5, 2), b) then
  begin
    Exit;
  end; // if

  a := $FF;
  if Length(s) = 8 then
  begin
    if not TryStrToInt('$' + Copy(s, 7, 2), a) then
    begin
      Exit;
    end; // if
  end; // if

  rec.R := r;
  rec.G := g;
  rec.B := b;
  rec.A := a;
  Result := rec.Color;
end; // HtmlToColor

//***************************************************************************
//
// OPERATION : Create a new unique stroke id string.
//
// I/P       : None
//
// O/P       : string
//
//***************************************************************************
function NewStrokeId: string;
begin
  Result := TGUID.NewGuid.ToString;
end; // NewStrokeId

constructor TAnnotationStroke.Create;
begin
  inherited Create;
  FId := NewStrokeId;
  FColor := TAlphaColors.Red;
  FWidth := CDefaultStrokeWidth;
  FPoints := TList<TAnnotationPoint>.Create;
end; // Create

destructor TAnnotationStroke.Destroy;
begin
  FreeAndNil(FPoints);
  inherited;
end; // Destroy

procedure TAnnotationStroke.AddPoint(const AX, AY: Single);
var
  pt: TAnnotationPoint;

begin
  pt.X := AX;
  pt.Y := AY;
  FPoints.Add(pt);
end; // AddPoint

//***************************************************************************
//
// OPERATION : Deep-copy this stroke (id, style, and points).
//
// I/P       : None
//
// O/P       : TAnnotationStroke - New stroke owned by the caller.
//
//***************************************************************************
function TAnnotationStroke.Clone: TAnnotationStroke;
var
  i: Integer;
  pt: TAnnotationPoint;

begin
  Result := TAnnotationStroke.Create;
  Result.Id := FId;
  Result.Color := FColor;
  Result.Width := FWidth;
  for i := 0 to FPoints.Count - 1 do
  begin
    pt := FPoints[i];
    Result.AddPoint(pt.X, pt.Y);
  end; // for
end; // Clone

//***************************************************************************
//
// OPERATION : Return the axis-aligned bounds of the stroke in page space.
//
// I/P       : None
//
// O/P       : TRectF - Bounding rectangle in normalised page coordinates.
//
//***************************************************************************
function TAnnotationStroke.Bounds: TRectF;
var
  pt: TAnnotationPoint;
  i: Integer;
  pad: Single;

begin
  if FPoints.Count = 0 then
  begin
    Result := TRectF.Empty;
    Exit;
  end; // if

  pt := FPoints[0];
  Result := RectF(pt.X, pt.Y, pt.X, pt.Y);
  for i := 1 to FPoints.Count - 1 do
  begin
    pt := FPoints[i];
    if pt.X < Result.Left then
    begin
      Result.Left := pt.X;
    end; // if
    if pt.Y < Result.Top then
    begin
      Result.Top := pt.Y;
    end; // if
    if pt.X > Result.Right then
    begin
      Result.Right := pt.X;
    end; // if
    if pt.Y > Result.Bottom then
    begin
      Result.Bottom := pt.Y;
    end; // if
  end; // for

  pad := FWidth * 0.5;
  if pad < 0.002 then
  begin
    pad := 0.002;
  end; // if
  Result.Inflate(pad, pad);
end; // Bounds

//***************************************************************************
//
// OPERATION : Translate every stroke point by a page-space delta.
//
// I/P       : ADX, ADY : Single - Normalised page offsets.
//
// O/P       : None
//
//***************************************************************************
procedure TAnnotationStroke.OffsetBy(const ADX, ADY: Single);
var
  i: Integer;
  pt: TAnnotationPoint;

begin
  if (ADX = 0) and (ADY = 0) then
  begin
    Exit;
  end; // if

  for i := 0 to FPoints.Count - 1 do
  begin
    pt := FPoints[i];
    pt.X := pt.X + ADX;
    pt.Y := pt.Y + ADY;
    FPoints[i] := pt;
  end; // for
end; // OffsetBy

constructor TAnnotationText.Create;
begin
  inherited Create;
  FId := NewStrokeId;
  FText := '';
  FColor := TAlphaColors.Red;
  FSize := 0.03;
  FBold := False;
  FItalic := False;
  FUnderline := False;
  FStrikeout := False;
  FX := 0;
  FY := 0;
end; // Create

function TAnnotationText.Clone: TAnnotationText;
begin
  Result := TAnnotationText.Create;
  Result.Id := FId;
  Result.Text := FText;
  Result.Color := FColor;
  Result.Size := FSize;
  Result.Bold := FBold;
  Result.Italic := FItalic;
  Result.Underline := FUnderline;
  Result.Strikeout := FStrikeout;
  Result.X := FX;
  Result.Y := FY;
end; // Clone

//***************************************************************************
//
// OPERATION : Approximate the text block bounds in normalised page space.
//
// I/P       : None
//
// O/P       : TRectF - Bounding rectangle used for selection and clamping.
//
//***************************************************************************
function TAnnotationText.Bounds: TRectF;
var
  linesArr: TArray<string>;
  i: Integer;
  maxLen: Integer;
  lineCount: Integer;
  w: Single;
  h: Single;

begin
  linesArr := FText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  maxLen := 1;
  lineCount := Length(linesArr);
  if lineCount < 1 then
  begin
    lineCount := 1;
  end; // if
  for i := 0 to High(linesArr) do
  begin
    if Length(linesArr[i]) > maxLen then
    begin
      maxLen := Length(linesArr[i]);
    end; // if
  end; // for

  w := FSize * 0.55 * maxLen;
  if w < FSize then
  begin
    w := FSize;
  end; // if
  h := FSize * 1.25 * lineCount;
  if h < FSize then
  begin
    h := FSize;
  end; // if
  Result := RectF(FX, FY, FX + w, FY + h);
end; // Bounds

//***************************************************************************
//
// OPERATION : Translate the text origin by a page-space delta.
//
// I/P       : ADX, ADY : Single - Normalised page offsets.
//
// O/P       : None
//
//***************************************************************************
procedure TAnnotationText.OffsetBy(const ADX, ADY: Single);
begin
  FX := FX + ADX;
  FY := FY + ADY;
end; // OffsetBy

{ TAnnotationShape }

constructor TAnnotationShape.Create;
begin
  inherited Create;
  FId := NewStrokeId;
  FColor := TAlphaColors.Red;
  FX1 := 0;
  FY1 := 0;
  FX2 := 0;
  FY2 := 0;
end; // Create

function TAnnotationShape.Clone: TAnnotationShape;
begin
  Result := TAnnotationShape.Create;
  Result.Id := FId;
  Result.Color := FColor;
  Result.X1 := FX1;
  Result.Y1 := FY1;
  Result.X2 := FX2;
  Result.Y2 := FY2;
end; // Clone

//***************************************************************************
//
// OPERATION : Return the normalised axis-aligned bounds of the shape.
//
// I/P       : None
//
// O/P       : TRectF - Bounding rectangle in page space.
//
//***************************************************************************
function TAnnotationShape.Bounds: TRectF;
begin
  Result := RectF(Min(FX1, FX2), Min(FY1, FY2), Max(FX1, FX2), Max(FY1, FY2));
end; // Bounds

//***************************************************************************
//
// OPERATION : Translate both shape corners by a page-space delta.
//
// I/P       : ADX, ADY : Single - Normalised page offsets.
//
// O/P       : None
//
//***************************************************************************
procedure TAnnotationShape.OffsetBy(const ADX, ADY: Single);
begin
  FX1 := FX1 + ADX;
  FY1 := FY1 + ADY;
  FX2 := FX2 + ADX;
  FY2 := FY2 + ADY;
end; // OffsetBy

constructor TAnnotationPage.Create;
begin
  inherited Create;
  FStrokes := TObjectList<TAnnotationStroke>.Create(True);
  FTexts := TObjectList<TAnnotationText>.Create(True);
  FShapes := TObjectList<TAnnotationShape>.Create(True);
end; // Create

destructor TAnnotationPage.Destroy;
begin
  FreeAndNil(FStrokes);
  FreeAndNil(FTexts);
  FreeAndNil(FShapes);
  inherited;
end; // Destroy

constructor TScoreAnnotations.Create;
begin
  inherited Create;
  FVersion := CAnnotationsVersion;
  FPages := TObjectDictionary<Integer, TAnnotationPage>.Create([doOwnsValues]);
  FDirty := False;
  FHistory := TAnnotationHistory.Create;
  FSuspendHistory := False;
  FOnChanged := nil;
end; // Create

destructor TScoreAnnotations.Destroy;
begin
  FreeAndNil(FHistory);
  FreeAndNil(FPages);
  inherited;
end; // Destroy

procedure TScoreAnnotations.Clear;
begin
  FPages.Clear;
  FVersion := CAnnotationsVersion;
  ClearHistory;
  FDirty := False;
end; // Clear

function TScoreAnnotations.GetPage(APageIndex: Integer;
  ACreate: Boolean): TAnnotationPage;
begin
  if not FPages.TryGetValue(APageIndex, Result) then
  begin
    if ACreate then
    begin
      Result := TAnnotationPage.Create;
      FPages.Add(APageIndex, Result);
    end // if
    else
    begin
      Result := nil;
    end; // else
  end; // if
end; // GetPage

function TScoreAnnotations.EnsurePage(APageIndex: Integer): TAnnotationPage;
begin
  Result := GetPage(APageIndex, True);
end; // EnsurePage

function TScoreAnnotations.PageStrokeCount(APageIndex: Integer): Integer;
var
  page: TAnnotationPage;

begin
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Result := 0
  end // if
  else
  begin
    Result := page.Strokes.Count;
  end; // else
end; // PageStrokeCount

function TScoreAnnotations.FindStrokeNear(APageIndex: Integer;
  const AX, AY, AHitRadius: Single): TAnnotationStroke;
var
  page: TAnnotationPage;
  stroke: TAnnotationStroke;
  pt: TAnnotationPoint;
  bestDist: Single;
  dist: Single;
  i, j: Integer;

begin
  Result := nil;
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Exit;
  end; // if

  bestDist := AHitRadius;
  for i := page.Strokes.Count - 1 downto 0 do
  begin
    stroke := page.Strokes[i];
    for j := 0 to stroke.Points.Count - 1 do
    begin
      pt := stroke.Points[j];
      dist := Hypot(pt.X - AX, pt.Y - AY);
      if dist <= bestDist then
      begin
        bestDist := dist;
        Result := stroke;
      end; // if
    end; // for
  end; // for
end; // FindStrokeNear

procedure TScoreAnnotations.DeleteStroke(APageIndex: Integer;
  AStroke: TAnnotationStroke);
var
  page: TAnnotationPage;
  edit: TAnnotationEdit;

begin
  page := GetPage(APageIndex, False);
  if (page = nil) or (AStroke = nil) then
  begin
    Exit;
  end; // if

  if not FSuspendHistory then
  begin
    edit := TAnnotationEdit.CreateDelete(APageIndex, AStroke);
    RecordEdit(edit);
  end; // if

  page.Strokes.Remove(AStroke);
  FDirty := True;
  DoChanged;
end; // DeleteStroke

procedure TScoreAnnotations.ClearPage(APageIndex: Integer);
var
  page: TAnnotationPage;
  copies: TObjectList<TAnnotationStroke>;
  textCopies: TObjectList<TAnnotationText>;
  shapeCopies: TObjectList<TAnnotationShape>;
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;
  edit: TAnnotationEdit;

begin
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Exit;
  end; // if

  if (page.Strokes.Count = 0) and (page.Texts.Count = 0) and
     (page.Shapes.Count = 0) then
  begin
    Exit;
  end; // if

  if not FSuspendHistory then
  begin
    copies := TObjectList<TAnnotationStroke>.Create(True);
    for stroke in page.Strokes do
    begin
      copies.Add(stroke.Clone);
    end; // for
    textCopies := TObjectList<TAnnotationText>.Create(True);
    for textItem in page.Texts do
    begin
      textCopies.Add(textItem.Clone);
    end; // for
    shapeCopies := TObjectList<TAnnotationShape>.Create(True);
    for shapeItem in page.Shapes do
    begin
      shapeCopies.Add(shapeItem.Clone);
    end; // for
    edit := TAnnotationEdit.CreateClear(APageIndex, copies, textCopies,
      shapeCopies);
    RecordEdit(edit);
  end; // if

  page.Strokes.Clear;
  page.Texts.Clear;
  page.Shapes.Clear;
  FDirty := True;
  DoChanged;
end; // ClearPage

//***************************************************************************
//
// OPERATION : Notify listeners that the annotation model changed.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TScoreAnnotations.DoChanged;
begin
  if Assigned(FOnChanged) then
  begin
    FOnChanged(Self);
  end; // if
end; // DoChanged

//***************************************************************************
//
// OPERATION : Clear the undo and redo stacks.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TScoreAnnotations.ClearHistory;
begin
  if FHistory <> nil then
  begin
    FHistory.Clear;
  end; // if
  DoChanged;
end; // ClearHistory

function TScoreAnnotations.CanUndo: Boolean;
begin
  Result := (FHistory <> nil) and FHistory.CanUndo;
end; // CanUndo

function TScoreAnnotations.CanRedo: Boolean;
begin
  Result := (FHistory <> nil) and FHistory.CanRedo;
end; // CanRedo

//***************************************************************************
//
// OPERATION : Push an edit onto the undo stack and discard redo history.
//
// I/P       : AEdit : TAnnotationEdit - Edit to own (history takes ownership).
//
// O/P       : None
//
//***************************************************************************
procedure TScoreAnnotations.RecordEdit(AEdit: TAnnotationEdit);
begin
  if (AEdit = nil) then
  begin
    Exit;
  end; // if

  if (FHistory = nil) or FSuspendHistory then
  begin
    AEdit.Free;
    Exit;
  end; // if

  FHistory.AddEdit(AEdit);
end; // RecordEdit

//***************************************************************************
//
// OPERATION : Record a completed freehand stroke for undo.
//
// I/P       : APageIndex : Integer - Page containing the stroke.
//
//             AStroke : TAnnotationStroke - Live stroke (cloned for history).
//
// O/P       : None
//
//***************************************************************************
procedure TScoreAnnotations.RecordStrokeAdded(APageIndex: Integer;
  AStroke: TAnnotationStroke);
begin
  if (AStroke = nil) or FSuspendHistory then
  begin
    Exit;
  end; // if

  RecordEdit(TAnnotationEdit.CreateAdd(APageIndex, AStroke));
  DoChanged;
end; // RecordStrokeAdded

function TScoreAnnotations.FindStrokeById(APageIndex: Integer;
  const AStrokeId: string): TAnnotationStroke;
var
  page: TAnnotationPage;
  stroke: TAnnotationStroke;

begin
  Result := nil;
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Exit;
  end; // if

  for stroke in page.Strokes do
  begin
    if stroke.Id = AStrokeId then
    begin
      Result := stroke;
      Exit;
    end; // if
  end; // for
end; // FindStrokeById

procedure TScoreAnnotations.AddStrokeCopy(APageIndex: Integer;
  AStroke: TAnnotationStroke);
var
  page: TAnnotationPage;

begin
  if AStroke = nil then
  begin
    Exit;
  end; // if

  page := EnsurePage(APageIndex);
  page.Strokes.Add(AStroke.Clone);
end; // AddStrokeCopy

procedure TScoreAnnotations.RemoveStrokeById(APageIndex: Integer;
  const AStrokeId: string);
var
  stroke: TAnnotationStroke;

begin
  stroke := FindStrokeById(APageIndex, AStrokeId);
  if stroke <> nil then
  begin
    GetPage(APageIndex, False).Strokes.Remove(stroke);
  end; // if
end; // RemoveStrokeById

function TScoreAnnotations.FindTextById(APageIndex: Integer;
  const ATextId: string): TAnnotationText;
var
  page: TAnnotationPage;
  textItem: TAnnotationText;

begin
  Result := nil;
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Exit;
  end; // if

  for textItem in page.Texts do
  begin
    if textItem.Id = ATextId then
    begin
      Result := textItem;
      Exit;
    end; // if
  end; // for
end; // FindTextById

procedure TScoreAnnotations.AddTextCopy(APageIndex: Integer;
  AText: TAnnotationText);
begin
  if AText = nil then
  begin
    Exit;
  end; // if

  EnsurePage(APageIndex).Texts.Add(AText.Clone);
end; // AddTextCopy

procedure TScoreAnnotations.RemoveTextById(APageIndex: Integer;
  const ATextId: string);
var
  textItem: TAnnotationText;
  page: TAnnotationPage;

begin
  page := GetPage(APageIndex, False);
  textItem := FindTextById(APageIndex, ATextId);
  if (page <> nil) and (textItem <> nil) then
  begin
    page.Texts.Remove(textItem);
  end; // if
end; // RemoveTextById

//***************************************************************************
//
// OPERATION : Move a stroke by a page-space delta and record undo history.
//
// I/P       : APageIndex : Integer - Page containing the stroke.
//
//             AStroke : TAnnotationStroke - Stroke to move.
//
//             ADX, ADY : Single - Normalised page offsets (clamped to page).
//
// O/P       : None
//
//***************************************************************************
procedure TScoreAnnotations.MoveStroke(APageIndex: Integer;
  AStroke: TAnnotationStroke; ADX, ADY: Single);
var
  bounds: TRectF;
  dx: Single;
  dy: Single;

begin
  if (AStroke = nil) or ((ADX = 0) and (ADY = 0)) then
  begin
    Exit;
  end; // if

  dx := ADX;
  dy := ADY;
  bounds := AStroke.Bounds;
  if bounds.Left + dx < 0 then
  begin
    dx := -bounds.Left;
  end; // if
  if bounds.Right + dx > 1 then
  begin
    dx := 1 - bounds.Right;
  end; // if
  if bounds.Top + dy < 0 then
  begin
    dy := -bounds.Top;
  end; // if
  if bounds.Bottom + dy > 1 then
  begin
    dy := 1 - bounds.Bottom;
  end; // if

  if (dx = 0) and (dy = 0) then
  begin
    Exit;
  end; // if

  AStroke.OffsetBy(dx, dy);
  FDirty := True;
  if not FSuspendHistory then
  begin
    RecordEdit(TAnnotationEdit.CreateMoveStroke(APageIndex, AStroke, dx, dy));
  end; // if
  DoChanged;
end; // MoveStroke

//***************************************************************************
//
// OPERATION : Move a text annotation by a page-space delta and record undo.
//
// I/P       : APageIndex : Integer - Page containing the text.
//
//             AText : TAnnotationText - Text item to move.
//
//             ADX, ADY : Single - Normalised page offsets (clamped to page).
//
// O/P       : None
//
//***************************************************************************
procedure TScoreAnnotations.MoveText(APageIndex: Integer;
  AText: TAnnotationText; ADX, ADY: Single);
var
  bounds: TRectF;
  dx: Single;
  dy: Single;

begin
  if (AText = nil) or ((ADX = 0) and (ADY = 0)) then
  begin
    Exit;
  end; // if

  dx := ADX;
  dy := ADY;
  bounds := AText.Bounds;
  if bounds.Left + dx < 0 then
  begin
    dx := -bounds.Left;
  end; // if
  if bounds.Right + dx > 1 then
  begin
    dx := 1 - bounds.Right;
  end; // if
  if bounds.Top + dy < 0 then
  begin
    dy := -bounds.Top;
  end; // if
  if bounds.Bottom + dy > 1 then
  begin
    dy := 1 - bounds.Bottom;
  end; // if

  if (dx = 0) and (dy = 0) then
  begin
    Exit;
  end; // if

  AText.OffsetBy(dx, dy);
  FDirty := True;
  if not FSuspendHistory then
  begin
    RecordEdit(TAnnotationEdit.CreateMoveText(APageIndex, AText, dx, dy));
  end; // if
  DoChanged;
end; // MoveText

//***************************************************************************
//
// OPERATION : Add a shape to a page and record undo history.
//
// I/P       : APageIndex : Integer - Target page.
//
//             AShape : TAnnotationShape - Shape to own.
//
// O/P       : TAnnotationShape - The added shape, or nil.
//
//***************************************************************************
function TScoreAnnotations.AddShape(APageIndex: Integer;
  AShape: TAnnotationShape): TAnnotationShape;
begin
  Result := nil;
  if AShape = nil then
  begin
    Exit;
  end; // if

  EnsurePage(APageIndex).Shapes.Add(AShape);
  Result := AShape;
  FDirty := True;
  if not FSuspendHistory then
  begin
    RecordEdit(TAnnotationEdit.CreateAddShape(APageIndex, AShape));
  end; // if
  DoChanged;
end; // AddShape

procedure TScoreAnnotations.DeleteShape(APageIndex: Integer;
  AShape: TAnnotationShape);
var
  page: TAnnotationPage;

begin
  page := GetPage(APageIndex, False);
  if (page = nil) or (AShape = nil) then
  begin
    Exit;
  end; // if

  if not FSuspendHistory then
  begin
    RecordEdit(TAnnotationEdit.CreateDeleteShape(APageIndex, AShape));
  end; // if

  page.Shapes.Remove(AShape);
  FDirty := True;
  DoChanged;
end; // DeleteShape

function TScoreAnnotations.FindShapeById(APageIndex: Integer;
  const AShapeId: string): TAnnotationShape;
var
  page: TAnnotationPage;
  shapeItem: TAnnotationShape;

begin
  Result := nil;
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Exit;
  end; // if

  for shapeItem in page.Shapes do
  begin
    if shapeItem.Id = AShapeId then
    begin
      Result := shapeItem;
      Exit;
    end; // if
  end; // for
end; // FindShapeById

function TScoreAnnotations.FindShapeNear(APageIndex: Integer; const AX, AY,
  AHitRadius: Single): TAnnotationShape;
var
  page: TAnnotationPage;
  shapeItem: TAnnotationShape;
  bounds: TRectF;
  i: Integer;

begin
  Result := nil;
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Exit;
  end; // if

  for i := page.Shapes.Count - 1 downto 0 do
  begin
    shapeItem := page.Shapes[i];
    bounds := shapeItem.Bounds;
    bounds.Inflate(AHitRadius, AHitRadius);
    if bounds.Contains(TPointF.Create(AX, AY)) then
    begin
      Result := shapeItem;
      Exit;
    end; // if
  end; // for
end; // FindShapeNear

procedure TScoreAnnotations.AddShapeCopy(APageIndex: Integer;
  AShape: TAnnotationShape);
begin
  if AShape = nil then
  begin
    Exit;
  end; // if
  EnsurePage(APageIndex).Shapes.Add(AShape.Clone);
end; // AddShapeCopy

procedure TScoreAnnotations.RemoveShapeById(APageIndex: Integer;
  const AShapeId: string);
var
  shapeItem: TAnnotationShape;
  page: TAnnotationPage;

begin
  shapeItem := FindShapeById(APageIndex, AShapeId);
  page := GetPage(APageIndex, False);
  if (page = nil) or (shapeItem = nil) then
  begin
    Exit;
  end; // if
  page.Shapes.Remove(shapeItem);
end; // RemoveShapeById

procedure TScoreAnnotations.MoveShape(APageIndex: Integer;
  AShape: TAnnotationShape; ADX, ADY: Single);
var
  bounds: TRectF;
  dx: Single;
  dy: Single;

begin
  if (AShape = nil) or ((ADX = 0) and (ADY = 0)) then
  begin
    Exit;
  end; // if

  dx := ADX;
  dy := ADY;
  bounds := AShape.Bounds;
  if bounds.Left + dx < 0 then
  begin
    dx := -bounds.Left;
  end; // if
  if bounds.Right + dx > 1 then
  begin
    dx := 1 - bounds.Right;
  end; // if
  if bounds.Top + dy < 0 then
  begin
    dy := -bounds.Top;
  end; // if
  if bounds.Bottom + dy > 1 then
  begin
    dy := 1 - bounds.Bottom;
  end; // if

  if (dx = 0) and (dy = 0) then
  begin
    Exit;
  end; // if

  AShape.OffsetBy(dx, dy);
  FDirty := True;
  if not FSuspendHistory then
  begin
    RecordEdit(TAnnotationEdit.CreateMoveShape(APageIndex, AShape, dx, dy));
  end; // if
  DoChanged;
end; // MoveShape

procedure TScoreAnnotations.RecordShapeAdded(APageIndex: Integer;
  AShape: TAnnotationShape);
begin
  if (AShape = nil) or FSuspendHistory then
  begin
    Exit;
  end; // if
  RecordEdit(TAnnotationEdit.CreateAddShape(APageIndex, AShape));
  DoChanged;
end; // RecordShapeAdded


function TScoreAnnotations.FindTextNear(APageIndex: Integer; const AX, AY,
  AHitRadius: Single): TAnnotationText;
var
  page: TAnnotationPage;
  textItem: TAnnotationText;
  bestDist: Single;
  dist: Single;

begin
  Result := nil;
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Exit;
  end; // if

  bestDist := AHitRadius;
  for textItem in page.Texts do
  begin
    dist := Hypot(textItem.X - AX, textItem.Y - AY);
    if dist <= bestDist then
    begin
      bestDist := dist;
      Result := textItem;
    end; // if
  end; // for
end; // FindTextNear

function TScoreAnnotations.AddText(APageIndex: Integer;
  AText: TAnnotationText): TAnnotationText;
begin
  Result := nil;
  if AText = nil then
  begin
    Exit;
  end; // if

  EnsurePage(APageIndex).Texts.Add(AText);
  Result := AText;
  FDirty := True;
  if not FSuspendHistory then
  begin
    RecordEdit(TAnnotationEdit.CreateAddText(APageIndex, AText));
  end; // if
  DoChanged;
end; // AddText

procedure TScoreAnnotations.DeleteText(APageIndex: Integer;
  AText: TAnnotationText);
var
  page: TAnnotationPage;

begin
  page := GetPage(APageIndex, False);
  if (page = nil) or (AText = nil) then
  begin
    Exit;
  end; // if

  if not FSuspendHistory then
  begin
    RecordEdit(TAnnotationEdit.CreateDeleteText(APageIndex, AText));
  end; // if

  page.Texts.Remove(AText);
  FDirty := True;
  DoChanged;
end; // DeleteText

procedure TScoreAnnotations.RecordTextAdded(APageIndex: Integer;
  AText: TAnnotationText);
begin
  if (AText = nil) or FSuspendHistory then
  begin
    Exit;
  end; // if

  RecordEdit(TAnnotationEdit.CreateAddText(APageIndex, AText));
  DoChanged;
end; // RecordTextAdded

//***************************************************************************
//
// OPERATION : Undo the most recent annotation edit.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TScoreAnnotations.Undo;
var
  edit: TAnnotationEdit;
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;

begin
  if not CanUndo then
  begin
    Exit;
  end; // if

  edit := FHistory.PopUndo;
  FSuspendHistory := True;
  try
    case edit.Kind of
      aekAddStroke:
        begin
          RemoveStrokeById(edit.PageIndex, edit.Stroke.Id);
        end; // aekAddStroke
      aekDeleteStroke:
        begin
          AddStrokeCopy(edit.PageIndex, edit.Stroke);
        end; // aekDeleteStroke
      aekAddText:
        begin
          RemoveTextById(edit.PageIndex, edit.TextItem.Id);
        end; // aekAddText
      aekDeleteText:
        begin
          AddTextCopy(edit.PageIndex, edit.TextItem);
        end; // aekDeleteText
      aekAddShape:
        begin
          RemoveShapeById(edit.PageIndex, edit.Shape.Id);
        end; // aekAddShape
      aekDeleteShape:
        begin
          AddShapeCopy(edit.PageIndex, edit.Shape);
        end; // aekDeleteShape
      aekClearPage:
        begin
          if edit.Strokes <> nil then
          begin
            for stroke in edit.Strokes do
            begin
              AddStrokeCopy(edit.PageIndex, stroke);
            end; // for
          end; // if
          if edit.Texts <> nil then
          begin
            for textItem in edit.Texts do
            begin
              AddTextCopy(edit.PageIndex, textItem);
            end; // for
          end; // if
          if edit.Shapes <> nil then
          begin
            for shapeItem in edit.Shapes do
            begin
              AddShapeCopy(edit.PageIndex, shapeItem);
            end; // for
          end; // if
        end; // aekClearPage
      aekMoveStroke:
        begin
          stroke := FindStrokeById(edit.PageIndex, edit.Stroke.Id);
          if stroke <> nil then
          begin
            stroke.OffsetBy(-edit.DX, -edit.DY);
          end; // if
        end; // aekMoveStroke
      aekMoveText:
        begin
          textItem := FindTextById(edit.PageIndex, edit.TextItem.Id);
          if textItem <> nil then
          begin
            textItem.OffsetBy(-edit.DX, -edit.DY);
          end; // if
        end; // aekMoveText
      aekMoveShape:
        begin
          shapeItem := FindShapeById(edit.PageIndex, edit.Shape.Id);
          if shapeItem <> nil then
          begin
            shapeItem.OffsetBy(-edit.DX, -edit.DY);
          end; // if
        end; // aekMoveShape
    end; // case
    FHistory.PushRedo(edit);
    FDirty := True;
  finally
    FSuspendHistory := False;
  end; // try
  DoChanged;
end; // Undo

//***************************************************************************
//
// OPERATION : Redo the most recently undone annotation edit.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TScoreAnnotations.Redo;
var
  edit: TAnnotationEdit;
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;

begin
  if not CanRedo then
  begin
    Exit;
  end; // if

  edit := FHistory.PopRedo;
  FSuspendHistory := True;
  try
    case edit.Kind of
      aekAddStroke:
        begin
          AddStrokeCopy(edit.PageIndex, edit.Stroke);
        end; // aekAddStroke
      aekDeleteStroke:
        begin
          RemoveStrokeById(edit.PageIndex, edit.Stroke.Id);
        end; // aekDeleteStroke
      aekAddText:
        begin
          AddTextCopy(edit.PageIndex, edit.TextItem);
        end; // aekAddText
      aekDeleteText:
        begin
          RemoveTextById(edit.PageIndex, edit.TextItem.Id);
        end; // aekDeleteText
      aekAddShape:
        begin
          AddShapeCopy(edit.PageIndex, edit.Shape);
        end; // aekAddShape
      aekDeleteShape:
        begin
          RemoveShapeById(edit.PageIndex, edit.Shape.Id);
        end; // aekDeleteShape
      aekClearPage:
        begin
          ClearPage(edit.PageIndex);
        end; // aekClearPage
      aekMoveStroke:
        begin
          stroke := FindStrokeById(edit.PageIndex, edit.Stroke.Id);
          if stroke <> nil then
          begin
            stroke.OffsetBy(edit.DX, edit.DY);
          end; // if
        end; // aekMoveStroke
      aekMoveText:
        begin
          textItem := FindTextById(edit.PageIndex, edit.TextItem.Id);
          if textItem <> nil then
          begin
            textItem.OffsetBy(edit.DX, edit.DY);
          end; // if
        end; // aekMoveText
      aekMoveShape:
        begin
          shapeItem := FindShapeById(edit.PageIndex, edit.Shape.Id);
          if shapeItem <> nil then
          begin
            shapeItem.OffsetBy(edit.DX, edit.DY);
          end; // if
        end; // aekMoveShape
    end; // case
    FHistory.PushUndo(edit);
    FDirty := True;
  finally
    FSuspendHistory := False;
  end; // try
  DoChanged;
end; // Redo

{ TAnnotationEdit }

constructor TAnnotationEdit.CreateAdd(APageIndex: Integer;
  AStroke: TAnnotationStroke);
begin
  inherited Create;
  FKind := aekAddStroke;
  FPageIndex := APageIndex;
  FStroke := AStroke.Clone;
  FStrokes := nil;
  FText := nil;
  FTexts := nil;
  FShape := nil;
  FShapes := nil;
  FDX := 0;
  FDY := 0;
end; // CreateAdd

constructor TAnnotationEdit.CreateDelete(APageIndex: Integer;
  AStroke: TAnnotationStroke);
begin
  inherited Create;
  FKind := aekDeleteStroke;
  FPageIndex := APageIndex;
  FStroke := AStroke.Clone;
  FStrokes := nil;
  FText := nil;
  FTexts := nil;
  FShape := nil;
  FShapes := nil;
  FDX := 0;
  FDY := 0;
end; // CreateDelete

constructor TAnnotationEdit.CreateAddText(APageIndex: Integer;
  AText: TAnnotationText);
begin
  inherited Create;
  FKind := aekAddText;
  FPageIndex := APageIndex;
  FStroke := nil;
  FStrokes := nil;
  FText := AText.Clone;
  FTexts := nil;
  FShape := nil;
  FShapes := nil;
  FDX := 0;
  FDY := 0;
end; // CreateAddText

constructor TAnnotationEdit.CreateDeleteText(APageIndex: Integer;
  AText: TAnnotationText);
begin
  inherited Create;
  FKind := aekDeleteText;
  FPageIndex := APageIndex;
  FStroke := nil;
  FStrokes := nil;
  FText := AText.Clone;
  FTexts := nil;
  FShape := nil;
  FShapes := nil;
  FDX := 0;
  FDY := 0;
end; // CreateDeleteText

constructor TAnnotationEdit.CreateClear(APageIndex: Integer;
  AStrokes: TObjectList<TAnnotationStroke>;
  ATexts: TObjectList<TAnnotationText>;
  AShapes: TObjectList<TAnnotationShape>);
begin
  inherited Create;
  FKind := aekClearPage;
  FPageIndex := APageIndex;
  FStroke := nil;
  FStrokes := AStrokes;
  FText := nil;
  FTexts := ATexts;
  FShape := nil;
  FShapes := AShapes;
  FDX := 0;
  FDY := 0;
end; // CreateClear

constructor TAnnotationEdit.CreateMoveStroke(APageIndex: Integer;
  AStroke: TAnnotationStroke; ADX, ADY: Single);
begin
  inherited Create;
  FKind := aekMoveStroke;
  FPageIndex := APageIndex;
  FStroke := AStroke.Clone;
  FStrokes := nil;
  FText := nil;
  FTexts := nil;
  FShape := nil;
  FShapes := nil;
  FDX := ADX;
  FDY := ADY;
end; // CreateMoveStroke

constructor TAnnotationEdit.CreateMoveText(APageIndex: Integer;
  AText: TAnnotationText; ADX, ADY: Single);
begin
  inherited Create;
  FKind := aekMoveText;
  FPageIndex := APageIndex;
  FStroke := nil;
  FStrokes := nil;
  FText := AText.Clone;
  FTexts := nil;
  FShape := nil;
  FShapes := nil;
  FDX := ADX;
  FDY := ADY;
end; // CreateMoveText

constructor TAnnotationEdit.CreateAddShape(APageIndex: Integer;
  AShape: TAnnotationShape);
begin
  inherited Create;
  FKind := aekAddShape;
  FPageIndex := APageIndex;
  FStroke := nil;
  FStrokes := nil;
  FText := nil;
  FTexts := nil;
  FShape := AShape.Clone;
  FShapes := nil;
  FDX := 0;
  FDY := 0;
end; // CreateAddShape

constructor TAnnotationEdit.CreateDeleteShape(APageIndex: Integer;
  AShape: TAnnotationShape);
begin
  inherited Create;
  FKind := aekDeleteShape;
  FPageIndex := APageIndex;
  FStroke := nil;
  FStrokes := nil;
  FText := nil;
  FTexts := nil;
  FShape := AShape.Clone;
  FShapes := nil;
  FDX := 0;
  FDY := 0;
end; // CreateDeleteShape

constructor TAnnotationEdit.CreateMoveShape(APageIndex: Integer;
  AShape: TAnnotationShape; ADX, ADY: Single);
begin
  inherited Create;
  FKind := aekMoveShape;
  FPageIndex := APageIndex;
  FStroke := nil;
  FStrokes := nil;
  FText := nil;
  FTexts := nil;
  FShape := AShape.Clone;
  FShapes := nil;
  FDX := ADX;
  FDY := ADY;
end; // CreateMoveShape


destructor TAnnotationEdit.Destroy;
begin
  FreeAndNil(FStroke);
  FreeAndNil(FStrokes);
  FreeAndNil(FText);
  FreeAndNil(FTexts);
  FreeAndNil(FShape);
  FreeAndNil(FShapes);
  inherited;
end; // Destroy

{ TAnnotationHistory }

constructor TAnnotationHistory.Create(AMaxDepth: Integer);
begin
  inherited Create;
  FMaxDepth := AMaxDepth;
  if FMaxDepth < 1 then
  begin
    FMaxDepth := 1;
  end; // if
  FUndo := TObjectList<TAnnotationEdit>.Create(True);
  FRedo := TObjectList<TAnnotationEdit>.Create(True);
end; // Create

destructor TAnnotationHistory.Destroy;
begin
  FreeAndNil(FUndo);
  FreeAndNil(FRedo);
  inherited;
end; // Destroy

procedure TAnnotationHistory.Clear;
begin
  FUndo.Clear;
  FRedo.Clear;
end; // Clear

function TAnnotationHistory.CanUndo: Boolean;
begin
  Result := FUndo.Count > 0;
end; // CanUndo

function TAnnotationHistory.CanRedo: Boolean;
begin
  Result := FRedo.Count > 0;
end; // CanRedo

procedure TAnnotationHistory.PushUndo(AEdit: TAnnotationEdit);
begin
  if AEdit = nil then
  begin
    Exit;
  end; // if

  FUndo.Add(AEdit);
  while FUndo.Count > FMaxDepth do
  begin
    FUndo.Delete(0);
  end; // while
end; // PushUndo

procedure TAnnotationHistory.PushRedo(AEdit: TAnnotationEdit);
begin
  if AEdit = nil then
  begin
    Exit;
  end; // if

  FRedo.Add(AEdit);
end; // PushRedo

function TAnnotationHistory.PopUndo: TAnnotationEdit;
begin
  Result := nil;
  if FUndo.Count = 0 then
  begin
    Exit;
  end; // if

  Result := FUndo.Last;
  FUndo.Extract(Result);
end; // PopUndo

function TAnnotationHistory.PopRedo: TAnnotationEdit;
begin
  Result := nil;
  if FRedo.Count = 0 then
  begin
    Exit;
  end; // if

  Result := FRedo.Last;
  FRedo.Extract(Result);
end; // PopRedo

procedure TAnnotationHistory.AddEdit(AEdit: TAnnotationEdit);
begin
  FRedo.Clear;
  PushUndo(AEdit);
end; // Record

procedure TScoreAnnotations.LoadFromJson(const AJson: string);
var
  root: TJSONValue;
  obj: TJSONObject;
  pagesObj: TJSONObject;
  pagePair: TJSONPair;
  pageIndex: Integer;
  pageObj: TJSONObject;
  strokesArr: TJSONArray;
  textsArr: TJSONArray;
  shapesArr: TJSONArray;
  strokeVal: TJSONValue;
  textVal: TJSONValue;
  shapeVal: TJSONValue;
  strokeObj: TJSONObject;
  textObj: TJSONObject;
  shapeObj: TJSONObject;
  pointsArr: TJSONArray;
  pointVal: TJSONValue;
  pointArr: TJSONArray;
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;
  page: TAnnotationPage;
  i, j: Integer;

begin
  Clear;
  if Trim(AJson) = '' then
  begin
    Exit;
  end; // if

  root := TJSONObject.ParseJSONValue(AJson);
  if root = nil then
  begin
    Exit;
  end; // if

  try
    if not (root is TJSONObject) then
    begin
      Exit;
    end; // if

    obj := TJSONObject(root);
    FVersion := obj.GetValue<Integer>('version', CAnnotationsVersion);
    pagesObj := obj.Values['pages'] as TJSONObject;
    if pagesObj = nil then
    begin
      Exit;
    end; // if

    for pagePair in pagesObj do
    begin
      if not TryStrToInt(pagePair.JsonString.Value, pageIndex) then
      begin
        Continue;
      end; // if
      if not (pagePair.JsonValue is TJSONObject) then
      begin
        Continue;
      end; // if

      pageObj := TJSONObject(pagePair.JsonValue);
      page := EnsurePage(pageIndex);
      strokesArr := pageObj.Values['strokes'] as TJSONArray;
      if strokesArr <> nil then
      begin
        for i := 0 to strokesArr.Count - 1 do
        begin
          strokeVal := strokesArr.Items[i];
          if not (strokeVal is TJSONObject) then
          begin
            Continue;
          end; // if

          strokeObj := TJSONObject(strokeVal);
          stroke := TAnnotationStroke.Create;
          stroke.Id := strokeObj.GetValue<string>('id', NewStrokeId);
          stroke.Color := HtmlToColor(strokeObj.GetValue<string>('color', '#C00000'));
          stroke.Width := strokeObj.GetValue<Single>('width', CDefaultStrokeWidth);
          pointsArr := strokeObj.Values['points'] as TJSONArray;
          if pointsArr <> nil then
          begin
            for j := 0 to pointsArr.Count - 1 do
            begin
              pointVal := pointsArr.Items[j];
              if pointVal is TJSONArray then
              begin
                pointArr := TJSONArray(pointVal);
                if pointArr.Count >= 2 then
                begin
                  stroke.AddPoint(pointArr.Items[0].AsType<Single>,
                    pointArr.Items[1].AsType<Single>);
                end; // if
              end; // if
            end; // for
          end; // if

          if stroke.Points.Count > 0 then
          begin
            page.Strokes.Add(stroke)
          end // if
          else
          begin
            stroke.Free;
          end; // else
        end; // for
      end; // if

      textsArr := pageObj.Values['texts'] as TJSONArray;
      if textsArr <> nil then
      begin
        for i := 0 to textsArr.Count - 1 do
        begin
          textVal := textsArr.Items[i];
          if not (textVal is TJSONObject) then
          begin
            Continue;
          end; // if

          textObj := TJSONObject(textVal);
          textItem := TAnnotationText.Create;
          textItem.Id := textObj.GetValue<string>('id', NewStrokeId);
          textItem.Text := textObj.GetValue<string>('text', '');
          textItem.Color := HtmlToColor(textObj.GetValue<string>('color', '#C00000'));
          textItem.Size := textObj.GetValue<Single>('size', 0.03);
          textItem.Bold := textObj.GetValue<Boolean>('bold', False);
          textItem.Italic := textObj.GetValue<Boolean>('italic', False);
          textItem.Underline := textObj.GetValue<Boolean>('underline', False);
          textItem.Strikeout := textObj.GetValue<Boolean>('strikeout', False);
          textItem.X := textObj.GetValue<Single>('x', 0);
          textItem.Y := textObj.GetValue<Single>('y', 0);
          if Trim(textItem.Text) <> '' then
          begin
            page.Texts.Add(textItem)
          end // if
          else
          begin
            textItem.Free;
          end; // else
        end; // for
      end; // if

      shapesArr := pageObj.Values['shapes'] as TJSONArray;
      if shapesArr <> nil then
      begin
        for i := 0 to shapesArr.Count - 1 do
        begin
          shapeVal := shapesArr.Items[i];
          if not (shapeVal is TJSONObject) then
          begin
            Continue;
          end; // if

          shapeObj := TJSONObject(shapeVal);
          shapeItem := TAnnotationShape.Create;
          shapeItem.Id := shapeObj.GetValue<string>('id', NewStrokeId);
          shapeItem.Color := HtmlToColor(
            shapeObj.GetValue<string>('color', '#C00000'));
          shapeItem.X1 := shapeObj.GetValue<Single>('x1', 0);
          shapeItem.Y1 := shapeObj.GetValue<Single>('y1', 0);
          shapeItem.X2 := shapeObj.GetValue<Single>('x2', 0);
          shapeItem.Y2 := shapeObj.GetValue<Single>('y2', 0);
          if (Abs(shapeItem.X2 - shapeItem.X1) > 0.0005) or
             (Abs(shapeItem.Y2 - shapeItem.Y1) > 0.0005) then
          begin
            page.Shapes.Add(shapeItem)
          end // if
          else
          begin
            shapeItem.Free;
          end; // else
        end; // for
      end; // if
    end; // for
  finally
    root.Free;
  end; // try

  FDirty := False;
end; // LoadFromJson

function TScoreAnnotations.SaveToJson: string;
var
  root: TJSONObject;
  pagesObj: TJSONObject;
  pageObj: TJSONObject;
  strokesArr: TJSONArray;
  textsArr: TJSONArray;
  shapesArr: TJSONArray;
  strokeObj: TJSONObject;
  textObj: TJSONObject;
  shapeObj: TJSONObject;
  pointsArr: TJSONArray;
  pointArr: TJSONArray;
  pageIndex: Integer;
  page: TAnnotationPage;
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;
  pt: TAnnotationPoint;
  i: Integer;

begin
  root := TJSONObject.Create;
  try
    root.AddPair('version', TJSONNumber.Create(FVersion));
    pagesObj := TJSONObject.Create;
    root.AddPair('pages', pagesObj);

    for pageIndex in FPages.Keys do
    begin
      page := FPages[pageIndex];
      if (page = nil) or
         ((page.Strokes.Count = 0) and (page.Texts.Count = 0) and
          (page.Shapes.Count = 0)) then
      begin
        Continue;
      end; // if

      pageObj := TJSONObject.Create;
      strokesArr := TJSONArray.Create;
      pageObj.AddPair('strokes', strokesArr);

      for stroke in page.Strokes do
      begin
        strokeObj := TJSONObject.Create;
        strokeObj.AddPair('id', stroke.Id);
        strokeObj.AddPair('color', ColorToHtml(stroke.Color));
        strokeObj.AddPair('width', TJSONNumber.Create(stroke.Width));
        pointsArr := TJSONArray.Create;
        for i := 0 to stroke.Points.Count - 1 do
        begin
          pt := stroke.Points[i];
          pointArr := TJSONArray.Create;
          pointArr.Add(pt.X);
          pointArr.Add(pt.Y);
          pointsArr.AddElement(pointArr);
        end; // for
        strokeObj.AddPair('points', pointsArr);
        strokesArr.AddElement(strokeObj);
      end; // for

      textsArr := TJSONArray.Create;
      pageObj.AddPair('texts', textsArr);
      for textItem in page.Texts do
      begin
        textObj := TJSONObject.Create;
        textObj.AddPair('id', textItem.Id);
        textObj.AddPair('text', textItem.Text);
        textObj.AddPair('color', ColorToHtml(textItem.Color));
        textObj.AddPair('size', TJSONNumber.Create(textItem.Size));
        textObj.AddPair('bold', TJSONBool.Create(textItem.Bold));
        textObj.AddPair('italic', TJSONBool.Create(textItem.Italic));
        textObj.AddPair('underline', TJSONBool.Create(textItem.Underline));
        textObj.AddPair('strikeout', TJSONBool.Create(textItem.Strikeout));
        textObj.AddPair('x', TJSONNumber.Create(textItem.X));
        textObj.AddPair('y', TJSONNumber.Create(textItem.Y));
        textsArr.AddElement(textObj);
      end; // for

      shapesArr := TJSONArray.Create;
      pageObj.AddPair('shapes', shapesArr);
      for shapeItem in page.Shapes do
      begin
        shapeObj := TJSONObject.Create;
        shapeObj.AddPair('id', shapeItem.Id);
        shapeObj.AddPair('kind', 'filledRect');
        shapeObj.AddPair('color', ColorToHtml(shapeItem.Color));
        shapeObj.AddPair('x1', TJSONNumber.Create(shapeItem.X1));
        shapeObj.AddPair('y1', TJSONNumber.Create(shapeItem.Y1));
        shapeObj.AddPair('x2', TJSONNumber.Create(shapeItem.X2));
        shapeObj.AddPair('y2', TJSONNumber.Create(shapeItem.Y2));
        shapesArr.AddElement(shapeObj);
      end; // for

      pagesObj.AddPair(IntToStr(pageIndex), pageObj);
    end; // for

    Result := root.ToJSON;
  finally
    root.Free;
  end; // try
end; // SaveToJson

//***************************************************************************
//
// OPERATION : Resolve a catalog score id from a full PDF path via hash or
//             relative path match.
//
// I/P       : AFullPdfPath : string - Absolute PDF path currently open.
//
// O/P       : Int64 - Score id, or -1 when not in the catalog.
//
//***************************************************************************
function FindScoreIdByPdfPath(const AFullPdfPath: string): Int64;
var
  pdfDir: string;
  fullBase: string;
  fullPath: string;
  relativePath: string;
  fileHash: string;

begin
  Result := -1;
  if (Trim(AFullPdfPath) = '') or (not TFile.Exists(AFullPdfPath)) then
  begin
    Exit;
  end; // if

  fullPath := TPath.GetFullPath(AFullPdfPath);
  fullPath := fullPath.Replace('/', TPath.DirectorySeparatorChar);
  fileHash := HashFile(fullPath);

  pdfDir := progConfig.ReadString('Files', 'PDF Dir', TPath.GetDocumentsPath);
  fullBase := TPath.GetFullPath(ExcludeTrailingPathDelimiter(pdfDir));
  fullBase := IncludeTrailingPathDelimiter(
    fullBase.Replace('/', TPath.DirectorySeparatorChar));

  relativePath := '';
  if fullPath.StartsWith(fullBase, True) then
  begin
    relativePath := fullPath.Substring(fullBase.Length);
  end; // if

  DataModule1.query.SQL.Text :=
    'SELECT id FROM scores WHERE (fileHash = :fileHash) ' +
    'OR (( :rel <> '''' ) AND (lower(path) = lower(:rel))) ' +
    'LIMIT 1';
  DataModule1.query.ParamByName('fileHash').AsString := fileHash;
  DataModule1.query.ParamByName('rel').AsString := relativePath;
  DataModule1.query.Open;
  try
    if not DataModule1.query.Eof then
    begin
      Result := DataModule1.query.FieldByName('id').AsLargeInt;
    end; // if
  finally
    DataModule1.query.Close;
  end; // try
end; // FindScoreIdByPdfPath

//***************************************************************************
//
// OPERATION : Load annotations JSON for a score into the model.
//
// I/P       : AScoreId : Int64 - Catalog score id.
//
//             AAnnotations : TScoreAnnotations - Destination model.
//
// O/P       : Boolean - True when a row was found (JSON may be empty).
//
//***************************************************************************
function LoadScoreAnnotations(AScoreId: Int64;
  AAnnotations: TScoreAnnotations): Boolean;
var
  json: string;

begin
  Result := False;
  if (AAnnotations = nil) or (AScoreId < 0) then
  begin
    Exit;
  end; // if

  AAnnotations.Clear;
  DataModule1.query.SQL.Text :=
    'SELECT annotations FROM scores WHERE id = :id';
  DataModule1.query.ParamByName('id').AsLargeInt := AScoreId;
  DataModule1.query.Open;
  try
    if not DataModule1.query.Eof then
    begin
      Result := True;
      json := DataModule1.query.FieldByName('annotations').AsString;
      AAnnotations.LoadFromJson(json);
    end; // if
  finally
    DataModule1.query.Close;
  end; // try
end; // LoadScoreAnnotations

//***************************************************************************
//
// OPERATION : Persist the annotations model JSON for a score.
//
// I/P       : AScoreId : Int64 - Catalog score id.
//
//             AAnnotations : TScoreAnnotations - Source model.
//
// O/P       : None
//
//***************************************************************************
procedure SaveScoreAnnotations(AScoreId: Int64;
  AAnnotations: TScoreAnnotations);
begin
  if (AAnnotations = nil) or (AScoreId < 0) then
  begin
    Exit;
  end; // if

  DataModule1.query.SQL.Text :=
    'UPDATE scores SET annotations = :annotations WHERE id = :id';
  DataModule1.query.ParamByName('annotations').AsString :=
    AAnnotations.SaveToJson;
  DataModule1.query.ParamByName('id').AsLargeInt := AScoreId;
  DataModule1.query.ExecSQL;
  AAnnotations.Dirty := False;
end; // SaveScoreAnnotations

end. // Score.Annotations
