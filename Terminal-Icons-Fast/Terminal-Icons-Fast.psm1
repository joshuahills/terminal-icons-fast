# Dot source public/private functions
# $public  = @(Get-ChildItem -Path ([IO.Path]::Combine($PSScriptRoot, 'Public/*.ps1'))  -Recurse -ErrorAction Stop)
# $private = @(Get-ChildItem -Path ([IO.Path]::Combine($PSScriptRoot, 'Private/*.ps1')) -Recurse -ErrorAction Stop)
# @($public + $private).ForEach({
#     try {
#         . $_.FullName
#     } catch {
#         throw $_
#         $PSCmdlet.ThrowTerminatingError("Unable to dot source [$($import.FullName)]")
#     }
# })

# This runs on every import, which usually means every time a shell is started, so it needs to stay fast.
# Preferences, themes and glyphs are loaded by these functions when they are first needed:
#   Initialize-Preferences, Import-Theme, Get-Glyph
# Use tools/Measure-ModulePerformance.ps1 to check the effect of any changes.
$moduleRoot    = $PSScriptRoot
$escape        = [char]27
$colorReset    = "${escape}[0m"
$defaultTheme  = 'devblackops'
$prefs         = $null
$userThemeData = @{
    CurrentIconTheme  = $null
    CurrentColorTheme = $null
    Themes = @{
        Color = @{}
        Icon  = @{}
    }
}

# Theme types for which every available theme has been loaded
$allThemesLoaded = @{}

# Escape sequences of the colors used so far, by RGB value
$colorSequences = @{}

# Glyphs that have been looked up, and the text of the file they come from
$glyphs    = @{}
$glyphText = $null

# Export-ModuleMember -Function $public.Basename

# The module name is included because it avoids a slow search for the command when no other module is loaded yet
Microsoft.PowerShell.Utility\Update-FormatData -Prepend ([IO.Path]::Combine($moduleRoot, 'Terminal-Icons-Fast.format.ps1xml'))
