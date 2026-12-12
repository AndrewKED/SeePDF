# SeePDF host integration — USB serial footswitch

Advice for wiring `TCommPortDriver` (`cpDrv` on Main) to the ESP32-C3 serial protocol.  
Device protocol: `KED_SeePDFFootSw/docs/Serial-Protocol.md`.

Do **not** pull in `DUnits12\ComPorts.pas` for FMX — it depends on VCL / VaComm / AsyncPro. Enumerate ports with a small registry helper (same key that unit uses).

## Goals

1. On startup: scan COM ports; accept the first that answers discovery.
2. While disconnected: about once per second, notice **new** COM ports (plug-in), probe them.
3. While connected: detect unplug; clear state and return to (2).
4. Map `P` / `N` / `PL` / `NL` to PDF navigation.
5. Status bar shows presence, firmware version, and COM port.

## Recommended shape

Keep Main thin. Add a dedicated helper (new unit), e.g. `source\Footswitch.Serial.pas`, that owns:

- Reference to the form’s `TCommPortDriver` (or creates one)
- A `TTimer` (Interval = 1000) for hotplug / disconnect checks
- Line buffer for RX
- State: `fsIdle`, `fsProbing`, `fsConnected`
- `PortName`, `FirmwareVersion` properties
- Events: `OnStatusChanged`, `OnPedalEvent` (or call Main methods via callback)

Main then: create helper in `FormCreate`, free in `FormDestroy`, refresh status bar on `OnStatusChanged`, navigate on pedal events.

Settings does **not** need a Scan button for the flow below; hotplug covers plug-in. A manual “Rescan” in Settings remains optional.

## Port enumeration (FMX-safe)

```pascal
procedure ListComPorts(APorts: TStrings);
var
  reg: TRegistry;
  names: TStringList;
  i: Integer;
  value: string;
begin
  APorts.Clear;
  reg := TRegistry.Create;
  names := TStringList.Create;
  try
    reg.RootKey := HKEY_LOCAL_MACHINE;
    reg.Access := KEY_READ;
    if not reg.OpenKeyReadOnly('\Hardware\DeviceMap\SerialComm') then
      Exit;
    reg.GetValueNames(names);
    for i := 0 to names.Count - 1 do
    begin
      value := reg.ReadString(names[i]);
      if value.StartsWith('COM', True) then
        APorts.Add(value);
    end;
  finally
    names.Free;
    reg.Free;
  end;
end;
```

`TCommPortDriver.PortName` should be `\\.\COM7` style for ports above COM9; using `\\.\` for all is fine.

## `TCommPortDriver` setup

```pascal
cpDrv.BaudRate := br115200;
cpDrv.DataBits := db8BITS;
cpDrv.Parity := ptNONE;
cpDrv.StopBits := sb1BITS;
cpDrv.HwFlow := hfNONE;
cpDrv.SwFlow := sfNONE;
cpDrv.PacketSize := -1;          // fire OnReceiveData (not packet mode)
cpDrv.EnableDTROnOpen := True; // USB CDC reset → boot banner SEEPDF-FS1…
cpDrv.OnReceiveData := cpDrvReceiveData;
```

Send discovery:

```pascal
cpDrv.SendString('?' + #10);
```

`OnReceiveData(Sender, DataPtr, DataSize)` — copy into a `RawByteString` / byte buffer (not `UnicodeString` char-by-char), append to a line accumulator, split on `#10`, trim `#13`, dispatch each line.

## State machine

### A. Startup (`FormCreate` after viewer create)

1. Load last port from ini (optional fast path):  
   `progConfig.ReadString('Footswitch', 'Port', '')`.
2. If non-empty and still in `ListComPorts`, probe that port first.
3. Else (or on failure): queue **all** current ports and probe in turn.
4. Start the 1 s timer.

### B. Probe one port (keep off a long blocking loop)

Prefer a **timer-driven** probe so the UI stays alive:

| Step | Action |
|---|---|
| Open | `Disconnect`; set `PortName`; `Connect`; clear RX buffer; record `FProbeStarted := Now` |
| Wait ~400–600 ms | Opening CDC often resets the ESP; boot line `SEEPDF-FS1…` may arrive unsolicited |
| Query | If identity not yet seen, `SendString('?'+#10)`; wait another ~300 ms |
| Success | Parse identity → `fsConnected`; save port to ini; `OnStatusChanged` |
| Fail | `Disconnect`; try next candidate / return to idle watching |

While `fsProbing`, ignore pedal lines except identity. Timeout each candidate (~1 s total) so a busy modem port cannot stall forever.

**Important:** only probe ports that are **new** during hotplug watching (see C). On cold start, probe the full list once (last-known first).

### C. Hotplug while disconnected (`fsIdle`, timer 1 s)

1. `ListComPorts` → `current`.
2. Any name in `current` not in `FSeenPorts` is **new** → queue for probe.
3. Set `FSeenPorts := current` (copy).
4. If queue non-empty and not probing, start probe of first new port.

On first timer tick after startup, initialise `FSeenPorts` to the ports already present **after** the startup scan finishes, so existing non-footswitch ports are not re-probed every second.

### D. Disconnect while connected (`fsConnected`, timer 1 s)

1. If `not cpDrv.Connected` → treat as removed.
2. Or: port name no longer in `ListComPorts` → `Disconnect`, clear version/port, `fsIdle`, refresh `FSeenPorts`, status “searching”.
3. Optional: `CheckLineStatus := True` if your CPDrv build drops `Connected` on USB unplug reliably.

## Identity + firmware version

Extend the device reply (firmware change) so one discovery line carries version, e.g.:

```text
SEEPDF-FS1;1.0.0
```

Host parse:

```pascal
function TryParseIdentity(const ALine: string;
  out AVersion: string): Boolean;
const
  PREFIX = 'SEEPDF-FS1';
var
  rest: string;
begin
  Result := False;
  AVersion := '';
  if not ALine.StartsWith(PREFIX, True) then
    Exit;
  Result := True;
  rest := Copy(ALine, Length(PREFIX) + 1, MaxInt);
  if (rest <> '') and (rest[1] = ';') then
    AVersion := Copy(rest, 2, MaxInt)
  else
    AVersion := 'unknown';
end;
```

Until firmware is updated, treat bare `SEEPDF-FS1` as connected with `unknown` version.

## Pedal → PDF navigation

Call viewer APIs (same as touch), only if a document is loaded:

| Line | Action |
|---|---|
| `P` | `FPdfViewer.PreviousPage` |
| `N` | `FPdfViewer.NextPage` |
| `PL` | `FPdfViewer.FirstPage` (or later: start of set) |
| `NL` | `FPdfViewer.LastPage` (or later: end of set) |

```pascal
procedure TfMain.HandleFootswitchLine(const ALine: string);
var
  ver: string;
begin
  if TryParseIdentity(ALine, ver) then
  begin
    FFootFirmware := ver;
    UpdateStatusBar;
    Exit;
  end;

  if (FPdfViewer = nil) or (FPdfViewer.Document = nil) or
     (not FPdfViewer.Document.IsLoaded) then
    Exit;

  if ALine = 'P' then
    FPdfViewer.PreviousPage
  else if ALine = 'N' then
    FPdfViewer.NextPage
  else if ALine = 'PL' then
    FPdfViewer.FirstPage
  else if ALine = 'NL' then
    FPdfViewer.LastPage;
end;
```

`OnPageChanged` already refreshes the page portion of the status bar.

## Status bar

Extend `UpdateStatusBar` so footswitch info is always visible (even with no PDF):

```pascal
function FootswitchStatusText: string;
begin
  if FFootConnected then
    Result := Format('Footswitch: %s  fw %s',
      [FFootPortDisplay, FFootFirmware])  // e.g. COM7, 1.0.0
  else
    Result := 'Footswitch: searching…';
end;

// When document loaded:
LStatusText := …page info… + '  |  ' + FootswitchStatusText;
// When no document:
StatusLabel.Text := FootswitchStatusText;
```

Examples:

- `Footswitch: searching…`
- `Footswitch: COM7  fw 1.0.0`
- `File: … | Page 3/12 | Footswitch: COM7  fw 1.0.0`

## Main form glue (sketch)

**FormCreate** (end):

```pascal
FFootSeenPorts := TStringList.Create;
FFootSeenPorts.Sorted := True;
FFootSeenPorts.Duplicates := dupIgnore;
// configure cpDrv as above
tmrFoot.Interval := 1000;
tmrFoot.OnTimer := tmrFootTimer;
tmrFoot.Enabled := True;
StartFootswitchSearch; // last port then full scan
```

**FormDestroy**:

```pascal
tmrFoot.Enabled := False;
if cpDrv.Connected then
  cpDrv.Disconnect;
FreeAndNil(FFootSeenPorts);
```

**Designer:** add `tmrFoot: TTimer` on Main (or create in code). Keep using existing `cpDrv`.

## Ini keys

```text
[Footswitch]
Port=COM7
```

Store the short name (`COM7`); build `\\.\COM7` when opening.

## Pitfalls

1. **Do not** use `DUnits12\ComPorts.pas` from this FMX app (VCL deps).
2. Unicode: build RX lines from bytes/`RawByteString`, then `string.Create` / `UTF8ToString` if needed (protocol is ASCII).
3. Opening CDC **resets** the ESP — expect a banner; still send `?` if banner missed.
4. Probing random COM devices can upset other serial hardware — keep probe short, prefer **new** ports only after startup, and last-known port first.
5. Only one SeePDF instance should own the footswitch COM port.
6. Long-press mapping to First/Last page is fine for v1; set/start-end can replace that later without firmware changes.

## Implementation order

1. Firmware: identity `SEEPDF-FS1;1.0.0` (or keep bare id until host parses both).
2. New unit + Main RX line parser + navigate `P`/`N`/`PL`/`NL` with a **manually** set COM port (prove navigation).
3. Startup scan + ini remember.
4. 1 s hotplug + unplug detection + status bar.
5. Optional Settings “Rescan now” that clears `FSeenPorts` and runs a full probe pass.
