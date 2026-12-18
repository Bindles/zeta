function Show-ZetaDashboard {
    <#
    .SYNOPSIS
        Open the NOVA orbital command deck: live telemetry, latency pulse and quick commands.

    .DESCRIPTION
        `zeta dash` prints one frame. `zeta dash watch` refreshes in place every 1.5 s
        (Ctrl+C exits). `zeta dash json` returns the same data as an object for scripts.

    .EXAMPLE
        zeta dash

    .EXAMPLE
        zeta dash watch
    #>
    [CmdletBinding()]
    param(
        [switch]$Watch,
        [switch]$Json,
        [switch]$Plain,
        [int]$IntervalMs = 1500
    )

    if ($Json) { return (Get-ZetaDashboardData) }

    if (-not $Watch) {
        return (Get-ZetaDashboardText -Plain:$Plain)
    }

    $esc = [string][char]27
    $frameIndex = 0
    while ($true) {
        $frame = Get-ZetaDashboardText -Plain:$Plain -Frame $frameIndex
        try {
            if ((Get-ZetaAnsiMode) -ne 'none') { [Console]::Write($esc + '[2J' + $esc + '[H') }
            else { Clear-Host }
            [Console]::Write($frame + "`n")
        }
        catch { break }
        $frameIndex++
        Start-Sleep -Milliseconds $IntervalMs
    }
}

function Enable-ZetaNova {
    <#
    .SYNOPSIS
        Switch Zeta into NOVA mode: flagship theme, shell integration, notifications,
        hyperlinks, banner and the matching Windows Terminal profile.

    .EXAMPLE
        zeta nova
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([switch]$NoBanner)

    if (-not $PSCmdlet.ShouldProcess('Zeta Nova mode')) { return }

    $config = Get-ZetaConfig -Refresh
    $config.theme = 'nova'
    if (-not ($config.features -is [hashtable])) { $config.features = @{} }
    $config.features.shellIntegration = $true
    $config.features.notifications = $true
    $config.features.hyperlinks = $true
    $config.features.banner = $true
    Save-ZetaConfig -Config $config

    $script:ZetaThemeCache = @{}
    $script:ZetaLeftCache = $null
    $script:ZetaHooksInstalled = $false
    [void](Initialize-Zeta)
    try { [void](Install-ZetaTerminalProfile -ThemeName 'nova' -Confirm:$false) } catch { }
    if (-not $NoBanner -and -not $script:ZetaBannerShown) { Show-ZetaNovaBanner }

    return [pscustomobject]@{
        Mode             = 'NOVA'
        Theme            = 'nova'
        ShellIntegration = $true
        Notifications    = $true
        Hyperlinks       = $true
        Banner           = $true
        TerminalProfile  = 'Zeta - nova'
    }
}
