# Clipback

Clipback is a local clipboard history utility for macOS 14 and later. It keeps recent copies of text, images, and file references in a searchable menu-bar picker.

## Use Clipback

Click the clipboard icon or press **⌘⇧C** to open the picker. Type to filter, use the arrow keys to select an entry, and press **Return** to restore it to the clipboard. Press **⌘V** in the previous app to paste.

## Build from source

Run `./ClipboardManager/build-app.sh` on a Mac with Xcode installed. The script builds and signs `dist/Clipback.app`. Open that app to start capturing clipboard history.

The Xcode project and scheme are both named `ClipboardManager`.
