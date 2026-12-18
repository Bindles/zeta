# Compile the active theme into a bash-sourceable file.
#
# One source of truth: theme JSON. PowerShell renders from it directly; bash gets a generated
# snapshot with pre-computed ANSI fragments, so the bash prompt needs no JSON parser and no
# colour maths at runtime. Regenerated on every theme change, which is what makes the look
# "live" in both shells.

function ConvertTo-ZetaBashSingleQuoted {
    param([AllowNull()][string]$Value)
    if ($null -eq $Value) { return "''" }
    return ("'" + ($Value -replace "'", "'\''") + "'")
}

function Get-ZetaBashThemePath {
    <#
    .SYNOPSIS
        Where the compiled bash theme lives. ZETA_BASH_THEME_FILE redirects it (tests).
    #>
    if ($env:ZETA_BASH_THEME_FILE) { return $env:ZETA_BASH_THEME_FILE }
    $homeDir = [Environment]::GetFolderPath('UserProfile')
    if (-not $homeDir) { $homeDir = $HOME }
    return (Join-Path (Join-Path $homeDir '.zeta') 'theme.bash')
}

function Get-ZetaBashAnsiLiteral {
    <#
    .SYNOPSIS
        #rrggbb -> a bash ANSI-C quoted string matching the active colour mode.
    #>
    param([string]$Hex, [switch]$Background, [string]$Mode = 'truecolor')

    if (-not $Hex -or $Mode -eq 'none') { return "`$''" }
    $ansi = ConvertTo-ZetaAnsi -Hex $Hex -Mode $Mode -Background:$Background
    if (-not $ansi) { return "`$''" }
    $body = $ansi.Replace([string][char]27, '\e')
    return ("`$'$body'")
}

function Get-ZetaBashPaletteArray {
    <#
    .SYNOPSIS
        A palette table as a bash array of 'r,g,b' entries, for runtime quantisation.
    #>
    param([object[]]$Palette)

    $parts = @()
    foreach ($entry in @($Palette)) {
        if (-not $entry -or @($entry).Count -lt 3) { continue }
        $parts += (ConvertTo-ZetaBashSingleQuoted ('{0},{1},{2}' -f $entry[0], $entry[1], $entry[2]))
    }
    return ($parts -join ' ')
}

function Get-ZetaXtermQuantiseTables {
    <#
    .SYNOPSIS
        Compact xterm-256 lookup data for the Bash runtime's O(1) palette quantiser.
    .DESCRIPTION
        The 6x6x6 cube is separable per channel, so Bash only needs the nearest cube level
        for each 0..255 channel value instead of scanning 256 palette entries per character.
        Greyscale entries are evenly spaced; export their base, step and count so the
        nearest grey can be calculated directly with the same tie-break as the full scan.
    #>
    $palette = @(Get-ZetaXtermPalette)
    $levels = @()
    for ($i = 0; $i -lt 6; $i++) { $levels += [int]$palette[16 + $i][2] }
    $levelMap = New-Object System.Text.StringBuilder
    for ($value = 0; $value -lt 256; $value++) {
        $best = 0
        $bestDistance = [double]::MaxValue
        for ($i = 0; $i -lt $levels.Count; $i++) {
            $delta = $value - $levels[$i]
            $distance = $delta * $delta
            if ($distance -lt $bestDistance) { $bestDistance = $distance; $best = $i }
        }
        [void]$levelMap.Append([string]$best)
    }
    $grayBase = [int]$palette[232][0]
    $grayStep = 0
    $grayCount = $palette.Count - 232
    if ($grayCount -gt 1) { $grayStep = [int]$palette[233][0] - $grayBase }
    return [pscustomobject]@{
        CubeLevels   = $levels
        CubeLevelMap = $levelMap.ToString()
        GrayBase     = $grayBase
        GrayStep     = $grayStep
        GrayCount    = $grayCount
    }
}

function Export-ZetaBashTheme {
    <#
    .SYNOPSIS
        Write the bash half of the theme: palette, glyphs, segment styles and ANSI fragments.

    .DESCRIPTION
        Produced from the same theme JSON and the same glyph-tier logic as the PowerShell
        prompt, so both shells agree on shape and colour. git-bash re-reads the file when its
        mtime changes, which is how a theme switch in either shell shows up in the other.

    .PARAMETER Path
        Output path. Defaults to ~/.zeta/theme.bash.

    .EXAMPLE
        Export-ZetaBashTheme

    .EXAMPLE
        Export-ZetaBashTheme -ThemeName nord
    #>
    [CmdletBinding()]
    param(
        [string]$ThemeName,
        [string]$Path
    )

    $config = Get-ZetaConfig
    if (-not $ThemeName) { $ThemeName = $config.theme }
    $theme = Import-ZetaTheme -Name $ThemeName
    $surface = Get-ZetaThemeSurface -Theme $theme
    # Both shells render the same colour depth; 256/16 quantisation happens here so the bash
    # prompt matches the PowerShell prompt in every mode.
    $mode = Get-ZetaAnsiMode
    $tier = Get-ZetaGlyphTier

    if (-not $Path) {
        $Path = Get-ZetaBashThemePath
        $directory = Split-Path -Parent $Path
        if ($directory -and -not (Test-Path -LiteralPath $directory)) {
            New-Item -ItemType Directory -Path $directory -Force | Out-Null
        }
    }

    $text = Get-ZetaToneColor -Theme $theme -Tone 'text'
    $muted = Get-ZetaToneColor -Theme $theme -Tone 'muted'
    $accent = Get-ZetaToneColor -Theme $theme -Tone 'accent'
    $ok = Get-ZetaToneColor -Theme $theme -Tone 'ok'
    $warn = Get-ZetaToneColor -Theme $theme -Tone 'warn'
    $err = Get-ZetaToneColor -Theme $theme -Tone 'err'
    $bg = Get-ZetaPaletteValue -Theme $theme -Key 'bg'

    $leftIds = @()
    foreach ($entry in @($theme.prompt.left)) {
        if ($entry -and $entry.segment) { $leftIds += [string]$entry.segment }
    }
    $rightIds = @()
    foreach ($entry in @($theme.prompt.right)) {
        if ($entry -and $entry.segment) { $rightIds += [string]$entry.segment }
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('# generated by Zeta - do not edit; run: zeta theme set <name>')
    $lines.Add(('# theme: {0}   generated: {1}' -f $theme.name, (Get-Date).ToString('s')))
    $lines.Add('')
    $lines.Add(('ZETA_THEME={0}' -f (ConvertTo-ZetaBashSingleQuoted $theme.name)))
    $lines.Add(('ZETA_GLYPHS={0}' -f (ConvertTo-ZetaBashSingleQuoted $tier)))
    $lines.Add(('ZETA_COLOR={0}' -f (ConvertTo-ZetaBashSingleQuoted $mode)))
    $lines.Add(('ZETA_PALETTE_BG={0}' -f (ConvertTo-ZetaBashSingleQuoted $bg)))
    foreach ($paletteKey in @('surface', 'surface2', 'text', 'muted', 'accent', 'ok', 'warn', 'err', 'info', 'magenta', 'cyan')) {
        $paletteName = 'ZETA_PALETTE_' + $paletteKey.ToUpperInvariant()
        $lines.Add(('{0}={1}' -f $paletteName, (ConvertTo-ZetaBashSingleQuoted ([string]$surface.Palette[$paletteKey]))))
    }
    $lines.Add('')

    # Readline colours completion candidates and their common prefix from LS_COLORS; export
    # the SGR parameters from the same surface role map as the PowerShell editor. The runtime
    # merges them into LS_COLORS and never replaces a colour the user already set.
    $compPrefixSgr = ''
    $compItemSgr = ''
    if ($mode -ne 'none') {
        $prefixAnsi = ConvertTo-ZetaAnsi -Hex ([string]$surface.Completion.ListPredictionSelected) -Mode $mode
        if ($prefixAnsi.Length -gt 3 -and $prefixAnsi[0] -eq [char]27 -and $prefixAnsi.EndsWith('m')) {
            $compPrefixSgr = $prefixAnsi.Substring(2, $prefixAnsi.Length - 3)
        }
        $itemAnsi = ConvertTo-ZetaAnsi -Hex ([string]$surface.Completion.ListPrediction) -Mode $mode
        if ($itemAnsi.Length -gt 3 -and $itemAnsi[0] -eq [char]27 -and $itemAnsi.EndsWith('m')) {
            $compItemSgr = $itemAnsi.Substring(2, $itemAnsi.Length - 3)
        }
    }
    $lines.Add(('ZETA_XTERM256_RGB=({0})' -f (Get-ZetaBashPaletteArray -Palette (Get-ZetaXtermPalette))))
    $lines.Add(('ZETA_XTERM16_RGB=({0})' -f (Get-ZetaBashPaletteArray -Palette (Get-ZetaAnsi16Palette))))
    $quant = Get-ZetaXtermQuantiseTables
    $lines.Add(('ZETA_XTERM_CUBE_LEVEL={0}' -f (ConvertTo-ZetaBashSingleQuoted $quant.CubeLevelMap)))
    $lines.Add(('ZETA_XTERM_CUBE_VALUES=({0})' -f (@($quant.CubeLevels) -join ' ')))
    $lines.Add(('ZETA_XTERM_GRAY_BASE={0}' -f $quant.GrayBase))
    $lines.Add(('ZETA_XTERM_GRAY_STEP={0}' -f $quant.GrayStep))
    $lines.Add(('ZETA_XTERM_GRAY_COUNT={0}' -f $quant.GrayCount))
    $lines.Add('')
    $configCatalog = @(Get-ZetaConfigCatalog)
    $configKeys = (@($configCatalog | ForEach-Object { $_.Key }) -join ' ')
    $configBooleans = (@($configCatalog | Where-Object { $_.Kind -eq 'Boolean' } | ForEach-Object { $_.Key }) -join ' ')
    $configChoiceParts = @()
    foreach ($entry in $configCatalog) {
        if ($entry.Choices -and @($entry.Choices.Keys).Count -gt 0) {
            $configChoiceParts += ('{0}={1}' -f $entry.Key, (@($entry.Choices.Keys) -join ' '))
        }
    }
    $configChoices = $configChoiceParts -join ';'
    $lines.Add(('ZETA_THEME_COMP_PREFIX_SGR={0}' -f (ConvertTo-ZetaBashSingleQuoted $compPrefixSgr)))
    $lines.Add(('ZETA_THEME_COMP_ITEM_SGR={0}' -f (ConvertTo-ZetaBashSingleQuoted $compItemSgr)))
    $lines.Add(('ZETA_CONFIG_KEYS={0}' -f (ConvertTo-ZetaBashSingleQuoted $configKeys)))
    $lines.Add(('ZETA_CONFIG_BOOLEANS={0}' -f (ConvertTo-ZetaBashSingleQuoted $configBooleans)))
    $lines.Add(('ZETA_CONFIG_CHOICES={0}' -f (ConvertTo-ZetaBashSingleQuoted $configChoices)))
    $lines.Add('')

    foreach ($glyph in @('corner', 'cornerEnd', 'dash', 'prompt', 'branch', 'ahead', 'behind', 'plus', 'modified', 'untracked', 'conflict', 'timer', 'folder', 'home', 'arrow', 'lock', 'node', 'python', 'rust', 'dotnet', 'go', 'kube', 'cloud', 'battery')) {
        $name = 'ZETA_GLYPH_' + $glyph.ToUpperInvariant()
        $lines.Add(('{0}={1}' -f $name, (ConvertTo-ZetaBashSingleQuoted (Get-ZetaGlyph $glyph))))
    }
    $lines.Add('')

    # Reset must be a real escape even when no hex is involved.
    $resetLiteral = "`$'\e[0m'"
    $boldLiteral = "`$'\e[1m'"
    $dimLiteral = "`$'\e[2m'"
    if ($mode -eq 'none') {
        $resetLiteral = "`$''"
        $boldLiteral = "`$''"
        $dimLiteral = "`$''"
    }
    $lines.Add(('ZETA_ANSI_RESET={0}' -f $resetLiteral))
    $lines.Add(('ZETA_ANSI_BOLD={0}' -f $boldLiteral))
    $lines.Add(('ZETA_ANSI_DIM={0}' -f $dimLiteral))
    $lines.Add(('ZETA_ANSI_TEXT={0}' -f (Get-ZetaBashAnsiLiteral -Hex $text -Mode $mode)))
    $lines.Add(('ZETA_ANSI_MUTED={0}' -f (Get-ZetaBashAnsiLiteral -Hex $muted -Mode $mode)))
    $lines.Add(('ZETA_ANSI_ACCENT={0}' -f (Get-ZetaBashAnsiLiteral -Hex $accent -Mode $mode)))
    $lines.Add(('ZETA_ANSI_OK={0}' -f (Get-ZetaBashAnsiLiteral -Hex $ok -Mode $mode)))
    $lines.Add(('ZETA_ANSI_WARN={0}' -f (Get-ZetaBashAnsiLiteral -Hex $warn -Mode $mode)))
    $lines.Add(('ZETA_ANSI_ERR={0}' -f (Get-ZetaBashAnsiLiteral -Hex $err -Mode $mode)))
    $lines.Add(('ZETA_ANSI_INFO={0}' -f (Get-ZetaBashAnsiLiteral -Hex $surface.Palette.info -Mode $mode)))
    $lines.Add(('ZETA_ANSI_MAGENTA={0}' -f (Get-ZetaBashAnsiLiteral -Hex $surface.Palette.magenta -Mode $mode)))
    $lines.Add(('ZETA_ANSI_CYAN={0}' -f (Get-ZetaBashAnsiLiteral -Hex $surface.Palette.cyan -Mode $mode)))
    $lines.Add('')

    $lines.Add(('ZETA_LEFT_SEGMENTS={0}' -f (ConvertTo-ZetaBashSingleQuoted ($leftIds -join ' '))))
    $lines.Add(('ZETA_RIGHT_SEGMENTS={0}' -f (ConvertTo-ZetaBashSingleQuoted ($rightIds -join ' '))))
    $lines.Add('')

    foreach ($entry in @($theme.prompt.left) + @($theme.prompt.right)) {
        if (-not $entry -or -not $entry.segment) { continue }
        $id = [string]$entry.segment
        $appearance = Get-ZetaSegmentAppearance -Entry $entry -Theme $theme -DefaultForeground $text
        $gradientSpec = @()
        foreach ($stopHex in @($appearance.Gradient)) {
            $rgb = ConvertFrom-ZetaHex ([string]$stopHex)
            if ($rgb) { $gradientSpec += ('{0},{1},{2}' -f $rgb[0], $rgb[1], $rgb[2]) }
        }

        $lines.Add(('ZETA_SEG_{0}_STYLE={1}' -f $id, (ConvertTo-ZetaBashSingleQuoted $appearance.Style)))
        $lines.Add(('ZETA_SEG_{0}_FG={1}' -f $id, (Get-ZetaBashAnsiLiteral -Hex $appearance.Fg -Mode $mode)))
        $lines.Add(('ZETA_SEG_{0}_FG_SET={1}' -f $id, $(if ($appearance.FgPinned) { '1' } else { '0' })))
        $lines.Add(('ZETA_SEG_{0}_BG={1}' -f $id, (Get-ZetaBashAnsiLiteral -Hex $appearance.Bg -Background -Mode $mode)))
        $lines.Add(('ZETA_SEG_{0}_BG_SET={1}' -f $id, $(if ($appearance.Bg) { '1' } else { '0' })))
        $lines.Add(('ZETA_SEG_{0}_GRADIENT={1}' -f $id, (ConvertTo-ZetaBashSingleQuoted ($gradientSpec -join ';'))))
        $boldValue = '0'
        if ($entry.ContainsKey('bold') -and $entry.bold) { $boldValue = '1' }
        $dimValue = '0'
        if ($entry.ContainsKey('dim') -and $entry.dim) { $dimValue = '1' }
        $lines.Add(('ZETA_SEG_{0}_BOLD={1}' -f $id, $boldValue))
        $lines.Add(('ZETA_SEG_{0}_DIM={1}' -f $id, $dimValue))
    }

    $content = ($lines -join "`n") + "`n"
    $temporary = "$Path.tmp"
    # UTF-8 without BOM: bash treats a BOM as part of the first token and errors on source.
    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($temporary, $content, $encoding)
    Move-Item -LiteralPath $temporary -Destination $Path -Force
    return $Path
}
