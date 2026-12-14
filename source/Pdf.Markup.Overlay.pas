{*******************************************************************************
  Unit: Pdf.Markup.Overlay

  Transparent FMX overlay that paints score markup strokes above TPdfViewer.
  Coordinates are normalized page space (0..1). When CaptureEnabled is True,
  the overlay accepts pen and eraser input.
*******************************************************************************}
unit Pdf.Markup.Overlay;

interface

uses
  System.Types,
  System.Classes,
  System.UITypes,
  FMX.Types,
  FMX.Controls,
  FMX.Graphics,
  DX.Pdf.Viewer.FMX,
  DX.Pdf.Document,
  Score.Annotations;

type
  TPdfMarkupTool = (pmtNone, pmtPen, pmtErase, pmtText, pmtMove, pmtShape);

  TPdfMarkupTextPlaceEvent = procedure(Sender: TObject;
    const APagePt: TAnnotationPoint; APageHeightPx: Single) of object;

  TMarkupSelectionKind = (mskNone, mskStroke, mskText, mskShape);

  TPdfMarkupOverlay = class(TControl)
  private
    FViewer: TPdfViewer;
    FAnnotations: TScoreAnnotations;
    FPageIndex: Integer;
    FTool: TPdfMarkupTool;
    FCaptureEnabled: Boolean;
    FDrawing: Boolean;
    FCurrentStroke: TAnnotationStroke;
    FPenColor: TAlphaColor;
    FPenWidth: Single;
    FLastPoint: TAnnotationPoint;
    FMinPointDist: Single;
    FEraseHitRadius: Single;
    FOnTextPlace: TPdfMarkupTextPlaceEvent;
    FSelKind: TMarkupSelectionKind;
    FSelId: string;
    FMoving: Boolean;
    FMoveStart: TAnnotationPoint;
    FDragDX: Single;
    FDragDY: Single;
    FShaping: Boolean;
    FShapeStart: TAnnotationPoint;
    FShapeEnd: TAnnotationPoint;
    procedure SetViewer(const AValue: TPdfViewer);
    procedure SetAnnotations(const AValue: TScoreAnnotations);
    procedure SetPageIndex(const AValue: Integer);
    procedure SetTool(const AValue: TPdfMarkupTool);
    procedure SetCaptureEnabled(const AValue: Boolean);
    procedure BeginPenStroke(const APagePt: TAnnotationPoint);
    procedure ContinuePenStroke(const APagePt: TAnnotationPoint);
    procedure EndPenStroke;
    procedure EraseAt(const APagePt: TAnnotationPoint);
    procedure CapturePointer;
    procedure ReleasePointer;
    procedure ClearSelection;
    procedure CancelMoveDrag;
    function ResolveSelection(out AStroke: TAnnotationStroke;
      out AText: TAnnotationText; out AShape: TAnnotationShape): Boolean;
    function PageBoundsToScreen(const APageBounds, APageRect: TRectF): TRectF;
    function ExpandGrabRect(const AScreenBounds: TRectF): TRectF;
    function SelectionGrabRect(const APageRect: TRectF;
      out ARect: TRectF): Boolean;
    function HitTestSelect(const AScreenPt: TPointF; const APageRect: TRectF;
      out AKind: TMarkupSelectionKind; out AId: string): Boolean;
    procedure BeginMoveDrag(const APagePt: TAnnotationPoint);
    procedure UpdateMoveDrag(const APagePt: TAnnotationPoint;
      const APageRect: TRectF);
    procedure EndMoveDrag;
    procedure HandleMoveMouseDown(const APagePt: TAnnotationPoint;
      const AScreenPt: TPointF; const APageRect: TRectF);
    procedure ClampDragDelta(const APageBounds: TRectF; var ADX, ADY: Single);
    procedure BeginShapeRect(const APagePt: TAnnotationPoint);
    procedure UpdateShapeRect(const APagePt: TAnnotationPoint);
    procedure EndShapeRect;
    procedure CancelShapeRect;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState;
      X, Y: Single); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState;
      X, Y: Single); override;
    procedure KeyDown(var Key: Word; var KeyChar: System.WideChar;
      Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    function GetPageDisplayRect(out ARect: TRectF): Boolean;
    function PageToScreen(const APagePt: TAnnotationPoint;
      const APageRect: TRectF): TPointF; overload;
    function PageToScreen(const AX, AY: Single;
      const APageRect: TRectF): TPointF; overload;
    function ScreenToPage(const AScreenPt: TPointF;
      const APageRect: TRectF): TAnnotationPoint;
    procedure Refresh;
    property Viewer: TPdfViewer read FViewer write SetViewer;
    property Annotations: TScoreAnnotations read FAnnotations write SetAnnotations;
    property PageIndex: Integer read FPageIndex write SetPageIndex;
    property Tool: TPdfMarkupTool read FTool write SetTool;
    property CaptureEnabled: Boolean read FCaptureEnabled write SetCaptureEnabled;
    property PenColor: TAlphaColor read FPenColor write FPenColor;
    property PenWidth: Single read FPenWidth write FPenWidth;
    property OnTextPlace: TPdfMarkupTextPlaceEvent read FOnTextPlace write FOnTextPlace;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

const
  CDefaultPenWidth = 0.004;
  CDefaultMinPointDist = 0.0025;
  CDefaultEraseHitRadius = 0.02;
  CMinGrabPx = 40.0;
  CMoveCommitEpsilon = 0.0005;
  CMinShapeSize = 0.005;

//***************************************************************************
//
// OPERATION : Create a transparent markup overlay with hit-testing off.
//
// I/P       : AOwner : TComponent - Owning component.
//
// O/P       : None
//
//***************************************************************************
constructor TPdfMarkupOverlay.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FPageIndex := -1;
  FAnnotations := nil;
  FViewer := nil;
  FTool := pmtNone;
  FCaptureEnabled := False;
  FDrawing := False;
  FCurrentStroke := nil;
  FPenColor := TAlphaColors.Red;
  FPenWidth := CDefaultPenWidth;
  FMinPointDist := CDefaultMinPointDist;
  FEraseHitRadius := CDefaultEraseHitRadius;
  FSelKind := mskNone;
  FSelId := '';
  FMoving := False;
  FDragDX := 0;
  FDragDY := 0;
  FShaping := False;
  HitTest := False;
  Stored := False;
  CanFocus := True;
end; // Create

//***************************************************************************
//
// OPERATION : Attach the PDF viewer used for page size and layout.
//
// I/P       : AValue : TPdfViewer - Viewer that renders the score page.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.SetViewer(const AValue: TPdfViewer);
begin
  if FViewer = AValue then
  begin
    Exit;
  end; // if

  FViewer := AValue;
  Refresh;
end; // SetViewer

//***************************************************************************
//
// OPERATION : Attach the annotations model whose strokes are painted.
//
// I/P       : AValue : TScoreAnnotations - Stroke model (not owned).
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.SetAnnotations(const AValue: TScoreAnnotations);
begin
  if FAnnotations = AValue then
  begin
    Exit;
  end; // if

  FAnnotations := AValue;
  Refresh;
end; // SetAnnotations

//***************************************************************************
//
// OPERATION : Select which page's strokes are drawn.
//
// I/P       : AValue : Integer - Zero-based page index.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.SetPageIndex(const AValue: Integer);
begin
  if FPageIndex = AValue then
  begin
    Exit;
  end; // if

  if FDrawing then
  begin
    EndPenStroke;
  end; // if
  CancelMoveDrag;
  CancelShapeRect;
  ClearSelection;

  FPageIndex := AValue;
  Refresh;
end; // SetPageIndex

//***************************************************************************
//
// OPERATION : Select the active markup tool (pen, eraser, or none).
//
// I/P       : AValue : TPdfMarkupTool - Tool mode.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.SetTool(const AValue: TPdfMarkupTool);
begin
  if FTool = AValue then
  begin
    Exit;
  end; // if

  if FDrawing then
  begin
    EndPenStroke;
  end; // if
  CancelMoveDrag;
  CancelShapeRect;
  if AValue <> pmtMove then
  begin
    ClearSelection;
  end; // if

  FTool := AValue;
  Refresh;
end; // SetTool

//***************************************************************************
//
// OPERATION : Enable or disable pointer capture for markup tools.
//
// I/P       : AValue : Boolean - True while markup mode is active.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.SetCaptureEnabled(const AValue: Boolean);
begin
  if FCaptureEnabled = AValue then
  begin
    Exit;
  end; // if

  if FDrawing then
  begin
    EndPenStroke;
  end; // if

  FCaptureEnabled := AValue;
  HitTest := AValue;
  if not AValue then
  begin
    CancelMoveDrag;
    CancelShapeRect;
    ClearSelection;
    ReleasePointer;
  end; // if
end; // SetCaptureEnabled

//***************************************************************************
//
// OPERATION : Force a redraw of the overlay.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.Refresh;
begin
  if not (csDestroying in ComponentState) then
  begin
    Repaint;
  end; // if
end; // Refresh

//***************************************************************************
//
// OPERATION : Repaint when the overlay is resized with the viewer.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.Resize;
begin
  inherited;
  Refresh;
end; // Resize

//***************************************************************************
//
// OPERATION : Capture the pointer so drag continues outside the control.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.CapturePointer;
begin
  if (Root <> nil) then
  begin
    Root.Captured := Self;
  end; // if
end; // CapturePointer

//***************************************************************************
//
// OPERATION : Release pointer capture when drawing ends.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.ReleasePointer;
begin
  if (Root <> nil) and (Root.Captured <> nil) and
     (Root.Captured.GetObject = Self) then
  begin
    Root.Captured := nil;
  end; // if
end; // ReleasePointer

//***************************************************************************
//
// OPERATION : Compute the letterboxed page image rectangle in overlay /
//             viewer client coordinates, matching TPdfViewer layout.
//
// I/P       : None
//
// O/P       : ARect : TRectF - Destination page rectangle when Result is True.
//
//             Boolean - True when a page is loaded and the rect is valid.
//
//***************************************************************************
function TPdfMarkupOverlay.GetPageDisplayRect(out ARect: TRectF): Boolean;
var
  page: TPdfPage;
  pageW: Double;
  pageH: Double;
  aspect: Double;
  ctrlW: Single;
  ctrlH: Single;
  logicalW: Single;
  logicalH: Single;
  imgLeft: Single;
  imgTop: Single;
  imgW: Single;
  imgH: Single;

begin
  Result := False;
  ARect := TRectF.Empty;

  if (FViewer = nil) or (not FViewer.IsDocumentLoaded) then
  begin
    Exit;
  end; // if

  if (FPageIndex < 0) or (FViewer.Document = nil) or
     (FPageIndex >= FViewer.PageCount) then
  begin
    Exit;
  end; // if

  ctrlW := FViewer.Width;
  ctrlH := FViewer.Height;
  if (ctrlW <= 0) or (ctrlH <= 0) then
  begin
    Exit;
  end; // if

  page := FViewer.Document.Pages[FPageIndex];
  if page = nil then
  begin
    Exit;
  end; // if

  pageW := page.Width;
  pageH := page.Height;
  if (pageW <= 0) or (pageH <= 0) then
  begin
    Exit;
  end; // if

  aspect := pageW / pageH;
  if ctrlW / ctrlH > aspect then
  begin
    logicalH := ctrlH;
    logicalW := logicalH * aspect;
  end // if
  else
  begin
    logicalW := ctrlW;
    logicalH := logicalW / aspect;
  end; // else

  // FImage uses Align Client with Margins (10, 0, 10, 0).
  imgLeft := 10;
  imgTop := 0;
  imgW := Max(0, ctrlW - 20);
  imgH := ctrlH;

  ARect := RectF(
    imgLeft + (imgW - logicalW) / 2,
    imgTop + (imgH - logicalH) / 2,
    imgLeft + (imgW - logicalW) / 2 + logicalW,
    imgTop + (imgH - logicalH) / 2 + logicalH);
  Result := (ARect.Width > 0) and (ARect.Height > 0);
end; // GetPageDisplayRect

//***************************************************************************
//
// OPERATION : Map a normalized page point into overlay/viewer coordinates.
//
// I/P       : APagePt : TAnnotationPoint - Normalized (0..1) page point.
//
//             APageRect : TRectF - Current page display rectangle.
//
// O/P       : TPointF - Point in overlay client space.
//
//***************************************************************************
function TPdfMarkupOverlay.PageToScreen(const APagePt: TAnnotationPoint;
  const APageRect: TRectF): TPointF;
begin
  Result := PageToScreen(APagePt.X, APagePt.Y, APageRect);
end; // PageToScreen

//***************************************************************************
//
// OPERATION : Map normalized page X/Y into overlay/viewer coordinates.
//
// I/P       : AX, AY : Single - Normalized page coordinates.
//
//             APageRect : TRectF - Current page display rectangle.
//
// O/P       : TPointF - Point in overlay client space.
//
//***************************************************************************
function TPdfMarkupOverlay.PageToScreen(const AX, AY: Single;
  const APageRect: TRectF): TPointF;
begin
  Result := TPointF.Create(
    APageRect.Left + AX * APageRect.Width,
    APageRect.Top + AY * APageRect.Height);
end; // PageToScreen

//***************************************************************************
//
// OPERATION : Map an overlay/viewer point into normalized page space.
//
// I/P       : AScreenPt : TPointF - Point in overlay client space.
//
//             APageRect : TRectF - Current page display rectangle.
//
// O/P       : TAnnotationPoint - Normalized (0..1) page point.
//
//***************************************************************************
function TPdfMarkupOverlay.ScreenToPage(const AScreenPt: TPointF;
  const APageRect: TRectF): TAnnotationPoint;
begin
  if APageRect.Width <= 0 then
  begin
    Result.X := 0
  end // if
  else
  begin
    Result.X := (AScreenPt.X - APageRect.Left) / APageRect.Width;
  end; // else

  if APageRect.Height <= 0 then
  begin
    Result.Y := 0
  end // if
  else
  begin
    Result.Y := (AScreenPt.Y - APageRect.Top) / APageRect.Height;
  end; // else
end; // ScreenToPage

//***************************************************************************
//
// OPERATION : Start a new freehand stroke at the given page point.
//
// I/P       : APagePt : TAnnotationPoint - First point in page space.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.BeginPenStroke(const APagePt: TAnnotationPoint);
var
  page: TAnnotationPage;

begin
  if (FAnnotations = nil) or (FPageIndex < 0) then
  begin
    Exit;
  end; // if

  page := FAnnotations.EnsurePage(FPageIndex);
  FCurrentStroke := TAnnotationStroke.Create;
  FCurrentStroke.Color := FPenColor;
  FCurrentStroke.Width := FPenWidth;
  FCurrentStroke.AddPoint(APagePt.X, APagePt.Y);
  page.Strokes.Add(FCurrentStroke);
  FLastPoint := APagePt;
  FDrawing := True;
  FAnnotations.Dirty := True;
  CapturePointer;
  Refresh;
end; // BeginPenStroke

//***************************************************************************
//
// OPERATION : Append a thinned point to the stroke in progress.
//
// I/P       : APagePt : TAnnotationPoint - Next page-space point.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.ContinuePenStroke(const APagePt: TAnnotationPoint);
begin
  if (not FDrawing) or (FCurrentStroke = nil) then
  begin
    Exit;
  end; // if

  if Hypot(APagePt.X - FLastPoint.X, APagePt.Y - FLastPoint.Y) < FMinPointDist then
  begin
    Exit;
  end; // if

  FCurrentStroke.AddPoint(APagePt.X, APagePt.Y);
  FLastPoint := APagePt;
  FAnnotations.Dirty := True;
  Refresh;
end; // ContinuePenStroke

//***************************************************************************
//
// OPERATION : Finish the current stroke, dropping it if too short.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.EndPenStroke;
var
  page: TAnnotationPage;

begin
  if not FDrawing then
  begin
    ReleasePointer;
    Exit;
  end; // if

  FDrawing := False;
  ReleasePointer;

  if (FCurrentStroke <> nil) and (FAnnotations <> nil) then
  begin
    if FCurrentStroke.Points.Count < 2 then
    begin
      if FAnnotations.Pages.TryGetValue(FPageIndex, page) then
      begin
        page.Strokes.Remove(FCurrentStroke);
      end // if
      else
      begin
        FreeAndNil(FCurrentStroke);
      end; // else
    end // if
    else
    begin
      FAnnotations.Dirty := True;
      FAnnotations.RecordStrokeAdded(FPageIndex, FCurrentStroke);
    end; // else
  end; // if

  FCurrentStroke := nil;
  Refresh;
end; // EndPenStroke

//***************************************************************************
//
// OPERATION : Delete the nearest stroke under the pointer.
//
// I/P       : APagePt : TAnnotationPoint - Hit point in page space.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.EraseAt(const APagePt: TAnnotationPoint);
var
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;

begin
  if FAnnotations = nil then
  begin
    Exit;
  end; // if

  stroke := FAnnotations.FindStrokeNear(FPageIndex, APagePt.X, APagePt.Y,
    FEraseHitRadius);
  if stroke <> nil then
  begin
    FAnnotations.DeleteStroke(FPageIndex, stroke);
    Refresh;
    Exit;
  end; // if

  textItem := FAnnotations.FindTextNear(FPageIndex, APagePt.X, APagePt.Y,
    FEraseHitRadius);
  if textItem <> nil then
  begin
    FAnnotations.DeleteText(FPageIndex, textItem);
    Refresh;
    Exit;
  end; // if

  shapeItem := FAnnotations.FindShapeNear(FPageIndex, APagePt.X, APagePt.Y,
    FEraseHitRadius);
  if shapeItem <> nil then
  begin
    FAnnotations.DeleteShape(FPageIndex, shapeItem);
    Refresh;
  end; // if
end; // EraseAt

//***************************************************************************
//
// OPERATION : Begin pen drawing or erase a stroke under the pointer.
//
// I/P       : Button, Shift, X, Y - Standard FMX mouse-down arguments.
//
// O/P       : None
//

//***************************************************************************
//
// OPERATION : Clear the current move-tool selection.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.ClearSelection;
begin
  if (FSelKind = mskNone) and (FSelId = '') then
  begin
    Exit;
  end; // if

  FSelKind := mskNone;
  FSelId := '';
  FDragDX := 0;
  FDragDY := 0;
  Refresh;
end; // ClearSelection

//***************************************************************************
//
// OPERATION : Abort an in-progress drag without committing a move.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.CancelMoveDrag;
begin
  if not FMoving then
  begin
    Exit;
  end; // if

  FMoving := False;
  FDragDX := 0;
  FDragDY := 0;
  ReleasePointer;
  Refresh;
end; // CancelMoveDrag

//***************************************************************************
//
// OPERATION : Resolve the selected annotation pointers for the current page.
//
// I/P       : None
//
// O/P       : AStroke / AText - Selected objects when found.
//
//             Boolean - True when a live selected object exists.
//
//***************************************************************************
function TPdfMarkupOverlay.ResolveSelection(out AStroke: TAnnotationStroke;
  out AText: TAnnotationText; out AShape: TAnnotationShape): Boolean;
begin
  AStroke := nil;
  AText := nil;
  AShape := nil;
  Result := False;
  if (FAnnotations = nil) or (FSelKind = mskNone) or (FSelId = '') then
  begin
    Exit;
  end; // if

  case FSelKind of
    mskStroke:
      begin
        AStroke := FAnnotations.FindStrokeById(FPageIndex, FSelId);
        Result := AStroke <> nil;
      end; // mskStroke
    mskText:
      begin
        AText := FAnnotations.FindTextById(FPageIndex, FSelId);
        Result := AText <> nil;
      end; // mskText
    mskShape:
      begin
        AShape := FAnnotations.FindShapeById(FPageIndex, FSelId);
        Result := AShape <> nil;
      end; // mskShape
  else
    begin
      Result := False;
    end; // else
  end; // case

  if not Result then
  begin
    FSelKind := mskNone;
    FSelId := '';
  end; // if
end; // ResolveSelection

//***************************************************************************
//
// OPERATION : Map a page-space bounds rect into overlay screen coordinates.
//
// I/P       : APageBounds : TRectF - Normalised page bounds.
//
//             APageRect : TRectF - Current page display rectangle.
//
// O/P       : TRectF - Screen-space bounds.
//
//***************************************************************************
function TPdfMarkupOverlay.PageBoundsToScreen(const APageBounds,
  APageRect: TRectF): TRectF;
var
  tl: TPointF;
  br: TPointF;

begin
  tl := PageToScreen(APageBounds.Left, APageBounds.Top, APageRect);
  br := PageToScreen(APageBounds.Right, APageBounds.Bottom, APageRect);
  Result := RectF(tl.X, tl.Y, br.X, br.Y);
end; // PageBoundsToScreen

//***************************************************************************
//
// OPERATION : Expand a screen rect to at least the minimum touch grab size.
//
// I/P       : AScreenBounds : TRectF - Tight screen bounds of an object.
//
// O/P       : TRectF - Possibly expanded grab rectangle.
//
//***************************************************************************
function TPdfMarkupOverlay.ExpandGrabRect(const AScreenBounds: TRectF): TRectF;
var
  cx: Single;
  cy: Single;
  halfW: Single;
  halfH: Single;

begin
  Result := AScreenBounds;
  if Result.Width < CMinGrabPx then
  begin
    cx := (Result.Left + Result.Right) * 0.5;
    halfW := CMinGrabPx * 0.5;
    Result.Left := cx - halfW;
    Result.Right := cx + halfW;
  end; // if
  if Result.Height < CMinGrabPx then
  begin
    cy := (Result.Top + Result.Bottom) * 0.5;
    halfH := CMinGrabPx * 0.5;
    Result.Top := cy - halfH;
    Result.Bottom := cy + halfH;
  end; // if
end; // ExpandGrabRect

//***************************************************************************
//
// OPERATION : Build the (possibly oversized) grab rectangle for the selection.
//
// I/P       : APageRect : TRectF - Current page display rectangle.
//
// O/P       : ARect : TRectF - Screen-space grab rectangle.
//
//             Boolean - True when a selection exists.
//
//***************************************************************************
function TPdfMarkupOverlay.SelectionGrabRect(const APageRect: TRectF;
  out ARect: TRectF): Boolean;
var
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;
  pageBounds: TRectF;

begin
  Result := False;
  ARect := TRectF.Empty;
  if not ResolveSelection(stroke, textItem, shapeItem) then
  begin
    Exit;
  end; // if

  if stroke <> nil then
  begin
    pageBounds := stroke.Bounds;
  end // if
  else if textItem <> nil then
  begin
    pageBounds := textItem.Bounds;
  end // else if
  else
  begin
    pageBounds := shapeItem.Bounds;
  end; // else

  pageBounds.Offset(FDragDX, FDragDY);
  ARect := ExpandGrabRect(PageBoundsToScreen(pageBounds, APageRect));
  Result := True;
end; // SelectionGrabRect

//***************************************************************************
//
// OPERATION : Clamp a drag delta so object bounds remain inside the page.
//
// I/P       : APageBounds : TRectF - Object bounds before the drag.
//
//             ADX, ADY : Single - Proposed page-space deltas (updated).
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.ClampDragDelta(const APageBounds: TRectF;
  var ADX, ADY: Single);
begin
  if APageBounds.Left + ADX < 0 then
  begin
    ADX := -APageBounds.Left;
  end; // if
  if APageBounds.Right + ADX > 1 then
  begin
    ADX := 1 - APageBounds.Right;
  end; // if
  if APageBounds.Top + ADY < 0 then
  begin
    ADY := -APageBounds.Top;
  end; // if
  if APageBounds.Bottom + ADY > 1 then
  begin
    ADY := 1 - APageBounds.Bottom;
  end; // if
end; // ClampDragDelta

//***************************************************************************
//
// OPERATION : Hit-test annotations for move selection, preferring topmost.
//
// I/P       : AScreenPt : TPointF - Pointer position in overlay coordinates.
//
//             APageRect : TRectF - Current page display rectangle.
//
// O/P       : AKind / AId - Selected entity when Result is True.
//
//             Boolean - True when an object grab rect contains the point.
//
//***************************************************************************
function TPdfMarkupOverlay.HitTestSelect(const AScreenPt: TPointF;
  const APageRect: TRectF; out AKind: TMarkupSelectionKind;
  out AId: string): Boolean;
var
  page: TAnnotationPage;
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;
  grab: TRectF;
  i: Integer;

begin
  Result := False;
  AKind := mskNone;
  AId := '';
  if (FAnnotations = nil) or
     (not FAnnotations.Pages.TryGetValue(FPageIndex, page)) or
     (page = nil) then
  begin
    Exit;
  end; // if

  for i := page.Texts.Count - 1 downto 0 do
  begin
    textItem := page.Texts[i];
    grab := ExpandGrabRect(PageBoundsToScreen(textItem.Bounds, APageRect));
    if grab.Contains(AScreenPt) then
    begin
      AKind := mskText;
      AId := textItem.Id;
      Result := True;
      Exit;
    end; // if
  end; // for

  for i := page.Strokes.Count - 1 downto 0 do
  begin
    stroke := page.Strokes[i];
    grab := ExpandGrabRect(PageBoundsToScreen(stroke.Bounds, APageRect));
    if grab.Contains(AScreenPt) then
    begin
      AKind := mskStroke;
      AId := stroke.Id;
      Result := True;
      Exit;
    end; // if
  end; // for

  for i := page.Shapes.Count - 1 downto 0 do
  begin
    shapeItem := page.Shapes[i];
    grab := ExpandGrabRect(PageBoundsToScreen(shapeItem.Bounds, APageRect));
    if grab.Contains(AScreenPt) then
    begin
      AKind := mskShape;
      AId := shapeItem.Id;
      Result := True;
      Exit;
    end; // if
  end; // for
end; // HitTestSelect

//***************************************************************************
//
// OPERATION : Start dragging the current selection from a page point.
//
// I/P       : APagePt : TAnnotationPoint - Pointer position in page space.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.BeginMoveDrag(const APagePt: TAnnotationPoint);
begin
  FMoving := True;
  FMoveStart := APagePt;
  FDragDX := 0;
  FDragDY := 0;
  CapturePointer;
  SetFocus;
end; // BeginMoveDrag

//***************************************************************************
//
// OPERATION : Update the live drag offset for the selected object.
//
// I/P       : APagePt : TAnnotationPoint - Current pointer page position.
//
//             APageRect : TRectF - Current page display rectangle.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.UpdateMoveDrag(const APagePt: TAnnotationPoint;
  const APageRect: TRectF);
var
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;
  bounds: TRectF;
  dx: Single;
  dy: Single;

begin
  if (not FMoving) or (not ResolveSelection(stroke, textItem, shapeItem)) then
  begin
    Exit;
  end; // if

  dx := APagePt.X - FMoveStart.X;
  dy := APagePt.Y - FMoveStart.Y;
  if stroke <> nil then
  begin
    bounds := stroke.Bounds;
  end // if
  else if textItem <> nil then
  begin
    bounds := textItem.Bounds;
  end // else if
  else
  begin
    bounds := shapeItem.Bounds;
  end; // else
  ClampDragDelta(bounds, dx, dy);
  FDragDX := dx;
  FDragDY := dy;
  Refresh;
end; // UpdateMoveDrag

//***************************************************************************
//
// OPERATION : Commit the drag as a single undoable move, or cancel if tiny.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.EndMoveDrag;
var
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;
  dx: Single;
  dy: Single;

begin
  if not FMoving then
  begin
    Exit;
  end; // if

  dx := FDragDX;
  dy := FDragDY;
  FMoving := False;
  FDragDX := 0;
  FDragDY := 0;
  ReleasePointer;

  if (Abs(dx) < CMoveCommitEpsilon) and (Abs(dy) < CMoveCommitEpsilon) then
  begin
    Refresh;
    Exit;
  end; // if

  if (FAnnotations = nil) or
     (not ResolveSelection(stroke, textItem, shapeItem)) then
  begin
    Refresh;
    Exit;
  end; // if

  if stroke <> nil then
  begin
    FAnnotations.MoveStroke(FPageIndex, stroke, dx, dy);
  end // if
  else if textItem <> nil then
  begin
    FAnnotations.MoveText(FPageIndex, textItem, dx, dy);
  end // else if
  else
  begin
    FAnnotations.MoveShape(FPageIndex, shapeItem, dx, dy);
  end; // else
  Refresh;
end; // EndMoveDrag

//***************************************************************************
//
// OPERATION : Select or begin dragging under the move tool.
//
// I/P       : APagePt : TAnnotationPoint - Pointer in page space.
//
//             AScreenPt : TPointF - Pointer in overlay coordinates.
//
//             APageRect : TRectF - Current page display rectangle.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.HandleMoveMouseDown(const APagePt: TAnnotationPoint;
  const AScreenPt: TPointF; const APageRect: TRectF);
var
  grab: TRectF;
  kind: TMarkupSelectionKind;
  id: string;

begin
  SetFocus;

  if SelectionGrabRect(APageRect, grab) and grab.Contains(AScreenPt) then
  begin
    BeginMoveDrag(APagePt);
    Exit;
  end; // if

  if HitTestSelect(AScreenPt, APageRect, kind, id) then
  begin
    FSelKind := kind;
    FSelId := id;
    FDragDX := 0;
    FDragDY := 0;
    Refresh;
  end // if
  else
  begin
    ClearSelection;
  end; // else

end; // HandleMoveMouseDown

//***************************************************************************
//
// OPERATION : Begin rubber-band rectangle creation at a page point.
//
// I/P       : APagePt : TAnnotationPoint - First corner in page space.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.BeginShapeRect(const APagePt: TAnnotationPoint);
begin
  FShaping := True;
  FShapeStart := APagePt;
  FShapeEnd := APagePt;
  CapturePointer;
  Refresh;
end; // BeginShapeRect

//***************************************************************************
//
// OPERATION : Update the opposite corner of the rubber-band rectangle.
//
// I/P       : APagePt : TAnnotationPoint - Current pointer page position.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.UpdateShapeRect(const APagePt: TAnnotationPoint);
begin
  if not FShaping then
  begin
    Exit;
  end; // if

  FShapeEnd := APagePt;
  Refresh;
end; // UpdateShapeRect

//***************************************************************************
//
// OPERATION : Abort an in-progress shape rubber-band without committing.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.CancelShapeRect;
begin
  if not FShaping then
  begin
    Exit;
  end; // if

  FShaping := False;
  ReleasePointer;
  Refresh;
end; // CancelShapeRect

//***************************************************************************
//
// OPERATION : Commit the rubber-band as a filled rectangle annotation.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.EndShapeRect;
var
  shapeItem: TAnnotationShape;
  bounds: TRectF;

begin
  if not FShaping then
  begin
    Exit;
  end; // if

  FShaping := False;
  ReleasePointer;

  bounds := RectF(
    Min(FShapeStart.X, FShapeEnd.X),
    Min(FShapeStart.Y, FShapeEnd.Y),
    Max(FShapeStart.X, FShapeEnd.X),
    Max(FShapeStart.Y, FShapeEnd.Y));
  if (bounds.Width < CMinShapeSize) or (bounds.Height < CMinShapeSize) then
  begin
    Refresh;
    Exit;
  end; // if

  if FAnnotations = nil then
  begin
    Refresh;
    Exit;
  end; // if

  shapeItem := TAnnotationShape.Create;
  shapeItem.Color := FPenColor;
  shapeItem.X1 := bounds.Left;
  shapeItem.Y1 := bounds.Top;
  shapeItem.X2 := bounds.Right;
  shapeItem.Y2 := bounds.Bottom;
  FAnnotations.AddShape(FPageIndex, shapeItem);
  Refresh;
end; // EndShapeRect



//***************************************************************************
procedure TPdfMarkupOverlay.MouseDown(Button: TMouseButton; Shift: TShiftState;
  X, Y: Single);
var
  pageRect: TRectF;
  pagePt: TAnnotationPoint;

begin
  inherited;

  if (not FCaptureEnabled) or (Button <> TMouseButton.mbLeft) then
  begin
    Exit;
  end; // if

  if not GetPageDisplayRect(pageRect) then
  begin
    Exit;
  end; // if

  if not pageRect.Contains(TPointF.Create(X, Y)) then
  begin
    Exit;
  end; // if

  pagePt := ScreenToPage(TPointF.Create(X, Y), pageRect);

  case FTool of
    pmtPen:
      begin
        BeginPenStroke(pagePt);
      end; // pmtPen
    pmtErase:
      begin
        EraseAt(pagePt);
      end; // pmtErase
    pmtText:
      begin
        if Assigned(FOnTextPlace) then
        begin
          FOnTextPlace(Self, pagePt, pageRect.Height);
        end; // if
      end; // pmtText
    pmtMove:
      begin
        HandleMoveMouseDown(pagePt, TPointF.Create(X, Y), pageRect);
      end; // pmtMove
    pmtShape:
      begin
        BeginShapeRect(pagePt);
      end; // pmtShape
  else
    begin
      // no tool
    end; // else
  end; // case
end; // MouseDown

//***************************************************************************
//
// OPERATION : Extend the pen stroke while the pointer is dragged.
//
// I/P       : Shift, X, Y - Standard FMX mouse-move arguments.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.MouseMove(Shift: TShiftState; X, Y: Single);
var
  pageRect: TRectF;
  pagePt: TAnnotationPoint;

begin
  inherited;

  if not FCaptureEnabled then
  begin
    Exit;
  end; // if

  if not GetPageDisplayRect(pageRect) then
  begin
    Exit;
  end; // if

  pagePt := ScreenToPage(TPointF.Create(X, Y), pageRect);
  pagePt.X := EnsureRange(pagePt.X, 0, 1);
  pagePt.Y := EnsureRange(pagePt.Y, 0, 1);

  if FMoving and (FTool = pmtMove) then
  begin
    UpdateMoveDrag(pagePt, pageRect);
    Exit;
  end; // if

  if FShaping and (FTool = pmtShape) then
  begin
    UpdateShapeRect(pagePt);
    Exit;
  end; // if

  if FDrawing and (FTool = pmtPen) then
  begin
    ContinuePenStroke(pagePt);
  end; // if
end; // MouseMove

//***************************************************************************
//
// OPERATION : End the pen stroke on pointer release.
//
// I/P       : Button, Shift, X, Y - Standard FMX mouse-up arguments.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.MouseUp(Button: TMouseButton; Shift: TShiftState;
  X, Y: Single);
begin
  inherited;

  if Button <> TMouseButton.mbLeft then
  begin
    Exit;
  end; // if

  if FMoving then
  begin
    EndMoveDrag;
  end; // if

  if FShaping then
  begin
    EndShapeRect;
  end; // if

  if FDrawing then
  begin
    EndPenStroke;
  end; // if
end; // MouseUp

//***************************************************************************
//
// OPERATION : Escape cancels an in-progress move drag or clears selection.
//
// I/P       : Key, KeyChar, Shift - Standard FMX key arguments.
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.KeyDown(var Key: Word; var KeyChar: System.WideChar;
  Shift: TShiftState);
begin
  inherited;

  if Key <> vkEscape then
  begin
    Exit;
  end; // if

  if FMoving then
  begin
    CancelMoveDrag;
    Key := 0;
  end // if
  else if FShaping then
  begin
    CancelShapeRect;
    Key := 0;
  end // else if
  else if FSelKind <> mskNone then
  begin
    ClearSelection;
    Key := 0;
  end; // else if
end; // KeyDown

//***************************************************************************
//
// OPERATION : Paint freehand strokes for the current page over the PDF.
//
// I/P       : None
//
// O/P       : None
//
//***************************************************************************
procedure TPdfMarkupOverlay.Paint;
var
  pageRect: TRectF;
  page: TAnnotationPage;
  stroke: TAnnotationStroke;
  textItem: TAnnotationText;
  shapeItem: TAnnotationShape;
  i: Integer;
  thickness: Single;
  p0: TPointF;
  p1: TPointF;
  origin: TPointF;
  fontSize: Single;
  styles: TFontStyles;
  lines: TArray<string>;
  lineIndex: Integer;
  lineHeight: Single;
  ox: Single;
  oy: Single;
  grab: TRectF;
  shapeBounds: TRectF;
  screenBounds: TRectF;
  path: TPathData;

begin
  inherited;

  if (FAnnotations = nil) or (FPageIndex < 0) then
  begin
    Exit;
  end; // if

  if not GetPageDisplayRect(pageRect) then
  begin
    Exit;
  end; // if

  if not FAnnotations.Pages.TryGetValue(FPageIndex, page) then
  begin
    Exit;
  end; // if

  if page = nil then
  begin
    Exit;
  end; // if

  Canvas.Fill.Kind := TBrushKind.Solid;
  Canvas.Stroke.Kind := TBrushKind.Solid;
  Canvas.Stroke.Join := TStrokeJoin.Round;
  Canvas.Stroke.Cap := TStrokeCap.Round;

  for shapeItem in page.Shapes do
  begin
    ox := 0;
    oy := 0;
    if (FSelKind = mskShape) and (shapeItem.Id = FSelId) then
    begin
      ox := FDragDX;
      oy := FDragDY;
    end; // if

    shapeBounds := shapeItem.Bounds;
    shapeBounds.Offset(ox, oy);
    screenBounds := PageBoundsToScreen(shapeBounds, pageRect);
    // Fill only — stroking the same semi-transparent colour doubles
    // opacity along the border (same class of issue as segmented pens).
    Canvas.Fill.Color := shapeItem.Color;
    Canvas.FillRect(screenBounds, 0, 0, AllCorners, 1);
  end; // for

  Canvas.Stroke.Kind := TBrushKind.Solid;
  Canvas.Stroke.Join := TStrokeJoin.Round;
  Canvas.Stroke.Cap := TStrokeCap.Round;

  for stroke in page.Strokes do
  begin
    if stroke.Points.Count < 2 then
    begin
      Continue;
    end; // if

    ox := 0;
    oy := 0;
    if (FSelKind = mskStroke) and (stroke.Id = FSelId) then
    begin
      ox := FDragDX;
      oy := FDragDY;
    end; // if

    Canvas.Stroke.Color := stroke.Color;
    thickness := stroke.Width * pageRect.Width;
    if thickness < 1 then
    begin
      thickness := 1;
    end; // if
    Canvas.Stroke.Thickness := thickness;

    // Draw as one path so round joins are not double-blended (segment
    // DrawLine + round caps made joints twice as opaque at low alpha).
    path := TPathData.Create;
    try
      p0 := PageToScreen(stroke.Points[0].X + ox, stroke.Points[0].Y + oy,
        pageRect);
      path.MoveTo(p0);
      for i := 1 to stroke.Points.Count - 1 do
      begin
        p1 := PageToScreen(stroke.Points[i].X + ox, stroke.Points[i].Y + oy,
          pageRect);
        path.LineTo(p1);
      end; // for
      Canvas.DrawPath(path, 1.0);
    finally
      path.Free;
    end; // try
  end; // for

  Canvas.Fill.Kind := TBrushKind.Solid;
  for textItem in page.Texts do
  begin
    if Trim(textItem.Text) = '' then
    begin
      Continue;
    end; // if

    ox := 0;
    oy := 0;
    if (FSelKind = mskText) and (textItem.Id = FSelId) then
    begin
      ox := FDragDX;
      oy := FDragDY;
    end; // if

    origin := PageToScreen(textItem.X + ox, textItem.Y + oy, pageRect);
    fontSize := textItem.Size * pageRect.Height;
    if fontSize < 6 then
    begin
      fontSize := 6;
    end; // if

    styles := [];
    if textItem.Bold then
    begin
      Include(styles, TFontStyle.fsBold);
    end; // if
    if textItem.Italic then
    begin
      Include(styles, TFontStyle.fsItalic);
    end; // if
    if textItem.Underline then
    begin
      Include(styles, TFontStyle.fsUnderline);
    end; // if
    if textItem.Strikeout then
    begin
      Include(styles, TFontStyle.fsStrikeOut);
    end; // if

    Canvas.Font.Size := fontSize;
    Canvas.Font.Style := styles;
    Canvas.Fill.Color := textItem.Color;
    lineHeight := fontSize * 1.25;
    lines := textItem.Text.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
    for lineIndex := 0 to High(lines) do
    begin
      Canvas.FillText(
        RectF(origin.X, origin.Y + lineIndex * lineHeight,
          pageRect.Right, origin.Y + (lineIndex + 1) * lineHeight),
        lines[lineIndex], False, 1, [], TTextAlign.Leading, TTextAlign.Leading);
    end; // for
  end; // for

  if FShaping then
  begin
    shapeBounds := RectF(
      Min(FShapeStart.X, FShapeEnd.X),
      Min(FShapeStart.Y, FShapeEnd.Y),
      Max(FShapeStart.X, FShapeEnd.X),
      Max(FShapeStart.Y, FShapeEnd.Y));
    screenBounds := PageBoundsToScreen(shapeBounds, pageRect);
    // Rubber-band uses the same black dashed style as move-selection,
    // so low-opacity / light pen colours stay visible while dragging.
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Color := TAlphaColors.Black;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Dash := TStrokeDash.Dash;
    Canvas.DrawRect(screenBounds, 0, 0, AllCorners, 1);
    Canvas.Stroke.Dash := TStrokeDash.Solid;
  end; // if

  if SelectionGrabRect(pageRect, grab) then
  begin
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Color := TAlphaColors.Black;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Dash := TStrokeDash.Dash;
    Canvas.DrawRect(grab, 0, 0, AllCorners, 1);
    Canvas.Stroke.Dash := TStrokeDash.Solid;
  end; // if
end; // Paint

end. // Pdf.Markup.Overlay
