<p align="center">
  <img src="images/icon.png" width="112" alt="DiskGlade">
</p>

# DiskGlade

[English](README.md) · [Türkçe](README.tr.md)

See what takes up space on your Mac. Scan a folder, explore it as a sunburst or treemap, then review the files you want to move to the Trash.

[**Download DiskGlade 1.0.0**](https://github.com/dogaerdemir/DiskGlade/releases/download/v1.0.0/DiskGlade-1.0.0.dmg) · [Release notes](https://github.com/dogaerdemir/DiskGlade/releases) · [SHA-256](https://github.com/dogaerdemir/DiskGlade/releases/download/v1.0.0/DiskGlade-1.0.0.dmg.sha256)

![DiskGlade showing a sunburst of macOS system folders](images/rings-en.jpg)

## Installation

Requires macOS 26 or later on Apple silicon or Intel. Open the signed, notarized disk image, drag DiskGlade into Applications and launch it there. English and Turkish follow the app language selected in System Settings.

The release checks GitHub once a day while running. Sparkle verifies both the update feed and the downloaded disk image. Automatic installation is enabled by default and may finish when you quit. Use the DiskGlade menu to change these preferences or choose **Check for Updates…**.

## Explore a folder

- **Disk Map** shows the relative size of folders and files. Select a folder to inspect it, or use the path bar to go back.
- **Categories** groups disk usage by file type. Open a category in **Large Files** to narrow it down by size, date or path.
- **Duplicates** compares file sizes, samples and full SHA-256 hashes. The suggested selection keeps the oldest copy in each group. Review shows a retained copy and rechecks the contents before moving files.

![Disk usage by folder in the treemap](images/map-en.jpg)

## Review before removing

**Cleanup** looks for local caches, logs, developer data and Trash items. **Applications** looks in the shared and user Applications folders. Both operate independently of the folder selected for the disk map. Application data and possible shared matches start unchecked. Review them carefully, especially when several apps share a developer or you have multiple versions of Xcode.

Ordinary files go to the Trash. You recover that space when the Trash is emptied. Deleting items already in the Trash and removing simulator devices or runtimes are permanent operations that require a separate acknowledgement. Back up important files first.

## What the numbers mean

Sizes represent allocated disk blocks. The map groups small files and the detailed lists include items occupying at least 1 MB. App bundles appear as a unit. Duplicate detection skips packages, hard-linked files and files with less than 1 MB of content. Shared APFS blocks, inaccessible locations and cloud-only data can affect totals. Estimates may differ from the space actually recovered.

Full Disk Access is optional. Some locations may remain unreadable. Scans run locally, with no analytics or advertising. Read the [privacy details](PRIVACY.md) for permissions and update traffic.

## Build and license

Open `DiskGlade.xcodeproj` in Xcode, select DiskGlade and run it on My Mac. The [build guide](BUILDING.md) covers the project layout, packaging, Homebrew cask generation and update signing.

Copyright © 2026 Doğa Erdemir. Distributed under [GPL-3.0-only](LICENSE). Release builds include [Sparkle](https://github.com/sparkle-project/Sparkle) and its license notices.
