# NOVA mode: the futuristic layer on top of Zeta.
#   - a compact neon startup banner with a gradient rule
#   - `zeta dash`: an orbital command deck with live telemetry and a latency sparkline
# This file is ASCII-only on purpose: Windows PowerShell 5.1 reads BOM-less scripts in the
# OEM code page. Non-ASCII glyphs come from [char] codes or the UTF-8 nova-logo.txt file.

$script:ZetaBannerShown = $false
$script:ZetaHudDot = [string][char]0x00B7
$script:ZetaHudTriangle = [string][char]0x25B8
$script:ZetaHudLambda = [string][char]0x03BB
$script:ZetaHudDiamond = [string][char]0x25C8
$script:ZetaHudEllipsis = [string][char]0x2026
$script:ZetaHudHeavy = [string][char]0x2501
$script:ZetaHudSpinner = @([string][char]0x25D0, [string][char]0x25D3, [string][char]0x25D1, [string][char]0x25D2)

function Get-ZetaNovaLogo {
    $path = Join-Path (Join-Path $script:ModuleRoot 'Themes') 'nova-logo.txt'
    if (Test-Path -LiteralPath $path) {
        try {
            $lines = @(Get-Content -LiteralPath $path -Encoding UTF8)
            if ($lines.Count -ge 3) { return $lines }
        }
        catch { }
    }
    return @('ZETA // NOVA')
}

function Format-ZetaHudText {
    param(
        [AllowNull()][string]$Text,
        [string]$Color,
        [string]$Mode = 'truecolor'
    )
    if ($null -eq $Text) { return '' }
    if ($Mode -eq 'none' -or -not $Color) { return $Text }
    return ((ConvertTo-ZetaAnsi -Hex $Color -Mode $Mode) + $Text + $script:ZetaEsc + '[0m')
}

function Format-ZetaHudRule {
    <#
    .SYNOPSIS
        Full-width horizontal rule painted with the theme gradient (plain in none/ascii mode).
    #>
    param(
        [int]$Width = 88,
        [hashtable]$Theme,
        [string]$Mode = 'truecolor',
        [switch]$Ascii
    )
    if ($Width -lt 1) { return '' }
    $glyph = $script:ZetaHudHeavy
    if ($Ascii) { $glyph = '-' }
    $rule = $glyph * $Width
    if ($Mode -eq 'none' -or -not $Theme) { return $rule }
    $accent = Get-ZetaPaletteValue -Theme $Theme -Key 'accent'
    $info = Get-ZetaPaletteValue -Theme $Theme -Key 'info'
    $magenta = Get-ZetaPaletteValue -Theme $Theme -Key 'magenta'
    return (ConvertTo-ZetaGradientText -Text $rule -Colors @($accent, $info, $magenta) -Mode $Mode)
}

function Get-ZetaSparkline {
    param(
        [double[]]$Values = @(),
        [switch]$Ascii
    )
    $blocks = @([string][char]0x2581, [string][char]0x2582, [string][char]0x2583, [string][char]0x2584, [string][char]0x2585, [string][char]0x2586, [string][char]0x2587, [string][char]0x2588)
    if ($Ascii) { $blocks = @('.', '.', ':', ':', '-', '~', '+', '#') }
    if (-not $Values -or $Values.Count -eq 0) { return '' }
    $max = ($Values | Measure-Object -Maximum).Maximum
    if ($max -le 0) { $max = 1 }
    $sb = New-Object System.Text.StringBuilder
    foreach ($value in $Values) {
        $level = [int][Math]::Round(($value / $max) * 7)
        if ($level -lt 0) { $level = 0 }
        if ($level -gt 7) { $level = 7 }
        [void]$sb.Append($blocks[$level])
    }
    return $sb.ToString()
}

function Get-ZetaDashboardData {
    param(
        [hashtable]$Config,
        [hashtable]$Theme
    )
    if (-not $Config) { $Config = Get-ZetaConfig -Refresh }
    if (-not $Theme) { $Theme = Import-ZetaTheme -Name $Config.theme }
    $path = (Get-Location).Path
    $git = $null
    try { $git = Get-ZetaSensorGit -Arguments @{ Path = $path } } catch { }
    $langs = @()
    try { $langs = @(Get-ZetaSensorLangs -Arguments @{ Path = $path }) } catch { }
    $core = Get-ZetaCorePath
    $sensorVersion = 'not built'
    if ($core) {
        try {
            $first = & $core version 2>$null | Select-Object -First 1
            if ($first) { $sensorVersion = [string]$first }
        }
        catch { }
    }
    $plugins = @()
    try { $plugins = @(Get-ZetaLoadedPluginNames) } catch { }
    $terminal = 'console host'
    if ($env:WT_SESSION) { $terminal = 'Windows Terminal' }
    elseif ($env:TERM_PROGRAM) { $terminal = [string]$env:TERM_PROGRAM }
    $user = $env:USERNAME
    if (-not $user) { $user = $env:USER }
    if (-not $user) { $user = 'user' }
    $psrl = Get-Module -ListAvailable PSReadLine | Sort-Object Version -Descending | Select-Object -First 1
    $history = @()
    try { $history = @(Get-ZetaRenderHistory) } catch { }
    $renderInfo = Get-ZetaPromptRenderInfo
    $gitSummary = Get-ZetaGitSummary -Git $git
    $gitState = [string]$gitSummary.Text
    if (-not $gitState) { $gitState = 'no repo' }
    $gitTone = [string]$gitSummary.Tone
    $langParts = @()
    foreach ($lang in $langs) {
        if (-not $lang) { continue }
        $langName = ''
        $langVersion = ''
        if ($lang -is [hashtable]) {
            if ($lang.ContainsKey('Name')) { $langName = [string]$lang['Name'] }
            if ($lang.ContainsKey('Version')) { $langVersion = [string]$lang['Version'] }
        }
        else {
            $langName = [string]$lang.Name
            if ($lang.PSObject.Properties['Version']) { $langVersion = [string]$lang.Version }
        }
        if (-not $langName) { continue }
        if ($langVersion) { $langParts += ($langName + ' ' + $langVersion) } else { $langParts += $langName }
    }
    $langNames = $langParts -join ', '
    if (-not $langNames) { $langNames = 'none detected' }

    return [pscustomobject]@{
        Version        = $script:ZetaVersion
        Theme          = [string]$Theme.name
        Host           = [System.Environment]::MachineName
        User           = [string]$user
        PowerShell     = $PSVersionTable.PSVersion.ToString()
        PSEdition      = [string]$PSVersionTable.PSEdition
        PSReadLine     = $(if ($psrl) { $psrl.Version.ToString() } else { 'missing' })
        Terminal       = $terminal
        Path           = $path
        DisplayPath    = (Get-ZetaDisplayPath -Path $path -MaxSegments 3 -Shorten)
        Git            = $gitState
        GitTone        = $gitTone
        Langs          = $langNames
        Sensor         = $(if ($core) { Split-Path -Leaf $core } else { 'PowerShell fallback' })
        SensorVersion  = $sensorVersion
        Worker         = $(if ($renderInfo.Async) { 'online' } else { 'sync mode' })
        Cache          = [int]$renderInfo.Cache
        BootMs         = [double]$renderInfo.BootMs
        Plugins        = $plugins.Count
        PluginNames    = ($plugins -join ', ')
        Glyphs         = (Get-ZetaGlyphTier)
        ColorMode      = (Get-ZetaAnsiMode)
        RenderMs       = [double]$renderInfo.RenderMs
        Clock          = (Get-Date).ToString('HH:mm')
        History        = @($history)
        Features       = [pscustomobject]@{
            ShellIntegration = [bool]$Config.features.shellIntegration
            Notifications    = [bool]$Config.features.notifications
            Hyperlinks       = [bool]$Config.features.hyperlinks
            Banner           = [bool]$Config.features.banner
        }
    }
}

function Format-ZetaHudBox {
    param(
        [string]$Title,
        [string[]]$Lines = @(),
        [int]$Width = 80,
        [hashtable]$Theme,
        [string]$Mode = 'truecolor',
        [switch]$Ascii
    )
    $muted = Get-ZetaToneColor -Theme $Theme -Tone 'muted'
    $tl = [string][char]0x256D; $tr = [string][char]0x256E
    $bl = [string][char]0x2570; $br = [string][char]0x256F
    $h = [string][char]0x2500; $v = [string][char]0x2502
    if ($Ascii) { $tl = '+'; $tr = '+'; $bl = '+'; $br = '+'; $h = '-'; $v = '|' }
    $inner = $Width - 4
    $titleText = (' {0} ' -f $Title)
    $fill = $inner - (Get-ZetaVisibleLength $titleText)
    if ($fill -lt 2) { $fill = 2 }
    $out = New-Object System.Collections.Generic.List[string]
    $out.Add('  ' + (Format-ZetaHudText -Text ($tl + $h + $titleText + ($h * $fill) + $tr) -Color $muted -Mode $Mode))
    foreach ($line in $Lines) {
        $text = [string]$line
        $used = Get-ZetaVisibleLength $text
        $pad = $inner - $used
        if ($pad -lt 0) { $pad = 0 }
        $out.Add('  ' + (Format-ZetaHudText -Text ($v + ' ') -Color $muted -Mode $Mode) + $text + (' ' * $pad) + ' ' + (Format-ZetaHudText -Text $v -Color $muted -Mode $Mode))
    }
    $out.Add('  ' + (Format-ZetaHudText -Text ($bl + ($h * ($Width - 2)) + $br) -Color $muted -Mode $Mode))
    return $out.ToArray()
}

function Get-ZetaHudRow {
    param(
        [string]$Label,
        [string]$Value,
        [string]$ValueColor,
        [hashtable]$Theme,
        [string]$Mode,
        [int]$MaxLength = 31
    )
    $muted = Get-ZetaToneColor -Theme $Theme -Tone 'muted'
    if ($MaxLength -gt 2 -and $Value.Length -gt $MaxLength) {
        $Value = $Value.Substring(0, $MaxLength - 1) + $script:ZetaHudEllipsis
    }
    return (Format-ZetaHudText -Text (('{0,-11}' -f $Label)) -Color $muted -Mode $Mode) + (Format-ZetaHudText -Text $Value -Color $ValueColor -Mode $Mode)
}

function Get-ZetaDashboardText {
    param([switch]$Plain, [int]$Frame = -1)

    $config = Get-ZetaConfig
    $theme = Import-ZetaTheme -Name $config.theme
    $data = Get-ZetaDashboardData -Config $config -Theme $theme
    $mode = Get-ZetaAnsiMode
    if ($Plain) { $mode = 'none' }
    $tier = Get-ZetaGlyphTier
    $ascii = ($tier -eq 'ascii')
    $width = Get-ZetaPromptWidth
    $innerWidth = 88
    if ($width -gt 0 -and $width -lt 92) { $innerWidth = [Math]::Max(64, $width - 4) }
    if ($innerWidth % 2 -eq 1) { $innerWidth++ }

    $dot = $script:ZetaHudDot
    $tri = $script:ZetaHudTriangle
    $text = Get-ZetaPaletteValue -Theme $theme -Key 'text'
    $muted = Get-ZetaPaletteValue -Theme $theme -Key 'muted'
    $accent = Get-ZetaPaletteValue -Theme $theme -Key 'accent'
    $info = Get-ZetaPaletteValue -Theme $theme -Key 'info'
    $magenta = Get-ZetaPaletteValue -Theme $theme -Key 'magenta'
    $ok = Get-ZetaPaletteValue -Theme $theme -Key 'ok'
    $warn = Get-ZetaPaletteValue -Theme $theme -Key 'warn'
    $err = Get-ZetaPaletteValue -Theme $theme -Key 'err'

    $lines = New-Object System.Collections.Generic.List[string]

    $logo = @(Get-ZetaNovaLogo)
    $logoWidth = 0
    foreach ($line in $logo) { $lw = Get-ZetaVisibleLength $line; if ($lw -gt $logoWidth) { $logoWidth = $lw } }
    if (-not $ascii -and $logoWidth -le $innerWidth - 4) {
        $colors = @($accent, $info, $magenta)
        foreach ($line in $logo) {
            if ($mode -eq 'none') { $lines.Add('  ' + $line) }
            else { $lines.Add('  ' + (ConvertTo-ZetaGradientText -Text $line -Colors $colors -Mode $mode)) }
        }
    }
    else {
        $title = 'ZETA // NOVA'
        if ($mode -eq 'none') { $lines.Add('  ' + $title) }
        else { $lines.Add('  ' + (ConvertTo-ZetaGradientText -Text $title -Colors @($accent, $info, $magenta) -Mode $mode)) }
    }
    $spin = ''
    if ($Frame -ge 0 -and -not $ascii) { $spin = $script:ZetaHudSpinner[$Frame % $script:ZetaHudSpinner.Count] + ' ' }
    $subtitleLeft = ('{0}ZETA // NOVA  {1}  ORBITAL COMMAND DECK' -f $spin, $dot)
    $subtitleRight = ('v{0}  {1}  {2}  {1}  {3}' -f $data.Version, $dot, $data.Terminal, $data.Clock)
    $gap = $innerWidth - (Get-ZetaVisibleLength $subtitleLeft) - (Get-ZetaVisibleLength $subtitleRight)
    if ($gap -lt 1) { $gap = 1 }
    $lines.Add('  ' + (Format-ZetaHudText -Text $subtitleLeft -Color $accent -Mode $mode) + (' ' * $gap) + (Format-ZetaHudText -Text $subtitleRight -Color $muted -Mode $mode))
    $lines.Add('  ' + (Format-ZetaHudRule -Width $innerWidth -Theme $theme -Mode $mode -Ascii:$ascii))
    $lines.Add('')

    # two-column telemetry
    $colWidth = [int][Math]::Floor(($innerWidth - 4) / 2)
    $maxValue = [Math]::Max(10, $colWidth - 11)
    $left = @(
        (Get-ZetaHudRow -Label 'host' -Value $data.Host -ValueColor $text -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'user' -Value $data.User -ValueColor $text -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'shell' -Value (('PS {0} ({1})' -f $data.PowerShell, $data.PSEdition)) -ValueColor $text -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'psreadline' -Value $data.PSReadLine -ValueColor $text -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'theme' -Value $data.Theme -ValueColor $accent -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'render' -Value (('{0} {1} {2}' -f $data.Glyphs, $dot, $data.ColorMode)) -ValueColor $muted -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'cache' -Value (('{0} keys {1} {2} ms boot' -f $data.Cache, $dot, [Math]::Round([double]$data.BootMs, 1))) -ValueColor $muted -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'banner' -Value $(if ($data.Features.Banner) { 'online' } else { 'off' }) -ValueColor $(if ($data.Features.Banner) { $ok } else { $muted }) -Theme $theme -Mode $mode -MaxLength $maxValue)
    )
    $gitColor = $muted
    if ($data.GitTone -eq 'ok') { $gitColor = $ok } elseif ($data.GitTone -eq 'warn') { $gitColor = $warn } elseif ($data.GitTone -eq 'err') { $gitColor = $err }
    $featuresText = ('marks {0} {1} notify {2} {3} links {4}' -f $(if ($data.Features.ShellIntegration) { 'on' } else { 'off' }), $dot, $(if ($data.Features.Notifications) { 'on' } else { 'off' }), $dot, $(if ($data.Features.Hyperlinks) { 'on' } else { 'off' }))
    $right = @(
        (Get-ZetaHudRow -Label 'path' -Value $data.DisplayPath -ValueColor $text -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'git' -Value $data.Git -ValueColor $gitColor -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'langs' -Value $data.Langs -ValueColor $info -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'sensor' -Value (('{0} {1}' -f $data.Sensor, $data.SensorVersion).Trim()) -ValueColor $text -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'worker' -Value $data.Worker -ValueColor $(if ($data.Worker -eq 'online') { $ok } else { $warn }) -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'plugins' -Value ([string]$data.Plugins) -ValueColor $text -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'features' -Value $featuresText -ValueColor $muted -Theme $theme -Mode $mode -MaxLength $maxValue)
        (Get-ZetaHudRow -Label 'clock' -Value $data.Clock -ValueColor $accent -Theme $theme -Mode $mode -MaxLength $maxValue)
    )
    if ($ascii) {
        $headerLeft = Format-ZetaHudText -Text '> CORE' -Color $accent -Mode $mode
        $headerRight = Format-ZetaHudText -Text '> ORBIT' -Color $magenta -Mode $mode
    }
    else {
        $headerLeft = Format-ZetaHudText -Text ($tri + ' CORE') -Color $accent -Mode $mode
        $headerRight = Format-ZetaHudText -Text ($tri + ' ORBIT') -Color $magenta -Mode $mode
    }
    $lines.Add('  ' + $headerLeft + (' ' * [Math]::Max(1, ($colWidth - (Get-ZetaVisibleLength $headerLeft)))) + '  ' + $headerRight)
    $rows = [Math]::Max($left.Count, $right.Count)
    for ($i = 0; $i -lt $rows; $i++) {
        $l = ''
        $r = ''
        if ($i -lt $left.Count) { $l = $left[$i] }
        if ($i -lt $right.Count) { $r = $right[$i] }
        $lPad = $colWidth - (Get-ZetaVisibleLength $l)
        if ($lPad -lt 0) { $lPad = 0 }
        $lines.Add('  ' + $l + (' ' * $lPad) + '  ' + $r)
    }
    $lines.Add('')

    # latency pulse
    $history = @($data.History)
    $spark = ''
    $stats = 'waiting for samples'
    if ($history.Count -gt 0) {
        $recent = @($history | Select-Object -Last 24)
        $spark = Get-ZetaSparkline -Values $recent -Ascii:$ascii
        $avg = ($recent | Measure-Object -Average).Average
        $last = $recent[$recent.Count - 1]
        $stats = ('last {0:N2} ms  {1}  avg {2:N2} ms  {3}  {4} samples' -f $last, $dot, $avg, $dot, $recent.Count)
    }
    $sparkPart = $spark
    if ($spark -and $mode -ne 'none' -and -not $ascii) {
        $sparkPart = ConvertTo-ZetaGradientText -Text $spark -Colors @($info, $accent, $magenta) -Mode $mode
    }
    $pulseLine = (Format-ZetaHudText -Text 'LATENCY PULSE  ' -Color $accent -Mode $mode) + $sparkPart + (Format-ZetaHudText -Text ('  ' + $stats) -Color $muted -Mode $mode)
    foreach ($boxLine in (Format-ZetaHudBox -Title 'PULSE' -Lines @($pulseLine) -Width $innerWidth -Theme $theme -Mode $mode -Ascii:$ascii)) { $lines.Add($boxLine) }
    $lines.Add('')

    $commands = ('zeta nova {0} zeta dash watch {0} zeta theme edit {0} zeta help {0} zeta doctor' -f $dot)
    foreach ($boxLine in (Format-ZetaHudBox -Title 'COMMAND DECK' -Lines @((Format-ZetaHudText -Text $commands -Color $text -Mode $mode)) -Width $innerWidth -Theme $theme -Mode $mode -Ascii:$ascii)) { $lines.Add($boxLine) }
    return ($lines -join "`n")
}

function Get-ZetaBannerText {
    $config = Get-ZetaConfig
    $mode = Get-ZetaAnsiMode
    $tier = Get-ZetaGlyphTier
    $dot = $script:ZetaHudDot
    if ($mode -eq 'none' -or $tier -eq 'ascii') {
        return ("ZETA // NOVA v{0}  -  orbital shell online`n  zeta dash  |  zeta nova  |  zeta theme edit  |  zeta help" -f $script:ZetaVersion)
    }
    $theme = Import-ZetaTheme -Name $config.theme
    $accent = Get-ZetaPaletteValue -Theme $theme -Key 'accent'
    $info = Get-ZetaPaletteValue -Theme $theme -Key 'info'
    $magenta = Get-ZetaPaletteValue -Theme $theme -Key 'magenta'
    $muted = Get-ZetaPaletteValue -Theme $theme -Key 'muted'
    $title = ConvertTo-ZetaGradientText -Text ($script:ZetaHudDiamond + ' ZETA // NOVA') -Colors @($accent, $info, $magenta) -Mode $mode
    $line1 = '  ' + $title + '  ' + (Format-ZetaHudText -Text (('v{0}  {1}  orbital shell online' -f $script:ZetaVersion, $dot)) -Color $muted -Mode $mode)
    $ruleWidth = 44
    $width = Get-ZetaPromptWidth
    if ($width -gt 20) { $ruleWidth = [Math]::Max(20, [Math]::Min(56, $width - 4)) }
    $rule = Format-ZetaHudRule -Width $ruleWidth -Theme $theme -Mode $mode
    $line2 = '  ' + (Format-ZetaHudText -Text $script:ZetaHudLambda -Color $accent -Mode $mode) + (Format-ZetaHudText -Text ('  zeta dash  {0}  zeta nova  {0}  zeta theme edit  {0}  zeta help' -f $dot) -Color $muted -Mode $mode)
    return ($line1 + "`n  " + $rule + "`n" + $line2)
}

function Show-ZetaNovaBanner {
    try {
        $text = Get-ZetaBannerText
        $script:ZetaBannerShown = $true
        [Console]::Out.WriteLine($text)
        [Console]::Out.WriteLine('')
    }
    catch { }
}
