<img src="docs/logo.png" width="128" alt="Blood Map logo: a drop of blood divided into map tiles">

# Blood Map

A small Mac app that shows what is using space on your disk as a clickable map. Bigger tiles take up more space. It is written in [Blood](https://github.com/anomalyco/blood), and its window is made with [BloodKit](https://github.com/copey02/bloodkit): Apple's own sidebar, toolbar, table and menus around a map drawn with Metal.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/map-dark.png">
  <img src="docs/map.png" alt="Map of /System/Library">
</picture>

## What it does

- **Sidebar:** your home folder, the whole disk, or a folder you choose.
- **Map:** click a folder to open it, click a file to select it, and press Esc to go back up. The inspector beside the map shows the size, the share and the place of what you selected.
- **Largest files:** lists the 100 biggest files in the open folder. Double-click one to find it on the map.
- **Saved scans:** the map opens with your last scan and reads only the folders that changed since.
- **Copy path** and **Show in Finder** for the selected file or the open folder.
- **Light and dark:** follows your Mac, or stays light or dark if you choose that in the toolbar, the View menu or the Blood Map page.
- **Updates:** looks for a new version by itself and puts it in place when you quit. You can turn this off.

Blood Map only looks. It has no way to delete or change your files, and nothing about them leaves your Mac ([privacy policy](docs/privacy.md)).

![A selected file, with its size and place in the inspector](docs/inspector.png)

![The largest files in /System/Library](docs/largest-files.png)

## Download

Get the zip from the [latest release](https://github.com/bob-rietveld/blood-map/releases/latest). You need a Mac with Apple silicon and macOS 15 or later.

Drag Blood Map to your Applications folder and open it. macOS blocks it the first time, because the app isn't notarized by Apple. Click Done, then go to System Settings > Privacy & Security and click Open Anyway. You only do this once.

From version 0.4.0 on, Blood Map keeps itself up to date. It looks for a new version on this page soon after it opens and every 6 hours after that, and only accepts one signed by the same developer. **Restart to Update** puts it in place at once; otherwise that happens when you quit. To stop this, turn off **Update Automatically** in the File menu; **Check for Updates…** still works then.

Version 0.3.1 can't update itself. Replace it by hand once: quit it, and drag the new one to Applications.

## Build it

You need a Mac with Apple silicon, macOS 15 or later, Apple's command line tools (`xcode-select --install`) and Blood 0.0.28. The [Blood repository](https://github.com/anomalyco/blood) explains how to install it.

```sh
git clone https://github.com/bob-rietveld/blood-map.git
cd blood-map
./build.sh
open "Blood Map.app"
```

The first build downloads BloodKit into `.bloodkit/`. To build with a BloodKit clone of your own, run `BLOODKIT=/path/to/bloodkit ./build.sh`. The app opens on your home folder, and macOS may ask for permission to read folders such as Documents and Downloads. Folders you don't allow are counted as "couldn't be read".

`./build.sh store` builds a version for the Mac App Store in `store/`. It runs in Apple's sandbox, so it asks which folder to map and can read nothing else.

## Keyboard

| Keys | Action |
|---|---|
| Cmd+O | Choose a folder |
| Esc or Cmd+Up | Go up a folder, or leave the list |
| Cmd+L | Switch between the map and the largest files |
| Option+Cmd+C | Copy the path of the selected file or the open folder |
| Option+Cmd+R | Show it in Finder |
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
- A copy you build yourself doesn't update itself. The App Store version leaves updates to the App Store.
- Saved scans are in `~/Library/Caches/local.blood.diskmap`. They hold file names and sizes, stay on your Mac, and can be deleted at any time. A scan of 1.7 million files takes 37 MB.

## Working on it

```sh
blood check
blood test
blood run diskmap.list.main -- ~/Downloads   # prints the largest folders
tools/try-update.sh                          # plays good and bad updates of the app you built
```

| File | Contents |
|---|---|
| `app/src/draw.blood` | The window: sidebar, toolbar, map, list, inspector and menus |
| `app/src/state.blood` | What the window remembers, and what a click does |
| `app/src/worker.blood` | The thread that holds the map, reads folders and sends the window what to show |
| `app/src/updates.blood` | What the window shows about updates, and the thread that looks for them |
| `app/native/looks.c` | Light or dark for the whole app |
| `state.blood` | The open folder, the selection and the running scan |
| `view.blood` | What the window shows of that, and where the tiles go |
| `scan.blood` | Background readers and updating a saved scan |
| `bulk.blood` | Reading a folder with `getattrlistbulk` |
| `events.blood` | Finding changed folders with FSEvents |
| `save.blood` | The saved scan file |
| `access.blood` | Asking for folders and remembering them, for the App Store version |
| `update.blood` | Fetching a new version, checking its signature and putting it in place |
| `tree.blood`, `layout.blood` | The folder tree and the tile layout |
| `list.blood` | The command-line version |
| `tools/release.sh` | Signs and packs a release |
| `icon.icns`, `app/logo.png`, `docs/logo.svg` | The app icon, the logo in the window, and the drawing both are made from |
