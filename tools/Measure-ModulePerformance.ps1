<#
.SYNOPSIS
    Benchmarks Terminal-Icons-Fast import time and formatting speed.
.DESCRIPTION
    Every sample runs in a new "-NoProfile" PowerShell process, because module import is dominated by one-off
    costs (parsing, JIT, type loading) which disappear when a module is re-imported into the same session.

    The module source can't be imported until it has been compiled into a single .psm1, so each variant is first
    assembled into a temporary directory in the same way that PowerShellBuild does it.

    The theme storage directory is redirected to a temporary directory. Your own preferences and themes are never
    read or written. Samples of different variants are interleaved so background noise affects them equally.

    Reported metrics (milliseconds):
      FirstRun     Import-Module when the theme storage directory is empty
      Import       Import-Module on every later run. This is the cost added to your profile
      FirstFormat  Formatting the first item, including any work deferred by the import
      Ready        Import + FirstFormat of the same process, to show that deferred work isn't just hidden
      Format1000   Formatting 1000 files and folders with Format-TerminalIcons
      List1000     Displaying the same 1000 items as a table, like a directory listing
.PARAMETER CompareRef
    Git ref(s) (commit, branch, tag) to benchmark against the working tree. The first one is the baseline.
.PARAMETER ModulePath
    Path(s) of already built module manifests to include, such as the version installed from the PowerShell Gallery.
.PARAMETER Iterations
    Number of samples to take of each variant.
.PARAMETER Shell
    PowerShell executable used to run the samples. Use 'powershell' to test Windows PowerShell 5.1.
.PARAMETER UserThemes
    Number of custom color and icon themes to put in the theme storage directory.
.PARAMETER Phases
    Also time each top level statement of the module, to show where the import time goes.
.PARAMETER Verify
    Also check that each variant produces exactly the same output as the first one, for every name and extension
    known to each theme. Differences are expected if the variants don't contain the same theme data.
.PARAMETER OutFile
    Save the raw samples to this path as JSON.
.EXAMPLE
    ./tools/Measure-ModulePerformance.ps1 -Phases

    Benchmark the working tree and show the slowest parts of the import.
.EXAMPLE
    ./tools/Measure-ModulePerformance.ps1 -CompareRef main -Iterations 20 -Verify

    Compare the working tree with the main branch, and check that icons and colors haven't changed.
#>
[CmdletBinding()]
param(
    [string[]]$CompareRef = @(),

    [string[]]$ModulePath = @(),

    [ValidateRange(1, 1000)]
    [int]$Iterations = 10,

    [string]$Shell = (Get-Process -Id $PID).Path,

    [ValidateRange(0, 100)]
    [int]$UserThemes = 0,

    [switch]$Phases,

    [switch]$Verify,

    [string]$OutFile
)

$ErrorActionPreference = 'Stop'
$moduleName = 'Terminal-Icons-Fast'
$repoRoot   = Split-Path $PSScriptRoot -Parent
$utf8       = [Text.UTF8Encoding]::new($false)
$workDir    = Join-Path ([IO.Path]::GetTempPath()) "$moduleName-bench-$([guid]::NewGuid().ToString('N').Substring(0, 8))"

# Assemble module source into an importable module, and return the path to its manifest
function Build-Variant {
    param([string]$SourceDir, [string]$Destination)

    # Versions from before the fork have a different name
    $moduleName = Split-Path $SourceDir -Leaf
    New-Item $Destination -ItemType Directory -Force > $null
    Copy-Item (Join-Path $SourceDir 'Data') $Destination -Recurse
    Copy-Item (Join-Path $SourceDir "$moduleName.format.ps1xml") $Destination

    $public = @(Get-ChildItem (Join-Path $SourceDir 'Public') -Filter *.ps1)
    $files  = @(Get-ChildItem (Join-Path $SourceDir 'Private') -Filter *.ps1) + $public +
        @(Get-Item (Join-Path $SourceDir "$moduleName.psm1"))
    $code   = @(
        'using namespace System.Management.Automation'
        'using namespace System.Collections.ObjectModel'
        $files.ForEach({ [IO.File]::ReadAllText($_.FullName) })
    ) -join "`n"
    [IO.File]::WriteAllText((Join-Path $Destination "$moduleName.psm1"), $code, $utf8)

    $exports  = "FunctionsToExport = @('$($public.BaseName -join "','")')"
    $manifest = [IO.File]::ReadAllText((Join-Path $SourceDir "$moduleName.psd1")) -replace 'FunctionsToExport\s*=\s*@\(\)', $exports
    $path     = Join-Path $Destination "$moduleName.psd1"
    [IO.File]::WriteAllText($path, $manifest, $utf8)
    $path
}

# Copy a built module, adding a timestamp after each top level statement
function Build-PhaseVariant {
    param([string]$Manifest, [string]$Destination)

    $moduleName = [IO.Path]::GetFileNameWithoutExtension($Manifest)
    Copy-Item (Split-Path $Manifest) $Destination -Recurse
    $psm1  = Join-Path $Destination "$moduleName.psm1"
    $code  = [IO.File]::ReadAllText($psm1)
    $ast   = [Management.Automation.Language.Parser]::ParseInput($code, [ref]$null, [ref]$null)
    $steps = @($ast.EndBlock.Statements.Where({ $_ -isnot [Management.Automation.Language.FunctionDefinitionAst] }))

    $sb   = [Text.StringBuilder]::new($code)
    $mark = '$global:benchMarks.Add([Diagnostics.Stopwatch]::GetTimestamp())'
    for ($i = $steps.Count - 1; $i -ge 0; $i--) {
        $sb.Insert($steps[$i].Extent.EndOffset, "`n$mark`n") > $null
    }
    if ($steps.Count) {
        $sb.Insert($steps[0].Extent.StartOffset, "$mark`n") > $null
    }
    [IO.File]::WriteAllText($psm1, $sb.ToString(), $utf8)

    [pscustomobject]@{
        Manifest = Join-Path $Destination "$moduleName.psd1"
        Labels   = @('(parse module, define functions)') + $steps.ForEach({
            $text = ($_.Extent.Text -replace '\s+', ' ')
            if ($text.Length -gt 90) { $text.Substring(0, 87) + '...' } else { $text }
        }) + @('(finish import)')
    }
}

# Runs inside the child process
$childScript = @'
param([string]$Manifest, [string]$Mode, [string]$ResultPath)
$ErrorActionPreference = 'Stop'
$global:benchMarks = [Collections.Generic.List[long]]::new()
$start = [Diagnostics.Stopwatch]::GetTimestamp()
Import-Module $Manifest
$end = [Diagnostics.Stopwatch]::GetTimestamp()
$msPerTick = 1000 / [Diagnostics.Stopwatch]::Frequency

if ($Mode -eq 'Verify') {
    $lines = [Collections.Generic.List[string]]::new()
    # Format some items before anything else has had a chance to load the other themes
    'a.ps1', 'LICENSE', 'b' | ForEach-Object { $lines.Add("first $([IO.FileInfo]::new($_) | Format-TerminalIcons)") }
    $colorNames = @((Get-TerminalIconsColorTheme).Keys | Sort-Object)
    $iconNames  = @((Get-TerminalIconsIconTheme).Keys | Sort-Object)
    $themes = @((Get-TerminalIconsColorTheme).Values) + @((Get-TerminalIconsIconTheme).Values)
    $dirs  = @('some-folder') + @($themes.ForEach({ $_.Types.Directories.WellKnown.Keys })) | Sort-Object -Unique
    $files = @('some-file', 'a.unknownext', 'x.y.unknownext') + @($themes.ForEach({
        $_.Types.Files.WellKnown.Keys
        $_.Types.Files.Keys.Where({ $_ -like '.*' }).ForEach({ "example$_" })
    })) | Sort-Object -Unique
    # Use real items, as Get-ChildItem adds properties which are missing from a new FileInfo or DirectoryInfo
    $root = Join-Path (Split-Path $ResultPath) 'verify-items'
    Remove-Item $root -Recurse -Force -ErrorAction Ignore
    foreach ($dir in $dirs) { $null = [IO.Directory]::CreateDirectory("$root/dirs/$dir") }
    $null = [IO.Directory]::CreateDirectory("$root/files")
    foreach ($name in $files) { [IO.File]::WriteAllText("$root/files/$name", '') }
    $linkType = if ($env:OS -eq 'Windows_NT') { 'Junction' } else { 'SymbolicLink' }
    $null = New-Item "$root/dirs/a-link" -ItemType $linkType -Value "$root/files"
    $items = @(Get-ChildItem "$root/dirs" -Force) + @(Get-ChildItem "$root/files" -Force)
    $items | Format-TerminalIcons | ForEach-Object { $lines.Add("default $_") }
    foreach ($icon in $iconNames) {
        foreach ($color in $colorNames) {
            Set-TerminalIconsTheme -IconTheme $icon -ColorTheme $color -Force
            $items | Format-TerminalIcons | ForEach-Object { $lines.Add("$icon/$color $_") }
        }
    }
    Set-TerminalIconsTheme -DisableIconTheme
    $items | Format-TerminalIcons | ForEach-Object { $lines.Add("noicon $_") }
    Set-TerminalIconsTheme -DisableColorTheme
    $items | Format-TerminalIcons | ForEach-Object { $lines.Add("notheme $_") }
    $lines.Add("glyphs $(@(Get-TerminalIconsGlyphs).Count)")
    [IO.File]::WriteAllLines($ResultPath, $lines)
    return
}

$items = @(Get-ChildItem (Join-Path (Split-Path $ResultPath) 'items'))
$file  = $items[0]
$t0 = [Diagnostics.Stopwatch]::GetTimestamp()
$null = Format-TerminalIcons $file
$t1 = [Diagnostics.Stopwatch]::GetTimestamp()
$t2 = [Diagnostics.Stopwatch]::GetTimestamp()
foreach ($item in $items) { $null = Format-TerminalIcons $item }
$t3 = [Diagnostics.Stopwatch]::GetTimestamp()
$null = $items | Format-Table | Out-String
$t4 = [Diagnostics.Stopwatch]::GetTimestamp()

$previous = $start
$steps = @(foreach ($m in @($global:benchMarks) + $end) { ($m - $previous) * $msPerTick; $previous = $m })
@{
    Import      = ($end - $start) * $msPerTick
    FirstFormat = ($t1 - $t0) * $msPerTick
    Ready       = ($end - $start + $t1 - $t0) * $msPerTick
    Format1000  = ($t3 - $t2) * $msPerTick
    List1000    = ($t4 - $t3) * $msPerTick
    Steps       = $steps
} | ConvertTo-Json | Set-Content $ResultPath
'@

function Invoke-Sample {
    param([string]$Manifest, [string]$Storage, [string]$Mode = 'Time')

    $resultPath = Join-Path $workDir 'result.txt'
    Remove-Item $resultPath -ErrorAction Ignore
    $saved = @{ APPDATA = $env:APPDATA; XDG_CONFIG_HOME = $env:XDG_CONFIG_HOME; PSModulePath = $env:PSModulePath }
    try {
        # Redirect the theme storage directory (Windows and Linux/macOS respectively)
        $env:APPDATA         = $Storage
        $env:XDG_CONFIG_HOME = $Storage
        # Don't leak this edition's module path into a different edition of PowerShell
        if ($Shell -ne (Get-Process -Id $PID).Path) { $env:PSModulePath = $null }
        $output = & $Shell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $childPath $Manifest $Mode $resultPath 2>&1
    } finally {
        foreach ($name in $saved.Keys) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
    }
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $resultPath)) {
        throw "Benchmark process failed for [$Manifest]:`n$($output | Out-String)"
    }
    if ($Mode -eq 'Verify') {
        , [IO.File]::ReadAllLines($resultPath)
    } else {
        Get-Content $resultPath -Raw | ConvertFrom-Json
    }
}

# Create a theme storage directory, containing only the custom themes
function New-Storage {
    param([string]$Path)

    $themeDir = [IO.Path]::Combine($Path, 'powershell', 'Community', 'Terminal-Icons')
    New-Item $themeDir -ItemType Directory -Force > $null
    for ($i = 1; $i -le $UserThemes; $i++) {
        foreach ($type in 'color', 'icon') {
            $theme = Import-PowerShellDataFile ([IO.Path]::Combine($repoRoot, $moduleName, 'Data', "${type}Themes", 'devblackops.psd1'))
            $theme.Name = "custom$i"
            $theme | Export-Clixml (Join-Path $themeDir "custom${i}_$type.xml")
        }
    }
    $Path
}

function Get-Median {
    param([double[]]$Values)

    $sorted = @($Values | Sort-Object)
    $mid    = [int][Math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) { $sorted[$mid] } else { ($sorted[$mid - 1] + $sorted[$mid]) / 2 }
}

try {
    New-Item $workDir -ItemType Directory > $null
    $childPath = Join-Path $workDir 'child.ps1'
    [IO.File]::WriteAllText($childPath, $childScript, $utf8)

    # Create the files used for the formatting benchmarks
    $itemDir = (New-Item (Join-Path $workDir 'items') -ItemType Directory).FullName
    $names   = 'a{0}.ps1', 'b{0}.md', 'c{0}.unknown', 'LICENSE{0}', 'd{0}.tar.gz', 'e{0}.json', 'f{0}', 'g{0}.cs', 'h{0}.x.y'
    foreach ($i in 1..100) {
        foreach ($name in $names) { [IO.File]::WriteAllText((Join-Path $itemDir ($name -f $i)), '') }
        $null = [IO.Directory]::CreateDirectory((Join-Path $itemDir "folder$i"))
    }

    # Build the variants
    $variants = [Collections.Generic.List[object]]::new()
    foreach ($ref in $CompareRef) {
        $dir = Join-Path $workDir "src$($variants.Count)"
        $zip = "$dir.zip"
        $refName = if (git -C $repoRoot ls-tree --name-only $ref "$moduleName/") { $moduleName } else { 'Terminal-Icons' }
        git -C $repoRoot archive --format=zip -o $zip $ref $refName
        if ($LASTEXITCODE -ne 0) { throw "Unable to read [$ref] from git." }
        Expand-Archive $zip $dir
        $manifest = Build-Variant (Join-Path $dir $refName) ([IO.Path]::Combine($workDir, "v$($variants.Count)", $moduleName))
        $variants.Add([pscustomobject]@{ Name = $ref; Manifest = $manifest })
    }
    foreach ($path in $ModulePath) {
        $item = Get-Item -LiteralPath $path
        $variants.Add([pscustomobject]@{ Name = "$($item.Directory.Name) (built)"; Manifest = $item.FullName })
    }
    $manifest = Build-Variant (Join-Path $repoRoot $moduleName) ([IO.Path]::Combine($workDir, "v$($variants.Count)", $moduleName))
    $variants.Add([pscustomobject]@{ Name = 'working tree'; Manifest = $manifest })

    foreach ($v in $variants) {
        $v | Add-Member Storage (New-Storage (Join-Path $workDir "storage$($variants.IndexOf($v))"))
        $v | Add-Member FirstRun (Invoke-Sample $v.Manifest $v.Storage).Import
        $v | Add-Member Samples ([Collections.Generic.List[object]]::new())
    }

    for ($i = 1; $i -le $Iterations; $i++) {
        Write-Progress -Activity "Benchmarking $moduleName" -Status "Iteration $i of $Iterations" -PercentComplete (100 * ($i - 1) / $Iterations)
        foreach ($v in $variants) {
            $v.Samples.Add((Invoke-Sample $v.Manifest $v.Storage))
        }
    }
    Write-Progress -Activity "Benchmarking $moduleName" -Completed

    # Report
    $baseline = Get-Median $variants[0].Samples.Import
    "Median of $Iterations runs, in milliseconds. Shell: $Shell. Custom themes: $UserThemes"
    $variants | ForEach-Object {
        $import = Get-Median $_.Samples.Import
        [pscustomobject]@{
            Variant     = $_.Name
            FirstRun    = [Math]::Round($_.FirstRun, 1)
            Import      = [Math]::Round($import, 1)
            ImportMin   = [Math]::Round(($_.Samples.Import | Measure-Object -Minimum).Minimum, 1)
            ImportMax   = [Math]::Round(($_.Samples.Import | Measure-Object -Maximum).Maximum, 1)
            FirstFormat = [Math]::Round((Get-Median $_.Samples.FirstFormat), 1)
            Ready       = [Math]::Round((Get-Median $_.Samples.Ready), 1)
            Format1000  = [Math]::Round((Get-Median $_.Samples.Format1000), 1)
            List1000    = [Math]::Round((Get-Median $_.Samples.List1000), 1)
            Speedup     = '{0:n1}x' -f ($baseline / $import)
        }
    } | Format-Table -AutoSize | Out-String -Width 200

    if ($Phases) {
        foreach ($v in $variants) {
            $phase   = Build-PhaseVariant $v.Manifest ([IO.Path]::Combine($workDir, "p$($variants.IndexOf($v))", $moduleName))
            $samples = @(for ($i = 0; $i -lt $Iterations; $i++) { Invoke-Sample $phase.Manifest $v.Storage })
            "Import phases: $($v.Name)"
            $(for ($s = 0; $s -lt $phase.Labels.Count; $s++) {
                [pscustomobject]@{
                    Ms    = [Math]::Round((Get-Median $samples.ForEach({ $_.Steps[$s] })), 1)
                    Phase = $phase.Labels[$s]
                }
            }) | Where-Object Ms -ge 0.5 | Sort-Object Ms -Descending | Format-Table -AutoSize | Out-String -Width 200
        }
    }

    if ($OutFile) {
        $variants | Select-Object Name, FirstRun, Samples | ConvertTo-Json -Depth 5 | Set-Content $OutFile
        "Raw samples saved to [$OutFile]"
    }

    if ($Verify) {
        $expected = $null
        $failed   = $false
        foreach ($v in $variants) {
            $storage = New-Storage (Join-Path $workDir "verify$($variants.IndexOf($v))")
            $actual  = Invoke-Sample $v.Manifest $storage 'Verify'
            if ($null -eq $expected) {
                $expected = $actual
                "Verify: $($expected.Count) lines of output recorded from [$($v.Name)]"
                continue
            }
            $diff = @(Compare-Object $expected $actual -CaseSensitive)
            if ($diff.Count) {
                $failed = $true
                "Verify: [$($v.Name)] DIFFERS in $($diff.Count) lines. First differences:"
                $diff | Select-Object -First 10 | Format-Table -AutoSize | Out-String -Width 200
            } else {
                "Verify: [$($v.Name)] output is identical"
            }
        }
        if ($failed) { Write-Error 'Variants do not produce the same output.' }
    }
} finally {
    Remove-Item $workDir -Recurse -Force -ErrorAction Ignore
}
