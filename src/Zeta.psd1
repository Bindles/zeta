@{
    RootModule        = 'Zeta.psm1'
    ModuleVersion     = '2.0.0'
    GUID              = 'b3c1e0f2-4a7d-4c2f-9a11-5e6d8c0f7a21'
    Author            = 'Zeta'
    CompanyName       = 'Zeta'
    Copyright         = '(c) Zeta contributors. MIT licensed.'
    Description       = 'Zeta NOVA - a futuristic PowerShell shell framework: gradient prompt, OSC 133 shell integration, HUD dashboard, desktop notifications, hyperlinks, themes, plugins, frecency jump and Git Bash bridge. Augments PowerShell, never replaces it.'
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
            ReleaseNotes = 'v2.0.0 NOVA - new flagship nova theme with gradient pills, OSC 133/7/9;9/9;4 shell integration, OSC 8 directory hyperlinks, OSC 777 long-command notifications, zeta dash HUD command deck, zeta nova mode, startup banner, one-line release installer and PowerShell Gallery packaging.'
        }
    }
}
