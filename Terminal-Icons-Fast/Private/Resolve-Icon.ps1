function Resolve-Icon {
    [OutputType([hashtable])]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, ValueFromPipeline)]
        [IO.FileSystemInfo]$FileInfo,

        [string]$IconTheme,

        [string]$ColorTheme
    )

    # This runs for every item in a directory listing, so it avoids function calls and
    # anything else that is slow unless it's needed for this item.
    begin {
        if ($null -eq $script:prefs) {
            Initialize-Preferences
        }
        if (-not $PSBoundParameters.ContainsKey('IconTheme')) {
            $IconTheme = $script:userThemeData.CurrentIconTheme
        }
        if (-not $PSBoundParameters.ContainsKey('ColorTheme')) {
            $ColorTheme = $script:userThemeData.CurrentColorTheme
        }

        $icons = $script:userThemeData.Themes.Icon[$IconTheme]
        if (-not $icons -and $IconTheme) {
            Import-Theme -Type Icon -Name $IconTheme
            $icons = $script:userThemeData.Themes.Icon[$IconTheme]
        }
        $colors = $script:userThemeData.Themes.Color[$ColorTheme]
        if (-not $colors -and $ColorTheme) {
            Import-Theme -Type Color -Name $ColorTheme
            $colors = $script:userThemeData.Themes.Color[$ColorTheme]
        }
    }

    process {
        $name        = $FileInfo.Name
        $isDirectory = $FileInfo -is [IO.DirectoryInfo]
        $iconName    = $null
        $rgb         = $null
        $color       = $script:colorReset
        $target      = ''

        if ($isDirectory) {
            $iconMap  = $icons.Types.Directories
            $colorMap = $colors.Types.Directories
        } else {
            $iconMap  = $icons.Types.Files
            $colorMap = $colors.Types.Files
        }

        # Only reparse points can be a symlink or junction. LinkType is slow, so don't get it for anything else
        $linkType = $null
        if ($FileInfo.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            $linkType = switch ($FileInfo.LinkType) {
                'Junction'     { 'junction' }
                'SymbolicLink' { 'symlink' }
            }
        }

        if ($linkType) {
            if ($icons) {
                $iconName = $iconMap[$linkType]
            }
            if ($colors) {
                $rgb = $colorMap[$linkType]
            }
            $color  = ''
            $target = ' ' + (Get-Glyph 'nf-md-arrow_right_thick') + ' ' + $FileInfo.Target
        } else {
            $extension     = $FileInfo.Extension
            $fullExtension = $null
            if (-not $isDirectory) {
                # Used when there are multiple extensions, and the last one isn't known
                $firstDot = $name.IndexOf([char]'.')
                if ($firstDot -ne -1) {
                    $fullExtension = $name.Substring($firstDot)
                }
            }

            if ($icons) {
                $iconName = $iconMap.WellKnown[$name]
                if (-not $iconName) {
                    if ($isDirectory) {
                        $iconName = $iconMap[$name]
                    } elseif ($iconMap.ContainsKey($extension)) {
                        $iconName = $iconMap[$extension]
                    } elseif ($fullExtension) {
                        $iconName = $iconMap[$fullExtension]
                    }
                    if (-not $iconName) {
                        $iconName = $iconMap['']
                    }

                    # Fallback if everything has gone horribly wrong
                    if (-not $iconName) {
                        $iconName = if ($isDirectory) { 'nf-oct-file_directory' } else { 'nf-fa-file' }
                    }
                }
            }

            if ($colors) {
                $rgb = $colorMap.WellKnown[$name]
                if (-not $rgb) {
                    if ($isDirectory) {
                        $rgb = $colorMap[$name]
                    } elseif ($extension -and $colorMap.ContainsKey($extension)) {
                        $rgb = $colorMap[$extension]
                    } elseif ($fullExtension) {
                        $rgb = $colorMap[$fullExtension]
                    }
                }
            }
        }

        # Convert each color to an escape sequence the first time it's used
        if ($rgb) {
            $key = "$rgb"
            if (-not $script:colorSequences.ContainsKey($key)) {
                $sequence = ConvertFrom-RGBColor -RGB $key
                $script:colorSequences[$key] = if ($sequence) { $sequence } else { $script:colorReset }
            }
            $color = $script:colorSequences[$key]
        }

        $icon = $null
        if ($iconName) {
            $icon = $script:glyphs[$iconName]
            if (-not $icon) {
                $icon = Get-Glyph $iconName
            }
        }

        @{
            Icon   = $icon
            Color  = $color
            Target = $target
        }
    }
}
