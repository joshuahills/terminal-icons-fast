Describe 'Lazy loading' {
    BeforeAll {
        # Use an empty theme storage directory, and a separate copy of the module state
        $script:savedAppData = $env:APPDATA
        $script:savedXdg     = $env:XDG_CONFIG_HOME
        $env:APPDATA         = "$TestDrive"
        $env:XDG_CONFIG_HOME = "$TestDrive"
        $script:storage      = [IO.Path]::Combine("$TestDrive", 'powershell', 'Community', 'Terminal-Icons')
        $script:manifest     = Join-Path (Get-Module Terminal-Icons-Fast).ModuleBase 'Terminal-Icons-Fast.psd1'
    }

    BeforeEach {
        Remove-Item $storage -Recurse -Force -ErrorAction Ignore
        Import-Module $manifest -Force
    }

    AfterAll {
        $env:APPDATA         = $savedAppData
        $env:XDG_CONFIG_HOME = $savedXdg
        Import-Module $manifest -Force
    }

    It 'Importing the module does not load themes or write files' {
        Test-Path $storage | Should -Be $false
        InModuleScope 'Terminal-Icons-Fast' {
            $script:userThemeData.Themes.Color.Count | Should -Be 0
            $script:userThemeData.Themes.Icon.Count  | Should -Be 0
        }
    }

    It 'Formatting only loads the current theme' {
        [IO.FileInfo]::new('test.ps1') | Format-TerminalIcons | Should -Match '38;2;'
        InModuleScope 'Terminal-Icons-Fast' {
            @($script:userThemeData.Themes.Color.Keys) | Should -Be 'devblackops'
        }
    }

    It 'Returns all builtin themes after only one was loaded' {
        $null = [IO.FileInfo]::new('test.ps1') | Format-TerminalIcons
        (Get-TerminalIconsColorTheme).Keys | Sort-Object | Should -Be @('devblackops', 'devblackops_light', 'dracula')
    }

    It 'Finds every glyph, with the same value as the full list' {
        $glyphs = Get-TerminalIconsGlyphs
        $glyphs.Count | Should -BeGreaterThan 9000
        InModuleScope 'Terminal-Icons-Fast' -Parameters @{ glyphs = $glyphs } {
            param($glyphs)
            $wrong = @($glyphs.Where({ (Get-Glyph $_.Name) -cne $_.Value }))
            $wrong.Name | Should -BeNullOrEmpty
            Get-Glyph 'nf-does-not-exist' | Should -BeNullOrEmpty
        }
    }

    It 'Keeps the selected custom theme in the next session' {
        Add-TerminalIconsColorTheme -Path $PSScriptRoot/../MyAwesomeColorTheme.psd1
        Set-TerminalIconsTheme -ColorTheme MyAwesomeTheme
        $before = [IO.FileInfo]::new('test.ps1') | Format-TerminalIcons

        Import-Module $manifest -Force
        [IO.FileInfo]::new('test.ps1') | Format-TerminalIcons | Should -Be $before
        (Get-TerminalIconsTheme).Color.Name | Should -Be 'MyAwesomeTheme'
    }

    It 'Does not bring back a theme removed in this session' {
        Remove-TerminalIconsTheme -ColorTheme dracula -Force -ErrorAction Stop
        (Get-TerminalIconsColorTheme).Keys | Should -Not -Contain 'dracula'
    }

    It 'Recovers from an invalid preferences file' {
        $null = New-Item $storage -ItemType Directory -Force
        $prefsPath = Join-Path $storage 'prefs.xml'
        Set-Content $prefsPath 'not xml'
        [IO.FileInfo]::new('test.ps1') | Format-TerminalIcons -WarningAction SilentlyContinue | Should -Match '38;2;'
        (Import-Clixml $prefsPath).CurrentColorTheme | Should -Be 'devblackops'
    }

    It 'Migrates themes using the separate migration data' {
        $path = Join-Path "$TestDrive" 'old.psd1'
        Set-Content $path "@{ a = 'nf-mdi-access_point' }"
        Invoke-TerminalIconsThemeMigration -Path $path | Should -Match "'nf-md-access_point'"
    }
}
