# PhotoSort

A lightweight SwiftUI photo viewer for macOS. Review one folder at a time, move keepers to `~/Pictures/Archive`, and send rejects to the Mac Trash. All processing stays on your Mac.

## Build and run

Use a Mac with recent Xcode Command Line Tools. Run `xcode-select --install` if needed.

```sh
git clone https://github.com/PromitXI/photosort.git
cd photosort
bash build.command
```

Extract `outputs/PhotoSort-1.2.zip` and drag PhotoSort into Applications. The build also produces an unsigned installer in `outputs/`. The app is signed locally with an ad hoc signature and has no Apple notarization.

For a custom icon, place a square `PhotoSort.webp` beside the script before building. Otherwise macOS supplies the default icon.

## Controls

| Key | Action |
| --- | --- |
| Command + O | Choose a folder. Press Shift + Command + G in the picker to paste a path. |
| ← / → | Previous or next image |
| End | Archive the displayed file |
| Delete or Forward Delete | Move the displayed file to Trash |

**File moves happen immediately.** Try a folder of copies first. After each move, the viewer advances automatically. Duplicate archive names get a numbered suffix. To recover a trashed photo, use Finder’s Put Back command where available.

PhotoSort skips subfolders, hidden files and symbolic links. Preview support depends on macOS image codecs.

## Contributing

Pull requests are welcome. Include your macOS version and steps to reproduce any bug. For changes to file handling, test with disposable copies and check duplicate names and the last photo in a folder.

[MIT License](LICENSE)
