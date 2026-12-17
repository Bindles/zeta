function Show-ZetaHelp {
    $sections = @(
        @{ Title = 'NOVA'; Items = @(
                @('zeta nova', 'switch to NOVA mode: theme, marks, notifications, links, banner'),
                @('zeta dash', 'open the orbital command deck'),
                @('zeta dash watch', 'live telemetry dashboard (Ctrl+C exits)'),
                @('zeta dash json', 'dashboard data as an object'),
                @('zeta banner', 'print the NOVA banner')
            ) },
        @{ Title = 'THEMES'; Items = @(
                @('zeta theme list', 'list installed themes'),
                @('zeta theme set <name>', 'switch theme (saved)'),
                @('zeta theme next | prev', 'cycle through themes'),
                @('zeta theme show [name]', 'inspect a theme'),
                @('zeta theme edit [name]', 'open the colour studio')
            ) },
        @{ Title = 'PROMPT & CONFIG'; Items = @(
                @('zeta config', 'show current settings'),
                @('zeta config get <key>', 'read one setting, e.g. prompt.duration'),
                @('zeta config set <key> <value>', 'change one, e.g. prompt.duration false'),
                @('zeta segments', 'list the prompt segments'),
                @('zeta completion [mode]', 'tab | menu | predictive'),
                @('zeta bench', 'measure prompt latency')
            ) },
        @{ Title = 'SHELL & PLUGINS'; Items = @(
                @('zeta shell [bash|pwsh]', 'enter another shell here; bash returns in its last dir'),
                @('zeta shell tab [bash|pwsh]', 'open a Windows Terminal tab at this directory'),
                @('zeta shell split [bash]', 'split the window, same directory'),
                @('zeta shell diagnose', 'check the bash handoff and name a broken link'),
                @('zeta shell list', 'shells found on this machine'),
                @('zeta plugin list', 'list plugins and their state'),
                @('zeta plugin add <name>', 'enable a plugin (saved)'),
                @('zeta plugin remove <name>', 'disable a plugin (saved)')
            ) },
        @{ Title = 'MAINTENANCE'; Items = @(
                @('zeta doctor', 'diagnose setup and speed'),
                @('zeta update', 'update from the git checkout'),
                @('zeta reload', 'reload the module in place'),
                @('zeta version', 'versions and paths')
            ) }
    )

    Write-Host (("Zeta {0} // NOVA - the oh-my-zsh of PowerShell" -f $script:ZetaVersion)) -ForegroundColor Cyan
    foreach ($section in $sections) {
        Write-Host ''
        Write-Host $section.Title -ForegroundColor DarkCyan
        foreach ($item in $section.Items) {
            Write-Host ("  {0,-31}" -f $item[0]) -NoNewline -ForegroundColor White
            Write-Host $item[1] -ForegroundColor DarkGray
        }
    }
}

function Show-ZetaConfig {
    $config = Get-ZetaConfig
    Write-Host 'Zeta configuration' -ForegroundColor Cyan
    Write-Host ("  file   {0}" -f (Get-ZetaConfigPath)) -ForegroundColor DarkGray
    Write-Host ''
    $rows = @(
        @('theme', [string]$config.theme, 'active colour theme'),
        @('glyphs', [string]$config.glyphs, 'auto | nerd | unicode | ascii'),
        @('color', [string]$config.color, 'auto | truecolor | 256 | 16 | none'),
        @('async', [string]$config.async, 'background sensor worker'),
        @('prompt.duration', [string]$config.prompt.duration, 'show last command time'),
        @('prompt.rightAlign', [string]$config.prompt.rightAlign, 'right-hand segments'),
        @('prompt.title', [string]$config.prompt.title, 'set the tab title'),
        @('prompt.notifyThresholdMs', [string]$config.prompt.notifyThresholdMs, 'notify after commands this long'),
        @('features.completion', [string]$config.features.completion, 'tab | menu | predictive'),
        @('features.predictions', [string]$config.features.predictions, 'PSReadLine predictions'),
        @('features.shellIntegration', [string]$config.features.shellIntegration, 'OSC 133 marks, cwd, progress'),
        @('features.notifications', [string]$config.features.notifications, 'OSC 777 long-command notify'),
        @('features.hyperlinks', [string]$config.features.hyperlinks, 'OSC 8 clickable directory'),
        @('features.banner', [string]$config.features.banner, 'NOVA banner on shell start'),
        @('plugins', (@($config.plugins) -join ', '), 'enabled plugins')
    )
    foreach ($row in $rows) {
        Write-Host ("  {0,-21}" -f $row[0]) -NoNewline -ForegroundColor White
        Write-Host ("{0,-26}" -f $row[1]) -NoNewline -ForegroundColor Cyan
        Write-Host $row[2] -ForegroundColor DarkGray
    }
    Write-Host ''
    Write-Host '  change a value: zeta config set <key> <value>' -ForegroundColor DarkGray
}

function zeta {
    <#
    .SYNOPSIS
        Zeta command surface: theme / plugin / config / doctor / bench / update.

    .EXAMPLE
        zeta theme list
        zeta theme set tokyo-night
        zeta theme next
        zeta config set prompt.duration false
        zeta plugin list
        zeta doctor
        zeta bench -Count 50
    #>
    [CmdletBinding()]
    param(
        [Parameter(Position = 0)][string]$Command = 'help',
        [Parameter(Position = 1)][string]$Argument,
        [Parameter(Position = 2)][string]$Argument2,
        [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest
    )

    $verb = $Command.ToLowerInvariant()
    if ($verb -in @('help', '-h', '--help', '/?')) { Show-ZetaHelp; return }

    switch ($verb) {
        'theme' {
            $action = ''
            if ($Argument) { $action = $Argument.ToLowerInvariant() }
            switch ($action) {
                'list' { Get-ZetaThemeList | Format-Table -AutoSize; return }
                'set' {
                    if (-not $Argument2) { throw 'usage: zeta theme set <name>' }
                    Set-ZetaTheme -Name $Argument2 -Persist -Confirm:$false | Out-Null
                    Write-Host ("Theme: {0}" -f $Argument2) -ForegroundColor Green
                    return
                }
                { $_ -in @('next', 'prev') } {
                    $current = [string](Get-ZetaConfig).theme
                    $target = Get-ZetaNextThemeName -Current $current -Direction $action
                    Set-ZetaTheme -Name $target -Persist -Confirm:$false | Out-Null
                    Write-Host ("Theme: {0}" -f $target) -ForegroundColor Green
                    return
                }
                'show' {
                    $name = $Argument2
                    if (-not $name) { Get-ZetaTheme } else { Get-ZetaTheme -Name $name }
                    return
                }
                'edit' { return (Start-ZetaThemeStudio -Theme $Argument2) }
                default {
                    Write-Host 'usage: zeta theme list | set <name> | next | prev | show [name] | edit [name]' -ForegroundColor Yellow
                    return
                }
            }
        }
        'plugin' {
            switch ($Argument) {
                'list' { Get-ZetaPlugin | Format-Table -AutoSize -Wrap; return }
                'add' {
                    if (-not $Argument2) { throw 'usage: zeta plugin add <name>' }
                    [void](Enable-ZetaPlugin -Name $Argument2 -Confirm:$false)
                    Write-Host ("Plugin enabled: {0}" -f $Argument2) -ForegroundColor Green
                    return
                }
                'remove' {
                    if (-not $Argument2) { throw 'usage: zeta plugin remove <name>' }
                    [void](Disable-ZetaPlugin -Name $Argument2 -Confirm:$false)
                    Write-Host ("Plugin disabled: {0}" -f $Argument2) -ForegroundColor Green
                    return
                }
                default {
                    Write-Host 'usage: zeta plugin list | add <name> | remove <name>' -ForegroundColor Yellow
                    return
                }
            }
        }
        'config' {
            $action = ''
            if ($Argument) { $action = $Argument.ToLowerInvariant() }
            switch ($action) {
                'get' {
                    if (-not $Argument2) { throw 'usage: zeta config get <key>' }
                    $value = Get-ZetaConfigValue -Config (Get-ZetaConfig) -Key $Argument2
                    if ($null -eq $value) {
                        Write-Host ("{0}: not set (no built-in default)" -f $Argument2) -ForegroundColor Yellow
                        return
                    }
                    return $value
                }
                'set' {
                    if (-not $Argument2) { throw 'usage: zeta config set <key> <value>' }
                    if (-not $Rest -or $Rest.Count -eq 0) { throw 'usage: zeta config set <key> <value>' }
                    $value = ConvertTo-ZetaConfigScalar -Text ($Rest -join ' ')
                    [void](Set-ZetaConfigValue -Key $Argument2 -Value $value)
                    # Apply without a restart: drop caches and re-run the lightweight init.
                    $script:ZetaThemeCache = @{}
                    $script:ZetaLeftCache = $null
                    $script:ZetaHooksInstalled = $false
                    [void](Initialize-Zeta)
                    Write-Host ("{0} = {1}" -f $Argument2, $value) -ForegroundColor Green
                    return
                }
                default { Show-ZetaConfig; return }
            }
        }
        'segments' {
            Get-ZetaSegmentCatalog | Format-Table -AutoSize -Wrap Id, Description
            return
        }
        'nova' { return (Enable-ZetaNova) }
        'dash' {
            $dashAction = ''
            if ($Argument) { $dashAction = $Argument.ToLowerInvariant() }
            switch ($dashAction) {
                'watch' { return (Show-ZetaDashboard -Watch) }
                { $_ -in @('json', '--json') } { return (Show-ZetaDashboard -Json) }
                { $_ -in @('plain', '--plain') } { return (Show-ZetaDashboard -Plain) }
                default { return (Show-ZetaDashboard) }
            }
        }
        'banner' { Show-ZetaNovaBanner; return }
        'doctor' { return (Invoke-ZetaDoctor) }
        'ui' { return (Start-ZetaThemeStudio) }
        'studio' { return (Start-ZetaThemeStudio) }
        'shell' {
            switch ($Argument) {
                { $_ -in @('bash', 'pwsh', 'powershell') } { return (Enter-ZetaShell -Name $Argument) }
                'ps' { return (Enter-ZetaShell -Name 'powershell') }
                'tab' {
                    $tabShell = 'bash'
                    if ($Argument2) { $tabShell = $Argument2 }
                    return (Open-ZetaShellTab -Name $tabShell)
                }
                'split' {
                    $splitShell = 'bash'
                    if ($Argument2) { $splitShell = $Argument2 }
                    return (Open-ZetaShellSplit -Name $splitShell)
                }
                'diagnose' { return (Test-ZetaShellHandoff) }
                default { return (Get-ZetaShell) }
            }
        }
        'completion' {
            switch ($Argument) {
                { $_ -in @('tab', 'menu', 'predictive') } {
                    return (Set-ZetaCompletion -Mode $Argument)
                }
                default { return (Get-ZetaCompletion) }
            }
        }
        'bench' { return (Measure-ZetaPrompt -Count 20) }
        'update' { return (Update-Zeta) }
        'version' {
            $core = Get-ZetaCorePath
            $coreVersion = 'not built'
            if ($core) { try { $coreVersion = (& $core version 2>$null | Select-Object -First 1) } catch { } }
            return [pscustomobject]@{
                Zeta       = $script:ZetaVersion
                PowerShell = $PSVersionTable.PSVersion.ToString()
                Sensor     = $coreVersion
                Module     = $script:ModuleRoot
                Config     = (Get-ZetaConfigPath)
            }
        }
        'reload' {
            $moduleName = 'Zeta'
            $moduleRoot = $script:ModuleRoot
            Remove-Module -Name $moduleName -Force -ErrorAction SilentlyContinue
            Import-Module -Name $moduleRoot -Force
            Initialize-Zeta
            Write-Host 'Zeta reloaded.' -ForegroundColor Green
            return
        }
        default { Show-ZetaHelp; return }
    }
}
