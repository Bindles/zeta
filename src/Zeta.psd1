@{
    RootModule        = 'Zeta.psm1'
    ModuleVersion     = '2.1.2'
    GUID              = 'b3c1e0f2-4a7d-4c2f-9a11-5e6d8c0f7a21'
    Author            = 'Zeta'
    CompanyName       = 'Zeta'
    Copyright         = '(c) Zeta contributors. MIT licensed.'
    Description       = 'Zeta NOVA - a futuristic PowerShell shell framework: gradient prompt, OSC 133 shell integration, HUD dashboard, desktop notifications, hyperlinks, 8 themes (dark and light), plugins, frecency jump and Git Bash bridge. Augments PowerShell, never replaces it.'
    PowerShellVersion = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')
    FunctionsToExport = @(
        'Initialize-Zeta'
        'Set-ZetaTheme'
        'Get-ZetaTheme'
        'Get-ZetaThemeList'
        'Get-ZetaThemeCompletion'
        'Get-ZetaConfigCatalog'
        'Enable-ZetaPlugin'
        'Disable-ZetaPlugin'
        'Get-ZetaPlugin'
        'Invoke-ZetaDoctor'
        'Get-ZetaCompletion'
        'Set-ZetaCompletion'
        'Get-ZetaShell'
        'Enter-ZetaShell'
        'Open-ZetaShellTab'
        'Export-ZetaBashTheme'
        'Install-ZetaBashProfile'
        'Open-ZetaShellSplit'
        'Test-ZetaShellHandoff'
        'Start-ZetaThemeStudio'
        'Stop-ZetaThemeStudio'
        'Measure-ZetaPrompt'
        'Install-ZetaTerminalProfile'
        'Update-Zeta'
        'Install-ZetaProfile'
        'Uninstall-Zeta'
        'Show-ZetaDashboard'
        'Enable-ZetaNova'
        'zeta'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags         = @('prompt', 'theme', 'terminal', 'oh-my-zsh', 'productivity', 'windows-terminal', 'shell-integration', 'osc133', 'nova', 'dashboard')
            ProjectUri   = 'https://github.com/Bindles/zeta'
            LicenseUri   = 'https://opensource.org/licenses/MIT'
            ReleaseNotes = 'v2.1.2 - accessible palettes (all 8 shipped themes pass WCAG AA) plus v2.1.1 constant-time Bash 256/16-colour gradient quantisation, gradient pill cache, and everything from v2.1.0: light polar theme, gradient directory pills on every shipped theme, richer command deck HUD and banner, palette swatches in zeta theme preview, themed terminal scheme names and font size, shared gradient/segment/git helpers, Bash sensor parity, theme contrast checks, themed completion and Studio preview, plus one-line installer and PowerShell Gallery packaging.'
        }
    }
}
