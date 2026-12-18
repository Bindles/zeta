function Set-ZetaTheme {
    <#
    .SYNOPSIS
        Switch the active theme and re-render the prompt.

    .EXAMPLE
        Set-ZetaTheme tokyo-night

    .EXAMPLE
        Set-ZetaTheme -Name catppuccin-mocha -Persist
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,

        [switch]$Persist
    )

    $available = @(Get-ZetaThemeDefinition)
    if (-not ($available | Where-Object { $_.Name -eq $Name })) {
        $names = ($available | Select-Object -ExpandProperty Name) -join ', '
        throw ("Zeta: theme '{0}' not found. Available: {1}" -f $Name, $names)
    }

    if ($PSCmdlet.ShouldProcess("theme -> $Name")) {
        $config = Get-ZetaConfig -Refresh
        $config.theme = $Name

        if ($Persist) { Save-ZetaConfig -Config $config }
        else { $script:ZetaConfigCache = $config }

        # Re-apply PSReadLine colours for the new palette.
        $script:ZetaHooksInstalled = $false
        try { Enable-ZetaPromptHooks } catch { }

        # Recompile the bash view of the theme so the other shell picks it up live.
        try { [void](Export-ZetaBashTheme -ThemeName $Name) } catch { }
        return $Name
    }
}

function Get-ZetaTheme {
    <#
    .SYNOPSIS
        Show the active theme, or a specific one.

    .EXAMPLE
        Get-ZetaTheme
    #>
    [CmdletBinding()]
    param([string]$Name)

    $config = Get-ZetaConfig
    if (-not $Name) { $Name = $config.theme }
    $theme = Import-ZetaTheme -Name $Name
    $row = @(Get-ZetaThemeMetadata -Name $Name | Select-Object -First 1)
    $meta = @{}
    if ($row.Count -gt 0) {
        $meta = @{ blurb = $row[0].Blurb; variant = $row[0].Variant; author = $row[0].Author }
    }
    else {
        $meta = Get-ZetaThemeMeta -Theme $theme
    }

    return [pscustomobject]@{
        Name     = $theme.name
        Active   = $(if ($row.Count -gt 0) { [bool]$row[0].Active } else { $Name -eq $config.theme })
        Blurb    = [string]$meta['blurb']
        Variant  = [string]$meta['variant']
        Author   = [string]$meta['author']
        Segments = (@($theme.prompt.left | ForEach-Object { $_.segment }) -join ', ')
        Right    = (@($theme.prompt.right | ForEach-Object { $_.segment }) -join ', ')
        Palette  = $theme.palette
        Surfaces = Get-ZetaThemeSurface -Theme $theme
        Path     = $(if ($row.Count -gt 0) { [string]$row[0].Path } else { '' })
    }
}

function Get-ZetaThemeList {
    <#
    .SYNOPSIS
        List installed themes (built-in + user). User themes override built-ins by name.

    .EXAMPLE
        Get-ZetaThemeList
    #>
    [CmdletBinding()]
    param()

    foreach ($theme in @(Get-ZetaThemeMetadata)) {
        [pscustomobject]@{
            Name       = $theme.Name
            Source     = $theme.Source
            Blurb      = $theme.Blurb
            Variant    = $theme.Variant
            Author     = $theme.Author
            Accent     = $theme.Accent
            Background = $theme.Background
            Path       = $theme.Path
        }
    }
}

function Get-ZetaThemeCompletion {
    <#
    .SYNOPSIS
        Theme completion results with descriptions and active-theme markers.
    .DESCRIPTION
        One source for `zeta theme ...`, `Set-ZetaTheme -Name`, `Get-ZetaTheme -Name` and
        `zeta config set theme`, so every theme completion stays identical.
    .EXAMPLE
        Get-ZetaThemeCompletion -WordToComplete 'to'
    #>
    [CmdletBinding()]
    param([string]$WordToComplete = '')

    foreach ($theme in @(Get-ZetaThemeMetadata | Sort-Object Name)) {
        $name = [string]$theme.Name
        if (-not $name) { continue }
        if ($WordToComplete -and $name -notlike "$WordToComplete*") { continue }
        $tip = [string]$theme.Blurb
        if (-not $tip) { $tip = 'theme ' + $name }
        $variant = [string]$theme.Variant
        if ($variant) { $tip = '{0} ({1})' -f $tip, $variant }
        $listText = $name
        if ($theme.Active) {
            $tip = $tip + ' - active theme'
            $listText = $name + ' (active)'
        }
        [System.Management.Automation.CompletionResult]::new($name, $listText, 'ParameterValue', $tip)
    }
}

function Get-ZetaNextThemeName {
    <#
    .SYNOPSIS
        Next or previous theme name in sorted order, wrapping at the ends.
    #>
    param(
        [string]$Current,
        [ValidateSet('next', 'prev')][string]$Direction = 'next'
    )

    $names = @(Get-ZetaThemeDefinition | ForEach-Object { $_.Name })
    if ($names.Count -eq 0) { return $Current }
    $index = [Array]::IndexOf($names, $Current)
    if ($index -lt 0) {
        if ($Direction -eq 'prev') { return $names[$names.Count - 1] }
        return $names[0]
    }
    if ($Direction -eq 'next') { return $names[($index + 1) % $names.Count] }
    return $names[($index - 1 + $names.Count) % $names.Count]
}

function Show-ZetaThemePreview {
    <#
    .SYNOPSIS
        Show where a theme's colours land: palette, editor, autocomplete, formatting, files and terminal.

    .EXAMPLE
        zeta theme preview tokyo-night
    #>
    [CmdletBinding()]
    param([string]$Name)

    $config = Get-ZetaConfig
    if (-not $Name) { $Name = $config.theme }
    $definition = Get-ZetaThemeDefinition | Where-Object { $_.Name -eq $Name } | Select-Object -First 1
    if (-not $definition) {
        $names = (@(Get-ZetaThemeDefinition | ForEach-Object { $_.Name }) -join ', ')
        throw ("Zeta: theme '{0}' not found. Available: {1}" -f $Name, $names)
    }

    $theme = Import-ZetaTheme -Name $Name
    $surface = Get-ZetaThemeSurface -Theme $theme
    $meta = Get-ZetaThemeMeta -Theme $theme
    $mode = Get-ZetaAnsiMode
    $esc = [string][char]27

    $paint = {
        param([string]$Text, [string]$Hex, [switch]$Background, [switch]$Bold)
        if ($mode -eq 'none' -or -not $Hex) { return $Text }
        $open = ConvertTo-ZetaAnsi -Hex $Hex -Mode $mode -Background:$Background
        if ($Bold) { $open += $esc + '[1m' }
        if (-not $open) { return $Text }
        return ($open + $Text + $esc + '[0m')
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('')
    $title = [string]$theme.name
    if ($meta['variant']) { $title = '{0} ({1})' -f $title, $meta['variant'] }
    if ($config.theme -eq $Name) { $title = $title + '  active' }
    $lines.Add('  ' + (& $paint ("Theme: {0}" -f $title) $surface.Editor.Command -Bold))
    if ($meta['blurb']) { $lines.Add('  ' + (& $paint ([string]$meta['blurb']) $surface.Editor.Comment)) }

    $lines.Add('')
    $lines.Add('  ' + (& $paint 'Palette' $surface.Editor.Parameter -Bold))
    $paletteKeys = @('bg', 'surface', 'surface2', 'text', 'muted', 'accent', 'ok', 'warn', 'err', 'info', 'magenta', 'cyan')
    $swatch = ''
    if ($mode -ne 'none') {
        $swatch = [string][char]0x2588 + [string][char]0x2588
        if ((Get-ZetaGlyphTier) -eq 'ascii') { $swatch = '##' }
    }
    for ($i = 0; $i -lt $paletteKeys.Count; $i += 4) {
        $parts = @()
        for ($j = $i; $j -lt [Math]::Min($i + 4, $paletteKeys.Count); $j++) {
            $key = $paletteKeys[$j]
            $cell = '{0} {1}' -f $key.PadRight(8), $surface.Palette[$key]
            if ($swatch) { $cell = $swatch + ' ' + $cell }
            $parts += (& $paint $cell $surface.Palette[$key])
        }
        $lines.Add('  ' + ($parts -join '  '))
    }

    $lines.Add('')
    $lines.Add('  ' + (& $paint 'Contrast (WCAG AA)' $surface.Editor.Parameter -Bold))
    $contrast = @(Get-ZetaThemeContrastReport -Theme $theme)
    $contrastFails = @($contrast | Where-Object { -not $_.Pass } | Sort-Object Ratio)
    if ($contrastFails.Count -eq 0) {
        $lines.Add('  ' + (& $paint ("all {0} checked pairs pass" -f $contrast.Count) $surface.Editor.Comment))
    }
    else {
        $lines.Add('  ' + (& $paint ("{0} of {1} checked pairs are below AA" -f $contrastFails.Count, $contrast.Count) $surface.Formatting.Warning))
        foreach ($item in $contrastFails) {
            $line = '  {0}  {1:N2}:1  needs {2:0.0}  ({3})' -f $item.Pair.PadRight(24), $item.Ratio, $item.Minimum, $item.Label
            $lines.Add('  ' + (& $paint $line $surface.Formatting.Warning))
        }
    }

    $lines.Add('')
    $lines.Add('  ' + (& $paint 'Line editor and autocomplete' $surface.Editor.Parameter -Bold))
    $sample = (& $paint 'Get-ZetaTheme' $surface.Editor.Command) + ' ' + (& $paint '-Name' $surface.Editor.Parameter) + ' ' + (& $paint "'nova'" $surface.Editor.String) + ' ' + (& $paint '# menu colours follow the theme' $surface.Editor.Comment)
    $lines.Add('  ' + $sample)
    $menuRows = @(
        @{ Text = 'dash'; Hint = 'open the orbital command deck'; Selected = $false }
        @{ Text = 'completion predictive'; Hint = 'menu plus inline history predictions'; Selected = $true }
        @{ Text = 'theme preview'; Hint = 'show every themed surface'; Selected = $false }
    )
    foreach ($row in $menuRows) {
        $pad = ' ' * [Math]::Max(1, 24 - ([string]$row.Text).Length)
        if ($row.Selected) {
            $rowText = '  ' + [string]$row.Text + $pad + [string]$row.Hint
            if ($mode -eq 'none') { $lines.Add($rowText) }
            else {
                $selectedOpen = (ConvertTo-ZetaAnsi -Hex $surface.Editor.ListPredictionSelected -Mode $mode) + (ConvertTo-ZetaAnsi -Hex $surface.Completion.SelectionBackground -Background -Mode $mode)
                $lines.Add($selectedOpen + $rowText + $esc + '[0m')
            }
        }
        else {
            $lines.Add('  ' + (& $paint ([string]$row.Text) $surface.Editor.ListPrediction) + $pad + (& $paint ([string]$row.Hint) $surface.Editor.ListPredictionTooltip))
        }
    }

    $lines.Add('')
    $lines.Add('  ' + (& $paint 'Formatting, files and terminal' $surface.Editor.Parameter -Bold))
    $formatting = (& $paint 'Error' $surface.Formatting.Error) + '  ' + (& $paint 'Warning' $surface.Formatting.Warning) + '  ' + (& $paint 'Verbose' $surface.Formatting.Verbose) + '  ' + (& $paint 'TableHeader' $surface.Formatting.TableHeader)
    $lines.Add('  ' + $formatting)
    $files = (& $paint 'project/' $surface.FileInfo.Directory) + '  ' + (& $paint 'run.exe' $surface.FileInfo.Executable) + '  ' + (& $paint 'script.ps1' $surface.FileInfo.Extensions['.ps1']) + '  ' + (& $paint 'backup.zip' $surface.FileInfo.Extensions['.zip']) + '  ' + (& $paint 'link' $surface.FileInfo.SymbolicLink)
    $lines.Add('  ' + $files)
    $terminal = (& $paint ('tab ' + $surface.Terminal.tabColor) $surface.Terminal.tabColor) + '  ' + (& $paint ('cursor ' + $surface.Terminal.cursorColor) $surface.Terminal.cursorColor) + '  ' + (& $paint ('selection ' + $surface.Terminal.selectionBackground) $surface.Terminal.selectionBackground)
    $lines.Add('  ' + $terminal)
    $lines.Add('')
    return ($lines -join "`n")
}
