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
  TPdfMarkupTool = (pmtNone, pmtPen, pmtErase);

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
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState;
      X, Y: Single); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState;
      X, Y: Single); override;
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
  end;

implementation

uses
  System.SysUtils,
  System.Math;

const
  CDefaultPenWidth = 0.004;
  CDefaultMinPointDist = 0.0025;
  CDefaultEraseHitRadius = 0.02;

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
  HitTest := False;
  Stored := False;
  CanFocus := False;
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

  FTool := AValue;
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

  if (not FCaptureEnabled) or (not FDrawing) or (FTool <> pmtPen) then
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
  ContinuePenStroke(pagePt);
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

  if FDrawing then
  begin
    EndPenStroke;
  end; // if
end; // MouseUp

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
  i: Integer;
  thickness: Single;
  p0: TPointF;
  p1: TPointF;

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

  if (page = nil) or (page.Strokes.Count = 0) then
  begin
    Exit;
  end; // if

  Canvas.Stroke.Kind := TBrushKind.Solid;
  Canvas.Stroke.Join := TStrokeJoin.Round;
  Canvas.Stroke.Cap := TStrokeCap.Round;

  for stroke in page.Strokes do
  begin
    if stroke.Points.Count < 2 then
    begin
      Continue;
    end; // if

    Canvas.Stroke.Color := stroke.Color;
    thickness := stroke.Width * pageRect.Width;
    if thickness < 1 then
    begin
      thickness := 1;
    end; // if
    Canvas.Stroke.Thickness := thickness;

    for i := 0 to stroke.Points.Count - 2 do
    begin
      p0 := PageToScreen(stroke.Points[i], pageRect);
      p1 := PageToScreen(stroke.Points[i + 1], pageRect);
      Canvas.DrawLine(p0, p1, 1.0);
    end; // for
  end; // for
end; // Paint

end. // Pdf.Markup.Overlay
