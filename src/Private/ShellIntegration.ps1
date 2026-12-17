# Modern terminal protocols: OSC 133 semantic prompt marks, OSC 7 / OSC 9;9 working
# directory, OSC 9;4 taskbar progress, OSC 777 desktop notifications and OSC 8 links.
#
# Every sequence is optional. A terminal that does not know a sequence ignores it, and
# the prompt degrades to plain text when the feature is off. Pure builders return
# strings so tests can assert the exact bytes without opening a terminal window.

$script:ZetaBell = [string][char]7
$script:ZetaShellCommandPending = $false

function Test-ZetaShellIntegration {
    <#
    .SYNOPSIS
        True when shell integration should be spoken in this session.
    .DESCRIPTION
        Needs the feature enabled and a terminal that can process OSC sequences. Tests set
        ZETA_SHELL_INTEGRATION=1 to force it without a terminal; ZETA_SHELL_INTEGRATION=0
        disables it everywhere.
    #>
    param([hashtable]$Config)

    if ($env:ZETA_SHELL_INTEGRATION -eq '0') { return $false }
    if (-not $Config) { $Config = Get-ZetaConfig }
    if ($Config.features -and $Config.features.ContainsKey('shellIntegration') -and -not $Config.features.shellIntegration) { return $false }
    if ($env:ZETA_SHELL_INTEGRATION -eq '1') { return $true }
    if ($env:WT_SESSION -or $env:TERM_PROGRAM) { return $true }
    if ($env:TERM -match 'kitty|wezterm|ghostty|foot') { return $true }
    return $false
}

function Get-ZetaOsc {
    param([Parameter(Mandatory)][string]$Payload)
    return ($script:ZetaEsc + ']' + $Payload + $script:ZetaBell)
}

function ConvertTo-ZetaFileUri {
    <#
    .SYNOPSIS
        Turn a local path into a file:// URI that is safe inside OSC 7 / OSC 8.
    #>
    param([Parameter(Mandatory)][string]$Path)

    $normalized = $Path -replace '\\', '/'
    if ($normalized -notmatch '^/') { $normalized = '/' + $normalized }
    $escaped = $normalized -replace '%', '%25' -replace ' ', '%20' -replace '#', '%23' -replace '\?', '%3F'
    return ('file://' + $escaped)
}

function Get-ZetaDirectoryUri {
    param([Parameter(Mandatory)][string]$Path)

    $hostName = [System.Environment]::MachineName
    $normalized = $Path -replace '\\', '/'
    if ($normalized -notmatch '^/') { $normalized = '/' + $normalized }
    $escaped = $normalized -replace '%', '%25' -replace ' ', '%20' -replace '#', '%23' -replace '\?', '%3F'
    return ('file://{0}{1}' -f $hostName, $escaped)
}

function Get-ZetaShellIntegrationMark {
    <#
    .SYNOPSIS
        One OSC 133 semantic-prompt marker. A prompt start, B input start, C command
        output start, D command finished with an exit status.
    #>
    param(
        [Parameter(Mandatory)][ValidateSet('A', 'B', 'C', 'D')][string]$Stage,
        [int]$ExitCode = 0
    )

    if ($Stage -eq 'D') { return (Get-ZetaOsc ("133;D;{0}" -f $ExitCode)) }
    return (Get-ZetaOsc ("133;{0}" -f $Stage))
}

function Get-ZetaProgressSequence {
    <#
    .SYNOPSIS
        OSC 9;4 taskbar/tab progress. State 0 clears it, 3 is indeterminate.
    #>
    param(
        [Parameter(Mandatory)][ValidateSet(0, 1, 2, 3, 4)][int]$State,
        [int]$Percent = 0
    )

    if ($State -eq 0 -or $State -eq 3) { return (Get-ZetaOsc ("9;4;{0}" -f $State)) }
    return (Get-ZetaOsc ("9;4;{0};{1}" -f $State, $Percent))
}

function Get-ZetaNotificationSequence {
    <#
    .SYNOPSIS
        OSC 777 desktop notification (Windows Terminal, WezTerm, Ghostty, foot).
    #>
    param(
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][string]$Body
    )

    # Semicolons separate OSC fields; control characters can terminate or split the sequence.
    $cleanTitle = ($Title -replace '[;\x00-\x1f\x7f]', ' ').Trim()
    $cleanBody = ($Body -replace '[;\x00-\x1f\x7f]', ' ').Trim()
    return (Get-ZetaOsc ("777;notify;{0};{1}" -f $cleanTitle, $cleanBody))
}

function Get-ZetaHyperlinkSequence {
    param(
        [string]$Uri = '',
        [string]$Text = ''
    )

    $open = $script:ZetaEsc + ']8;;' + $Uri + $script:ZetaBell
    if (-not $Text) { return $open + $script:ZetaEsc + ']8;;' + $script:ZetaBell }
    return ($open + $Text + $script:ZetaEsc + ']8;;' + $script:ZetaBell)
}

function Get-ZetaPromptPrefix {
    <#
    .SYNOPSIS
        The OSC sequences written before the visible first prompt line: clear progress,
        close the previous command with its exit status, announce the working directory,
        and mark the prompt start.
    #>
    param(
        [Parameter(Mandatory)][string]$Path,
        [int]$ExitCode = 0,
        [switch]$CommandPending
    )

    $text = Get-ZetaProgressSequence -State 0
    if ($CommandPending -or $script:ZetaShellCommandPending) {
        $text += Get-ZetaShellIntegrationMark -Stage 'D' -ExitCode $ExitCode
        $script:ZetaShellCommandPending = $false
    }
    $text += Get-ZetaOsc ("7;{0}" -f (Get-ZetaDirectoryUri -Path $Path))
    $text += Get-ZetaOsc ("9;9;{0}" -f $Path)
    $text += Get-ZetaShellIntegrationMark -Stage 'A'
    return $text
}

function Write-ZetaShellIntegrationRaw {
    <#
    .SYNOPSIS
        Write a raw OSC sequence to the console. Used by the PSReadLine history hook when a
        command line is accepted (OSC 133;C and an indeterminate taskbar spinner).
    #>
    param([string]$Sequence)

    if (-not $Sequence) { return }
    try { [Console]::Out.Write($Sequence) } catch { }
}

function Send-ZetaTerminalNotification {
    param(
        [string]$Title,
        [string]$Body
    )

    if (-not $Title) { $Title = 'Zeta' }
    if (-not $Body) { return }
    try { [Console]::Out.Write((Get-ZetaNotificationSequence -Title $Title -Body $Body)) } catch { }
}
