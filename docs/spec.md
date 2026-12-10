# Clipback v1

## User experience

A local menu-bar utility for macOS 14 or newer. Launching it shows a template clipboard icon and starts capture with the picker closed. Clicking the icon or pressing the global shortcut ⌘⇧C opens the same newest-first picker. Typing filters previews. Up and Down move selection, Escape dismisses, and Return or clicking a row restores the original contents to the general pasteboard. Focus returns to the previous app so the user can paste with ⌘V. A Settings action opens a SwiftUI settings window.

## Implementation boundaries

| Component | Contract |
|---|---|
| App lifecycle and PickerController | The SwiftUI App and AppKit delegate own one monitor, store, status item, shortcut registration, and popover. Both open triggers use the same controller. |
| ClipboardMonitor | Sample NSPasteboard.general.changeCount every 500 ms while the app is running. Initialize the counter from the current pasteboard. On change, snapshot the current contents. Polling can miss intermediate writes. If the counter changes during a read, discard the mixed snapshot and retry the latest revision. |
| Clipboard snapshot | Preserve pasteboard-item order and supported representations per item. Support strings, HTML, RTF, file URLs, PNG, and TIFF. Skip empty or unsupported copies. If the board or any item carries a concealed, transient, or auto-generated marker, skip the entire copy before loading payloads. |
| HistoryStore | Use a local SwiftData store. One observed copy is one entry, including multi-file copies. Identical ordered items with identical type/data pairs move the existing entry to the top. Representation enumeration order has no effect on equality. Persist recency across launches. Serialize insert, promotion, and eviction in one save. |
| Restore | Write the selected snapshot, preserving item boundaries and formats. On success suppress capture of that exact self-written revision and dismiss. Keep subsequent external writes eligible. On write failure keep the picker open and show a retryable error. |
| Preferences | Keep the newest 10, 100, or 200 entries, default 200. Persist the choice and trim immediately on reduction. Increasing it affects future capacity. Use a global shortcut recorder in Settings, default ⌘⇧C. |
| Access state | When macOS reports pasteboard reads denied, show capture paused with a reason. Resume on access restoration. Keep previously saved history available. |

## Delivery order

Ship a working plain-text capture and restore path first. Extend the same snapshot model to rich text, images, and grouped file URLs before declaring v1 complete. File URL history stores references to the original files. The item limit counts history entries. Automatic paste and cloud sync are outside v1.

The polling interval matches [Maccy's documented default](https://github.com/p0deje/Maccy#speed-up-clipboard-check-interval). Tasks and verification live in the [tracker](tasks.md) and [acceptance suite](acceptance.md).
