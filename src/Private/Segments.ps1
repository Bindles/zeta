# Segment registry. A segment returns a model (text + tone), never a coloured string.
# Adding a segment = one switch branch here; no renderer changes.

function Get-ZetaGitSummary {
    <#
    .SYNOPSIS
        Git segment text and tone from a sensor result. Shared by the prompt and the HUD.
    #>
    param($Git)

    if (-not ($Git -and $Git.Repo -and $Git.Branch)) {
        return @{ Text = ''; Tone = 'muted' }
    }
    $parts = @()
    if ($Git.Ahead -gt 0) { $parts += ('{0}{1}' -f (Get-ZetaGlyph 'ahead'), $Git.Ahead) }
    if ($Git.Behind -gt 0) { $parts += ('{0}{1}' -f (Get-ZetaGlyph 'behind'), $Git.Behind) }
    if ($Git.Staged -gt 0) { $parts += ('{0}{1}' -f (Get-ZetaGlyph 'plus'), $Git.Staged) }
    if ($Git.Modified -gt 0) { $parts += ('{0}{1}' -f (Get-ZetaGlyph 'modified'), $Git.Modified) }
    if ($Git.Untracked -gt 0) { $parts += ('{0}{1}' -f (Get-ZetaGlyph 'untracked'), $Git.Untracked) }
    if ($Git.Conflict -gt 0) { $parts += ('{0}{1}' -f (Get-ZetaGlyph 'conflict'), $Git.Conflict) }
    if ($Git.Stash -gt 0) { $parts += ('stash{0}' -f $Git.Stash) }
    $text = ('{0} {1}' -f (Get-ZetaGlyph 'branch'), [string]$Git.Branch).Trim()
    if ($parts.Count -gt 0) { $text = $text + ' ' + ($parts -join ' ') }
    $tone = 'warn'
    if ($Git.Conflict -gt 0) { $tone = 'err' }
    elseif ($Git.Clean) { $tone = 'ok' }
    return @{ Text = $text; Tone = $tone }
}

function Get-ZetaSegmentCell {
    param(
        [Parameter(Mandatory)][string]$Id,
        [hashtable]$Entry = @{},
        [hashtable]$Theme,
        [hashtable]$State
    )

    $tone = 'text'
    $text = ''
    $icon = ''

    switch ($Id) {
        'context' {
            $user = $env:USERNAME
            if (-not $user) { $user = $env:USER }
            if (-not $user) { $user = 'user' }
            $hostName = [System.Environment]::MachineName
            $remote = [bool]($env:SSH_CONNECTION -or $env:SSH_CLIENT)
            if ($remote) {
                $text = "$user@$hostName"
                $icon = Get-ZetaGlyph 'arrow'
                $tone = 'warn'
            }
            elseif (Test-ZetaElevated) {
                $text = $user
                $icon = Get-ZetaGlyph 'lock'
                $tone = 'err'
            }
        }

        'dir' {
            $path = $State.Path
            $text = Get-ZetaDisplayPath -Path $path -MaxSegments 3 -Shorten
            $homePath = $HOME
            # At home the path is already '~'; a home glyph would read '~ ~'.
            if (-not ($homePath -and $path -eq $homePath)) { $icon = Get-ZetaGlyph 'folder' }
            $tone = 'text'
        }

        'git' {
            $summary = Get-ZetaGitSummary -Git $State.Git
            $text = [string]$summary.Text
            $tone = [string]$summary.Tone
        }

        'langs' {
            $langs = $State.Langs
            if ($langs -and $langs.Count -gt 0) {
                $parts = @()
                foreach ($lang in $langs) {
                    $glyph = Get-ZetaGlyph $lang.Name
                    $label = $lang.Name
                    if ($lang.Version) { $label = $lang.Version }
                    if ($glyph) { $parts += "$glyph $label" } else { $parts += $label }
                }
                $text = $parts -join '  '
                $tone = 'info'
            }
        }

        'duration' {
            # Below half a second a timer is noise, not information.
            if ($State.DurationMs -ge 500) {
                $text = '{0} {1}' -f (Get-ZetaGlyph 'timer'), (Format-ZetaDuration $State.DurationMs)
                $tone = 'muted'
            }
        }

        'clock' {
            $text = (Get-Date).ToString('HH:mm')
            $tone = 'muted'
        }

        'status' {
            if ($State.ExitCode -ne 0) {
                $text = ('{0} {1}' -f (Get-ZetaGlyph 'conflict'), $State.ExitCode)
                $tone = 'err'
            }
        }

        'psversion' {
            $text = 'PS ' + $PSVersionTable.PSVersion.ToString(2)
            $tone = 'muted'
        }

        'jobs' {
            $count = @(Get-Job -ErrorAction SilentlyContinue | Where-Object { $_.State -eq 'Running' }).Count
            if ($count -gt 0) { $text = "$(Get-ZetaGlyph 'bolt') $count"; $tone = 'warn' }
        }

        'admin' {
            if (Test-ZetaElevated) { $text = Get-ZetaGlyph 'lock'; $tone = 'err' }
        }

        'kube' {
            if ($State.Kube) {
                $ctx = [string]$State.Kube
                if ($ctx.Length -gt 22) { $ctx = $ctx.Substring(0, 21) + [char]0x2026 }
                $text = "$(Get-ZetaGlyph 'kube') $ctx"
                $tone = 'info'
            }
        }

        'aws' {
            $profileName = $env:AWS_PROFILE
            if (-not $profileName) { $profileName = $env:AWS_DEFAULT_PROFILE }
            if ($profileName) { $text = "$(Get-ZetaGlyph 'cloud') $profileName"; $tone = 'warn' }
        }

        'docker' {
            if ($env:DOCKER_CONTEXT -and $env:DOCKER_CONTEXT -ne 'default') {
                $text = "$(Get-ZetaGlyph 'docker') $($env:DOCKER_CONTEXT)"
                $tone = 'info'
            }
        }

        'venv' {
            if ($env:VIRTUAL_ENV) {
                $text = "$(Get-ZetaGlyph 'python') $(Split-Path -Leaf $env:VIRTUAL_ENV)"
                $tone = 'ok'
            }
        }

        'battery' {
            $battery = $State.Battery
            if ($battery -and $battery.Percent -lt 100) {
                $text = "$($battery.Percent)%"
                if ($battery.Percent -le 15) { $tone = 'err' } else { $tone = 'muted' }
            }
        }

        'history' {
            if ($State.HistoryId) { $text = "#$($State.HistoryId)"; $tone = 'muted' }
        }

        'hostname' {
            $text = [System.Environment]::MachineName
            $tone = 'muted'
        }

        'time' {
            $text = (Get-Date).ToString('HH:mm:ss')
            $tone = 'muted'
        }

        'date' {
            $text = (Get-Date).ToString('yyyy-MM-dd')
            $tone = 'muted'
        }

        'cwd' {
            $text = $State.Path
            $tone = 'text'
        }

        default {
            return (New-ZetaCell -Id $Id -Text '' -Style 'plain')
        }
    }

    if ($Entry.ContainsKey('icon') -and $Entry.icon) { $icon = [string]$Entry.icon }
    if ($Entry.ContainsKey('prefix') -and $Entry.prefix) { $text = [string]$Entry.prefix + $text }
    if ($Entry.ContainsKey('suffix') -and $Entry.suffix) { $text = $text + [string]$Entry.suffix }

    $appearance = Get-ZetaSegmentAppearance -Entry $Entry -Theme $Theme -DefaultForeground (Get-ZetaToneColor -Theme $Theme -Tone $tone)

    $href = ''
    if ($Id -eq 'dir' -and $State -and $State.ContainsKey('Hyperlinks') -and $State.Hyperlinks -and $State.Path) {
        $href = ConvertTo-ZetaFileUri -Path ([string]$State.Path)
    }

    return (New-ZetaCell -Id $Id -Text $text -Icon $icon -Fg $appearance.Fg -Bg $appearance.Bg -Style $appearance.Style -Bold:($Entry.ContainsKey('bold') -and $Entry.bold) -Dim:($Entry.ContainsKey('dim') -and $Entry.dim) -Gradient $appearance.Gradient -Href $href)
}

function Get-ZetaSegmentCatalog {
    <#
    .SYNOPSIS
        Every segment id with a one-line description (used by docs and `zeta segments`).
    #>
    return @(
        [pscustomobject]@{ Id = 'context';  Description = 'Admin lock or SSH user@host badge' }
        [pscustomobject]@{ Id = 'dir';      Description = 'Current folder, shortened; ~ for home' }
        [pscustomobject]@{ Id = 'git';      Description = 'Branch, ahead/behind, staged, modified, untracked, conflicts' }
        [pscustomobject]@{ Id = 'langs';    Description = 'Project languages detected from marker files' }
        [pscustomobject]@{ Id = 'duration'; Description = 'Last command time, shown from 500 ms' }
        [pscustomobject]@{ Id = 'clock';    Description = 'Time of day (HH:mm)' }
        [pscustomobject]@{ Id = 'status';   Description = 'Non-zero exit code of the last command' }
        [pscustomobject]@{ Id = 'psversion'; Description = 'PowerShell version' }
        [pscustomobject]@{ Id = 'jobs';     Description = 'Running background jobs' }
        [pscustomobject]@{ Id = 'admin';    Description = 'Elevation lock' }
        [pscustomobject]@{ Id = 'kube';     Description = 'Current Kubernetes context' }
        [pscustomobject]@{ Id = 'aws';      Description = 'AWS profile' }
        [pscustomobject]@{ Id = 'docker';   Description = 'Docker context' }
        [pscustomobject]@{ Id = 'venv';     Description = 'Active Python virtual environment' }
        [pscustomobject]@{ Id = 'battery';  Description = 'Battery percentage' }
        [pscustomobject]@{ Id = 'history';  Description = 'History number' }
        [pscustomobject]@{ Id = 'hostname'; Description = 'Machine name' }
        [pscustomobject]@{ Id = 'time';     Description = 'Time with seconds (HH:mm:ss)' }
        [pscustomobject]@{ Id = 'date';     Description = 'Current date (yyyy-MM-dd)' }
        [pscustomobject]@{ Id = 'cwd';      Description = 'Full working directory' }
    )
}

function Get-ZetaSegmentIds {
    return @(Get-ZetaSegmentCatalog | ForEach-Object { $_.Id })
}
