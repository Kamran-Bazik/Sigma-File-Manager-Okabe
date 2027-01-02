# Sigma-File-Manager-Okabe

An **unofficial, modified** portable build of [Sigma File Manager](https://github.com/aleksey-hoffman/sigma-file-manager),
made from one pinned upstream commit: `8551c3fba1d3985ce19d8f5d5c7161abcac9647a` (`v2.4.0`).

This repo holds only the build recipe: the patch is [`okabe/okabe.patch`](okabe/okabe.patch), and
[`okabe/look.py`](okabe/look.py) changes the icon colour. Each release also has the complete patched source. Sigma File
Manager is © 2021 - present Aleksey Hoffman, GNU GPL v3 or later ([`LICENSE.md`](LICENSE.md)); so is this build. Not
affiliated with or endorsed by the author. Please don't report problems of this build to him.

## What is different from the official program

- **Updates are off.** It never checks for, downloads or installs updates, and Settings > About says so. Watch upstream's
  releases yourself.
- **Extensions only on request.** The extension list is fetched when you open the Extensions page, not at every start, and
  installed extensions are not updated by themselves.
- **Folder and profile names can't be run as commands.** Upstream passed them through `cmd` or PowerShell when opening a
  terminal, opening some files and making junctions. In the official 2.4.0, "open in terminal" on a folder named
  `a&md,pwned` really ran `md pwned`.
- **WebView2's own background connections are switched off.** The "What's new" window no longer opens by itself (it loads
  media from GitHub); you can still open it in Settings.
- `serde_json` is 1.0.157 instead of 1.0.154 (security fixes).
- Own name, own identifier and icon colour (teal #33D5CA), so it doesn't mix with an official install. The program's theme
  is unchanged.

## What still connects, when you use it

The Extensions page and installing extensions (GitHub, jsDelivr), wallpaper previews and "What's new" (GitHub), pictures
linked from a Markdown file you preview, and sharing on the local network when you start it. An extension can download or run
programs if you grant it that: install only ones you trust.

## Use

**Windows:** unzip and run `Sigma-File-Manager-Okabe.exe`. Settings stay in `sigma-file-manager-data` beside it. As in
upstream's portable version, it can't be made the default file manager. It needs Microsoft's WebView2 runtime. The build is
not code-signed, so SmartScreen warns.

**Linux:** make the AppImage executable and run it. Settings go to your home folder, or to `sigma-file-manager-data` beside
the AppImage if you create that folder first. It was only started once on the build machine.
