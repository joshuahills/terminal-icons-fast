function Initialize-Preferences {
    [OutputType([void])]
    [CmdletBinding()]
    param()

    # Load preferences and set the current theme, unless that has already been done
    if ($null -eq $script:prefs) {
        $script:prefs = Import-Preferences
        $script:userThemeData.CurrentIconTheme  = $script:prefs.CurrentIconTheme
        $script:userThemeData.CurrentColorTheme = $script:prefs.CurrentColorTheme
    }
}
