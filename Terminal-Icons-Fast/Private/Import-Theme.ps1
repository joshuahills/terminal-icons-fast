function Import-Theme {
    [OutputType([void])]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('Color', 'Icon')]
        [string]$Type,

        # Only make sure that this theme is loaded. All themes are loaded by default
        [string]$Name
    )

    $themes = $script:userThemeData.Themes[$Type]
    if ($script:allThemesLoaded[$Type] -or ($Name -and $themes.ContainsKey($Name))) {
        return
    }

    $suffix      = "_$($Type.ToLower()).xml"
    $builtinPath = [IO.Path]::Combine($script:moduleRoot, 'Data', "$($Type.ToLower())Themes")
    $userPath    = Get-ThemeStoragePath

    # Themes are stored in a file with the same name, so there's usually no need to read the others
    if ($Name) {
        $theme = $null
        if ([IO.File]::Exists("$builtinPath/$Name.psd1")) {
            $theme = Import-BuiltinTheme -Path "$builtinPath/$Name.psd1" -Type $Type
        } elseif ([IO.File]::Exists("$userPath/$Name$suffix")) {
            $theme = Import-Clixml -LiteralPath "$userPath/$Name$suffix"
        }
        if ($theme -and $theme.Name -eq $Name) {
            $themes[$theme.Name] = $theme
            return
        }
    }

    # Never replace a theme that is already loaded, as it may have been modified in this session
    foreach ($file in [IO.Directory]::GetFiles($builtinPath, '*.psd1')) {
        if (-not $themes.ContainsKey([IO.Path]::GetFileNameWithoutExtension($file))) {
            $theme = Import-BuiltinTheme -Path $file -Type $Type
            $themes[$theme.Name] = $theme
        }
    }

    # Builtin themes take precedence over user themes with the same name. Copies of the builtin themes
    # are common, as they were saved on every import by Terminal-Icons v0.11.0 and earlier.
    # We're ignoring the old 'theme.xml' from Terminal-Icons v0.3.1 and earlier
    if ($userPath) {
        foreach ($file in [IO.Directory]::GetFiles($userPath, "*$suffix")) {
            $fileName = [IO.Path]::GetFileName($file)
            if (-not $themes.ContainsKey($fileName.Substring(0, $fileName.Length - $suffix.Length))) {
                $theme = Import-Clixml -LiteralPath $file
                if ($theme.Name -and -not $themes.ContainsKey($theme.Name)) {
                    $themes[$theme.Name] = $theme
                }
            }
        }
    }

    $script:allThemesLoaded[$Type] = $true
}
