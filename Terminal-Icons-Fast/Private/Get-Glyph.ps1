function Get-Glyph {
    [OutputType([string])]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    # Themes only use a few hundred of the 9000+ glyphs. Finding those in the text of the file is many times
    # faster than running it to create a hashtable of them all. This relies on each glyph being on its own line,
    # with a lowercase name, and the name and value both in single quotes.
    if (-not $script:glyphs.ContainsKey($Name)) {
        if (-not $script:glyphText) {
            $script:glyphText = [IO.File]::ReadAllText([IO.Path]::Combine($script:moduleRoot, 'Data', 'glyphs.ps1'))
        }

        $glyph = $null
        $key   = "'$($Name.ToLowerInvariant())'"
        $index = $script:glyphText.IndexOf($key, [StringComparison]::Ordinal)
        if ($index -ge 0) {
            $start = $script:glyphText.IndexOf([char]"'", $index + $key.Length) + 1
            $end   = $script:glyphText.IndexOf([char]"'", $start)
            $glyph = $script:glyphText.Substring($start, $end - $start)
        }
        $script:glyphs[$Name] = $glyph
    }
    $script:glyphs[$Name]
}
