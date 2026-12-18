# Prompt writer. Keep this file allocation-light: it runs before every command.

$script:ZetaCommandStart = $null
$script:ZetaLastDurationMs = 0
$script:ZetaLastExitCode = 0
$script:ZetaLastRenderMs = 0
$script:ZetaHooksInstalled = $false
$script:ZetaEditorColors = @{}
$script:ZetaEditorTheme = ''
$script:ZetaPowerShellStyleTheme = ''
$script:ZetaPowerShellStyleDefaults = $null
$script:ZetaTitleCache = ''
$script:ZetaPromptRendered = $false
$script:ZetaVisitHook = $null
$script:ZetaLastVisitPath = ''
$script:ZetaLeftCache = $null
$script:ZetaRenderHistory = New-Object 'System.Collections.Generic.List[double]'

function Get-ZetaPromptState {
    param([int]$ExitCode = 0, [double]$DurationMs = 0)

    $config = Get-ZetaConfig
    $path = (Get-Location).Path

    $gitKey = "git|$path"
    $git = Get-ZetaCached -Key $gitKey -Sensor 'git' -Arguments @{ Path = $path } -Ttl $config.cache.git -Fallback $null

    $langsKey = "langs|$path"
    $langs = Get-ZetaCached -Key $langsKey -Sensor 'langs' -Arguments @{ Path = $path } -Ttl $config.cache.langs -Fallback $null

    $kube = $null
    if ([bool]$env:KUBECONFIG -or (Test-Path -LiteralPath (Join-Path $HOME '.kube/config') -ErrorAction SilentlyContinue)) {
        $kube = Get-ZetaCached -Key 'kube' -Sensor 'kube' -Ttl $config.cache.kube -Fallback $null
    }

    $battery = $null
    if (-not $env:ZETA_NO_BATTERY) {
        $battery = Get-ZetaCached -Key 'battery' -Sensor 'battery' -Ttl 60000 -Fallback $null
    }

    return @{
        Path       = $path
        ExitCode   = $ExitCode
        DurationMs = $DurationMs
        Git        = $git
        Langs      = $langs
        Kube       = $kube
        Battery    = $battery
        HistoryId  = 0
        Hyperlinks = $false
        Config     = $config
    }
}

function Get-ZetaPromptCells {
    param(
        [object[]]$Entries,
        [hashtable]$Theme,
        [hashtable]$State
    )

    $cells = @()
    if (-not $Entries) { return $cells }
    foreach ($entry in $Entries) {
        if (-not $entry) { continue }
        $id = [string]$entry.segment
        if (-not $id) { continue }
        $cell = Get-ZetaSegmentCell -Id $id -Entry (ConvertTo-ZetaHashtable $entry) -Theme $Theme -State $State
        if ($cell -and $cell.Text) { $cells += $cell }
    }
    return $cells
}

function Format-ZetaTransientLine {
    <#
    .SYNOPSIS
        Compact replacement for the previous prompt line (experimental).
    #>
    param([hashtable]$Theme, [hashtable]$State)

    $mode = Get-ZetaAnsiMode
    $arrow = Get-ZetaGlyph 'prompt'
    $dir = Get-ZetaDisplayPath -Path $State.Path -MaxSegments 2 -Shorten
    $accent = Get-ZetaToneColor -Theme $Theme -Tone 'accent'
    if ($mode -eq 'none') { return "$arrow $dir" }
    return ('{0}{1}{2} {3}{0}' -f ($script:ZetaEsc + '[0m'), (ConvertTo-ZetaAnsi -Hex $accent -Mode $mode), $arrow, $dir)
}

function Get-ZetaPromptSignature {
    <#
    .SYNOPSIS
        Fingerprint of everything the LEFT line depends on. If it matches, the rendered
        string is reused verbatim - this is what keeps warm renders in the low milliseconds.
    #>
    param(
        [hashtable]$State,
        [hashtable]$Theme,
        [int]$Width,
        [string]$Mode,
        [int]$RightReserve
    )

    $git = ''
    if ($State.Git -and $State.Git.Repo) {
        $git = '{0},{1},{2},{3},{4},{5},{6},{7}' -f $State.Git.Branch, $State.Git.Ahead, $State.Git.Behind, $State.Git.Staged, $State.Git.Modified, $State.Git.Untracked, $State.Git.Conflict, $State.Git.Stash
    }
    $langs = ''
    if ($State.Langs) { $langs = (@($State.Langs | ForEach-Object { "$($_.Name):$($_.Version)" }) -join ',') }

    return ('{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}|{8}|{9}|{10}|{11}|{12}|{13}|{14}|{15}' -f `
            $Theme.name, $Mode, $Width, $RightReserve, $State.Path, $State.ExitCode, $git, $langs,
        $State.Kube, $env:VIRTUAL_ENV, $env:AWS_PROFILE, $env:AWS_DEFAULT_PROFILE, $env:DOCKER_CONTEXT, (Test-ZetaElevated), (Get-ZetaGlyphTier), $State.Hyperlinks)
}

function Write-ZetaPrompt {
    param([switch]$Force, [switch]$Capture, [bool]$Success = $true)

    $config = Get-ZetaConfig
    $theme = Import-ZetaTheme -Name $config.theme
    $mode = Get-ZetaAnsiMode
    $width = Get-ZetaPromptWidth
    $renderStart = [DateTime]::UtcNow

    # Exit code must be captured by the caller (Set-ZetaPromptFunction) as its very first
    # statement: any successful command in between resets $? to True.
    $exitCode = 0
    if (-not $Success) {
        $exitCode = 1
        $native = 0
        # The variable does not exist until the first native command runs (StrictMode-safe read).
        if (Test-Path Variable:\global:LASTEXITCODE) { $native = [int]$global:LASTEXITCODE }
        if ($native -ne 0) { $exitCode = $native }
    }

    $rawDurationMs = 0
    if ($script:ZetaCommandStart) {
        $rawDurationMs = ([DateTime]::UtcNow - $script:ZetaCommandStart).TotalMilliseconds
        $script:ZetaLastDurationMs = $rawDurationMs
        $script:ZetaCommandStart = $null
    }
    $durationMs = 0
    if ($config.prompt.duration) { $durationMs = $rawDurationMs }
    $script:ZetaLastExitCode = $exitCode

    [void](Receive-ZetaWorker)
    $state = Get-ZetaPromptState -ExitCode $exitCode -DurationMs $durationMs

    # Real terminal only: OSC 133/7/9;9 marks and clickable directory links are for a live
    # terminal, never for captured prompt strings used by docs and parity tests.
    $integration = $false
    if (-not $Capture -and (Test-ZetaShellIntegration -Config $config)) { $integration = $true }
    if ($integration -and $config.features.hyperlinks) { $state.Hyperlinks = $true }

    # Directory tracking for the z plugin: one append per actual cd, never per prompt.
    if ($script:ZetaVisitHook -and $script:ZetaLastVisitPath -ne $state.Path) {
        $script:ZetaLastVisitPath = $state.Path
        try { & $script:ZetaVisitHook $state.Path } catch { }
    }

    $separator = Get-ZetaGlyph 'pipe'
    if ($theme.glyphs -and $theme.glyphs.ContainsKey('separator') -and $theme.glyphs.separator) { $separator = [string]$theme.glyphs.separator }

    # The right side is cheap and changes every render (duration / clock). Build it first so the
    # left side can be laid out against the space it actually leaves.
    $rightCells = @()
    if ($config.prompt.rightAlign) {
        $rightCells = @(Get-ZetaPromptCells -Entries $theme.prompt.right -Theme $theme -State $state)
    }
    $rightText = ''
    $rightLength = 0
    if ($rightCells.Count -gt 0) {
        $rightText = Format-ZetaCells -Cells $rightCells -Theme $theme -Mode $mode -Separator $separator
        # Count the visible length of the rendered cells so block padding and gaps are
        # reserved in every colour mode.
        $rightLength = Get-ZetaVisibleLength $rightText
    }

    $corner = Get-ZetaGlyph 'corner'
    $cornerEnd = Get-ZetaGlyph 'cornerEnd'
    $dash = Get-ZetaGlyph 'dash'
    $arrow = Get-ZetaGlyph 'prompt'
    $muted = Get-ZetaToneColor -Theme $theme -Tone 'muted'
    $accent = Get-ZetaToneColor -Theme $theme -Tone 'accent'
    # Box corners are two cells in the unicode tier and zero in the plain ascii tier.
    # Plain colour mode also adds one space after the frame.
    $frameLength = Get-ZetaVisibleLength ($corner + $dash)
    if ($mode -eq 'none') { $frameLength += 1 }

    # The left side is expensive (segment dispatch, palette lookups, width maths) and only
    # changes when its inputs change - so memoise the rendered string on a signature.
    $signature = Get-ZetaPromptSignature -State $state -Theme $theme -Width $width -Mode $mode -RightReserve $rightLength
    $cached = $script:ZetaLeftCache
    if ($cached -and $cached.Signature -eq $signature) {
        $leftText = $cached.Text
        $leftLength = $cached.Length
    }
    else {
        $leftCells = @(Get-ZetaPromptCells -Entries $theme.prompt.left -Theme $theme -State $state)
        $leftCells = @(Fit-ZetaCells -Cells $leftCells -Width $width -RightReserve $rightLength -FrameWidth $frameLength)
        $leftText = Format-ZetaCells -Cells $leftCells -Theme $theme -Mode $mode -Separator $separator

        $leftLength = (Get-ZetaVisibleLength $leftText) + $frameLength
        $script:ZetaLeftCache = @{ Signature = $signature; Text = $leftText; Length = $leftLength }
    }

    $padding = ''
    if ($rightLength -gt 0 -and $width -gt ($leftLength + $rightLength)) {
        $padding = ' ' * ($width - $leftLength - $rightLength)
    }

    $esc = $script:ZetaEsc
    if ($mode -eq 'none') {
        # Plain cells have no pill padding here, so keep one space after the frame.
        $line1 = "$corner$dash $leftText$padding$rightText"
        $line2 = "$cornerEnd$dash$arrow "
    }
    else {
        $line1 = (ConvertTo-ZetaAnsi -Hex $muted -Mode $mode) + $corner + $dash + "$esc[0m" + $leftText + $padding + $rightText
        $line2 = (ConvertTo-ZetaAnsi -Hex $muted -Mode $mode) + $cornerEnd + $dash + "$esc[0m" + (ConvertTo-ZetaAnsi -Hex $accent -Mode $mode) + $arrow + "$esc[0m" + ' '
    }

    $output = $line1 + "`n" + $line2
    $script:ZetaPromptRendered = $true

    if ($integration) {
        $prefix = Get-ZetaPromptPrefix -Path $state.Path -ExitCode $exitCode
        if ($config.features.notifications -and $rawDurationMs -gt 0 -and $rawDurationMs -ge [int]$config.prompt.notifyThresholdMs) {
            $label = Get-ZetaDisplayPath -Path $state.Path -MaxSegments 2 -Shorten
            $took = Format-ZetaDuration -Milliseconds $rawDurationMs
            if ($exitCode -eq 0) { $body = "Command finished in $took" }
            else { $body = "Command failed (exit $exitCode) in $took" }
            Send-ZetaTerminalNotification -Title ("Zeta | {0}" -f $label) -Body $body
        }
        # OSC 133 A starts the prompt, B starts the command line; C is emitted when a line
        # is accepted by PSReadLine, D is emitted at the start of the next prompt.
        $output = $prefix + $output + (Get-ZetaShellIntegrationMark -Stage 'B')
    }

    if (-not $Capture -and $config.prompt.title) { Update-ZetaTerminalTitle -Theme $theme -Path $state.Path -Git $state.Git }

    $script:ZetaLastRenderMs = [Math]::Round((([DateTime]::UtcNow) - $renderStart).TotalMilliseconds, 2)
    if ($script:ZetaRenderHistory) {
        $script:ZetaRenderHistory.Add([double]$script:ZetaLastRenderMs)
        if ($script:ZetaRenderHistory.Count -gt 32) { $script:ZetaRenderHistory.RemoveAt(0) }
    }
    # Return the prompt; do not write it. When a prompt function returns an empty string,
    # the console host appends its own "PS>" fallback after ours.
    return $output
}

function Update-ZetaTerminalTitle {
    param([hashtable]$Theme, [string]$Path, [hashtable]$Git)

    try {
        if (-not $Path) { $Path = (Get-Location).Path }
        $display = Get-ZetaDisplayPath -Path $Path -MaxSegments 2
        $branch = ''
        if ($Git -and $Git.Repo -and $Git.Branch) { $branch = '  ' + (Get-ZetaGlyph 'branch') + ' ' + $Git.Branch }
        $title = "$display$branch  |  Zeta $($Theme.name)"
        if ($title -eq $script:ZetaTitleCache) { return }
        $Host.UI.RawUI.WindowTitle = $title
        $script:ZetaTitleCache = $title
    }
    catch { }
}

function Test-ZetaPredictiveSupport {
    <#
    .SYNOPSIS
        True when PSReadLine exposes PredictionSource (2.2+). PSReadLine 2.0 (ships with 5.1) does not.
    #>
    try {
        if (-not (Get-Module -Name PSReadLine)) { Import-Module PSReadLine -ErrorAction Stop }
        $options = Get-PSReadLineOption -ErrorAction Stop
        return [bool]($options.PSObject.Properties['PredictionSource'])
    }
    catch { return $false }
}

function Set-ZetaCompletionKeys {
    <#
    .SYNOPSIS
        Bind Tab to the configured completion style; the other style always lives on Shift+Tab.
    .DESCRIPTION
        tab        -> Tab cycles inline completions, Shift+Tab opens the selection menu
        menu       -> Tab opens the dropdown menu, Shift+Tab cycles inline
        predictive -> same as menu, plus PSReadLine ListView predictions (requires 2.2+)
    #>
    param([string]$Mode = 'tab')

    try { if (-not (Get-Module -Name PSReadLine)) { Import-Module PSReadLine -ErrorAction Stop } } catch { return $false }

    $primary = 'Complete'
    $alternate = 'MenuComplete'
    if ($Mode -eq 'menu' -or $Mode -eq 'predictive') {
        $primary = 'MenuComplete'
        $alternate = 'Complete'
    }

    $bound = $true
    try { Set-PSReadLineKeyHandler -Key Tab -Function $primary -ErrorAction Stop }
    catch { $bound = $false }
    try { Set-PSReadLineKeyHandler -Key 'Shift+Tab' -Function $alternate -ErrorAction Stop } catch { }
    return $bound
}

function Set-ZetaPredictiveMode {
    <#
    .SYNOPSIS
        Toggle PSReadLine predictions. Returns Success + the real reason on failure.
    .DESCRIPTION
        PSReadLine refuses to enable predictions when the console output is redirected or lacks
        VT processing, so a bare boolean loses the one detail the user needs to fix it.
    #>
    param([bool]$Enabled)

    if (-not $Enabled) {
        try { Set-PSReadLineOption -PredictionSource None -ErrorAction Stop } catch { }
        return @{ Success = $false; Message = 'disabled' }
    }
    try {
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin -ErrorAction Stop
        Set-PSReadLineOption -PredictionViewStyle ListView -ErrorAction Stop
        return @{ Success = $true; Message = 'enabled' }
    }
    catch {
        return @{ Success = $false; Message = $_.Exception.Message }
    }
}

function Set-ZetaSyntaxColors {
    <#
    .SYNOPSIS
        Theme PSReadLine's syntax highlighting, selection and completion/prediction menus.
    .DESCRIPTION
        Values are passed as #rrggbb where PSReadLine accepts them on both 2.0 (5.1) and 2.2+
        (PS7). Newer tokens are added only when the installed PSReadLine exposes their option
        property, so an older module never rejects the whole map. Selection rows combine the
        palette foreground and surface2 background with real ANSI sequences built from [char]27
        (not a backtick-e literal, which Windows PowerShell 5.1 cannot parse).
    #>
    param([hashtable]$Theme)

    if (-not $Theme) { return $false }
    $mode = Get-ZetaAnsiMode
    if ($mode -eq 'none') { return $false }
    try {
        if (-not (Get-Module -Name PSReadLine)) { Import-Module PSReadLine -ErrorAction Stop }
        $options = Get-PSReadLineOption -ErrorAction Stop
        $surface = Get-ZetaThemeSurface -Theme $Theme
        $tokenProperties = @{
            Command                = 'CommandColor'
            Parameter              = 'ParameterColor'
            String                 = 'StringColor'
            Operator               = 'OperatorColor'
            Variable               = 'VariableColor'
            Comment                = 'CommentColor'
            Keyword                = 'KeywordColor'
            Number                 = 'NumberColor'
            Type                   = 'TypeColor'
            Member                 = 'MemberColor'
            Error                  = 'ErrorColor'
            Selection              = 'SelectionColor'
            Default                = 'DefaultTokenColor'
            Emphasis               = 'EmphasisColor'
            ContinuationPrompt     = 'ContinuationPromptColor'
            InlinePrediction       = 'InlinePredictionColor'
            ListPrediction         = 'ListPredictionColor'
            ListPredictionSelected = 'ListPredictionSelectedColor'
            ListPredictionTooltip  = 'ListPredictionTooltipColor'
        }
        $colors = @{}
        foreach ($token in @($surface.Editor.Keys)) {
            $propertyName = $tokenProperties[$token]
            if (-not $propertyName) { continue }
            if (-not $options.PSObject.Properties[$propertyName]) { continue }
            if ($token -eq 'Selection' -and $mode -ne 'none') {
                $colors[$token] = (ConvertTo-ZetaAnsi -Hex $surface.Editor.Default -Mode $mode) + (ConvertTo-ZetaAnsi -Hex $surface.Editor.Selection -Background -Mode $mode)
            }
            elseif ($token -eq 'ListPredictionSelected' -and $mode -ne 'none') {
                $colors[$token] = (ConvertTo-ZetaAnsi -Hex $surface.Editor.ListPredictionSelected -Mode $mode) + (ConvertTo-ZetaAnsi -Hex $surface.Editor.Selection -Background -Mode $mode)
            }
            else {
                $colors[$token] = [string]$surface.Editor[$token]
            }
        }
        if ($colors.Count -eq 0) { return $false }
        Set-PSReadLineOption -Colors $colors -ErrorAction Stop
        $script:ZetaEditorColors = $colors
        $script:ZetaEditorTheme = [string]$Theme.name
        return $true
    }
    catch { return $false }
}

function Test-ZetaPowerShellStyleSupport {
    <#
    .SYNOPSIS
        True on PowerShell 7.2+ where $PSStyle can theme formatting and file listings.
    #>
    try { return [bool](Get-Variable -Name 'PSStyle' -Scope Global -ErrorAction Stop) }
    catch { return $false }
}

function Set-ZetaPowerShellStyle {
    <#
    .SYNOPSIS
        Theme PowerShell 7 formatting, progress, table headers and Get-ChildItem colours.
    .DESCRIPTION
        Capability-gated: Windows PowerShell 5.1 has no $PSStyle, so the function returns false.
        Plain colour mode (none / NO_COLOR) leaves $PSStyle untouched instead of forcing ANSI.
    #>
    param([hashtable]$Theme)

    if (-not $Theme) { return $false }
    if (-not (Test-ZetaPowerShellStyleSupport)) { return $false }
    $mode = Get-ZetaAnsiMode
    if ($mode -eq 'none') { return $false }
    try {
        $ps = Get-Variable -Name 'PSStyle' -Scope Global -ValueOnly -ErrorAction Stop
        $surface = Get-ZetaThemeSurface -Theme $Theme
        $applied = $false

        # Remember PowerShell's own defaults once so disabling theme colours can restore them.
        if ($null -eq $script:ZetaPowerShellStyleDefaults) {
            $defaults = @{ Formatting = @{}; FileInfo = @{}; Extensions = @{}; Progress = $null }
            foreach ($key in @($surface.Formatting.Keys)) {
                try { $defaults.Formatting[$key] = $ps.Formatting.$key } catch { }
            }
            foreach ($key in @('Directory', 'SymbolicLink', 'Executable')) {
                try { $defaults.FileInfo[$key] = $ps.FileInfo.$key } catch { }
            }
            foreach ($ext in @($surface.FileInfo.Extensions.Keys)) {
                try { $defaults.Extensions[$ext] = $ps.FileInfo.Extension[$ext] } catch { }
            }
            try { $defaults.Progress = $ps.Progress.Style } catch { }
            $script:ZetaPowerShellStyleDefaults = $defaults
        }

        foreach ($key in @($surface.Formatting.Keys)) {
            $ansi = ConvertTo-ZetaAnsi -Hex $surface.Formatting[$key] -Mode $mode
            if (-not $ansi) { continue }
            try { $ps.Formatting.$key = $ansi; $applied = $true } catch { }
        }
        foreach ($key in @('Directory', 'SymbolicLink', 'Executable')) {
            $ansi = ConvertTo-ZetaAnsi -Hex $surface.FileInfo[$key] -Mode $mode
            if (-not $ansi) { continue }
            try { $ps.FileInfo.$key = $ansi; $applied = $true } catch { }
        }
        foreach ($ext in @($surface.FileInfo.Extensions.Keys)) {
            $ansi = ConvertTo-ZetaAnsi -Hex $surface.FileInfo.Extensions[$ext] -Mode $mode
            if (-not $ansi) { continue }
            try { $ps.FileInfo.Extension[$ext] = $ansi; $applied = $true } catch { }
        }
        if ($surface.Progress -and $surface.Progress.Style) {
            $ansi = ConvertTo-ZetaAnsi -Hex $surface.Progress.Style -Mode $mode
            if ($ansi) { try { $ps.Progress.Style = $ansi; $applied = $true } catch { } }
        }
        if ($applied) { $script:ZetaPowerShellStyleTheme = [string]$Theme.name }
        return $applied
    }
    catch { return $false }
}

function Get-ZetaEditorThemeState {
    <#
    .SYNOPSIS
        Last applied editor theme and token map (used by diagnostics and verification).
    #>
    return [pscustomobject]@{
        Theme      = $script:ZetaEditorTheme
        Tokens     = @($script:ZetaEditorColors.Keys | Sort-Object)
        Colors     = $script:ZetaEditorColors
        StyleTheme = $script:ZetaPowerShellStyleTheme
    }
}

function Reset-ZetaEditorThemeRuntime {
    <#
    .SYNOPSIS
        Clear Zeta editor/PSStyle roles and restore PowerShell's colour defaults.
    .DESCRIPTION
        Used when syntax highlighting is disabled or colour mode is plain (none/NO_COLOR), so
        the doctor report and tracked state never claim colours are still applied.
    #>
    try {
        if (-not (Get-Module -Name PSReadLine)) { Import-Module PSReadLine -ErrorAction Stop }
        Set-PSReadLineOption -Colors @{} -ErrorAction Stop
    }
    catch { }
    if ($script:ZetaPowerShellStyleDefaults -and (Test-ZetaPowerShellStyleSupport)) {
        try {
            $ps = Get-Variable -Name 'PSStyle' -Scope Global -ValueOnly -ErrorAction Stop
            $defaults = $script:ZetaPowerShellStyleDefaults
            foreach ($key in @($defaults.Formatting.Keys)) {
                try { $ps.Formatting.$key = $defaults.Formatting[$key] } catch { }
            }
            foreach ($key in @($defaults.FileInfo.Keys)) {
                try { $ps.FileInfo.$key = $defaults.FileInfo[$key] } catch { }
            }
            foreach ($ext in @($defaults.Extensions.Keys)) {
                if ($null -eq $defaults.Extensions[$ext]) { continue }
                try { $ps.FileInfo.Extension[$ext] = $defaults.Extensions[$ext] } catch { }
            }
            if ($null -ne $defaults.Progress) {
                try { $ps.Progress.Style = $defaults.Progress } catch { }
            }
        }
        catch { }
    }
    $script:ZetaEditorColors = @{}
    $script:ZetaEditorTheme = ''
    $script:ZetaPowerShellStyleTheme = ''
    return $true
}

function Enable-ZetaPromptHooks {
    <#
    .SYNOPSIS
        PSReadLine integration: timing hook + history UX + theming of the line editor.
        Every call is capability-gated so a PSReadLine upgrade cannot break the prompt.
    #>
    if ($script:ZetaHooksInstalled) { return }
    if (-not (Get-Module -Name PSReadLine)) {
        try { Import-Module PSReadLine -ErrorAction Stop } catch { return }
    }
    $config = Get-ZetaConfig

    try {
        # Timing: fires when the line is accepted, before execution - no Enter rebinding.
        Set-PSReadLineOption -AddToHistoryHandler {
            param([string]$line)
            $now = [DateTime]::UtcNow
            $global:ZetaCommandStart = $now
            $global:ZetaLastCommandLine = $line
            try { $script:ZetaCommandStart = $now } catch { }
            try {
                $cfg = Get-ZetaConfig
                if (Test-ZetaShellIntegration -Config $cfg) {
                    $script:ZetaShellCommandPending = $true
                    Write-ZetaShellIntegrationRaw -Sequence ((Get-ZetaShellIntegrationMark -Stage 'C') + (Get-ZetaProgressSequence -State 3))
                }
            }
            catch { }
            return $true
        }
    }
    catch { }

    try {
        Set-PSReadLineOption -HistorySearchCursorMovesToEnd
        Set-PSReadLineOption -BellStyle None -ErrorAction Stop
    }
    catch { }

    if ($config.features.historySearch) {
        try {
            Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
            Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
        }
        catch { }
        try { Set-PSReadLineKeyHandler -Key 'Ctrl+d' -Function DeleteCharOrExit } catch { }
    }

    # Completion style is independent of history search: Tab is always bound, Shift+Tab is the
    # alternate style, so switching modes never leaves you without completion.
    [void](Set-ZetaCompletionKeys -Mode ([string]$config.features.completion))

    if ($config.features.predictions) {
        try {
            if (Test-ZetaPredictiveSupport) {
                Set-PSReadLineOption -PredictionSource HistoryAndPlugin -ErrorAction Stop
                Set-PSReadLineOption -PredictionViewStyle ListView -ErrorAction Stop
            }
        }
        catch { }
    }

    if ($config.features.syntaxHighlighting -and (Get-ZetaAnsiMode) -ne 'none') {
        $activeTheme = Import-ZetaTheme -Name $config.theme
        [void](Set-ZetaSyntaxColors -Theme $activeTheme)
        [void](Set-ZetaPowerShellStyle -Theme $activeTheme)
    }
    else {
        [void](Reset-ZetaEditorThemeRuntime)
    }

    $script:ZetaHooksInstalled = $true
}

function Remove-ZetaPromptHooks {
    try { Set-PSReadLineOption -AddToHistoryHandler $null } catch { }
    $script:ZetaHooksInstalled = $false
}

function Get-ZetaRenderHistory {
    return @($script:ZetaRenderHistory)
}

function Set-ZetaPromptFunction {
    <#
    .SYNOPSIS
        Install the global prompt. Replaces any previous Zeta prompt, never user code.
    #>
    $scriptBlock = {
        # First statement on purpose: $? still holds the executed command's status here.
        # Anything that runs first would reset it to True.
        $zetaSuccess = $?
        try {
            return (Write-ZetaPrompt -Success $zetaSuccess)
        }
        catch {
            # A broken prompt must never trap the user in a shell with no prompt.
            return 'zeta> '
        }
    }
    Set-Item -Path Function:\global:prompt -Value $scriptBlock -Force
}

function Get-ZetaPromptRenderInfo {
    return @{
        RenderMs   = $script:ZetaLastRenderMs
        DurationMs = $script:ZetaLastDurationMs
        ExitCode   = $script:ZetaLastExitCode
        BootMs     = $script:ZetaBootMs
        Async      = [bool]$script:ZetaWorkerReady
        Cache      = $script:ZetaCache.Count
        Failures   = $script:ZetaWorkerFailures
    }
}
