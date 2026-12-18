function Get-ZetaCompletion {
    <#
    .SYNOPSIS
        Show the completion style and the Tab / Shift+Tab bindings that are actually in effect.

    .DESCRIPTION
        Modes:
          tab        Tab cycles completions inline (default, classic PowerShell behaviour)
          menu       Tab opens the selection dropdown; arrow keys pick, Enter accepts
          predictive menu + PSReadLine ListView predictions (needs PSReadLine 2.2+, i.e. PS7)

        Whichever mode is active, the other one stays on Shift+Tab.

    .EXAMPLE
        Get-ZetaCompletion
    #>
    [CmdletBinding()]
    param()

    $config = Get-ZetaConfig
    $mode = [string]$config.features.completion
    if (-not $mode) { $mode = 'tab' }

    $tab = ''
    $shiftTab = ''
    try {
        $handlers = @(Get-PSReadLineKeyHandler -ErrorAction Stop)
        $tabHandler = @($handlers | Where-Object { $_.Key -eq 'Tab' } | Select-Object -First 1)
        $shiftHandler = @($handlers | Where-Object { $_.Key -eq 'Shift+Tab' } | Select-Object -First 1)
        if ($tabHandler.Count -gt 0) { $tab = [string]$tabHandler[0].Function }
        if ($shiftHandler.Count -gt 0) { $shiftTab = [string]$shiftHandler[0].Function }
    }
    catch { }

    $psrl = Get-Module -ListAvailable PSReadLine | Sort-Object Version -Descending | Select-Object -First 1
    $psrlVersion = ''
    if ($psrl) { $psrlVersion = $psrl.Version.ToString() }

    $predictionSource = ''
    try { $predictionSource = [string](Get-PSReadLineOption).PredictionSource } catch { }

    $completionColors = @{}
    try {
        $surface = Get-ZetaThemeSurface -Theme (Import-ZetaTheme -Name $config.theme)
        if ($surface) { $completionColors = $surface.Completion }
    }
    catch { }

    return [pscustomobject]@{
        Mode                = $mode
        Tab                 = $tab
        ShiftTab            = $shiftTab
        PredictionSource    = $predictionSource
        PredictiveSupported = (Test-ZetaPredictiveSupport)
        PSReadLine          = $psrlVersion
        Theme               = [string]$config.theme
        CompletionColors    = $completionColors
    }
}

function Set-ZetaCompletion {
    <#
    .SYNOPSIS
        Switch completion style: inline Tab cycling, a selection dropdown, or predictive.

    .DESCRIPTION
        Applies immediately and persists to config.json, so the choice survives a restart.
        Tab always completes; Shift+Tab gives you the other style without changing the mode.

    .PARAMETER Mode
        tab        Tab cycles completions inline (default)
        menu       Tab opens the dropdown menu, arrow keys select, Enter accepts
        predictive menu plus inline history predictions (requires PSReadLine 2.2+)

    .EXAMPLE
        Set-ZetaCompletion menu

    .EXAMPLE
        Set-ZetaCompletion tab      # back to classic Tab behaviour
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0)]
        [ValidateSet('tab', 'menu', 'predictive')]
        [string]$Mode
    )

    if ($Mode -eq 'predictive' -and -not (Test-ZetaPredictiveSupport)) {
        $version = 'unknown'
        $psrl = Get-Module -ListAvailable PSReadLine | Sort-Object Version -Descending | Select-Object -First 1
        if ($psrl) { $version = $psrl.Version.ToString() }
        throw ("Zeta: 'predictive' needs PSReadLine 2.2+ (installed: {0}). Use -Mode menu for the dropdown." -f $version)
    }

    if (-not $PSCmdlet.ShouldProcess("completion -> $Mode")) { return }

    $config = Get-ZetaConfig -Refresh
    if (-not ($config.features -is [hashtable])) { $config.features = @{} }
    $config.features.completion = $Mode
    Save-ZetaConfig -Config $config

    [void](Set-ZetaCompletionKeys -Mode $Mode)
    if ($Mode -eq 'predictive') {
        $predictive = Set-ZetaPredictiveMode -Enabled $true
        if (-not $predictive.Success) {
            Write-Warning ("Zeta: predictions unavailable here - {0} Tab still opens the dropdown." -f $predictive.Message)
        }
    }

    return (Get-ZetaCompletion)
}

# Argument completion for the `zeta` command itself: subcommands, themes with descriptions,
# plugins, shell names, completion modes, config keys and values. Works on 5.1 and 7.
Register-ArgumentCompleter -CommandName 'zeta' -ScriptBlock {
    # A command-name completer receives (wordToComplete, commandAst, cursorPosition) on 5.1 and 7.
    param($wordToComplete, $commandAst, $cursorPosition)

    $words = @()
    foreach ($element in $commandAst.CommandElements) {
        if ($element -is [System.Management.Automation.Language.CommandParameterAst]) { continue }
        $words += $element.Extent.Text.Trim('"', "'")
    }
    $tokens = @($words | Select-Object -Skip 1)
    if ($tokens.Count -gt 0 -and $wordToComplete -and $tokens[$tokens.Count - 1] -eq $wordToComplete) {
        $tokens = @($tokens | Select-Object -First ($tokens.Count - 1))
    }

    $position = $tokens.Count
    $first = ''
    $second = ''
    $third = ''
    if ($position -ge 1) { $first = $tokens[0].ToLowerInvariant() }
    if ($position -ge 2) { $second = $tokens[1].ToLowerInvariant() }
    if ($position -ge 3) { $third = $tokens[2].ToLowerInvariant() }

    $results = New-Object System.Collections.ArrayList
    $add = {
        param([string]$Text, [string]$Description, [string]$Type = 'ParameterValue', [string]$ListText = '')
        if (-not $Text) { return }
        if (-not $ListText) { $ListText = $Text }
        if (-not $Description) { $Description = $Text }
        [void]$results.Add([pscustomobject]@{ Text = $Text; ListText = $ListText; Type = $Type; ToolTip = $Description })
    }

    $addThemes = {
        foreach ($item in @(Get-ZetaThemeCompletion)) {
            [void]$results.Add([pscustomobject]@{
                Text = [string]$item.CompletionText
                ListText = [string]$item.ListItemText
                Type = [string]$item.ResultType
                ToolTip = [string]$item.ToolTip
            })
        }
    }

    $commandDescriptions = @{
        nova       = 'switch to NOVA mode: theme, marks, notifications, links, banner'
        dash       = 'open the orbital command deck'
        banner     = 'print the NOVA banner'
        theme      = 'list, switch, inspect or edit colour themes'
        plugin     = 'list, enable or disable plugins'
        config     = 'show or change configuration values'
        segments   = 'list prompt segments and what they show'
        completion = 'choose tab, menu or predictive completion'
        shell      = 'jump to bash or PowerShell, open tabs or splits'
        doctor     = 'diagnose setup, theme wiring and speed'
        ui         = 'open the Zeta theme studio (browser)'
        studio     = 'open the Zeta theme studio (browser)'
        bench      = 'measure prompt render latency'
        update     = 'update from the git checkout'
        reload     = 'reload the module in place'
        version    = 'show versions and paths'
        help       = 'show command help'
    }

    switch ($position) {
        0 {
            foreach ($command in @($commandDescriptions.Keys | Sort-Object)) {
                & $add $command $commandDescriptions[$command] 'Command'
            }
        }
        1 {
            switch ($first) {
                'dash' {
                    & $add 'watch' 'live telemetry dashboard (Ctrl+C exits)'
                    & $add 'json' 'dashboard data as JSON'
                    & $add 'plain' 'dashboard with no ANSI colour'
                }
                'theme' {
                    & $add 'list' 'list installed themes with their descriptions'
                    & $add 'set' 'switch theme and save it'
                    & $add 'show' 'inspect a theme and its resolved surfaces'
                    & $add 'preview' 'preview editor, autocomplete and feature colours'
                    & $add 'edit' 'open the colour studio'
                    & $add 'next' 'cycle to the next theme'
                    & $add 'prev' 'cycle to the previous theme'
                }
                'plugin' {
                    & $add 'list' 'list plugins and their state'
                    & $add 'add' 'enable a plugin (saved)'
                    & $add 'remove' 'disable a plugin (saved)'
                }
                'config' {
                    & $add 'get' 'read one setting'
                    & $add 'set' 'change one setting (saved, applied live)'
                }
                'completion' {
                    & $add 'tab' 'Tab cycles completions inline (classic)'
                    & $add 'menu' 'Tab opens the dropdown; arrows pick, Enter accepts'
                    & $add 'predictive' 'menu plus PSReadLine history/plugin predictions'
                }
                'shell' {
                    & $add 'bash' 'enter Git Bash in this directory'
                    & $add 'pwsh' 'enter PowerShell 7 in this directory'
                    & $add 'powershell' 'enter Windows PowerShell in this directory'
                    & $add 'tab' 'open a new Windows Terminal tab here'
                    & $add 'split' 'split the Windows Terminal pane here'
                    & $add 'diagnose' 'check the bash handoff and name a broken link'
                    & $add 'list' 'list shells found on this machine'
                }
            }
        }
        2 {
            switch ($first) {
                'theme' {
                    if ($second -in @('set', 'show', 'preview', 'edit')) { & $addThemes }
                }
                'plugin' {
                    if ($second -in @('add', 'remove')) {
                        foreach ($plugin in @(Get-ZetaPlugin)) {
                            $name = [string]$plugin.Name
                            if (-not $name) { continue }
                            $desc = 'plugin ' + $name
                            if ($plugin.PSObject.Properties['Description'] -and $plugin.Description) { $desc = [string]$plugin.Description }
                            if ($plugin.PSObject.Properties['State'] -and $plugin.State) { $desc = '{0} ({1})' -f $desc, $plugin.State }
                            & $add $name $desc 'ParameterValue'
                        }
                    }
                }
                'config' {
                    if ($second -in @('get', 'set')) {
                        foreach ($entry in @(Get-ZetaConfigCatalog)) {
                            & $add $entry.Key $entry.Description 'ParameterName'
                        }
                    }
                }
                'shell' {
                    if ($second -in @('tab', 'split')) {
                        & $add 'bash' 'open Git Bash'
                        & $add 'pwsh' 'open PowerShell 7'
                    }
                }
            }
        }
        3 {
            if ($first -eq 'config' -and $second -eq 'set') {
                $valueKey = $third
                if ($valueKey -eq 'theme') {
                    & $addThemes
                }
                else {
                    $definition = @(Get-ZetaConfigCatalog | Where-Object { $_.Key -eq $valueKey } | Select-Object -First 1)
                    if ($definition.Count -gt 0) {
                        $entry = $definition[0]
                        if ($entry.Kind -eq 'Boolean') {
                            & $add 'true' 'enable'
                            & $add 'false' 'disable'
                        }
                        elseif (@($entry.Choices.Keys).Count -gt 0) {
                            foreach ($choice in @($entry.Choices.Keys)) {
                                & $add ([string]$choice) ([string]$entry.Choices[$choice])
                            }
                        }
                    }
                }
            }
        }
    }

    $seen = @{}
    foreach ($candidate in @($results | Sort-Object Text)) {
        if ($candidate.Text -notlike "$wordToComplete*") { continue }
        if ($seen.ContainsKey($candidate.Text)) { continue }
        $seen[$candidate.Text] = $true
        [System.Management.Automation.CompletionResult]::new($candidate.Text, $candidate.ListText, $candidate.Type, $candidate.ToolTip)
    }
}

$zetaThemeParameterCompleter = {
    param($commandName, $parameterName, $wordToComplete, $commandAst, $fakeBoundParameters)
    Get-ZetaThemeCompletion -WordToComplete $wordToComplete
}
Register-ArgumentCompleter -CommandName 'Set-ZetaTheme' -ParameterName 'Name' -ScriptBlock $zetaThemeParameterCompleter
Register-ArgumentCompleter -CommandName 'Get-ZetaTheme' -ParameterName 'Name' -ScriptBlock $zetaThemeParameterCompleter
