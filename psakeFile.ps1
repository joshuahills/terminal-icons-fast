properties {
    # Build settings
    $PSBPreference.Build.CompileModule   = $true
    $PSBPreference.Build.CopyDirectories = @('Data')
    # The license has to be included in every copy of the module
    $PSBPreference.Build.CompileHeader   = "<#`n$([IO.File]::ReadAllText("$PSScriptRoot/LICENSE").Trim())`n#>`n" + @'
using namespace System.Management.Automation
using namespace System.Collections.ObjectModel
'@

    # Help settings. The default is the language of the computer running the build
    $PSBPreference.Help.DefaultLocale    = 'en-US'

    # Test settings
    $PSBPreference.Test.ImportModule                =   $true
    $PSBPreference.Test.OutputFile                  = [IO.Path]::Combine($PSBPreference.Build.OutDir, 'testResults.xml')
    $PSBPreference.Test.ScriptAnalysis.SettingsPath = [IO.Path]::Combine($PSBPreference.Test.RootDir, 'ScriptAnalyzerSettings.psd1')

    # Publish settings
    if ($galleryApiKey) {
        $PSBPreference.Publish.PSRepositoryApiKey = $galleryApiKey.GetNetworkCredential().password
    }
}

task default -depends Test

# Only the first task to use -FromModule can have a preaction or postaction. psake ignores them on any others
task Pester -FromModule PowerShellBuild -Version '0.6.1' -preaction {Remove-Module Terminal-Icons-Fast -ErrorAction SilentlyContinue} -postaction {
    # PowerShellBuild 0.6.1 never notices failed tests, so check the results here
    [xml]$testResults = Get-Content $PSBPreference.Test.OutputFile -Raw
    $failed = [int]$testResults.'test-results'.failures + [int]$testResults.'test-results'.errors
    if ([int]$testResults.'test-results'.total -eq 0) {
        throw 'No Pester tests were run'
    }
    if ($failed -gt 0) {
        throw "$failed Pester test(s) failed"
    }
}

# platyPS doesn't know that ProgressAction (added in PowerShell 7.4) is a common parameter, so remove it from the help
TaskTearDown {
    param($task)

    if ($task.Name -eq 'GenerateMarkdown') {
        foreach ($file in Get-ChildItem $PSBPreference.Docs.RootDir -Filter *.md -Recurse) {
            $text    = [IO.File]::ReadAllText($file.FullName)
            $cleaned = $text -replace '(?s)### -ProgressAction\r?\n.*?(?=### )' -replace ' ?\[-ProgressAction <ActionPreference>\]'
            if ($cleaned -cne $text) {
                [IO.File]::WriteAllText($file.FullName, $cleaned)
            }
        }
    }
}
task UpdateGlyphs {
    Import-Module PowerHtml

    $cheatsheet = 'https://www.nerdfonts.com/cheat-sheet'
    $parsedHtml = Invoke-WebRequest $cheatsheet | ConvertFrom-Html
    $glyphs     = $parsedHtml.SelectNodes("//div[@class='class-name']").ForEach({
        [pscustomobject]@{
            name      = $_.InnerText
            codePoint = $_.NextSibling[0].InnerText
        }
    })

    $sb = [Text.StringBuilder]::new()
    $sb.AppendLine('@{') > $null
    $glyphs.ForEach({
        $icon = [char][int]"0x$($_.codePoint)"
        $sb.AppendFormat("    '{0}' = '{1}'`n", $_.Name, $icon ) > $null
    })
    $sb.AppendLine('}') > $null

    $now = [int][double]::Parse((Get-Date -UFormat %s))
    $fileName = "$PSScriptRoot/Terminal-Icons-Fast/Data/glyphs_$now.ps1"
    $sb.ToString().Trim() | Out-File $fileName -Encoding utf8

} -description 'Create a list of glyphs, sourced from nerdfonts.com'

task InstallAct {
    if (-not (Get-Command -Name act -CommandType Application -ErrorAction SilentlyContinue)) {
        if ($IsWindows) {
            choco install act-cli
        } elseif ($IsLinux) {
            curl https://raw.githubusercontent.com/nektos/act/master/install.sh | sudo bash
        } elseIf ($IsMacOS) {
            brew install nektos/tap/act
        }
    } else {
        'act already installed'
    }
}

task TestGHAction -depends Build, InstallAct  {
    act -j test -P ubuntu-latest=nektos/act-environments-ubuntu:18.04
}
