# AGENTS.md - modules/widgets/overview/

## OVERVIEW
GNOME Activities-style workspace overview, integrated into `UnifiedShellPanel` (no separate popup surface). The current workspace's wallpaper + windows shrink toward the center while the dark backdrop grows inward; workspace miniviews slide in along the top. A scrolling variant is kept for `GlobalStates.compositorLayout === "scrolling"`.

## STRUCTURE

| File | Role |
|------|------|
| `OverviewView.qml` | Loader switching between the GNOME overview and scrolling layout |
| `Overview.qml` | GNOME overview. Shrink animation, workspace strip, centered current workspace |
| `WorkspaceThumbnail.qml` | Workspace miniview in the top strip. Wallpaper + mini window rects, click/drop target |
| `OverviewWindow.qml` | Window preview in the current workspace. Live preview, focus, close, drag |
| `ScrollingOverview.qml` | Vertical scrolling layout. Auto-centers on active workspace |
| `ScrollingWorkspace.qml` | Individual workspace in scrolling mode. Handles horizontal scroll for window overflow |
| `OverviewButton.qml` | Toggle button to open/close overview |

## WHERE TO LOOK

| Task | File | Notes |
|------|------|-------|
| Host / chrome hiding | `modules/shell/UnifiedShellPanel.qml` | Loads `OverviewView`, exclusive keyboard focus, full-screen mask, bar/dock/notch fade |
| Shrink transition | `Overview.qml` | `progress` 0→1 animates the workspace layer from fullscreen to centered/scaled |
| Workspace strip | `Overview.qml` + `WorkspaceThumbnail.qml` | Occupied + active workspaces when `Config.workspaces.dynamic` |
| Window rendering | `OverviewWindow.qml` | `ScreencopyView` preview, drag handling, tooltip |
| Window actions | `OverviewWindow.qml` | Single click = focus + close, middle click = close, drag onto a thumbnail = move workspace |

## CONVENTIONS

- Uses `AxctlService.dispatch()` for Hyprland commands (workspace switch, window move/focus)
- Uses `CompositorData.windowList`, `CompositorData.monitors` and `CompositorData.workspaceWindowsMap`
- Uses `ToplevelManager.toplevels` + `ScreencopyView` for live window previews (gated by `active`)
- Uses `Styling.srItem("overprimary")` for overview accent color
- `Overview.qml` `progress` drives the whole transition: wrapper `x`/`y`/`scale`, backdrop, strip fade
- Bar/dock/notch hide by returning `false` from their `reveal` when `Visibilities.getForScreen(...).overview` is true
- Drag between workspaces uses `Overview.draggingTargetWorkspace` set by `WorkspaceThumbnail.DropArea`

## ANTI-PATTERNS

- Don't hardcode monitor dimensions. Use `monitorData.scale` and rotation-aware helpers in `Overview.qml`
- Don't add a separate popup `PanelWindow`; the overview must stay inside `UnifiedShellPanel`
- Don't set `ScreencopyView.captureSource` without gating it on the overview being open
- Don't forget `Qt.callLater()` for async focus after overview closes
- Don't forget to reset `horizontalScrollOffset` when workspace windows change in scrolling mode
