function Invoke-TerminalIconsThemeMigration {
    <#
    .SYNOPSIS
        Used to migrate your terminal icon themes to Nerd Fonts v3.
    .DESCRIPTION
        Used to migrate your terminal icon themes to Nerd Fonts v3.
    .PARAMETER Path
        The path to the Terminal-Icons icon theme file.
    .PARAMETER LiteralPath
        The literal path to the Terminal-Icons icon theme file.
    .EXAMPLE
        PS> Invoke-TerminalIconsThemeMigration -Path ./my_icon_theme.psd1 | Out-File ./migrated_icon_theme.psd1

        Loads the theme, migrates classes and then saves the newly migrated theme using the Out-File command.
    .INPUTS
        None.
    .OUTPUTS
        System.String

        The theme that has been fully migrated.
    .LINK
        Invoke-TerminalIconsThemeMigration
    .LINK
        Invoke-TerminalIconsThemeMigration
    #>
    param(
        [Parameter(
            Mandatory,
            ParameterSetName = 'Path',
            Position = 0,
            ValueFromPipeline,
            ValueFromPipelineByPropertyName
        )]
        [ValidateNotNullOrEmpty()]
        [SupportsWildcards()]
        [string[]]$Path,

        [Parameter(
            Mandatory,
            ParameterSetName = 'LiteralPath',
            Position = 0,
            ValueFromPipelineByPropertyName
        )]
        [ValidateNotNullOrEmpty()]
        [Alias('PSPath')]
        [string[]]$LiteralPath
    )
    $migrationData = . $moduleRoot/Data/glyphMigration.ps1
    $MigrationMap  = $migrationData.MigrationMap
    $RemovedGlyphs = $migrationData.RemovedGlyphs

    # Resolve path(s)
    if ($PSCmdlet.ParameterSetName -eq 'Path') {
        $paths = Resolve-Path -Path $Path | Select-Object -ExpandProperty Path
    } elseif ($PSCmdlet.ParameterSetName -eq 'LiteralPath') {
        $paths = Resolve-Path -LiteralPath $LiteralPath | Select-Object -ExpandProperty Path
    }

    foreach ($resolvedPath in $paths) {
        if (Test-Path $resolvedPath) {
            $item = Get-Item -LiteralPath $resolvedPath

            $Theme = Get-Content $item -Raw

            foreach ($OldGlyph in $MigrationMap.Keys) {
                $Theme = $Theme -replace "('|`")$OldGlyph('|`")", "`$1$($MigrationMap[$OldGlyph])`$2"
            }

            $GlyphsWithNoAutoMigration = @()
            foreach ($OldGlyph in $RemovedGlyphs) {
                if ($Theme -match $OldGlyph) {
                    $GlyphsWithNoAutoMigration += $OldGlyph
                }
            }

            if ($GlyphsWithNoAutoMigration.Count -gt 0) {
                Write-Warning "The following glyphs were found to be present in your theme and do not have any auto-migration path. Please find a replacement for them yourself:`r`n`r`n$($GlyphsWithNoAutoMigration -join "`r`n")"
            }

            return $Theme
        } else {
            Write-Error "Path [$resolvedPath] is not valid."
        }
    }
}
