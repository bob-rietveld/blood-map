<img src="docs/logo.png" width="128" alt="Blood Map logo: a drop of blood divided into map tiles">

# Blood Map

A small Mac app that shows what is using space on your disk as a clickable map. Bigger tiles take up more space. It is written in [Blood](https://github.com/anomalyco/blood), and the whole app is about 2 MB.

![Map of /System/Library](docs/map.png)

## What it does

- **Map:** click a folder to open it, click a file to select it, and press Esc to go back up.
- **Largest files:** lists the 100 biggest files in the open folder. Click one to find it on the map.
- **Saved scans:** the map opens with your last scan and reads only the folders that changed since.
- **Copy path** and **Show in Finder** for the selected file or the open folder.

Blood Map only looks. It has no way to delete or change your files, and it sends nothing anywhere ([privacy policy](docs/privacy.md)).

![The largest files in /System/Library](docs/largest-files.png)

## Download

Get the zip from the [latest release](https://github.com/bob-rietveld/blood-map/releases/latest). You need a Mac with Apple silicon and macOS 15 or later.

Drag Blood Map to your Applications folder and open it. macOS blocks it the first time, because the app isn't notarized by Apple. Click Done, then go to System Settings > Privacy & Security and click Open Anyway. You only do this once.

## Build it

You need a Mac with Apple silicon, macOS 15 or later, Apple's command line tools (`xcode-select --install`) and Blood 0.0.26. The [Blood repository](https://github.com/anomalyco/blood) explains how to install it.

```sh
git clone https://github.com/bob-rietveld/blood-map.git
cd blood-map
./build.sh
open "Blood Map.app"
```

The first build downloads Blood's `ui` package. The app opens on your home folder, and macOS may ask for permission to read folders such as Documents and Downloads. Folders you don't allow are counted as "couldn't be read".

`./build.sh store` builds a version for the Mac App Store in `store/`. It runs in Apple's sandbox, so it asks which folder to map and can read nothing else.

## Keyboard

| Keys | Action |
|---|---|
| Esc or Backspace | Go up a folder, or leave the list |
| Cmd+L | Switch between the map and the largest files |
| Cmd+C | Copy the path of the item under the pointer, or else the selected file or open folder |
| Cmd+R | Read what changed |
| Cmd+Shift+R | Read everything again |

## Speed

Measured on an M4 Mac mini:

| Folder | Full scan | Opening it again |
|---|---|---|
| 1.7 million files, 29 GB | 9.3 s | 0.1 s |
| `/Library`, 220,000 files | 1.2 s | under 0.1 s |

A full scan uses 16 background readers and asks macOS for a whole folder at a time (`getattrlistbulk`). Later scans use the log of changed folders that macOS keeps (FSEvents), so the time depends on how much has changed.

## Good to know

- Sizes are the space used on disk, and 1 GB is 1,000,000,000 bytes, as in Finder.
- A file with several hard links is counted once. Copies that share space on APFS (clones) are each counted in full.
- Each folder lists its 200 largest files, and groups the rest as "smaller files".
- Everything is read again when the last full scan is more than 30 days old.
- Saved scans are in `~/Library/Caches/local.blood.diskmap`. They hold file names and sizes, stay on your Mac, and can be deleted at any time. A scan of 1.7 million files takes 37 MB.

## Working on it

```sh
blood check
blood test
blood run diskmap.list.main -- ~/Downloads   # prints the largest folders
```

| File | Contents |
|---|---|
| `main.blood` | The window, map and list |
| `scan.blood` | Background readers and updating a saved scan |
| `bulk.blood` | Reading a folder with `getattrlistbulk` |
| `events.blood` | Finding changed folders with FSEvents |
| `save.blood` | The saved scan file |
| `access.blood` | Asking for folders and remembering them, for the App Store version |
| `tree.blood`, `layout.blood` | The folder tree and the tile layout |
| `list.blood` | The command-line version |
| `icon.icns`, `docs/logo.svg` | The app icon and the drawing it is made from |
