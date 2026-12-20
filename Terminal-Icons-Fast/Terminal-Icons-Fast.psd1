@{
    RootModule        = 'Terminal-Icons-Fast.psm1'
    ModuleVersion     = '1.1.0'
    GUID              = '669b146f-a22c-4d67-af0c-256bcc165248'
    Author            = 'Josh Hills'
    CompanyName       = 'Josh Hills'
    Copyright         = '(c) 2019 Brandon Olin, (c) 2026 Josh Hills. Released under the MIT License.'
    Description       = 'A fork of Terminal-Icons by Brandon Olin that imports several times faster. Adds file and folder icons to the terminal based on name or extension. Use it in place of Terminal-Icons: do not import both.'
    PowerShellVersion = '5.1'
    # PowerShellHostName = ''
    # PowerShellHostVersion = ''
    RequiredModules = @()
    FunctionsToExport = @()
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags         = @('Color', 'Terminal', 'Console', 'NerdFonts', 'Icon')
            LicenseUri   = 'https://raw.githubusercontent.com/joshuahills/terminal-icons-fast/main/LICENSE'
            ProjectUri   = 'https://github.com/joshuahills/terminal-icons-fast'
            IconUri      = 'https://github.com/joshuahills/terminal-icons-fast/raw/main/media/icon_256.png'
            ReleaseNotes = 'https://raw.githubusercontent.com/joshuahills/terminal-icons-fast/main/CHANGELOG.md'
        }
    }
}
