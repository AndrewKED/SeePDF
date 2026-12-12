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
    property Id: string read FId write FId;
    property Color: TAlphaColor read FColor write FColor;
    property Width: Single read FWidth write FWidth;
    property Points: TList<TAnnotationPoint> read FPoints;
  end;

  TAnnotationPage = class
  private
    FStrokes: TObjectList<TAnnotationStroke>;
  public
    constructor Create;
    destructor Destroy; override;
    property Strokes: TObjectList<TAnnotationStroke> read FStrokes;
  end;

  TScoreAnnotations = class
  private
    FVersion: Integer;
    FPages: TObjectDictionary<Integer, TAnnotationPage>;
    FDirty: Boolean;
    function GetPage(APageIndex: Integer; ACreate: Boolean): TAnnotationPage;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure LoadFromJson(const AJson: string);
    function SaveToJson: string;
    function PageStrokeCount(APageIndex: Integer): Integer;
    function EnsurePage(APageIndex: Integer): TAnnotationPage;
    function FindStrokeNear(APageIndex: Integer; const AX, AY,
      AHitRadius: Single): TAnnotationStroke;
    procedure DeleteStroke(APageIndex: Integer; AStroke: TAnnotationStroke);
    procedure ClearPage(APageIndex: Integer);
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
  System.JSON,
  System.IOUtils,
  System.StrUtils,
  System.Hash,
  System.Math,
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
  Result := Format('#%.2x%.2x%.2x', [rec.R, rec.G, rec.B]);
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
  r, g, b: Integer;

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

  if Length(s) <> 6 then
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

  Result := TAlphaColorF.Create(r / 255, g / 255, b / 255, 1).ToAlphaColor;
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

constructor TAnnotationPage.Create;
begin
  inherited Create;
  FStrokes := TObjectList<TAnnotationStroke>.Create(True);
end; // Create

destructor TAnnotationPage.Destroy;
begin
  FreeAndNil(FStrokes);
  inherited;
end; // Destroy

constructor TScoreAnnotations.Create;
begin
  inherited Create;
  FVersion := CAnnotationsVersion;
  FPages := TObjectDictionary<Integer, TAnnotationPage>.Create([doOwnsValues]);
  FDirty := False;
end; // Create

destructor TScoreAnnotations.Destroy;
begin
  FreeAndNil(FPages);
  inherited;
end; // Destroy

procedure TScoreAnnotations.Clear;
begin
  FPages.Clear;
  FVersion := CAnnotationsVersion;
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

begin
  page := GetPage(APageIndex, False);
  if (page = nil) or (AStroke = nil) then
  begin
    Exit;
  end; // if

  page.Strokes.Remove(AStroke);
  FDirty := True;
end; // DeleteStroke

procedure TScoreAnnotations.ClearPage(APageIndex: Integer);
var
  page: TAnnotationPage;

begin
  page := GetPage(APageIndex, False);
  if page = nil then
  begin
    Exit;
  end; // if

  page.Strokes.Clear;
  FDirty := True;
end; // ClearPage

procedure TScoreAnnotations.LoadFromJson(const AJson: string);
var
  root: TJSONValue;
  obj: TJSONObject;
  pagesObj: TJSONObject;
  pagePair: TJSONPair;
  pageIndex: Integer;
  pageObj: TJSONObject;
  strokesArr: TJSONArray;
  strokeVal: TJSONValue;
  strokeObj: TJSONObject;
  pointsArr: TJSONArray;
  pointVal: TJSONValue;
  pointArr: TJSONArray;
  stroke: TAnnotationStroke;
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
      if strokesArr = nil then
      begin
        Continue;
      end; // if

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
  strokeObj: TJSONObject;
  pointsArr: TJSONArray;
  pointArr: TJSONArray;
  pageIndex: Integer;
  page: TAnnotationPage;
  stroke: TAnnotationStroke;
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
      if (page = nil) or (page.Strokes.Count = 0) then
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
