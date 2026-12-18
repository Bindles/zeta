# Theme model + colour pipeline.
# A theme is JSON: palette (hex) + prompt layout (segment references) + optional terminal scheme.

$script:ZetaThemeCache = @{}
$script:ZetaWarnedThemes = @{}
$script:ZetaXtermPalette = $null
$script:ZetaThemeTick = 0

$script:ZetaBuiltinTheme = @{
    name    = 'fallback'
    palette = @{
        bg = '#111318'; surface = '#1b1f27'; surface2 = '#232833'
        text = '#e6e9ef'; muted = '#6b7280'
        accent = '#7aa2f7'; ok = '#9ece6a'; warn = '#e0af68'; err = '#f7768e'; info = '#7dcfff'
    }
    prompt  = @{
        left  = @(
            @{ segment = 'context'; style = 'plain'; fg = 'muted' }
            @{ segment = 'dir'; style = 'pill'; bg = 'accent'; fg = 'bg' }
            @{ segment = 'git'; style = 'plain'; fg = 'ok' }
        )
        right = @(
            @{ segment = 'duration'; style = 'plain'; fg = 'muted' }
            @{ segment = 'clock'; style = 'plain'; fg = 'muted' }
        )
    }
    glyphs  = @{}
    terminal = @{ name = 'Zeta Fallback' }
}

function Get-ZetaThemeDirectories {
    $dirs = @()
    $builtin = Join-Path $script:ModuleRoot 'Themes'
    if (Test-Path -LiteralPath $builtin) { $dirs += $builtin }
    $user = Get-ZetaUserThemePath
    if (Test-Path -LiteralPath $user) { $dirs += $user }
    return $dirs
}

function Get-ZetaThemeDefinition {
    <#
    .SYNOPSIS
        All discoverable themes, user themes win over built-ins with the same name.
    #>
    $seen = @{}
    $themes = @()
    $builtinRoot = Join-Path $script:ModuleRoot 'Themes'
    foreach ($dir in (Get-ZetaThemeDirectories)) {
        foreach ($file in (Get-ChildItem -LiteralPath $dir -Filter '*.json' -File -ErrorAction SilentlyContinue)) {
            if ($seen.ContainsKey($file.BaseName)) { continue }
            $seen[$file.BaseName] = $true
            # Path-prefix, not a wildcard: '*\Themes\*' also matches a user folder called
            # "themes" (Windows compares case-insensitively) and mislabels user themes.
            $source = 'user'
            if ($file.FullName.StartsWith($builtinRoot, [StringComparison]::OrdinalIgnoreCase)) { $source = 'builtin' }
            $themes += [pscustomobject]@{
                Name   = $file.BaseName
                Path   = $file.FullName
                Source = $source
            }
        }
    }
    return ($themes | Sort-Object Name)
}

function Get-ZetaThemeMeta {
    <#
    .SYNOPSIS
        The optional meta block of a loaded theme, or an empty table.
    #>
    param([hashtable]$Theme)
    if ($Theme -and $Theme.ContainsKey('meta') -and $Theme.meta -is [hashtable]) { return $Theme.meta }
    return @{}
}

function Get-ZetaThemeMetadata {
    <#
    .SYNOPSIS
        One metadata row per installed theme: name, source, description, variant, author,
        active marker and path. Listing, inspection and completion all read these rows.
    #>
    [CmdletBinding()]
    param([string]$Name = '')

    $active = ''
    try { $active = [string](Get-ZetaConfig).theme } catch { }
    foreach ($definition in @(Get-ZetaThemeDefinition)) {
        if ($Name -and $definition.Name -ne $Name) { continue }
        $loaded = $null
        try { $loaded = Import-ZetaTheme -Name $definition.Name -WarningAction SilentlyContinue } catch { }
        $meta = Get-ZetaThemeMeta -Theme $loaded
        [pscustomobject]@{
            Name       = [string]$definition.Name
            Source     = [string]$definition.Source
            Blurb      = [string]$meta['blurb']
            Variant    = [string]$meta['variant']
            Author     = [string]$meta['author']
            Active     = ($active -and $definition.Name -eq $active)
            Accent     = $(if ($loaded) { Get-ZetaPaletteValue -Theme $loaded -Key 'accent' } else { '' })
            Background = $(if ($loaded) { Get-ZetaPaletteValue -Theme $loaded -Key 'bg' } else { '' })
            Path       = [string]$definition.Path
        }
    }
}

function Import-ZetaTheme {
    <#
    .SYNOPSIS
        Load and normalise a theme by name (cached). Never throws: falls back to a built-in.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Name)

    if ($script:ZetaThemeCache.ContainsKey($Name)) {
        $cached = $script:ZetaThemeCache[$Name]
        # Themes are edited on disk (Studio, hand-edited JSON). Re-stat every few calls so a
        # save lands in the running shell without a reload, at ~zero cost per prompt.
        $script:ZetaThemeTick++
        if (($script:ZetaThemeTick % 3) -eq 0 -and $cached.File -and (Test-Path -LiteralPath $cached.File)) {
            $stamp = (Get-Item -LiteralPath $cached.File).LastWriteTimeUtc.Ticks
            if ($stamp -ne $cached.Stamp) { [void]$script:ZetaThemeCache.Remove($Name) }
            else { return $cached.Theme }
        }
        else { return $cached.Theme }
    }

    $theme = $null
    $file = $null
    foreach ($dir in (Get-ZetaThemeDirectories)) {
        $candidate = Join-Path $dir "$Name.json"
        if (Test-Path -LiteralPath $candidate) { $file = $candidate; break }
    }

    if ($file) {
        try {
            $raw = Get-Content -LiteralPath $file -Raw -Encoding UTF8
            $parsed = ConvertTo-ZetaHashtable (ConvertFrom-Json -InputObject $raw)
            if ($parsed -is [hashtable]) { $theme = $parsed }
        }
        catch {
            Write-Warning ("Zeta: theme '{0}' failed to parse: {1}" -f $Name, $_.Exception.Message)
        }
    }

    if (-not $theme) {
        if (-not $script:ZetaWarnedThemes.ContainsKey($Name)) {
            Write-Warning ("Zeta: theme '{0}' not found, using fallback." -f $Name)
            $script:ZetaWarnedThemes[$Name] = $true
        }
        $theme = $script:ZetaBuiltinTheme
        $theme.name = 'fallback'
    }

    # Strict-mode-safe normalisation: user themes (and the README example) may omit optional
    # sections such as glyphs or meta. Missing properties must not throw here.
    if (-not $theme.ContainsKey('palette') -or -not $theme.palette -or -not ($theme.palette -is [hashtable])) {
        $theme.palette = $script:ZetaBuiltinTheme.palette
    }
    if (-not $theme.ContainsKey('prompt') -or -not $theme.prompt -or -not ($theme.prompt -is [hashtable])) {
        $theme.prompt = $script:ZetaBuiltinTheme.prompt
    }
    if (-not $theme.prompt.ContainsKey('left') -or -not $theme.prompt.left) { $theme.prompt.left = @() }
    if (-not $theme.prompt.ContainsKey('right') -or -not $theme.prompt.right) { $theme.prompt.right = @() }
    if (-not $theme.ContainsKey('glyphs') -or -not $theme.glyphs) { $theme.glyphs = @{} }
    if (-not $theme.ContainsKey('name') -or -not $theme.name) { $theme.name = $Name }

    $stampValue = 0
    if ($file) {
        try { $stampValue = (Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks } catch { }
    }
    $script:ZetaThemeCache[$Name] = @{ Theme = $theme; File = $file; Stamp = $stampValue }
    return $theme
}

function Resolve-ZetaColor {
    <#
    .SYNOPSIS
        Resolve a palette key or literal #hex to #rrggbb.
    #>
    param(
        [AllowNull()][string]$Value,
        [hashtable]$Theme
    )

    if (-not $Value) { return $null }
    if ($Value.StartsWith('#')) { return $Value.ToLowerInvariant() }
    if ($Theme -and $Theme.palette -and $Theme.palette.ContainsKey($Value)) { return $Theme.palette[$Value] }
    return $null
}

function Get-ZetaSegmentAppearance {
    <#
    .SYNOPSIS
        Resolve one prompt entry (style, fg, bg, gradient) against a theme.
    .DESCRIPTION
        Shared by the PowerShell segment builder and the Bash theme compiler, so a theme entry
        means the same thing in both shells. DefaultForeground is used when the entry pins no
        colour; FgPinned tells Bash whether the shell should apply a tone fallback.
    #>
    param(
        [hashtable]$Entry = @{},
        [hashtable]$Theme,
        [string]$DefaultForeground = '#ffffff'
    )

    $style = 'plain'
    if ($Entry.ContainsKey('style') -and $Entry.style) { $style = [string]$Entry.style }

    $fg = $DefaultForeground
    $fgPinned = $false
    if ($Entry.ContainsKey('fg') -and $Entry.fg) {
        $resolved = Resolve-ZetaColor -Value ([string]$Entry.fg) -Theme $Theme
        if ($resolved) { $fg = $resolved; $fgPinned = $true }
    }

    $bg = $null
    if ($Entry.ContainsKey('bg') -and $Entry.bg) { $bg = Resolve-ZetaColor -Value ([string]$Entry.bg) -Theme $Theme }

    $gradient = @()
    if ($Entry.ContainsKey('gradient') -and $Entry.gradient) {
        foreach ($stop in @($Entry.gradient)) {
            $resolvedStop = Resolve-ZetaColor -Value ([string]$stop) -Theme $Theme
            if ($resolvedStop) { $gradient += $resolvedStop }
        }
    }
    if (-not $bg -and $gradient.Count -ge 1) { $bg = $gradient[0] }

    return @{
        Style    = $style
        Fg       = $fg
        FgPinned = $fgPinned
        Bg       = $bg
        Gradient = @($gradient)
    }
}

function Get-ZetaXtermPalette {
    # 0-15 basic, 16-231 6x6x6 cube, 232-255 greyscale - the standard xterm-256 table.
    if ($null -ne $script:ZetaXtermPalette) { return $script:ZetaXtermPalette }
    $table = New-Object 'System.Collections.Generic.List[object]'
    $base = @(
        @(0, 0, 0), @(128, 0, 0), @(0, 128, 0), @(128, 128, 0),
        @(0, 0, 128), @(128, 0, 128), @(0, 128, 128), @(192, 192, 192),
        @(128, 128, 128), @(255, 0, 0), @(0, 255, 0), @(255, 255, 0),
        @(0, 0, 255), @(255, 0, 255), @(0, 255, 255), @(255, 255, 255)
    )
    foreach ($c in $base) { $table.Add($c) }
    $steps = @(0, 95, 135, 175, 215, 255)
    foreach ($r in $steps) { foreach ($g in $steps) { foreach ($b in $steps) { $table.Add(@($r, $g, $b)) } } }
    for ($i = 0; $i -lt 24; $i++) { $v = 8 + ($i * 10); $table.Add(@($v, $v, $v)) }
    $script:ZetaXtermPalette = $table.ToArray()
    return $script:ZetaXtermPalette
}

function ConvertFrom-ZetaHex {
    param([Parameter(Mandatory)][string]$Hex)

    $clean = $Hex.TrimStart('#')
    if ($clean.Length -eq 3) {
        $clean = '{0}{0}{1}{1}{2}{2}' -f $clean[0], $clean[1], $clean[2]
    }
    if ($clean.Length -ne 6) { return $null }
    try {
        return @(
            [Convert]::ToInt32($clean.Substring(0, 2), 16)
            [Convert]::ToInt32($clean.Substring(2, 2), 16)
            [Convert]::ToInt32($clean.Substring(4, 2), 16)
        )
    }
    catch { return $null }
}

function Get-ZetaNearestPaletteIndex {
    param([int]$R, [int]$G, [int]$B, [object[]]$Palette, [int]$Start = 0)

    $best = $Start
    $bestDistance = [double]::MaxValue
    for ($i = $Start; $i -lt $Palette.Count; $i++) {
        $entry = $Palette[$i]
        $dr = $R - $entry[0]; $dg = $G - $entry[1]; $db = $B - $entry[2]
        # perceptual weighting; green dominates luminance
        $distance = (2 * $dr * $dr) + (4 * $dg * $dg) + (3 * $db * $db)
        if ($distance -lt $bestDistance) { $bestDistance = $distance; $best = $i }
    }
    return $best
}

function Get-ZetaAnsi16Palette {
    <#
    .SYNOPSIS
        16-colour ANSI palette (0-255 RGB triplets) used for quantisation.
    #>
    return @(
        @(0, 0, 0), @(128, 0, 0), @(0, 128, 0), @(128, 128, 0),
        @(0, 0, 128), @(128, 0, 128), @(0, 128, 128), @(192, 192, 192),
        @(128, 128, 128), @(255, 0, 0), @(0, 255, 0), @(255, 255, 0),
        @(0, 0, 255), @(255, 0, 255), @(0, 255, 255), @(255, 255, 255)
    )
}

function ConvertTo-ZetaAnsi {
    <#
    .SYNOPSIS
        #rrggbb -> ANSI SGR, quantised to the active colour mode.
    #>
    param(
        [string]$Hex,
        [switch]$Background,
        [string]$Mode = 'truecolor'
    )

    if (-not $Hex) { return '' }
    if ($Mode -eq 'none') { return '' }
    $rgb = ConvertFrom-ZetaHex $Hex
    if (-not $rgb) { return '' }

    $prefix = 38
    if ($Background) { $prefix = 48 }

    if ($Mode -eq 'truecolor') {
        return ("$([char]27)[{0};2;{1};{2};{3}m" -f $prefix, $rgb[0], $rgb[1], $rgb[2])
    }
    if ($Mode -eq '256') {
        $index = Get-ZetaNearestPaletteIndex -R $rgb[0] -G $rgb[1] -B $rgb[2] -Palette (Get-ZetaXtermPalette)
        return ("$([char]27)[{0};5;{1}m" -f $prefix, $index)
    }
    # 16 colours: 30-37 / 90-97 foreground, 40-47 / 100-107 background.
    $index = Get-ZetaNearestPaletteIndex -R $rgb[0] -G $rgb[1] -B $rgb[2] -Palette (Get-ZetaAnsi16Palette)
    if ($index -lt 8) {
        if ($Background) { $code = 40 + $index } else { $code = 30 + $index }
    }
    else {
        if ($Background) { $code = 100 + ($index - 8) } else { $code = 90 + ($index - 8) }
    }
    return ("$([char]27)[{0}m" -f $code)
}

function Get-ZetaPaletteValue {
    <#
    .SYNOPSIS
        StrictMode-safe palette read (a hashtable missing a key throws on dot access).
    #>
    param(
        [hashtable]$Theme,
        [Parameter(Mandatory)][string]$Key,
        [string]$Default = '#ffffff'
    )

    if ($Theme -and $Theme.palette -and $Theme.palette.ContainsKey($Key)) {
        $value = $Theme.palette[$Key]
        if ($value) { return [string]$value }
    }
    return $Default
}

function Get-ZetaToneColor {
    param([hashtable]$Theme, [string]$Tone)

    if (-not $Tone) { $Tone = 'text' }
    $color = Resolve-ZetaColor -Value $Tone -Theme $Theme
    if ($color) { return $color }
    return (Resolve-ZetaColor -Value 'text' -Theme $Theme)
}

function Get-ZetaThemeSurface {
    <#
    .SYNOPSIS
        Resolve one palette into the colour roles used by every themed Zeta surface.
    .DESCRIPTION
        Prompt layout, the PSReadLine editor, autocomplete and prediction menus, PowerShell 7
        formatting/file listings, and Windows Terminal chrome all read from this map. Themes
        stay simple palettes; adding a new feature means adding a role here, not a new file
        format.
    #>
    param([Parameter(Mandatory)][hashtable]$Theme)

    $bg = Get-ZetaPaletteValue -Theme $Theme -Key 'bg' -Default '#111318'
    $surface = Get-ZetaPaletteValue -Theme $Theme -Key 'surface' -Default '#1b1f27'
    $surface2 = Get-ZetaPaletteValue -Theme $Theme -Key 'surface2' -Default '#232833'
    $text = Get-ZetaPaletteValue -Theme $Theme -Key 'text' -Default '#e6e9ef'
    $muted = Get-ZetaPaletteValue -Theme $Theme -Key 'muted' -Default '#6b7280'
    $accent = Get-ZetaPaletteValue -Theme $Theme -Key 'accent' -Default '#7aa2f7'
    $ok = Get-ZetaPaletteValue -Theme $Theme -Key 'ok' -Default '#9ece6a'
    $warn = Get-ZetaPaletteValue -Theme $Theme -Key 'warn' -Default '#e0af68'
    $err = Get-ZetaPaletteValue -Theme $Theme -Key 'err' -Default '#f7768e'
    $info = Get-ZetaPaletteValue -Theme $Theme -Key 'info' -Default '#7dcfff'
    $magenta = Get-ZetaPaletteValue -Theme $Theme -Key 'magenta' -Default $info
    $cyan = Get-ZetaPaletteValue -Theme $Theme -Key 'cyan' -Default $info

    $editor = @{
        Command            = $accent
        Parameter          = $info
        String             = $ok
        Operator           = $muted
        Variable           = $warn
        Comment            = $muted
        Keyword            = $err
        Number             = $info
        Type               = $info
        Member             = $text
        Error              = $err
        Selection          = $surface2
        Default            = $text
        Emphasis           = $warn
        ContinuationPrompt = $muted
        InlinePrediction   = $muted
        ListPrediction     = $info
        ListPredictionSelected = $accent
        ListPredictionTooltip = $muted
    }

    $completion = @{
        InlinePrediction        = $editor.InlinePrediction
        ListPrediction          = $editor.ListPrediction
        ListPredictionSelected  = $editor.ListPredictionSelected
        ListPredictionTooltip   = $editor.ListPredictionTooltip
        SelectionBackground     = $surface2
        SelectionForeground     = $text
    }

    $formatting = @{
        FormatAccent           = $accent
        ErrorAccent            = $err
        Error                  = $err
        Warning                = $warn
        Verbose                = $info
        Debug                  = $muted
        TableHeader            = $accent
        CustomTableHeaderLabel = $info
        FeedbackName           = $info
        FeedbackText           = $text
        FeedbackAction         = $accent
    }

    $extensions = @{
        '.ps1'    = $warn
        '.psd1'   = $warn
        '.psm1'   = $warn
        '.ps1xml' = $warn
        '.zip'    = $err
        '.tgz'    = $err
        '.gz'     = $err
        '.tar'    = $err
        '.nupkg'  = $err
        '.cab'    = $err
        '.7z'     = $err
    }

    return @{
        Theme      = [string]$Theme.name
        Palette    = @{
            bg = $bg; surface = $surface; surface2 = $surface2; text = $text; muted = $muted
            accent = $accent; ok = $ok; warn = $warn; err = $err; info = $info; magenta = $magenta; cyan = $cyan
        }
        Editor     = $editor
        Completion = $completion
        Formatting = $formatting
        FileInfo   = @{
            Directory    = $accent
            SymbolicLink = $cyan
            Executable   = $ok
            Extensions   = $extensions
        }
        Progress   = @{ Style = $accent }
        Terminal   = @{
            tabColor          = $accent
            cursorColor       = $accent
            selectionBackground = $surface2
            background        = $bg
            foreground        = $text
        }
    }
}

function Get-ZetaRelativeLuminance {
    <#
    .SYNOPSIS
        WCAG relative luminance of an sRGB colour channel triplet (0-255).
    #>
    param([object[]]$Rgb)
    if (-not $Rgb -or $Rgb.Count -lt 3) { return $null }
    $linear = @()
    foreach ($channel in $Rgb) {
        $c = [double]$channel / 255.0
        if ($c -le 0.04045) { $c = $c / 12.92 }
        else { $c = [Math]::Pow(($c + 0.055) / 1.055, 2.4) }
        $linear += $c
    }
    return (0.2126 * $linear[0]) + (0.7152 * $linear[1]) + (0.0722 * $linear[2])
}

function Get-ZetaContrastRatio {
    <#
    .SYNOPSIS
        WCAG contrast ratio between two #rrggbb colours (1 to 21).
    #>
    param([Parameter(Mandatory)][string]$Foreground, [Parameter(Mandatory)][string]$Background)

    $fg = ConvertFrom-ZetaHex $Foreground
    $bg = ConvertFrom-ZetaHex $Background
    if (-not $fg -or -not $bg) { return $null }
    $l1 = Get-ZetaRelativeLuminance -Rgb $fg
    $l2 = Get-ZetaRelativeLuminance -Rgb $bg
    if ($null -eq $l1 -or $null -eq $l2) { return $null }
    $high = [Math]::Max([double]$l1, [double]$l2)
    $low = [Math]::Min([double]$l1, [double]$l2)
    return (($high + 0.05) / ($low + 0.05))
}

function Get-ZetaThemeContrastReport {
    <#
    .SYNOPSIS
        Contrast ratios for the palette pairs that carry text, checked against WCAG AA.
    .DESCRIPTION
        Body text needs 4.5:1; secondary text and bold accent/status text need 3:1. Each pair
        is checked against bg, surface and surface2 so hard-to-read combinations are flagged.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][hashtable]$Theme)

    $palette = @{}
    foreach ($key in @('bg', 'surface', 'surface2', 'text', 'muted', 'accent', 'ok', 'warn', 'err', 'info', 'magenta', 'cyan')) {
        $palette[$key] = Get-ZetaPaletteValue -Theme $Theme -Key $key
    }
    $roles = @(
        @{ Key = 'text'; Minimum = 4.5; Label = 'body text' }
        @{ Key = 'muted'; Minimum = 3.0; Label = 'secondary text' }
        @{ Key = 'accent'; Minimum = 3.0; Label = 'accent text' }
        @{ Key = 'ok'; Minimum = 3.0; Label = 'ok text' }
        @{ Key = 'warn'; Minimum = 3.0; Label = 'warning text' }
        @{ Key = 'err'; Minimum = 3.0; Label = 'error text' }
        @{ Key = 'info'; Minimum = 3.0; Label = 'info text' }
        @{ Key = 'magenta'; Minimum = 3.0; Label = 'magenta text' }
        @{ Key = 'cyan'; Minimum = 3.0; Label = 'cyan text' }
    )
    foreach ($role in $roles) {
        foreach ($background in @('bg', 'surface', 'surface2')) {
            $ratio = Get-ZetaContrastRatio -Foreground $palette[$role.Key] -Background $palette[$background]
            if ($null -eq $ratio) { continue }
            $minimum = [double]$role.Minimum
            [pscustomobject]@{
                Pair       = ('{0} on {1}' -f $role.Key, $background)
                Foreground = [string]$role.Key
                Background = [string]$background
                Label      = [string]$role.Label
                Ratio      = [Math]::Round([double]$ratio, 2)
                Minimum    = $minimum
                Pass       = ([double]$ratio -ge $minimum)
            }
        }
    }
}

function ConvertTo-ZetaGradientStops {
    <#
    .SYNOPSIS
        Parse gradient colour stops once into RGB triplets.
    #>
    param([AllowNull()][string[]]$Colors = @())

    $stops = New-Object System.Collections.ArrayList
    foreach ($color in @($Colors)) {
        if (-not $color) { continue }
        $rgb = ConvertFrom-ZetaHex ([string]$color)
        if ($rgb) { [void]$stops.Add($rgb) }
    }
    return $stops.ToArray()
}

function Get-ZetaGradientRgb {
    <#
    .SYNOPSIS
        Interpolate parsed gradient stops at a fraction from 0 to 1. One implementation for
        hex lookup, gradient text and gradient pills.
    #>
    param(
        [object[]]$Stops = @(),
        [double]$Fraction = 0
    )

    if ($Stops.Count -eq 0) { return @(255, 255, 255) }
    if ($Stops.Count -eq 1) { return $Stops[0] }
    if ($Fraction -lt 0) { $Fraction = 0 }
    if ($Fraction -gt 1) { $Fraction = 1 }
    $segments = $Stops.Count - 1
    $scaled = $Fraction * $segments
    $index = [int][Math]::Floor($scaled)
    if ($index -ge $segments) { $index = $segments - 1 }
    $local = $scaled - $index
    $a = $Stops[$index]
    $b = $Stops[$index + 1]
    return @(
        [int][Math]::Round($a[0] + (($b[0] - $a[0]) * $local)),
        [int][Math]::Round($a[1] + (($b[1] - $a[1]) * $local)),
        [int][Math]::Round($a[2] + (($b[2] - $a[2]) * $local))
    )
}

function Get-ZetaGradientColor {
    <#
    .SYNOPSIS
        Interpolate a multi-stop #rrggbb gradient at a fraction from 0 to 1.
    #>
    param(
        [Parameter(Mandatory)][string[]]$Colors,
        [double]$Fraction = 0
    )

    $stops = @(ConvertTo-ZetaGradientStops -Colors $Colors)
    if ($stops.Count -eq 0) { return '#ffffff' }
    $rgb = Get-ZetaGradientRgb -Stops $stops -Fraction $Fraction
    return ('#{0:x2}{1:x2}{2:x2}' -f $rgb[0], $rgb[1], $rgb[2])
}

function ConvertTo-ZetaGradientText {
    <#
    .SYNOPSIS
        Colour text with a left-to-right foreground gradient. Returns plain text in none mode.
    #>
    param(
        [AllowNull()][string]$Text,
        [string[]]$Colors = @(),
        [string]$Mode = 'truecolor'
    )

    if (-not $Text) { return '' }
    if ($Mode -eq 'none' -or -not $Colors -or $Colors.Count -eq 0) { return $Text }
    # Parse stops once: interpolating per character from hex strings spent 80-220 ms per render.
    $stops = @(ConvertTo-ZetaGradientStops -Colors $Colors)
    if ($stops.Count -eq 0) { return $Text }
    $esc = $script:ZetaEsc
    $sb = New-Object System.Text.StringBuilder
    $length = $Text.Length
    $denominator = [Math]::Max(1, $length - 1)
    for ($i = 0; $i -lt $length; $i++) {
        $ch = $Text[$i]
        if ([char]::IsWhiteSpace($ch)) { [void]$sb.Append($ch); continue }
        $rgb = Get-ZetaGradientRgb -Stops $stops -Fraction ($i / $denominator)
        if ($Mode -eq 'truecolor') {
            [void]$sb.Append(("{0}[38;2;{1};{2};{3}m" -f $esc, $rgb[0], $rgb[1], $rgb[2]))
        }
        else {
            [void]$sb.Append((ConvertTo-ZetaAnsi -Hex ('#{0:x2}{1:x2}{2:x2}' -f $rgb[0], $rgb[1], $rgb[2]) -Mode $Mode))
        }
        [void]$sb.Append($ch)
    }
    [void]$sb.Append($esc + '[0m')
    return $sb.ToString()
}

function ConvertTo-ZetaGradientBackground {
    <#
    .SYNOPSIS
        Render a block cell with a background gradient across its padded text.
        Foreground colour and bold are applied once; callers append the trailing reset.
    #>
    param(
        [AllowNull()][string]$Text,
        [string[]]$Colors = @(),
        [string]$Mode = 'truecolor',
        [string]$Foreground = '#ffffff',
        [switch]$Bold
    )

    if (-not $Text) { return '' }
    $boldPart = ''
    if ($Bold) { $boldPart = $script:ZetaEsc + '[1m' }
    $stops = @(ConvertTo-ZetaGradientStops -Colors $Colors)
    if ($Mode -eq 'none' -or $stops.Count -lt 2) {
        return (ConvertTo-ZetaAnsi -Hex $Foreground -Mode $Mode) + $boldPart + $Text
    }
    $esc = $script:ZetaEsc
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append((ConvertTo-ZetaAnsi -Hex $Foreground -Mode $Mode))
    if ($Bold) { [void]$sb.Append($boldPart) }
    $length = $Text.Length
    $denominator = [Math]::Max(1, $length - 1)
    for ($i = 0; $i -lt $length; $i++) {
        $rgb = Get-ZetaGradientRgb -Stops $stops -Fraction ($i / $denominator)
        if ($Mode -eq 'truecolor') {
            [void]$sb.Append(("{0}[48;2;{1};{2};{3}m" -f $esc, $rgb[0], $rgb[1], $rgb[2]))
        }
        else {
            [void]$sb.Append((ConvertTo-ZetaAnsi -Hex ('#{0:x2}{1:x2}{2:x2}' -f $rgb[0], $rgb[1], $rgb[2]) -Background -Mode $Mode))
        }
        [void]$sb.Append($Text[$i])
    }
    return $sb.ToString()
}
