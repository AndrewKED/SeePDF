# Placeholder / unfinished buttons

Catalogue of toolbar and dialog buttons that are visible (or wired) but do **not** yet perform their intended function. Use this list when planning the next implementation pass; update status as work lands.

Last reviewed: 2026-12-15 (Manage Sets item ops done)

## Status key

| Status | Meaning |
|--------|---------|
| `stub` | Handler exists but is empty / comments only |
| `unwired` | Control has no `OnClick` (and no `ModalResult` close behaviour) |
| `disabled` | Shown but intentionally disabled until the feature exists |
| `hidden` | Present in the form, currently not shown |
| `done` | Implemented — remove from the active lists below when verified |

---

## Manage PDFs (`ManagePDFs.Form`)

| Control | Hint / role | Status | Intended behaviour | Notes |
|---------|-------------|--------|--------------------|-------|
| `bDelete` | Delete | stub | Delete the selected score row and any audio link; do **not** delete files on disk; refuse if the score is used in a set | Comment in handler outlines the rules |
| `bSearch` | Search | done | Free-text / find UI for the scores grid | 2026-12-15 — `NameSearch.Form` live match |
| `bAudio` | Audio | stub | Open PDF↔audio linking UI | `TPDFAudioLink` create/show is commented out |

## Manage Audio (`ManageAudio.Form`)

| Control | Hint / role | Status | Intended behaviour | Notes |
|---------|-------------|--------|--------------------|-------|
| `bDelete` | Delete | stub | Delete the selected audio row and any score link; do **not** delete files; refuse if linked inappropriately | Same stub pattern as Manage PDFs |
| `bSearch` | Search | done | Free-text / find UI for the audio grid | 2026-12-15 — `NameSearch.Form` |

## Manage Sets (`ManageSets.Form`)

| Control | Hint / role | Status | Intended behaviour | Notes |
|---------|-------------|--------|--------------------|-------|
| `bSearch` | Search | done | Search within sets | 2026-12-15 — `NameSearch.Form`; enabled when rows exist |
| `sbFilter` | Filter | disabled + stub | Filter the sets list | Click only clears pressed state |
| `bAccept` | Accept | stub | Accept in-form edit (item notes / Panel4 mode) | Set create/edit already uses `SetEdit`; dialog OK is via **View** |
| `bCancel` | Cancel | stub | Cancel in-form edit | Dialog cancel is via Escape; FMX hint currently says "Accept" — fix when wiring |
| `bMoveUp` | Move PDF up | done | Swap `itemOrder` with the previous set item | 2026-12-15 — selection follows the moved row |
| `bMoveDown` | Move PDF down | done | Swap `itemOrder` with the next set item | 2026-12-15 |
| `bRemovePDF` | Remove PDF | done | `DELETE` selected row from `set_items` | 2026-12-15 — confirms; does not delete the PDF file |

### Related (hidden)

| Control | Status | Notes |
|---------|--------|-------|
| `Panel4` Accept / Cancel | hidden + stub | Same handlers as `bAccept` / `bCancel`; reserved for future item-notes edit mode (`Panel4.Visible := False`) |

## Select PDFs (`SelectPDFs.Form`)

| Control | Hint / role | Status | Intended behaviour | Notes |
|---------|-------------|--------|--------------------|-------|
| `bSearch` | Search | done | Search within the picker list | 2026-12-15 — `NameSearch.Form` |

## Play Audio (`PlayAudio.Form`)

| Control | Hint / role | Status | Intended behaviour | Notes |
|---------|-------------|--------|--------------------|-------|
| `sbRepeat` | Repeat | stub | Toggle loop / repeat playback | Handler body commented out |

---

## Suggested implementation order

1. ~~**Manage Sets item ops** — Remove PDF, Move up, Move down~~ *(done 2026-12-15)*
2. **Deletes** — Manage PDFs / Manage Audio delete with referential checks.
3. **PDF ↔ audio link** — Manage PDFs `bAudio` / linking form.
4. ~~**Search** — wire `bSearch`~~ *(done 2026-12-15)*; **Filter** — enable Manage Sets / remaining filter work when criteria exist.
5. **Play Audio repeat** — `sbRepeat`.
6. **Manage Sets in-form Accept/Cancel** — only if Panel4 item-notes editing is still desired; otherwise remove or repurpose the controls.

---

## Not placeholders

These look like icon-only buttons but **already work** via `ModalResult` (no `OnClick` required):

| Form | Control | Behaviour |
|------|---------|-----------|
| Settings | `Button1` | Cancel / close (`ModalResult = mrCancel`) |
| Play Audio | `bQuit` | Cancel / close (`ModalResult = mrCancel`) |

Annotation tools on Main (**Shape**, **Move**, etc.) have real overlay behaviour and are not listed here.

---

## How to update this document

1. When a button is implemented, set **Status** to `done` and add a one-line note (date / PR / behaviour).
2. After a release or review pass, move `done` rows to a short “Completed” section at the bottom, or delete them.
3. When adding a new temporary control, add a row here in the same commit if practical.

## Completed

| Date | Form | Control | Notes |
|------|------|---------|-------|
| 2026-12-15 | Manage Sets | `bMoveUp`, `bMoveDown`, `bRemovePDF` | Reorder via temp `itemOrder` swap; remove confirms and keeps score on disk |
