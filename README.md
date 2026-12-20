# Terminal-Icons-Fast

A PowerShell module to show file and folder icons in the terminal.

This is a fork of [Terminal-Icons](https://github.com/devblackops/Terminal-Icons) by Brandon Olin. It shows the same icons and colors, but adds far less time to your PowerShell profile.
In a benchmark on one Windows PC with PowerShell 7.7, importing the module took about 0.1 seconds instead of 0.7. Some of that work is done by the first directory listing instead.

| GitHub Actions | PSGallery | License |
|----------------|-----------|---------|
[![GitHub Actions Status][github-actions-badge]][github-actions-build] | [![PowerShell Gallery][psgallery-badge]][psgallery] | [![License][license-badge]][license]

<p align="center">
    <img src="./media/icon_256.png" alt="Icon">
</p>

## Overview

*Terminal-Icons-Fast* is a PowerShell module that adds file and folder icons when displaying items in the terminal.
This relies on the custom fonts provided by [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts).

> You must be using one of the fonts provided by Nerd Fonts for this module to work as these fonts include tons of custom glyphs/icons that are referenced by their unicode number.

## How Does this Work?

It uses a custom [format.ps1xml](https://docs.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_format.ps1xml?view=powershell-6) file that inspects the items being displayed and looks up their appropriate icon based on name or extension.
Icons for well-known files/folders are attempted to be used first before displaying an icon based on the file extension.
Any files/folders that are not matched are shown using a generic file or folder icon.

## Installation

To install the module from the [PowerShell Gallery](https://www.powershellgallery.com/):

```powershell
Install-Module -Name Terminal-Icons-Fast -Repository PSGallery
```

### Switching from Terminal-Icons

Both modules have the same commands, so `Install-Module` won't install this one while the original is installed.
Uninstall the original first:

```powershell
Remove-Module Terminal-Icons -ErrorAction SilentlyContinue
Uninstall-Module Terminal-Icons -AllVersions
Install-Module -Name Terminal-Icons-Fast -Repository PSGallery
```

To keep both installed, add `-AllowClobber` to the `Install-Module` command instead.

Then replace `Import-Module -Name Terminal-Icons` with `Import-Module -Name Terminal-Icons-Fast` in your profile.
The commands have the same names, and your existing preferences and custom themes are used.
Both modules export the same commands, so only import one of them.

## Usage

```powershell
Import-Module -Name Terminal-Icons-Fast

Get-Item ./README.md

Get-ChildItem

Get-ChildItem | Format-List

Get-ChildItem | Format-Wide
```

## Commands

| Command | Description
|---------|-------------|
Add-TerminalIconsColorTheme | Add a Terminal-Icons color theme for the current user.
Add-TerminalIconsIconTheme  | Add a Terminal-Icons icon theme for the current user.
Format-TerminalIcons        | Prepend a custom icon (with color) to the provided file or folder object when displayed.
Get-TerminalIconsColorTheme | List the available color themes.
Get-TerminalIconsIconTheme  | List the available icon themes.
Get-TerminalIconsTheme      | Get the currently applied color and icon theme.
Remove-TerminalIconsTheme   | Removes a given icon or color theme.
Set-TerminalIconsColorTheme | **DEPRECATED** Set the Terminal-Icons color theme.
Set-TerminalIconsIconTheme  | **DEPRECATED** Set the Terminal-Icons icon theme.
Set-TerminalIconsTheme      | Set the Terminal-Icons icon and/or color theme.
Show-TerminalIconsTheme     | List example directories and files to show the currently applied color and icon themes.

## Screenshots

```powershell
Get-ChildItem -Path . -Force
```

![Screenshot 1](./media/screenshot.png)

## Tips

If using the default console in Windows and not something like VSCode, ConEmu, Terminus, etc., you may have issues getting a nerd font to be recognized correctly.
Try following this [quick guide](https://gist.github.com/markwragg/6301bfcd56ce86c3de2bd7e2f09a8839) by [Mark Wragg](https://twitter.com/markwragg).
[Issue #269](https://github.com/ryanoasis/nerd-fonts/issues/269) on Nerd Fonts has more information.

## Contributions

Any ideas on how to improve this module are welcome.
If you have ideas for an appropriate [glyph](http://nerdfonts.com/#cheat-sheet) to display for a well-known folder or file, or a particular file extension, please raise an [issue](https://github.com/joshuahills/terminal-icons-fast/issues/new).
If you'd like to submit an entirely new color or icon theme, take a look at the existing ones [here](https://github.com/joshuahills/terminal-icons-fast/tree/main/Terminal-Icons-Fast/Data/colorThemes) and [here](https://github.com/joshuahills/terminal-icons-fast/tree/main/Terminal-Icons-Fast/Data/iconThemes), create your new file(s) named what ever you like, and submit a pull request.

[github-actions-badge]: https://github.com/joshuahills/terminal-icons-fast/workflows/CI/badge.svg
[github-actions-build]: https://github.com/joshuahills/terminal-icons-fast/actions
[psgallery-badge]:      https://img.shields.io/powershellgallery/dt/terminal-icons-fast.svg
[psgallery]:            https://www.powershellgallery.com/packages/terminal-icons-fast
[license-badge]:        https://img.shields.io/github/license/joshuahills/terminal-icons-fast.svg
[license]:              ./LICENSE
