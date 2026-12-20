function Import-BuiltinTheme {
    [OutputType([hashtable])]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [ValidateSet('Color', 'Icon')]
        [string]$Type
    )

    $theme = Import-PowerShellDataFile -LiteralPath $Path
    if ($Type -eq 'Color') {
        $theme.Types.Directories[''] = $script:colorReset
        $theme.Types.Files['']       = $script:colorReset
    }
    $theme
}
