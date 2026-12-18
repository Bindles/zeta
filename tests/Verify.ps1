<#
.SYNOPSIS
    Zeta verification suite. Dependency-free: runs on 5.1 and 7, no Pester required.

.DESCRIPTION
    Exercises the parts that can silently rot: theme parsing, ANSI emission, glyph fallback,
    layout maths, both git implementations (Rust and PowerShell), the frecency index, plugin
    loading, the Windows Terminal fragment and the diagnostics surface.

.EXAMPLE
    .\tests\Verify.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$script:Passed = 0
$script:Failed = 0
$script:Failures = New-Object System.Collections.ArrayList

function Test-Case {
    param([string]$Name, [scriptblock]$Body)

    try {
        & $Body
        $script:Passed++
        Write-Host ("  PASS  {0}" -f $Name) -ForegroundColor DarkGreen
    }
    catch {
        $script:Failed++
        [void]$script:Failures.Add([pscustomobject]@{ Test = $Name; Error = $_.Exception.Message })
        Write-Host ("  FAIL  {0}" -f $Name) -ForegroundColor Red
        Write-Host ("        {0}" -f $_.Exception.Message) -ForegroundColor DarkRed
    }
}

function Assert-True {
    param($Condition, [string]$Message = 'expected true')
    if (-not $Condition) { throw $Message }
}

function Assert-Equal {
    param($Expected, $Actual, [string]$Message = '')
    if ($Expected -ne $Actual) { throw ("expected [{0}] got [{1}] {2}" -f $Expected, $Actual, $Message) }
}

function Assert-Match {
    param([string]$Pattern, [string]$Text, [string]$Message = '')
    if ($Text -notmatch $Pattern) { throw ("pattern /{0}/ not found in [{1}] {2}" -f $Pattern, $Text, $Message) }
}

function Remove-ZetaAnsi {
    param([string]$Text)
    # OSC sequences (hyperlinks, shell integration, notifications) end with BEL or ESC-backslash.
    $escaped = $Text -replace ([char]27 + '\][^\x07\x1b]*(?:\x07|\x1b\\)'), ''
    $escaped = $escaped -replace ([char]27 + '\[[0-9;]*[A-Za-z]'), ''
    # bash readline marks zero-width sequences with \[ \]; they are not visible text.
    return ($escaped -replace '\\\[|\\\]', '')
}

function Get-ZetaComparable {
    param([string]$Text)
    # Mask the date and clock so a rollover between the two shells cannot fail a parity check.
    $plain = Remove-ZetaAnsi $Text
    $plain = $plain -replace '\d{4}-\d{2}-\d{2}', 'YYYY-MM-DD'
    $plain = $plain -replace '\d{2}:\d{2}:\d{2}', 'HH:MM:SS'
    return ($plain -replace '\d{2}:\d{2}', 'HH:MM')
}

function Get-ZetaComparableColor {
    param([string]$Text)
    # Keep ANSI colour codes, drop bash readline markers, and mask the date and clock text.
    $unwrapped = $Text.Replace('\[', '').Replace('\]', '')
    $unwrapped = $unwrapped -replace '\d{4}-\d{2}-\d{2}', 'YYYY-MM-DD'
    $unwrapped = $unwrapped -replace '\d{2}:\d{2}:\d{2}', 'HH:MM:SS'
    return ($unwrapped -replace '\d{2}:\d{2}', 'HH:MM')
}

function Invoke-ZetaBashProbe {
    <#
    .SYNOPSIS
        Run a bash probe from the shared Zeta runtime preamble.
    #>
    param(
        [string]$ThemeName = 'zeta',
        [bool]$Elevated = $false,
        [string]$UserName = '',
        [switch]$ClearSsh,
        [int]$Width = 100,
        [string]$Body = ''
    )

    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return @() }

    $themeFile = & $module { param($n) Export-ZetaBashTheme -ThemeName $n } $ThemeName
    $runtime = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Shell/zeta.bash'
    $corePath = & $module { Get-ZetaCorePath }

    $setup = @()
    if ($UserName) {
        $quotedUser = & $module { param($v) ConvertTo-ZetaBashSingleQuoted $v } $UserName
        $setup += ('export USERNAME={0}' -f $quotedUser)
    }
    if ($ClearSsh) { $setup += 'unset SSH_CONNECTION SSH_CLIENT' }
    $elevatedValue = '0'
    if ($Elevated) { $elevatedValue = '1' }

    $script = @'
export LC_ALL=C.UTF-8
export LANG=C.UTF-8
export ZETA_THEME_FILE='__THEME__'
export ZETA_CORE='__CORE__'
export ZETA_WIDTH=__WIDTH__
export COLUMNS=__WIDTH__
export ZETA_ELEVATED=__ELEVATED__
__SETUP__
. '__RUNTIME__'
__BODY__
'@
    $script = $script.Replace('__THEME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themeFile))
    $script = $script.Replace('__CORE__', $(if ($corePath) { & $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $corePath } else { '' }))
    $script = $script.Replace('__ELEVATED__', $elevatedValue)
    $script = $script.Replace('__WIDTH__', [string]$Width)
    $script = $script.Replace('__SETUP__', ($setup -join "`n"))
    $script = $script.Replace('__RUNTIME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $runtime))
    $script = $script.Replace('__BODY__', $Body)

    $probe = Join-Path $env:TEMP ('zeta-parity-' + [Guid]::NewGuid().ToString('N') + '.sh')
    try {
        [System.IO.File]::WriteAllText($probe, $script.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
        return @(& $bash (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $probe) 2>$null)
    }
    finally { Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue }
}

function Invoke-ZetaParityPrompt {
    <#
    .SYNOPSIS
        Run the same prompt in bash and PowerShell with matching environment.
    #>
    param(
        [string]$ThemeName = 'zeta',
        [string]$WorkingDirectory = '',
        [int]$Width = 100,
        [bool]$Elevated = $false,
        [string]$UserName = '',
        [switch]$ClearSsh,
        [string]$ColorMode = 'truecolor',
        [switch]$Failed,
        [hashtable]$Environment = @{}
    )

    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return $null }

    $trackedNames = @('USERNAME', 'SSH_CONNECTION', 'SSH_CLIENT')
    foreach ($name in $Environment.Keys) {
        if ($trackedNames -notcontains $name) { $trackedNames += $name }
    }
    $savedEnv = @{}
    foreach ($name in $trackedNames) {
        $savedEnv[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
    }
    $previousElevated = & $module { $script:ZetaElevatedCache }
    $previousTheme = & $module { (Get-ZetaConfig).theme }
    $previousWidth = $env:ZETA_WIDTH
    $previousColor = $env:ZETA_COLOR
    $pushed = $false
    try {
        foreach ($name in $Environment.Keys) {
            $value = $Environment[$name]
            if ($null -eq $value) { Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue }
            else { [Environment]::SetEnvironmentVariable($name, [string]$value, 'Process') }
        }
        if ($UserName) { [Environment]::SetEnvironmentVariable('USERNAME', $UserName, 'Process') }
        if ($ClearSsh) {
            Remove-Item -LiteralPath 'Env:SSH_CONNECTION' -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath 'Env:SSH_CLIENT' -ErrorAction SilentlyContinue
        }
        & $module { param($value) $script:ZetaElevatedCache = $value } ([bool]$Elevated)
        $env:ZETA_WIDTH = [string]$Width
        $env:ZETA_COLOR = $ColorMode
        if ($WorkingDirectory) {
            Push-Location -LiteralPath $WorkingDirectory
            $pushed = $true
        }

        $exitValue = '0'
        if ($Failed) { $exitValue = '1' }
        $body = @'
printf '%s\n' "$PWD"
__zeta_exit=__EXIT__
__zeta_build_prompt
printf '%s' "$PS1"
'@
        $body = $body.Replace('__EXIT__', $exitValue)
        $bashLines = @(Invoke-ZetaBashProbe -ThemeName $ThemeName -Width $Width -Elevated $Elevated -UserName $UserName -ClearSsh:$ClearSsh -Body $body)
        $bashPwd = ''
        $bashOut = ''
        if ($bashLines.Count -gt 0) {
            $bashPwd = [string]$bashLines[0]
            $bashOut = ($bashLines | Select-Object -Skip 1) -join "`n"
        }
        $psOut = & $module {
            param($n, $success)
            $script:ZetaConfigCache = $null
            $script:ZetaLeftCache = $null
            Set-ZetaTheme -Name $n -Confirm:$false | Out-Null
            Write-ZetaPrompt -Capture -Success $success
        } $ThemeName (-not $Failed)
        return [pscustomobject]@{
            Bash                      = $bashOut
            PowerShell                = $psOut
            PlainBash                 = (Remove-ZetaAnsi $bashOut)
            PlainPowerShell           = (Remove-ZetaAnsi $psOut)
            ComparableBash            = (Get-ZetaComparable $bashOut)
            ComparablePowerShell      = (Get-ZetaComparable $psOut)
            ComparableColorBash       = (Get-ZetaComparableColor $bashOut)
            ComparableColorPowerShell = (Get-ZetaComparableColor $psOut)
            BashPwd                   = $bashPwd
        }
    }
    finally {
        if ($pushed) { Pop-Location }
        & $module { param($value) $script:ZetaElevatedCache = $value } $previousElevated
        foreach ($name in $savedEnv.Keys) {
            $savedValue = $savedEnv[$name]
            if ($null -eq $savedValue) { Remove-Item -LiteralPath ('Env:' + $name) -ErrorAction SilentlyContinue }
            else { [Environment]::SetEnvironmentVariable($name, [string]$savedValue, 'Process') }
        }
        $env:ZETA_WIDTH = $previousWidth
        $env:ZETA_COLOR = $previousColor
        if ($previousTheme -and $previousTheme -ne $ThemeName) {
            Set-ZetaTheme -Name $previousTheme -Confirm:$false | Out-Null
        }
    }
}

function New-ZetaParityGitFixture {
    param([string]$Root, [string]$Kind)

    $repoRoot = Join-Path $Root $Kind
    $repoDir = Join-Path $repoRoot 'alpha/beta'
    New-Item -ItemType Directory -Path $repoDir -Force | Out-Null
    Push-Location -LiteralPath $repoRoot
    try {
        & git init -q 2>$null
        if ($LASTEXITCODE -ne 0) { throw ("could not create the {0} git fixture (init failed)" -f $Kind) }
        'first' | Set-Content -LiteralPath (Join-Path $repoRoot 'a.txt') -Encoding UTF8
        & git -c 'user.email=test@zeta.local' -c 'user.name=Zeta Test' add . 2>$null
        & git -c 'user.email=test@zeta.local' -c 'user.name=Zeta Test' -c 'commit.gpgsign=false' commit -qm 'init' 2>$null
        if ($LASTEXITCODE -ne 0) { throw ("could not create the {0} git fixture (commit failed)" -f $Kind) }
    }
    finally { Pop-Location }
    if ($Kind -eq 'dirty') { 'second' | Add-Content -LiteralPath (Join-Path $repoRoot 'a.txt') -Encoding UTF8 }
    $branch = [string](& git -C $repoRoot rev-parse --abbrev-ref HEAD 2>$null | Select-Object -First 1)
    Assert-True (-not [string]::IsNullOrWhiteSpace($branch)) ("{0} git fixture has no branch" -f $Kind)
    return @{ Dir = $repoDir; Branch = $branch }
}

function Write-ZetaParityFile {
    param([string]$Path, [string]$Content)
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}

function Get-ZetaParityEnvironment {
    param([string]$Root)

    # Put deterministic markers in the shared parent (depth 3 from each git fixture)
    # and provide matching sensor inputs so langs, kube, aws and battery render in both
    # shells without depending on host files or hardware.
    Write-ZetaParityFile (Join-Path $Root 'package.json') '{"name":"zeta-parity"}'
    Write-ZetaParityFile (Join-Path $Root '.nvmrc') 'v20'
    Write-ZetaParityFile (Join-Path $Root 'pyproject.toml') '[project]'
    Write-ZetaParityFile (Join-Path $Root '.python-version') '3.12'
    Write-ZetaParityFile (Join-Path $Root 'Cargo.toml') '[package]'
    Write-ZetaParityFile (Join-Path $Root 'rust-toolchain.toml') "[toolchain]`nchannel = `"1.80`"`n"
    $kubePath = Join-Path $Root 'kube-config'
    Write-ZetaParityFile $kubePath "apiVersion: v1`nkind: Config`ncurrent-context: `"zeta-parity-cluster-123`"`n"
    return @{
        VIRTUAL_ENV          = $null
        AWS_PROFILE          = 'zeta-test'
        AWS_DEFAULT_PROFILE  = $null
        DOCKER_CONTEXT       = $null
        KUBECONFIG           = $kubePath
        ZETA_NO_BATTERY      = $null
        ZETA_BATTERY_PERCENT = '42'
    }
}

function Get-ZetaParitySegmentExpectations {
    return & $module {
        $ellipsis = [string][char]0x2026
        [pscustomobject]@{
            Langs      = "$(Get-ZetaGlyph 'node') 20  $(Get-ZetaGlyph 'python') 3.12  $(Get-ZetaGlyph 'rust') 1.80"
            Kube       = "$(Get-ZetaGlyph 'kube') zeta-parity-cluster-1$ellipsis"
            Aws        = "$(Get-ZetaGlyph 'cloud') zeta-test"
            Battery    = '42%'
            ExtraLangs = "$(Get-ZetaGlyph 'dotnet') 8.0.100  $(Get-ZetaGlyph 'go') 1.22.3"
        }
    }
}

function New-ZetaParityBlockTheme {
    param([string]$SourcePath, [string]$Name, [string]$DestinationPath)

    $raw = Get-Content -LiteralPath $SourcePath -Raw -Encoding UTF8 | ConvertFrom-Json
    $variant = @{ name = $Name; palette = @{}; glyphs = @{} }
    foreach ($prop in $raw.PSObject.Properties) {
        if ($prop.Name -in @('name', 'palette', 'glyphs', 'prompt')) { continue }
        $variant[$prop.Name] = $prop.Value
    }
    foreach ($prop in $raw.palette.PSObject.Properties) { $variant.palette[$prop.Name] = $prop.Value }
    $glyphProp = $raw.PSObject.Properties['glyphs']
    if ($glyphProp -and $glyphProp.Value) {
        foreach ($prop in $glyphProp.Value.PSObject.Properties) { $variant.glyphs[$prop.Name] = $prop.Value }
    }

    $prompt = @{}
    $blockCount = 0
    foreach ($side in @('left', 'right')) {
        $source = @()
        $sideProp = $raw.prompt.PSObject.Properties[$side]
        if ($sideProp) { $source = @($sideProp.Value) }
        $entries = @()
        foreach ($entry in $source) {
            $copy = @{}
            foreach ($prop in $entry.PSObject.Properties) { $copy[$prop.Name] = $prop.Value }
            $copy.style = 'block'
            $hasGradient = $copy.ContainsKey('gradient') -and @($copy.gradient).Count -gt 0
            if ((-not $copy.ContainsKey('bg') -or -not $copy.bg) -and -not $hasGradient) { $copy.bg = 'surface2' }
            $entries += $copy
            $blockCount++
        }
        $prompt[$side] = $entries
    }
    Assert-True ($blockCount -ge 2) ("theme '{0}' has no segments to block-style" -f $Name)
    $variant.prompt = $prompt

    $json = $variant | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($DestinationPath, $json, (New-Object System.Text.UTF8Encoding($false)))
    return $blockCount
}

# --- environment ------------------------------------------------------------------
$root = Split-Path -Parent $PSScriptRoot
$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("zeta-verify-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp -Force | Out-Null
# Native bash output is UTF-8; decode it as UTF-8 even on a legacy Windows console.
try {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
    $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
}
catch { }

$env:ZETA_ROOT = Join-Path $temp 'data'
$env:ZETA_COLOR = 'truecolor'
$env:ZETA_GLYPHS = 'unicode'
$env:ZETA_WIDTH = '100'
$env:ZETA_NO_ASYNC = '1'
$env:LOCALAPPDATA = Join-Path $temp 'localappdata'
$env:ZETA_BASH_THEME_FILE = Join-Path $temp 'theme.bash'

Write-Host '== Zeta verification ==' -ForegroundColor Cyan
Write-Host ("  PowerShell {0} ({1})" -f $PSVersionTable.PSVersion, $PSVersionTable.PSEdition) -ForegroundColor DarkGray

Import-Module (Join-Path $root 'src/Zeta.psd1') -Force
$module = Get-Module Zeta

# --- 1. module --------------------------------------------------------------------
Test-Case 'module imports and reports its version' {
    Assert-True ($null -ne $module) 'module not loaded'
    $version = & $module { $script:ZetaVersion }
    $manifest = Import-PowerShellDataFile (Join-Path $root 'src/Zeta.psd1')
    Assert-Equal ([string]$manifest.ModuleVersion) $version 'manifest and module version disagree'
}

Test-Case 'defaults are complete and mergeable' {
    $config = & $module { Get-ZetaConfig -Refresh }
    Assert-Equal 'nova' $config.theme
    Assert-True ($config.features.shellIntegration) 'shell integration missing from defaults'
    Assert-True ($config.plugins -contains 'core') 'core plugin missing from defaults'
    Assert-True ($config.cache.git -gt 0) 'git cache ttl missing'
}

# --- 2. themes --------------------------------------------------------------------
Test-Case 'every shipped theme parses with a valid palette' {
    $themes = @(Get-ZetaThemeList)
    Assert-True ($themes.Count -ge 6) ("expected >= 6 themes, found {0}" -f $themes.Count)
    foreach ($theme in $themes) {
        $loaded = & $module { param($n) Import-ZetaTheme -Name $n } $theme.Name
        Assert-True ($loaded.palette.ContainsKey('bg')) ("{0}: no bg" -f $theme.Name)
        Assert-Match '^#[0-9a-fA-F]{6}$' $loaded.palette.bg ("{0}: bg not hex" -f $theme.Name)
        Assert-True (@($loaded.prompt.left).Count -ge 2) ("{0}: empty layout" -f $theme.Name)
    }
}

Test-Case 'unknown theme falls back instead of throwing' {
    $theme = & $module { Import-ZetaTheme -Name 'does-not-exist' }
    Assert-Equal 'fallback' $theme.name
}

Test-Case 'zeta theme preview renders themed editor, completion and feature samples' {
    $previous = $env:ZETA_COLOR
    try {
        $env:ZETA_COLOR = 'truecolor'
        $out = zeta theme preview tokyo-night
        $text = [string]($out -join "`n")
        Assert-Match 'Theme: tokyo-night' $text 'preview lost the theme title'
        Assert-Match 'autocomplete' $text 'preview lost the editor/completion section'
        Assert-Match 'completion predictive' $text 'preview lost the completion sample'
        Assert-Match 'TableHeader' $text 'preview lost the formatting sample'
        Assert-True ($text.IndexOf([char]27) -ge 0) 'truecolor preview emitted no ANSI'
        $escaped = $text.Replace([string][char]27, '<E>')
        Assert-Match '38;2;122;162;247' $escaped 'preview did not use the theme accent'
        Assert-Match '48;2;47;53;73' $escaped 'preview did not use the completion selection background'
        $env:ZETA_COLOR = 'none'
        $plain = [string](zeta theme preview tokyo-night)
        Assert-True ($plain.IndexOf([char]27) -lt 0) 'plain preview emitted ANSI with colour disabled'
        Assert-Match 'Theme: tokyo-night' $plain 'plain preview lost its text'
    }
    finally { $env:ZETA_COLOR = $previous }
}

Test-Case 'theme contrast check flags hard-to-read palette pairs' {
    $blackWhite = & $module { Get-ZetaContrastRatio -Foreground '#ffffff' -Background '#000000' }
    Assert-True ($blackWhite -gt 20.9 -and $blackWhite -lt 21.1) ("contrast ratio for white on black was {0}" -f $blackWhite)
    $shipped = @(Get-ZetaThemeList | Where-Object { $_.Source -eq 'builtin' } | Sort-Object Name)
    Assert-True ($shipped.Count -ge 7) 'shipped themes missing from contrast check'
    foreach ($entry in $shipped) {
        $report = @(& $module { param($n) Get-ZetaThemeContrastReport -Theme (Import-ZetaTheme -Name $n) } $entry.Name)
        Assert-Equal 27 $report.Count ("{0}: wrong number of contrast pairs" -f $entry.Name)
        $textPairs = @($report | Where-Object { $_.Foreground -eq 'text' })
        Assert-Equal 3 $textPairs.Count ("{0}: body text pairs missing" -f $entry.Name)
        foreach ($pair in $textPairs) {
            Assert-True ([bool]$pair.Pass) ("{0}: {1} should pass 4.5:1" -f $entry.Name, $pair.Pair)
        }
        $findings = @($report | Where-Object { -not $_.Pass })
        Assert-Equal 0 $findings.Count ("{0}: unexpected contrast finding: {1}" -f $entry.Name, (($findings | ForEach-Object { '{0} {1:N2}' -f $_.Pair, $_.Ratio }) -join ', '))
    }

    # A theme with an intentionally low-contrast palette still exercises the warning paths.
    $probeName = 'contrast-probe'
    $probePath = Join-Path (Join-Path $env:ZETA_ROOT 'themes') ($probeName + '.json')
    $probeDoc = '{"name":"contrast-probe","meta":{"variant":"dark","blurb":"Contrast probe","author":"Zeta"},"palette":{"bg":"#1a1b26","surface":"#24283b","surface2":"#2f3549","text":"#c0caf5","muted":"#565f89","accent":"#7aa2f7","ok":"#9ece6a","warn":"#e0af68","err":"#f7768e","info":"#7dcfff","magenta":"#bb9af7","cyan":"#7dcfff"},"prompt":{"left":[{"segment":"dir","style":"plain","fg":"accent"}],"right":[{"segment":"clock","style":"plain","fg":"muted"}]}}'
    $previous = $env:ZETA_COLOR
    $previousTheme = [string](& $module { (Get-ZetaConfig).theme })
    try {
        New-Item -ItemType Directory -Path (Split-Path -Parent $probePath) -Force | Out-Null
        Set-Content -LiteralPath $probePath -Value $probeDoc -Encoding UTF8
        & $module { if ($script:ZetaThemeCache.ContainsKey('contrast-probe')) { [void]$script:ZetaThemeCache.Remove('contrast-probe') } }
        $probe = & $module { Import-ZetaTheme -Name 'contrast-probe' }
        $probeReport = @(& $module { param($t) Get-ZetaThemeContrastReport -Theme $t } $probe)
        Assert-Equal 27 $probeReport.Count 'contrast probe report lost pairs'
        $probeFails = @($probeReport | Where-Object { -not $_.Pass } | Sort-Object Ratio)
        Assert-Equal 3 $probeFails.Count 'contrast probe findings changed'
        $tokyo = @($probeFails | Where-Object { $_.Pair -eq 'muted on surface2' })
        Assert-Equal 1 $tokyo.Count 'contrast probe muted on surface2 was not flagged'
        Assert-True ($tokyo[0].Ratio -lt 2.1) 'contrast probe muted on surface2 ratio was wrong'

        $env:ZETA_COLOR = 'truecolor'
        $probePreview = (zeta theme preview contrast-probe) -join "`n"
        Assert-Match 'Contrast \(WCAG AA\)' $probePreview 'preview lost the contrast section'
        Assert-Match '3 of 27 checked pairs are below AA' $probePreview 'preview lost the contrast summary'
        Assert-Match 'muted on surface2\s+1\.97:1\s+needs 3\.0' $probePreview 'preview did not flag muted on surface2'
        $env:ZETA_COLOR = 'none'
        $plainPreview = (zeta theme preview contrast-probe) -join "`n"
        Assert-True ($plainPreview.IndexOf([char]27) -lt 0) 'plain preview emitted ANSI with contrast findings'
        Assert-Match 'muted on surface2' $plainPreview 'plain preview lost contrast findings'
        $env:ZETA_COLOR = 'truecolor'

        & $module { Set-ZetaTheme -Name 'contrast-probe' -Confirm:$false | Out-Null }
        $warnReport = Invoke-ZetaDoctor -Json
        $warnCheck = @($warnReport.checks | Where-Object { $_.Check -eq 'Theme contrast' })
        Assert-Equal 1 $warnCheck.Count 'theme contrast check missing from doctor'
        Assert-Equal 'warn' ([string]$warnCheck[0].Status) 'doctor did not warn about hard-to-read theme pairs'
        Assert-Match 'contrast-probe' ([string]$warnCheck[0].Detail) 'doctor contrast detail lost the theme name'
        Assert-Match 'muted on surface2 1\.97:1' ([string]$warnCheck[0].Detail) 'doctor contrast detail lost the failing pair'
        Assert-Match 'needs 3\.0' ([string]$warnCheck[0].Detail) 'doctor contrast detail lost the threshold'
        Assert-Match 'zeta theme preview contrast-probe' ([string]$warnCheck[0].Fix) 'doctor contrast fix did not point to preview'
        & $module { Set-ZetaTheme -Name 'nova' -Confirm:$false | Out-Null }
        $okReport = Invoke-ZetaDoctor -Json
        $okCheck = @($okReport.checks | Where-Object { $_.Check -eq 'Theme contrast' })
        Assert-Equal 1 $okCheck.Count 'theme contrast check missing for a passing theme'
        Assert-Equal 'ok' ([string]$okCheck[0].Status) 'doctor did not pass a readable theme'
        Assert-Match 'all 27 checked palette pairs pass WCAG AA' ([string]$okCheck[0].Detail) 'doctor pass detail lost the pair count'
    }
    finally {
        & $module { param($n) Set-ZetaTheme -Name $n -Confirm:$false | Out-Null } $previousTheme
        Remove-Item -LiteralPath $probePath -Force -ErrorAction SilentlyContinue
        & $module { if ($script:ZetaThemeCache.ContainsKey('contrast-probe')) { [void]$script:ZetaThemeCache.Remove('contrast-probe') } }
        $env:ZETA_COLOR = $previous
    }
}

Test-Case 'theme surfaces map palette keys across editor, completion, terminal and shell features' {
    $themes = @(Get-ZetaThemeList | Where-Object { $_.Source -eq 'builtin' } | Sort-Object Name)
    Assert-True ($themes.Count -ge 7) ("expected >= 7 built-in themes, found {0}" -f $themes.Count)
    foreach ($entry in $themes) {
        $theme = & $module { param($n) Import-ZetaTheme -Name $n } $entry.Name
        $surface = & $module { param($t) Get-ZetaThemeSurface -Theme $t } $theme
        $palette = $theme.palette
        Assert-Equal $palette.accent $surface.Editor.Command ("{0}: Command role" -f $entry.Name)
        Assert-Equal $palette.ok $surface.Editor.String ("{0}: String role" -f $entry.Name)
        Assert-Equal $palette.err $surface.Editor.Keyword ("{0}: Keyword role" -f $entry.Name)
        Assert-Equal $palette.surface2 $surface.Editor.Selection ("{0}: Selection role" -f $entry.Name)
        Assert-Equal $palette.info $surface.Editor.ListPrediction ("{0}: ListPrediction role" -f $entry.Name)
        Assert-Equal $palette.accent $surface.Editor.ListPredictionSelected ("{0}: selected completion role" -f $entry.Name)
        Assert-Equal $palette.muted $surface.Editor.ListPredictionTooltip ("{0}: completion tooltip role" -f $entry.Name)
        Assert-Equal $palette.text $surface.Editor.Default ("{0}: Default role" -f $entry.Name)
        Assert-Equal $palette.surface2 $surface.Completion.SelectionBackground ("{0}: completion selection background" -f $entry.Name)
        Assert-Equal $palette.text $surface.Completion.SelectionForeground ("{0}: completion selection foreground" -f $entry.Name)
        Assert-Equal $palette.err $surface.Formatting.Error ("{0}: formatting error role" -f $entry.Name)
        Assert-Equal $palette.warn $surface.Formatting.Warning ("{0}: formatting warning role" -f $entry.Name)
        Assert-Equal $palette.accent $surface.Formatting.TableHeader ("{0}: table header role" -f $entry.Name)
        Assert-Equal $palette.accent $surface.FileInfo.Directory ("{0}: directory colour role" -f $entry.Name)
        Assert-Equal $palette.warn $surface.FileInfo.Extensions['.ps1'] ("{0}: script extension role" -f $entry.Name)
        Assert-Equal $palette.err $surface.FileInfo.Extensions['.zip'] ("{0}: archive extension role" -f $entry.Name)
        Assert-Equal $palette.accent $surface.Terminal.tabColor ("{0}: terminal tab colour" -f $entry.Name)
        Assert-Equal $palette.surface2 $surface.Terminal.selectionBackground ("{0}: terminal selection colour" -f $entry.Name)
        Assert-True ($entry.Blurb.Length -gt 0) ("{0}: theme list lost its blurb" -f $entry.Name)
        Assert-True ($entry.Variant.Length -gt 0) ("{0}: theme list lost its variant" -f $entry.Name)
    }
    $info = Get-ZetaTheme -Name 'tokyo-night'
    Assert-True ($null -ne $info.Surfaces.Editor) 'Get-ZetaTheme did not expose resolved surfaces'
    $fallback = & $module { param($t) Get-ZetaThemeSurface -Theme $t } (& $module { Import-ZetaTheme -Name 'does-not-exist' -WarningAction SilentlyContinue })
    Assert-Match '^#[0-9a-f]{6}$' $fallback.Editor.Command 'fallback editor role did not resolve'
    Assert-Match '^#[0-9a-f]{6}$' $fallback.FileInfo.SymbolicLink 'fallback file-info role did not resolve'
}

Test-Case 'minimal custom themes do not break listing, preview or completion' {
    $themeDir = Join-Path $env:ZETA_ROOT 'themes'
    New-Item -ItemType Directory -Path $themeDir -Force | Out-Null
    $path = Join-Path $themeDir 'minimal-test.json'
    $doc = '{"name":"minimal-test","palette":{"bg":"#101010","text":"#eeeeee","accent":"#00ff00","ok":"#00cc00","warn":"#ffcc00","err":"#ff0000","info":"#00ccff"},"prompt":{"left":[{"segment":"dir","style":"plain","fg":"accent"}],"right":[{"segment":"clock","style":"plain","fg":"muted"}]}}'
    try {
        Set-Content -LiteralPath $path -Value $doc -Encoding UTF8
        & $module { if ($script:ZetaThemeCache.ContainsKey('minimal-test')) { [void]$script:ZetaThemeCache.Remove('minimal-test') } }
        $listed = @(Get-ZetaThemeList | Where-Object { $_.Name -eq 'minimal-test' })
        Assert-Equal 1 $listed.Count 'minimal theme missing from theme list'
        $info = Get-ZetaTheme -Name 'minimal-test'
        Assert-Equal 'minimal-test' $info.Name 'minimal theme could not be inspected'
        Assert-Match '^#[0-9a-f]{6}$' $info.Surfaces.Editor.Command 'minimal theme lost resolved surfaces'
        $matches = @((TabExpansion2 'zeta theme set ' 15).CompletionMatches)
        Assert-True (@($matches | Where-Object { $_.CompletionText -eq 'minimal-test' }).Count -eq 1) 'minimal theme missing from zeta completion'
        Assert-True (@($matches | Where-Object { $_.CompletionText -eq 'tokyo-night' }).Count -eq 1) 'one minimal theme broke other theme completions'
        $direct = @((TabExpansion2 'Set-ZetaTheme -Name ' 20).CompletionMatches)
        Assert-True (@($direct | Where-Object { $_.CompletionText -eq 'minimal-test' }).Count -eq 1) 'minimal theme missing from parameter completion'
        $preview = [string](zeta theme preview minimal-test)
        Assert-Match 'Theme: minimal-test' $preview 'minimal theme preview failed'
    }
    finally {
        Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
        & $module { if ($script:ZetaThemeCache.ContainsKey('minimal-test')) { [void]$script:ZetaThemeCache.Remove('minimal-test') } }
    }
}

# --- 3. colour pipeline -----------------------------------------------------------
Test-Case 'truecolor emits 24-bit SGR' {
    $ansi = & $module { ConvertTo-ZetaAnsi -Hex '#ff0000' -Mode 'truecolor' }
    Assert-Equal ([char]27 + '[38;2;255;0;0m') $ansi
    $bg = & $module { ConvertTo-ZetaAnsi -Hex '#00ff00' -Background -Mode 'truecolor' }
    Assert-Equal ([char]27 + '[48;2;0;255;0m') $bg
}

Test-Case '256 and 16 colour modes quantise' {
    $c256 = & $module { ConvertTo-ZetaAnsi -Hex '#7aa2f7' -Mode '256' }
    Assert-Match '\[38;5;\d+m' $c256
    $c16 = & $module { ConvertTo-ZetaAnsi -Hex '#7aa2f7' -Mode '16' }
    Assert-Match '\[(3|9|4|10)\d+m' $c16
}

Test-Case 'colour mode none emits nothing' {
    $none = & $module { ConvertTo-ZetaAnsi -Hex '#ffffff' -Mode 'none' }
    Assert-Equal '' $none
}

Test-Case 'glyph tiers degrade nerd -> unicode -> ascii' {
    $nerd = & $module { $env:ZETA_GLYPHS = 'nerd'; Get-ZetaGlyph -Name 'separator' }
    $uni = & $module { $env:ZETA_GLYPHS = 'unicode'; Get-ZetaGlyph -Name 'separator' }
    $ascii = & $module { $env:ZETA_GLYPHS = 'ascii'; Get-ZetaGlyph -Name 'separator' }
    Assert-Equal ([string][char]0xE0B0) $nerd
    Assert-Equal ([string][char]0x203A) $uni
    Assert-Equal '>' $ascii
    $env:ZETA_GLYPHS = 'unicode'
}

Test-Case 'ascii fallback is plain, with no box art' {
    try {
        $glyphs = & $module {
            $env:ZETA_GLYPHS = 'ascii'
            @{
                Corner = Get-ZetaGlyph -Name 'corner'
                End    = Get-ZetaGlyph -Name 'cornerEnd'
                Dash   = Get-ZetaGlyph -Name 'dash'
                Prompt = Get-ZetaGlyph -Name 'prompt'
                Folder = Get-ZetaGlyph -Name 'folder'
            }
        }
        Assert-Equal '' $glyphs.Corner 'ascii corner should be empty'
        Assert-Equal '' $glyphs.End 'ascii cornerEnd should be empty'
        Assert-Equal '' $glyphs.Dash 'ascii dash should be empty'
        Assert-Equal '>' $glyphs.Prompt 'ascii prompt should be >'
        Assert-Equal '' $glyphs.Folder 'ascii folder icon should be empty'
        $plain = Remove-ZetaAnsi (& $module { $script:ZetaLeftCache = $null; Write-ZetaPrompt -Capture })
        Assert-True ($plain -notmatch '\+-') 'ascii prompt still draws +- corners'
        Assert-Match '(?m)^> $' $plain 'ascii prompt line should be a single >'
    }
    finally { $env:ZETA_GLYPHS = 'unicode' }
}

# --- 4. rendering ------------------------------------------------------------------
Test-Case 'prompt renders two lines, no escape leakage' {
    $rendered = & $module { Write-ZetaPrompt -Capture }
    $lines = $rendered -split "`n"
    Assert-Equal 2 $lines.Count ("expected 2 lines, got {0}" -f $lines.Count)
    $plain = Remove-ZetaAnsi $rendered
    Assert-True ($plain -notmatch 'e\[') 'literal "e[" leaked into output (5.1 escape bug)'
    Assert-Match '\u276F|\>' $plain 'prompt arrow missing'
}

Test-Case 'every theme renders without throwing' {
    foreach ($theme in @(Get-ZetaThemeList)) {
        $output = & $module { param($n) $script:ZetaConfigCache = $null; Set-ZetaTheme -Name $n | Out-Null; Write-ZetaPrompt -Capture } $theme.Name
        Assert-True ($output.Length -gt 0) ("{0}: empty render" -f $theme.Name)
    }
    & $module { Set-ZetaTheme -Name 'zeta' | Out-Null }
}

Test-Case 'NO_COLOR produces plain text' {
    $previous = $env:ZETA_COLOR
    $env:ZETA_COLOR = 'none'
    try {
        $plain = & $module { Write-ZetaPrompt -Capture }
        Assert-True ($plain.IndexOf([char]27) -lt 0) 'escape emitted with colour disabled'
    }
    finally { $env:ZETA_COLOR = $previous }
}

Test-Case 'layout respects a narrow width' {
    $previous = $env:ZETA_WIDTH
    $previousUser = $env:USERNAME
    $previousElevated = & $module { $script:ZetaElevatedCache }
    $env:ZETA_WIDTH = '40'
    # Include a long user name in the admin context, as CI runners do.
    $env:USERNAME = 'runneradmin'
    & $module { $script:ZetaElevatedCache = $true }
    try {
        $narrow = Remove-ZetaAnsi (& $module { Write-ZetaPrompt -Capture })
        foreach ($line in ($narrow -split "`n")) {
            Assert-True ($line.Length -le 40) ("line is {0} chars (>40): {1}" -f $line.Length, $line)
        }
    }
    finally {
        $env:ZETA_WIDTH = $previous
        $env:USERNAME = $previousUser
        & $module { param($value) $script:ZetaElevatedCache = $value } $previousElevated
    }
}

Test-Case 'failed commands surface in the prompt' {
    $ok = & $module { param($s) Write-ZetaPrompt -Capture -Success $s } $false
    $plainFailed = Remove-ZetaAnsi $ok
    $okNow = & $module { Write-ZetaPrompt -Capture -Success $true }
    $plainOk = Remove-ZetaAnsi $okNow
    Assert-True ($plainFailed.Length -gt 0) 'failed render empty'
    Assert-True ($plainFailed -ne $plainOk) 'exit status did not change the prompt'
}

Test-Case 'durations format sensibly' {
    $formatted = & $module { Format-ZetaDuration -Milliseconds 1500 }
    Assert-Equal '1.50s' $formatted
    $fast = & $module { Format-ZetaDuration -Milliseconds 250 }
    Assert-Equal '250ms' $fast
}

Test-Case 'duration segment stays quiet below half a second' {
    $fast = & $module {
        $theme = Import-ZetaTheme -Name 'zeta'
        (Get-ZetaSegmentCell -Id 'duration' -Entry @{ segment = 'duration' } -Theme $theme -State @{ DurationMs = 250 }).Text
    }
    Assert-Equal '' $fast 'a 250 ms command should not show the timer'
    $slow = & $module {
        $theme = Import-ZetaTheme -Name 'zeta'
        (Get-ZetaSegmentCell -Id 'duration' -Entry @{ segment = 'duration' } -Theme $theme -State @{ DurationMs = 900 }).Text
    }
    Assert-Match '900ms' $slow 'a 900 ms command should show the timer'
}

Test-Case 'home directory shows a single tilde' {
    Push-Location -LiteralPath $HOME
    try {
        & $module { $script:ZetaLeftCache = $null; $script:ZetaConfigCache = $null; Set-ZetaTheme -Name 'zeta' -Confirm:$false | Out-Null }
        $plain = Remove-ZetaAnsi (& $module { $script:ZetaLeftCache = $null; Write-ZetaPrompt -Capture })
        Assert-True ($plain -notmatch '~ ~') 'home icon duplicates the tilde'
        # An admin runner shows the lock + user badge before the path; match the tilde anywhere.
        Assert-Match '(?m)(^|\s)~(\s|$)' $plain 'home path missing from the prompt'
    }
    finally { Pop-Location }
}

Test-Case 'prompt function returns text instead of writing to the host' {
    & $module { Set-ZetaPromptFunction }
    try {
        $returned = prompt
        Assert-True ($returned -is [string]) 'prompt() did not return a string'
        Assert-True ($returned.Length -gt 0) 'prompt() returned an empty string (the host would append PS>)'
        Assert-True (($returned -split "`n").Count -ge 2) 'prompt() should return both lines'
    }
    finally {
        # Leave a safe prompt behind for the rest of the test run.
        Set-Item -Path Function:\global:prompt -Value { 'PS> ' } -Force
    }
}

Test-Case 'git segment changes colour with state in the default theme' {
    $theme = & $module { Import-ZetaTheme -Name 'zeta' }
    $clean = & $module { param($t)
        (Get-ZetaSegmentCell -Id 'git' -Entry @{ segment = 'git' } -Theme $t -State @{ Git = @{ Repo = $true; Branch = 'main'; Ahead = 0; Behind = 0; Staged = 0; Modified = 0; Untracked = 0; Conflict = 0; Stash = 0; Clean = $true } }).Fg
    } $theme
    $dirty = & $module { param($t)
        (Get-ZetaSegmentCell -Id 'git' -Entry @{ segment = 'git' } -Theme $t -State @{ Git = @{ Repo = $true; Branch = 'main'; Ahead = 0; Behind = 0; Staged = 0; Modified = 2; Untracked = 0; Conflict = 0; Stash = 0; Clean = $false } }).Fg
    } $theme
    $conflict = & $module { param($t)
        (Get-ZetaSegmentCell -Id 'git' -Entry @{ segment = 'git' } -Theme $t -State @{ Git = @{ Repo = $true; Branch = 'main'; Ahead = 0; Behind = 0; Staged = 0; Modified = 0; Untracked = 0; Conflict = 1; Stash = 0; Clean = $false } }).Fg
    } $theme
    Assert-Equal $theme.palette.ok $clean 'clean repo should use the ok tone'
    Assert-Equal $theme.palette.warn $dirty 'dirty repo should use the warn tone'
    Assert-Equal $theme.palette.err $conflict 'conflict should use the err tone'
}

# --- 5. git sensor: both implementations -------------------------------------------
$repo = Join-Path $temp 'demo-repo'
New-Item -ItemType Directory -Path $repo -Force | Out-Null
Push-Location $repo
try {
    & git init -q 2>$null
    'first' | Set-Content -LiteralPath (Join-Path $repo 'a.txt') -Encoding UTF8
    & git -c 'user.email=test@zeta.local' -c 'user.name=Zeta Test' add . 2>$null
    & git -c 'user.email=test@zeta.local' -c 'user.name=Zeta Test' commit -qm 'init' 2>$null
    'second' | Add-Content -LiteralPath (Join-Path $repo 'a.txt') -Encoding UTF8
    'new' | Set-Content -LiteralPath (Join-Path $repo 'b.txt') -Encoding UTF8
}
finally { Pop-Location }

$expectedBranch = (& git -C $repo rev-parse --abbrev-ref HEAD 2>$null | Select-Object -First 1)

Test-Case 'git sensor (rust) reports branch and dirty counts' {
    $core = & $module { Get-ZetaCorePath }
    if (-not $core) { throw 'zeta-core not built - run build.ps1 first (this test asserts the native path)' }
    $state = & $module { param($p) Get-ZetaSensorGit -Arguments @{ Path = $p } } $repo
    Assert-Equal $expectedBranch $state.Branch
    Assert-True ($state.Modified -ge 1) ('modified count: {0}' -f $state.Modified)
    Assert-True ($state.Untracked -ge 1) ('untracked count: {0}' -f $state.Untracked)
    Assert-True (-not $state.Clean) 'repo should be dirty'
}

Test-Case 'git sensor (powershell fallback) agrees with the native one' {
    $native = & $module { param($p) Get-ZetaSensorGit -Arguments @{ Path = $p } } $repo
    $env:ZETA_NO_CORE = '1'
    try {
        $fallback = & $module { param($p) Get-ZetaSensorGit -Arguments @{ Path = $p } } $repo
    }
    finally { Remove-Item Env:\ZETA_NO_CORE -ErrorAction SilentlyContinue }

    Assert-Equal $native.Branch $fallback.Branch 'branch mismatch'
    Assert-Equal $native.Modified $fallback.Modified 'modified mismatch'
    Assert-Equal $native.Untracked $fallback.Untracked 'untracked mismatch'
}

Test-Case 'git sensor is empty outside a repository' {
    $outside = Join-Path $temp 'not-a-repo'
    New-Item -ItemType Directory -Path $outside -Force | Out-Null
    $state = & $module { param($p) Get-ZetaSensorGit -Arguments @{ Path = $p } } $outside
    Assert-True (-not $state.Repo) 'detected a repo where there is none'
}

# --- 6. frecency -------------------------------------------------------------------
Test-Case 'frecency index ranks by recency and frequency' {
    [void](& $module { Initialize-ZetaPlugins })
    $deep = Join-Path $temp 'projects/zeta-core'
    New-Item -ItemType Directory -Path $deep -Force | Out-Null

    $core = & $module { Get-ZetaCorePath }
    if ($core) { & $core z add --path $deep | Out-Null }
    & $module { param($p) Add-ZetaZVisit -Path $p } $deep

    $ranked = & $module { Get-ZetaZRanked -Term 'zeta-core' -Limit 5 }
    Assert-True (@($ranked).Count -ge 1) 'no frecency results'
    Assert-Match 'zeta-core' (@($ranked)[0].Path)
}

Test-Case 'frecency ignores directories that no longer exist' {
    $ghost = Join-Path $temp 'ghost-dir'
    New-Item -ItemType Directory -Path $ghost -Force | Out-Null
    & $module { param($p) Add-ZetaZVisit -Path $p } $ghost
    Remove-Item -LiteralPath $ghost -Recurse -Force
    $ranked = @(& $module { Get-ZetaZRanked -Term 'ghost-dir' -Limit 5 })
    Assert-Equal 0 $ranked.Count 'deleted directory still ranked'
}

# --- 7. plugins --------------------------------------------------------------------
Test-Case 'plugin inventory is discoverable' {
    $plugins = @(Get-ZetaPlugin)
    Assert-True ($plugins.Count -ge 8) ("expected >= 8 plugins, found {0}" -f $plugins.Count)
    Assert-True (@($plugins | Where-Object { $_.Name -eq 'z' }).Count -eq 1) 'z plugin missing'
}

Test-Case 'enabling a plugin defines its commands' {
    $loaded = Enable-ZetaPlugin -Name 'clip' -Confirm:$false
    Assert-True $loaded 'clip plugin failed to load'
    Assert-True ($null -ne (Get-Command -Name 'copypath' -ErrorAction SilentlyContinue)) 'copypath not defined'
}

Test-Case 'plugin helpers land in module scope, not a discarded child scope' {
    & $module { Initialize-ZetaPlugins } | Out-Null
    $found = & $module { [bool](Get-Command -Name 'Get-ZetaZRanked' -ErrorAction SilentlyContinue) }
    Assert-True $found 'z helpers missing from module scope'
}

Test-Case 'completion defaults to classic Tab cycling' {
    $state = Get-ZetaCompletion
    Assert-Equal 'tab' $state.Mode
    Assert-True ($state.PSObject.Properties['PredictiveSupported']) 'no capability flag'
}

Test-Case 'menu mode binds Tab to the dropdown and Shift+Tab to cycling' {
    $result = Set-ZetaCompletion -Mode 'menu' -Confirm:$false
    Assert-Equal 'menu' $result.Mode
    $live = Get-ZetaCompletion
    Assert-Equal 'MenuComplete' $live.Tab ('Tab is {0}' -f $live.Tab)
    Assert-Equal 'Complete' $live.ShiftTab ('Shift+Tab is {0}' -f $live.ShiftTab)
}

Test-Case 'switching back restores classic Tab completion' {
    [void](Set-ZetaCompletion -Mode 'tab' -Confirm:$false)
    $live = Get-ZetaCompletion
    Assert-Equal 'Complete' $live.Tab
    Assert-Equal 'MenuComplete' $live.ShiftTab
}

Test-Case 'the choice persists to config.json' {
    [void](Set-ZetaCompletion -Mode 'menu' -Confirm:$false)
    $saved = Get-Content -LiteralPath (Join-Path $env:ZETA_ROOT 'config.json') -Raw | ConvertFrom-Json
    Assert-Equal 'menu' $saved.features.completion
    [void](Set-ZetaCompletion -Mode 'tab' -Confirm:$false)
}

Test-Case 'predictive mode refuses to lie about unsupported PSReadLine' {
    if (-not (& $module { Test-ZetaPredictiveSupport })) {
        $threw = $false
        try { Set-ZetaCompletion -Mode 'predictive' -Confirm:$false | Out-Null } catch { $threw = $true }
        Assert-True $threw 'expected a terminating error on PSReadLine 2.0'
        $live = Get-ZetaCompletion
        Assert-Equal 'tab' $live.Mode 'mode must not change when the request fails'
    }
}

Test-Case 'predictive mode is accepted where PSReadLine supports it' {
    if (& $module { Test-ZetaPredictiveSupport }) {
        $result = Set-ZetaCompletion -Mode 'predictive' -Confirm:$false -WarningAction SilentlyContinue
        Assert-Equal 'predictive' $result.Mode
        Assert-Equal 'MenuComplete' $result.Tab 'predictive must still give a dropdown on Tab'
        $state = Get-ZetaCompletion
        Assert-True ($state.PSObject.Properties['PredictionSource']) 'PredictionSource missing from state'
        [void](Set-ZetaCompletion -Mode 'tab' -Confirm:$false)
    }
}

Test-Case 'syntax highlighting accepts palette colours on this PSReadLine' {
    $theme = & $module { param($n) Import-ZetaTheme -Name $n } 'zeta'
    $applied = & $module { param($t) Set-ZetaSyntaxColors -Theme $t } $theme
    Assert-True $applied 'PSReadLine rejected the palette (hex must be used, not a 5.1-literal ANSI string)'
    $rejectedEmpty = & $module { Set-ZetaSyntaxColors -Theme $null }
    Assert-True (-not $rejectedEmpty) 'null theme should not report success'
}

Test-Case 'PSReadLine and PowerShell 7 get full theme roles and update on theme switch' {
    $previous = [string](& $module { (Get-ZetaConfig).theme })
    try {
        & $module { $script:ZetaConfigCache = $null; Set-ZetaTheme -Name 'tokyo-night' -Confirm:$false | Out-Null }
        $theme = & $module { Import-ZetaTheme -Name 'tokyo-night' }
        $surface = & $module { param($t) Get-ZetaThemeSurface -Theme $t } $theme
        $state = & $module { Get-ZetaEditorThemeState }
        Assert-Equal 'tokyo-night' $state.Theme 'theme switch did not re-apply PSReadLine colours'
        foreach ($token in @('Command', 'Parameter', 'String', 'Operator', 'Variable', 'Comment', 'Keyword', 'Number', 'Type', 'Member', 'Error', 'Selection', 'Default', 'Emphasis', 'ContinuationPrompt')) {
            Assert-True ($state.Colors.ContainsKey($token)) ("PSReadLine token {0} was not applied" -f $token)
        }
        Assert-Match '38;2;' ([string]$state.Colors['Selection']) 'Selection lost its foreground ANSI sequence'
        Assert-Match '48;2;' ([string]$state.Colors['Selection']) 'Selection lost its background ANSI sequence'
        $options = $null
        try {
            if (-not (Get-Module PSReadLine)) { Import-Module PSReadLine -ErrorAction Stop }
            $options = Get-PSReadLineOption -ErrorAction Stop
        }
        catch { }
        $hasList = ($null -ne $options -and [bool]($options.PSObject.Properties['ListPredictionColor']))
        if ($hasList) {
            foreach ($token in @('InlinePrediction', 'ListPrediction', 'ListPredictionSelected', 'ListPredictionTooltip')) {
                Assert-True ($state.Colors.ContainsKey($token)) ("completion token {0} was not applied" -f $token)
            }
            Assert-Match '48;2;' ([string]$state.Colors['ListPredictionSelected']) 'selected completion row lost its background ANSI sequence'
        }
        elseif ($state.Colors.ContainsKey('ListPrediction')) {
            Assert-True $false 'ListPrediction should be gated off on this PSReadLine'
        }
        if (& $module { Test-ZetaPowerShellStyleSupport }) {
            $mode = & $module { Get-ZetaAnsiMode }
            $expectedErr = & $module { param($hex, $m) ConvertTo-ZetaAnsi -Hex $hex -Mode $m } $surface.Formatting.Error $mode
            $expectedHeader = & $module { param($hex, $m) ConvertTo-ZetaAnsi -Hex $hex -Mode $m } $surface.Formatting.TableHeader $mode
            $expectedScript = & $module { param($hex, $m) ConvertTo-ZetaAnsi -Hex $hex -Mode $m } $surface.FileInfo.Extensions['.ps1'] $mode
            Assert-Equal $expectedErr $PSStyle.Formatting.Error 'PSStyle error colour was not themed'
            Assert-Equal $expectedHeader $PSStyle.Formatting.TableHeader 'PSStyle table header was not themed'
            Assert-Equal $expectedHeader $PSStyle.FileInfo.Directory 'PSStyle directory colour was not themed'
            Assert-Equal $expectedScript $PSStyle.FileInfo.Extension['.ps1'] 'PSStyle script extension colour was not themed'
        }
        $completion = Get-ZetaCompletion
        Assert-Equal 'tokyo-night' $completion.Theme 'completion state did not report the active theme'
        Assert-Equal $surface.Completion.ListPredictionSelected $completion.CompletionColors.ListPredictionSelected 'completion state lost its menu colours'

        $previousColor = $env:ZETA_COLOR
        try {
            $env:ZETA_COLOR = 'none'
            & $module { $script:ZetaHooksInstalled = $false; Enable-ZetaPromptHooks }
            $idleState = & $module { Get-ZetaEditorThemeState }
            Assert-Equal '' $idleState.Theme 'plain colour mode left stale editor theme state'
            Assert-Equal '' $idleState.StyleTheme 'plain colour mode left stale PSStyle state'
            Assert-Equal 0 @($idleState.Tokens).Count 'plain colour mode kept applied editor tokens'
        }
        finally {
            $env:ZETA_COLOR = $previousColor
            & $module { $script:ZetaHooksInstalled = $false; Enable-ZetaPromptHooks }
        }
        $syntaxBefore = [bool](& $module { (Get-ZetaConfig).features.syntaxHighlighting })
        try {
            & $module { [void](Get-ZetaConfig); $script:ZetaConfigCache.features.syntaxHighlighting = $false; $script:ZetaHooksInstalled = $false; Enable-ZetaPromptHooks }
            $disabledState = & $module { Get-ZetaEditorThemeState }
            Assert-Equal '' $disabledState.Theme 'disabled syntax highlighting left stale editor state'
            Assert-Equal '' $disabledState.StyleTheme 'disabled syntax highlighting left stale PSStyle state'
        }
        finally {
            & $module { param($value) $script:ZetaConfigCache.features.syntaxHighlighting = $value; $script:ZetaHooksInstalled = $false; Enable-ZetaPromptHooks } $syntaxBefore
        }
    }
    finally {
        if ($previous) { & $module { param($n) $script:ZetaConfigCache = $null; Set-ZetaTheme -Name $n -Confirm:$false | Out-Null } $previous }
    }
}

Test-Case 'shell inventory reports what is installed' {
    $shells = @(Get-ZetaShell)
    Assert-True ($shells.Count -ge 3) 'expected pwsh / powershell / bash entries'
    $bashEntry = @($shells | Where-Object { $_.Name -eq 'bash' })[0]
    Assert-True ($null -ne $bashEntry) 'no bash entry'
    if (Test-Path 'C:\Program Files\Git\bin\bash.exe') {
        Assert-True $bashEntry.Available 'Git Bash exists but was not discovered'
        Assert-Match 'Git\\bin\\bash\.exe$' $bashEntry.Path
    }
}

Test-Case 'generated bash rcfile is real bash syntax' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    $rc = & $module { param($t) New-ZetaBashRcFile -TokenPosix $t } '/c/temp/zeta-token.txt'
    try {
        Assert-True (Test-Path -LiteralPath $rc) 'rcfile not written'
        & $bash -n $rc
        Assert-Equal 0 $LASTEXITCODE 'bash -n rejected the generated rcfile'
    }
    finally { Remove-Item -LiteralPath (Split-Path -Parent $rc) -Recurse -Force -ErrorAction SilentlyContinue }
}

Test-Case 'bash handoff records the directory it ended in, and it converts back' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    $cwdFile = Join-Path $env:TEMP ('zeta-cwd-' + [guid]::NewGuid().ToString('N') + '.txt')
    $posixCwd = & $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $cwdFile
    $rc = & $module { param($t) New-ZetaBashRcFile -TokenPosix $t } $posixCwd
    try {
        $target = 'C:\Windows'
        $posixTarget = & $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $target
        $previousEap = $ErrorActionPreference
        try {
            # 5.1 turns a native command's stderr into a terminating error when EAP=Stop.
            $ErrorActionPreference = 'Continue'
            & $bash --rcfile $rc -i -c "cd '$posixTarget' && exit 0" 2>&1 | Out-Null
        }
        finally { $ErrorActionPreference = $previousEap }
        Assert-True (Test-Path -LiteralPath $cwdFile) 'bash did not write the cwd file on exit'
        $recorded = (Get-Content -LiteralPath $cwdFile -Raw).Trim()
        $back = & $module { param($p) ConvertFrom-ZetaPosixPath -Path $p } $recorded
        Assert-Equal $target $back 'posix -> windows conversion lost the directory'
    }
    finally {
        Remove-Item -LiteralPath $cwdFile -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath (Split-Path -Parent $rc) -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'windows terminal tab arguments target the same directory' {
    $arguments = & $module { Get-ZetaShellTabArguments -Name 'bash' -Path 'C:\Windows' }
    Assert-Equal 'new-tab' $arguments[2]
    Assert-Equal '-d' $arguments[3]
    Assert-Equal 'C:\Windows' $arguments[4]
    Assert-True ($arguments -contains 'Zeta Bash') 'tab title missing'
}

Test-Case 'missing Git Bash produces an actionable error' {
    $previous = $env:ZETA_BASH_PATH
    $env:ZETA_BASH_PATH = 'C:\definitely\not\bash.exe'
    try {
        $threw = $false
        $message = ''
        try { Enter-ZetaShell -Name 'bash' } catch { $threw = $true; $message = $_.Exception.Message }
        Assert-True $threw 'expected a terminating error'
        Assert-Match 'winget install' $message 'error does not tell the user how to fix it'
    }
    finally {
        if ($null -eq $previous) { Remove-Item Env:\ZETA_BASH_PATH -ErrorAction SilentlyContinue }
        else { $env:ZETA_BASH_PATH = $previous }
    }
}

Test-Case 'bash half of the theme is generated and valid' {
    $themeFile = & $module { Export-ZetaBashTheme -ThemeName 'tokyo-night' }
    Assert-True (Test-Path -LiteralPath $themeFile) 'theme.bash not written'
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    & $bash -n (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themeFile)
    Assert-Equal 0 $LASTEXITCODE 'bash rejected the generated theme file'
    $content = Get-Content -LiteralPath $themeFile -Raw
    Assert-Match "ZETA_THEME='tokyo-night'" $content
    Assert-Match 'ZETA_SEG_dir_BG=' $content
    Assert-Match "ZETA_PALETTE_ACCENT='#7aa2f7'" $content 'bash palette lost the accent colour'
    Assert-Match 'ZETA_ANSI_INFO=' $content 'bash palette lost info ANSI'
    Assert-Match 'ZETA_ANSI_MAGENTA=' $content 'bash palette lost magenta ANSI'
    Assert-Match "ZETA_THEME_COMP_PREFIX_SGR='38;2;" $content 'bash theme lost the completion prefix colour'
    Assert-Match "ZETA_THEME_COMP_ITEM_SGR='38;2;" $content 'bash theme lost the completion item colour'
    Assert-Match "ZETA_CONFIG_KEYS='.*features\.completion" $content 'bash theme lost the config key list'
    Assert-Match "ZETA_CONFIG_CHOICES='.*features\.completion=tab menu predictive" $content 'bash theme lost config value choices'
}

Test-Case 'bash Tab completion follows the theme and keeps user colours' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    $runtime = (Resolve-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Shell/zeta.bash')).Path
    $themesDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Themes'
    $pluginsDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Plugins'
    $themeA = & $module { Export-ZetaBashTheme -ThemeName 'tokyo-night' -Path (Join-Path $env:TEMP ('zeta-comp-a-' + [Guid]::NewGuid().ToString('N') + '.bash')) }
    $themeB = & $module { Export-ZetaBashTheme -ThemeName 'nord' -Path (Join-Path $env:TEMP ('zeta-comp-b-' + [Guid]::NewGuid().ToString('N') + '.bash')) }
    $previousColor = $env:ZETA_COLOR
    try {
        $env:ZETA_COLOR = 'none'
        $themeC = & $module { Export-ZetaBashTheme -ThemeName 'zeta' -Path (Join-Path $env:TEMP ('zeta-comp-c-' + [Guid]::NewGuid().ToString('N') + '.bash')) }
    }
    finally { $env:ZETA_COLOR = $previousColor }
    $userInputrc = Join-Path $env:TEMP ('zeta-inputrc-' + [Guid]::NewGuid().ToString('N'))
    Set-Content -LiteralPath $userInputrc -Value 'set colored-stats off' -Encoding ASCII
    $posix = { param($p) & $module { param($x) ConvertTo-ZetaPosixPath -Path $x } $p }
    $expectedInputrc = & $posix ($themeA + '.inputrc')
    $userInputrcPosix = & $posix $userInputrc
    $sgr = {
        param($themeName, $role)
        & $module {
            param($n, $r)
            $surface = Get-ZetaThemeSurface -Theme (Import-ZetaTheme -Name $n)
            $ansi = ConvertTo-ZetaAnsi -Hex ([string]$surface.Completion[$r]) -Mode 'truecolor'
            $ansi.Substring(2, $ansi.Length - 3)
        } $themeName $role
    }
    $tokyoPrefix = & $sgr 'tokyo-night' 'ListPredictionSelected'
    $tokyoItem = & $sgr 'tokyo-night' 'ListPrediction'
    $nordPrefix = & $sgr 'nord' 'ListPredictionSelected'
    $nordItem = & $sgr 'nord' 'ListPrediction'
    Assert-True ($tokyoPrefix -ne $nordPrefix -and $tokyoItem -ne $nordItem) 'test themes share the same completion SGR'

    $script = @'
export LC_ALL=C.UTF-8
export LANG=C.UTF-8
export ZETA_THEME_FILE='__THEME_A__'
export ZETA_THEMES_DIR='__THEMES__'
export ZETA_PLUGINS_DIR='__PLUGINS__'
export LS_COLORS='di=01;34:*.tar=01;31'
export INPUTRC='__USER_INPUTRC__'
. '__RUNTIME__'

printf 'inputrc=%s\n' "$INPUTRC"
printf 'inputrc-content=%s\n' "$(tr '\n' '|' < "$INPUTRC")"
printf 'complete=%s\n' "$(complete -p zeta 2>/dev/null)"
COMP_WORDS=(zeta ''); COMP_CWORD=1; __zeta_complete; printf 'root=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta theme set ''); COMP_CWORD=3; __zeta_complete; printf 'themes=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta config get ''); COMP_CWORD=3; __zeta_complete; printf 'keys=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta config set features.completion ''); COMP_CWORD=4; __zeta_complete; printf 'choices=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta config set features.banner ''); COMP_CWORD=4; __zeta_complete; printf 'bools=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta config set features.syntaxHighlighting ''); COMP_CWORD=4; __zeta_complete; printf 'camelBools=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta config set prompt.exitCode ''); COMP_CWORD=4; __zeta_complete; printf 'exitBools=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta config set features.syntaxhighlighting ''); COMP_CWORD=4; __zeta_complete; printf 'lowerBools=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta config get features.syntaxh); COMP_CWORD=3; __zeta_complete; printf 'partialKey=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta config set theme ''); COMP_CWORD=4; __zeta_complete; printf 'themevalue=%s\n' "${COMPREPLY[*]}"
COMP_WORDS=(zeta plugin add ''); COMP_CWORD=3; __zeta_complete; printf 'plugins=%s\n' "${COMPREPLY[*]}"
printf 'ls=%s\n' "$LS_COLORS"
printf 'managed=%s\n' "$__zeta_comp_managed"

LS_COLORS="di=01;34:*readline-colored-completion-prefix=01;31:*.readline-colored-completion-prefix=$ZETA_THEME_COMP_PREFIX_SGR"
__zeta_completion_colors
printf 'mixedPrefix=%s\n' "$LS_COLORS"

LS_COLORS="di=01;34:fi=01;31:fi=$ZETA_THEME_COMP_ITEM_SGR"
__zeta_completion_colors
printf 'mixedFi=%s\n' "$LS_COLORS"

LS_COLORS='di=01;34:fi=01;31:fi=02;32'
unset __zeta_comp_managed
__zeta_completion_colors
printf 'dupFi=%s\n' "$LS_COLORS"

LS_COLORS='di=01;34:*.readline-colored-completion-prefix=04;36:fi=05;37'
unset __zeta_comp_managed
__zeta_completion_colors
printf 'owned=%s\n' "$LS_COLORS"

LS_COLORS='di=01;34:no=02;32'
unset __zeta_comp_managed
__zeta_completion_colors
printf 'userNo=%s\n' "$LS_COLORS"

LS_COLORS='di=01;34'
unset __zeta_comp_managed
ZETA_COMP_PREFIX_COLOR='01;35'
ZETA_COMP_ITEM_COLOR='01;33'
__zeta_completion_colors
printf 'override=%s\n' "$LS_COLORS"
unset ZETA_COMP_PREFIX_COLOR ZETA_COMP_ITEM_COLOR

LS_COLORS='di=01;34'
unset __zeta_comp_managed
__zeta_completion_colors
ZETA_THEME_FILE='__THEME_B__'
__zeta_theme_stamp=0
__zeta_theme_check
printf 'switched=%s\n' "$LS_COLORS"
( ZETA_THEME_FILE='__THEME_A__'; __zeta_theme_stamp=0; __zeta_theme_check; printf 'nested=%s\n' "$LS_COLORS" )

ZETA_THEME_FILE='__THEME_C__'
__zeta_theme_stamp=0
__zeta_theme_check
printf 'plain=%s\n' "$LS_COLORS"
printf 'plain-inputrc=%s\n' "$(tr '\n' '|' < "$INPUTRC")"
'@
    $script = $script.Replace('__THEME_A__', (& $posix $themeA))
    $script = $script.Replace('__THEME_B__', (& $posix $themeB))
    $script = $script.Replace('__THEME_C__', (& $posix $themeC))
    $script = $script.Replace('__USER_INPUTRC__', $userInputrcPosix)
    $script = $script.Replace('__THEMES__', (& $posix $themesDir))
    $script = $script.Replace('__PLUGINS__', (& $posix $pluginsDir))
    $script = $script.Replace('__RUNTIME__', (& $posix $runtime))

    $probe = Join-Path $env:TEMP ('zeta-complete-' + [Guid]::NewGuid().ToString('N') + '.sh')
    [System.IO.File]::WriteAllText($probe, $script.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
    try {
        $lines = @(& $bash (& $posix $probe) 2>$null)
        $out = $lines -join "`n"
        Assert-Match ("(?m)^inputrc={0}$" -f [regex]::Escape($expectedInputrc)) $out 'generated inputrc was not selected'
        $inputrcLine = @($lines | Where-Object { $_ -like 'inputrc-content=*' })[0]
        Assert-Match '^inputrc-content=# zeta inputrc\|set colored-stats on\|set colored-completion-prefix on\|\$include ' $inputrcLine 'generated inputrc did not enable colours before including the user inputrc'
        Assert-Match ([regex]::Escape($userInputrcPosix)) $inputrcLine 'generated inputrc did not include the user inputrc'
        Assert-Match 'complete=complete -F __zeta_complete zeta' $out 'bash completion was not registered'
        Assert-Match '(?m)^root=.*\btheme\b' $out 'root commands were not completed'
        Assert-Match '(?m)^themes=.*\btokyo-night\b' $out 'theme names were not completed'
        Assert-Match '(?m)^keys=.*\bfeatures\.completion\b' $out 'config keys were not completed'
        Assert-Match '(?m)^choices=.*\bpredictive\b' $out 'config choices were not completed'
        Assert-Match '(?m)^bools=.*\btrue\b.*\bfalse\b' $out 'boolean values were not completed'
        Assert-Match '(?m)^camelBools=.*\btrue\b.*\bfalse\b' $out 'camelCase boolean values were not completed'
        Assert-Match '(?m)^exitBools=.*\btrue\b.*\bfalse\b' $out 'prompt.exitCode values were not completed'
        Assert-Match '(?m)^lowerBools=.*\btrue\b.*\bfalse\b' $out 'lowercase boolean key values were not completed'
        Assert-Match '(?m)^partialKey=.*\bfeatures\.syntaxHighlighting\b' $out 'lowercase partial camelCase key was not completed'
        Assert-Match '(?m)^themevalue=.*\btokyo-night\b' $out 'config set theme did not complete themes'
        Assert-Match '(?m)^plugins=.*\bgit\b' $out 'plugin names were not completed'
        Assert-True ($out.IndexOf([char]27) -lt 0) 'completion candidates contained ANSI escapes'
        $lsLine = @($lines | Where-Object { $_ -like 'ls=*' })[0]
        Assert-True ($null -ne $lsLine) 'LS_COLORS was not reported'
        Assert-Match ([regex]::Escape('di=01;34')) $lsLine 'user LS_COLORS entry was lost'
        Assert-Match ([regex]::Escape('*.tar=01;31')) $lsLine 'user LS_COLORS extension was lost'
        Assert-Match ([regex]::Escape("*readline-colored-completion-prefix=$tokyoPrefix")) $lsLine 'theme completion prefix colour missing'
        Assert-Match ([regex]::Escape("fi=$tokyoItem")) $lsLine 'theme completion item colour missing'
        $managedLine = @($lines | Where-Object { $_ -like 'managed=*' })[0]
        Assert-Match ([regex]::Escape("*readline-colored-completion-prefix=$tokyoPrefix")) $managedLine 'managed LS_COLORS entries were not recorded'
        Assert-Match ([regex]::Escape("fi=$tokyoItem")) $managedLine 'managed fi entry was not recorded'
        $mixedPrefixLine = @($lines | Where-Object { $_ -like 'mixedPrefix=*' })[0]
        Assert-Match ([regex]::Escape('*readline-colored-completion-prefix=01;31')) $mixedPrefixLine 'user prefix spelling was overwritten'
        Assert-True ($mixedPrefixLine -notmatch [regex]::Escape("*.readline-colored-completion-prefix=$tokyoPrefix")) 'Zeta kept its other prefix spelling over the user prefix'
        $mixedFiLine = @($lines | Where-Object { $_ -like 'mixedFi=*' })[0]
        Assert-Match ([regex]::Escape('fi=01;31')) $mixedFiLine 'user fi before Zeta fi was overwritten'
        Assert-True ($mixedFiLine -notmatch [regex]::Escape("fi=$tokyoItem")) 'Zeta kept its fi over the user fi'
        Assert-Match ([regex]::Escape("*readline-colored-completion-prefix=$tokyoPrefix")) $mixedFiLine 'theme prefix colour missing with user fi'
        $dupFiLine = @($lines | Where-Object { $_ -like 'dupFi=*' })[0]
        Assert-Match ([regex]::Escape('fi=01;31')) $dupFiLine 'first duplicate user fi was lost'
        Assert-Match ([regex]::Escape('fi=02;32')) $dupFiLine 'second duplicate user fi was lost'
        Assert-True ($dupFiLine -notmatch [regex]::Escape("fi=$tokyoItem")) 'Zeta added fi over duplicate user fi'
        $ownedLine = @($lines | Where-Object { $_ -like 'owned=*' })[0]
        Assert-Match ([regex]::Escape('04;36')) $ownedLine 'user-owned completion prefix colour was overwritten'
        Assert-Match ([regex]::Escape('fi=05;37')) $ownedLine 'user-owned item colour was overwritten'
        Assert-True ($ownedLine -notmatch [regex]::Escape($tokyoPrefix)) 'theme prefix colour replaced the user-owned prefix colour'
        Assert-True ($ownedLine -notmatch [regex]::Escape($tokyoItem)) 'theme item colour replaced the user-owned item colour'
        $noLine = @($lines | Where-Object { $_ -like 'userNo=*' })[0]
        Assert-Match ([regex]::Escape('no=02;32')) $noLine 'user no colour was lost'
        Assert-True ($noLine -notmatch 'fi=') 'Zeta added fi over the user no colour'
        Assert-True ($noLine -notmatch [regex]::Escape($tokyoItem)) 'theme item colour replaced the user no colour'
        Assert-Match ([regex]::Escape("*readline-colored-completion-prefix=$tokyoPrefix")) $noLine 'theme prefix colour missing with user no colour'
        $overrideLine = @($lines | Where-Object { $_ -like 'override=*' })[0]
        Assert-Match ([regex]::Escape('01;35')) $overrideLine 'ZETA_COMP_PREFIX_COLOR was not used'
        Assert-Match ([regex]::Escape('fi=01;33')) $overrideLine 'ZETA_COMP_ITEM_COLOR was not used'
        Assert-True ($overrideLine -notmatch [regex]::Escape($tokyoPrefix)) 'theme prefix colour replaced ZETA_COMP_PREFIX_COLOR'
        Assert-True ($overrideLine -notmatch [regex]::Escape($tokyoItem)) 'theme item colour replaced ZETA_COMP_ITEM_COLOR'
        $switchedLine = @($lines | Where-Object { $_ -like 'switched=*' })[0]
        Assert-Match ([regex]::Escape("*readline-colored-completion-prefix=$nordPrefix")) $switchedLine 'theme switch did not update the completion prefix colour'
        Assert-Match ([regex]::Escape("fi=$nordItem")) $switchedLine 'theme switch did not update the completion item colour'
        Assert-True ($switchedLine -notmatch [regex]::Escape($tokyoPrefix)) 'old prefix colour stayed after a theme switch'
        Assert-True ($switchedLine -notmatch [regex]::Escape($tokyoItem)) 'old item colour stayed after a theme switch'
        Assert-Match ([regex]::Escape('di=01;34')) $switchedLine 'theme switch lost the user LS_COLORS entry'
        $nestedLine = @($lines | Where-Object { $_ -like 'nested=*' })[0]
        Assert-Match ([regex]::Escape("*readline-colored-completion-prefix=$tokyoPrefix")) $nestedLine 'nested shell did not replace inherited Zeta prefix entries'
        Assert-Match ([regex]::Escape("fi=$tokyoItem")) $nestedLine 'nested shell did not replace inherited Zeta fi entry'
        Assert-True ($nestedLine -notmatch [regex]::Escape($nordPrefix)) 'nested shell kept the old theme prefix colour'
        Assert-True ($nestedLine -notmatch [regex]::Escape($nordItem)) 'nested shell kept the old theme item colour'
        $plainLine = @($lines | Where-Object { $_ -like 'plain=*' })[0]
        Assert-Equal 'plain=di=01;34' $plainLine 'plain colour mode kept completion colours'
        $plainInputrc = @($lines | Where-Object { $_ -like 'plain-inputrc=*' })[0]
        Assert-True ($plainInputrc -notmatch 'set colored-stats on') 'plain colour mode kept readline colour options on'
        Assert-Match ([regex]::Escape($userInputrcPosix)) $plainInputrc 'plain colour mode dropped the user inputrc include'
    }
    finally {
        Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $themeA -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $themeB -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $themeC -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath ($themeA + '.inputrc') -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath ($themeB + '.inputrc') -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath ($themeC + '.inputrc') -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $userInputrc -Force -ErrorAction SilentlyContinue
        & $module { Export-ZetaBashTheme -ThemeName 'zeta' | Out-Null }
    }
}

Test-Case 'bash and PowerShell render the same prompt text' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    # Run both shells in the same nested home-relative folder so path truncation
    # is compared without depending on the CI user or workspace layout. The admin
    # context is forced off in both shells so the test does not depend on the CI token.
    $parityRoot = Join-Path $HOME ('.zeta-parity-' + [Guid]::NewGuid().ToString('N'))
    $parityDir = Join-Path $parityRoot 'alpha/beta'
    New-Item -ItemType Directory -Path $parityDir -Force | Out-Null
    try {
        $result = Invoke-ZetaParityPrompt -WorkingDirectory $parityDir
        Assert-Equal $result.ComparablePowerShell $result.ComparableBash 'bash and PowerShell prompts diverged'
    }
    finally {
        Remove-Item -LiteralPath $parityRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'every shipped theme matches in bash and PowerShell layout and colour' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $themes = @(Get-ZetaThemeList | Sort-Object Name)
    Assert-True ($themes.Count -ge 6) ("expected >= 6 themes, found {0}" -f $themes.Count)
    $conflict = & $module { Get-ZetaGlyph 'conflict' }
    $branchGlyph = & $module { Get-ZetaGlyph 'branch' }
    $expectations = Get-ZetaParitySegmentExpectations

    $parityRoot = Join-Path $HOME ('.zeta-theme-parity-' + [Guid]::NewGuid().ToString('N'))
    $extraRoot = $null
    try {
        $repos = @{}
        foreach ($kind in @('dirty', 'clean')) {
            $repos[$kind] = New-ZetaParityGitFixture -Root $parityRoot -Kind $kind
        }

        $segmentEnv = Get-ZetaParityEnvironment -Root $parityRoot
        & $module { Clear-ZetaCache }
        $states = @(
            @{ Kind = 'dirty'; Elevated = $true; UserName = 'zeta-admin'; Failed = $true; Width = 180; Wide = $true },
            @{ Kind = 'clean'; Elevated = $false; UserName = ''; Failed = $false; Width = 60; Wide = $false }
        )

        foreach ($theme in $themes) {
            $name = $theme.Name
            $themeDef = & $module { param($n) Import-ZetaTheme -Name $n } $name
            $segments = @()
            foreach ($entry in @($themeDef.prompt.left) + @($themeDef.prompt.right)) {
                if ($entry -and $entry.segment) { $segments += [string]$entry.segment }
            }
            $paletteAnsi = & $module {
                param($t)
                $found = @()
                foreach ($hex in $t.palette.Values) {
                    $found += ConvertTo-ZetaAnsi -Hex $hex -Mode 'truecolor'
                    $found += ConvertTo-ZetaAnsi -Hex $hex -Background -Mode 'truecolor'
                }
                $found
            } $themeDef

            foreach ($state in $states) {
                $repo = $repos[$state.Kind]
                $result = Invoke-ZetaParityPrompt -ThemeName $name -Width ([int]$state.Width) -WorkingDirectory $repo.Dir -Elevated ([bool]$state.Elevated) -UserName ([string]$state.UserName) -ClearSsh -Failed:([bool]$state.Failed) -Environment $segmentEnv
                $rawPs = $result.ComparableColorPowerShell
                $rawBash = $result.ComparableColorBash
                Assert-Equal $rawPs $rawBash ("bash and PowerShell layout/colour diverged for theme '{0}' ({1} state)" -f $name, $state.Kind)
                Assert-True ($rawPs.IndexOf([char]27) -ge 0) ("theme '{0}' rendered without ANSI colour" -f $name)
                Assert-True ($result.PlainPowerShell.Contains("$branchGlyph $($repo.Branch)")) ("theme '{0}' ({1} state) lost the git segment" -f $name, $state.Kind)
                if ($state.Failed) {
                    Assert-True ($result.PlainPowerShell.Contains('zeta-admin')) ("theme '{0}' lost the admin context" -f $name)
                    Assert-True ($result.PlainPowerShell.Contains("$conflict 1")) ("theme '{0}' lost the failed status" -f $name)
                }
                if ($state.Wide) {
                    if ($segments -contains 'langs') {
                        Assert-True ($result.PlainPowerShell.Contains($expectations.Langs)) ("theme '{0}' lost the langs segment" -f $name)
                        Assert-True ($result.PlainBash.Contains($expectations.Langs)) ("bash theme '{0}' lost the langs segment" -f $name)
                    }
                    if ($segments -contains 'kube') {
                        Assert-True ($result.PlainPowerShell.Contains($expectations.Kube)) ("theme '{0}' lost the kube segment" -f $name)
                        Assert-True ($result.PlainBash.Contains($expectations.Kube)) ("bash theme '{0}' lost the kube segment" -f $name)
                    }
                    if ($segments -contains 'aws') {
                        Assert-True ($result.PlainPowerShell.Contains($expectations.Aws)) ("theme '{0}' lost the aws segment" -f $name)
                        Assert-True ($result.PlainBash.Contains($expectations.Aws)) ("bash theme '{0}' lost the aws segment" -f $name)
                    }
                    if ($segments -contains 'battery') {
                        Assert-True ($result.PlainPowerShell.Contains($expectations.Battery)) ("theme '{0}' lost the battery segment" -f $name)
                        Assert-True ($result.PlainBash.Contains($expectations.Battery)) ("bash theme '{0}' lost the battery segment" -f $name)
                    }
                }

                $usesPalette = $false
                foreach ($ansi in @($paletteAnsi)) {
                    if ($rawPs.Contains([string]$ansi)) { $usesPalette = $true; break }
                }
                Assert-True $usesPalette ("theme '{0}' did not use its own palette colours" -f $name)
            }
        }

        # Extra language markers exercise the dotnet and go paths as well.
        $extraRoot = Join-Path $HOME ('.zeta-lang-parity-' + [Guid]::NewGuid().ToString('N'))
        $extraDir = Join-Path $extraRoot 'alpha/beta'
        New-Item -ItemType Directory -Path $extraDir -Force | Out-Null
        Write-ZetaParityFile (Join-Path $extraRoot 'App.csproj') '<Project />'
        Write-ZetaParityFile (Join-Path $extraRoot 'global.json') '{"sdk":{"version":"8.0.100"}}'
        Write-ZetaParityFile (Join-Path $extraRoot 'go.mod') "module example.com/zeta`n`ngo 1.22.3`n"
        $extra = Invoke-ZetaParityPrompt -ThemeName 'nova' -Width 180 -WorkingDirectory $extraDir -Elevated $true -UserName 'zeta-admin' -ClearSsh -Failed -Environment $segmentEnv
        Assert-Equal $extra.ComparableColorPowerShell $extra.ComparableColorBash 'bash and PowerShell dotnet/go language segments diverged'
        Assert-True ($extra.PlainPowerShell.Contains($expectations.ExtraLangs)) ("PowerShell lost the dotnet/go language text: {0}" -f $extra.PlainPowerShell)
        Assert-True ($extra.PlainBash.Contains($expectations.ExtraLangs)) ("bash lost the dotnet/go language text: {0}" -f $extra.PlainBash)
    }
    finally {
        & $module { Clear-ZetaCache }
        Remove-Item -LiteralPath $parityRoot -Recurse -Force -ErrorAction SilentlyContinue
        if ($extraRoot) { Remove-Item -LiteralPath $extraRoot -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

Test-Case 'every shipped theme matches in bash and PowerShell with block styles' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $themes = @(Get-ZetaThemeList | Where-Object { $_.Source -eq 'builtin' } | Sort-Object Name)
    Assert-True ($themes.Count -ge 8) ("expected >= 8 shipped themes, found {0}" -f $themes.Count)
    $conflict = & $module { Get-ZetaGlyph 'conflict' }
    $branchGlyph = & $module { Get-ZetaGlyph 'branch' }
    $expectations = Get-ZetaParitySegmentExpectations

    $parityRoot = Join-Path $HOME ('.zeta-block-parity-' + [Guid]::NewGuid().ToString('N'))
    $themeDir = Join-Path $env:ZETA_ROOT 'themes'
    New-Item -ItemType Directory -Path $themeDir -Force | Out-Null
    try {
        $repos = @{}
        foreach ($kind in @('dirty', 'clean')) {
            $repos[$kind] = New-ZetaParityGitFixture -Root $parityRoot -Kind $kind
        }
        $segmentEnv = Get-ZetaParityEnvironment -Root $parityRoot
        & $module { Clear-ZetaCache }
        $states = @(
            @{ Kind = 'dirty'; Elevated = $true; UserName = 'zeta-admin'; Failed = $true; Width = 180; Wide = $true },
            @{ Kind = 'clean'; Elevated = $false; UserName = ''; Failed = $false; Width = 60; Wide = $false }
        )

        foreach ($theme in $themes) {
            $name = $theme.Name
            $variantName = 'parity-block-' + $name
            $variantPath = Join-Path $themeDir ($variantName + '.json')
            try {
                [void](New-ZetaParityBlockTheme -SourcePath $theme.Path -Name $variantName -DestinationPath $variantPath)
                $variantDef = & $module { param($n) Import-ZetaTheme -Name $n } $variantName
                $segments = @()
                foreach ($entry in @($variantDef.prompt.left) + @($variantDef.prompt.right)) {
                    if ($entry -and $entry.segment) { $segments += [string]$entry.segment }
                }
                $clock = @($variantDef.prompt.right | Where-Object { $_.segment -eq 'clock' })[0]
                Assert-True ($null -ne $clock) ("theme '{0}' has no clock segment to check block padding" -f $name)
                $clockBgHex = & $module { param($t, $value) Resolve-ZetaColor -Value $value -Theme $t } $variantDef $clock.bg

                foreach ($mode in @('truecolor', '256', '16')) {
                    $clockBgAnsi = & $module { param($hex, $m) ConvertTo-ZetaAnsi -Hex $hex -Background -Mode $m } $clockBgHex $mode
                    $paletteAnsi = & $module {
                        param($t, $m)
                        $found = @()
                        foreach ($hex in $t.palette.Values) {
                            $found += ConvertTo-ZetaAnsi -Hex $hex -Mode $m
                            $found += ConvertTo-ZetaAnsi -Hex $hex -Background -Mode $m
                        }
                        $found
                    } $variantDef $mode

                    foreach ($state in $states) {
                        $repo = $repos[$state.Kind]
                        $result = Invoke-ZetaParityPrompt -ThemeName $variantName -ColorMode $mode -Width ([int]$state.Width) -WorkingDirectory $repo.Dir -Elevated ([bool]$state.Elevated) -UserName ([string]$state.UserName) -ClearSsh -Failed:([bool]$state.Failed) -Environment $segmentEnv
                        $rawPs = $result.ComparableColorPowerShell
                        $rawBash = $result.ComparableColorBash
                        Assert-Equal $rawPs $rawBash ("bash and PowerShell block layout/colour diverged for theme '{0}' ({1} state, {2} mode)" -f $name, $state.Kind, $mode)
                        Assert-True ($rawPs.IndexOf([char]27) -ge 0) ("block theme '{0}' rendered without ANSI colour ({1} mode)" -f $name, $mode)
                        if ($mode -eq '256') {
                            Assert-Match '\[(?:38|48);5;\d+m' $rawPs ("PowerShell block theme '{0}' did not quantise to 256 colours" -f $name)
                            Assert-True ($rawPs -notmatch '\[(?:38|48);2;') ("PowerShell block theme '{0}' kept truecolor in 256 mode" -f $name)
                            Assert-True ($rawBash -notmatch '\[(?:38|48);2;') ("bash block theme '{0}' kept truecolor in 256 mode" -f $name)
                        }
                        elseif ($mode -eq '16') {
                            Assert-True ($rawPs -notmatch '\[(?:38|48);(?:2|5);') ("PowerShell block theme '{0}' kept extended colour in 16 mode" -f $name)
                            Assert-True ($rawBash -notmatch '\[(?:38|48);(?:2|5);') ("bash block theme '{0}' kept extended colour in 16 mode" -f $name)
                        }
                        Assert-True ($rawPs.Contains($clockBgAnsi)) ("PowerShell block theme '{0}' did not render the clock as a block ({1} mode)" -f $name, $mode)
                        Assert-True ($rawBash.Contains($clockBgAnsi)) ("bash block theme '{0}' did not render the clock as a block ({1} mode)" -f $name, $mode)
                        Assert-True ($result.PlainPowerShell.Contains("$branchGlyph $($repo.Branch)")) ("block theme '{0}' ({1} state) lost the git segment" -f $name, $state.Kind)
                        if ($state.Failed) {
                            Assert-True ($result.PlainPowerShell.Contains('zeta-admin')) ("block theme '{0}' lost the admin context" -f $name)
                            Assert-True ($result.PlainPowerShell.Contains("$conflict 1")) ("block theme '{0}' lost the failed status" -f $name)
                        }
                        if ($state.Wide) {
                            if ($segments -contains 'langs') {
                                Assert-True ($result.PlainPowerShell.Contains($expectations.Langs)) ("block theme '{0}' lost the langs segment" -f $name)
                                Assert-True ($result.PlainBash.Contains($expectations.Langs)) ("bash block theme '{0}' lost the langs segment" -f $name)
                            }
                            if ($segments -contains 'kube') {
                                Assert-True ($result.PlainPowerShell.Contains($expectations.Kube)) ("block theme '{0}' lost the kube segment" -f $name)
                                Assert-True ($result.PlainBash.Contains($expectations.Kube)) ("bash block theme '{0}' lost the kube segment" -f $name)
                            }
                            if ($segments -contains 'aws') {
                                Assert-True ($result.PlainPowerShell.Contains($expectations.Aws)) ("block theme '{0}' lost the aws segment" -f $name)
                                Assert-True ($result.PlainBash.Contains($expectations.Aws)) ("bash block theme '{0}' lost the aws segment" -f $name)
                            }
                            if ($segments -contains 'battery') {
                                Assert-True ($result.PlainPowerShell.Contains($expectations.Battery)) ("block theme '{0}' lost the battery segment" -f $name)
                                Assert-True ($result.PlainBash.Contains($expectations.Battery)) ("bash block theme '{0}' lost the battery segment" -f $name)
                            }
                        }

                        $usesPalette = $false
                        foreach ($ansi in @($paletteAnsi)) {
                            if ($rawPs.Contains([string]$ansi)) { $usesPalette = $true; break }
                        }
                        Assert-True $usesPalette ("block theme '{0}' did not use its own palette colours ({1} mode)" -f $name, $mode)
                    }
                }

                # Plain colour mode still keeps block padding and the same right-side spacing.
                $dirtyRepo = $repos['dirty']
                $noneResult = Invoke-ZetaParityPrompt -ThemeName $variantName -ColorMode 'none' -Width 100 -WorkingDirectory $dirtyRepo.Dir -Elevated $true -UserName 'zeta-admin' -ClearSsh -Failed -Environment $segmentEnv
                $nonePs = $noneResult.ComparableColorPowerShell
                $noneBash = $noneResult.ComparableColorBash
                Assert-Equal $nonePs $noneBash ("bash and PowerShell block layout diverged for theme '{0}' (none colour mode)" -f $name)
                Assert-True ($nonePs.IndexOf([char]27) -lt 0) ("block theme '{0}' emitted ANSI with colour disabled" -f $name)
                $noneLine = @($nonePs -split "`n")[0]
                Assert-Equal 100 $noneLine.Length ("block theme '{0}' plain first line has {1} cells, expected 100" -f $name, $noneLine.Length)
            }
            finally {
                Remove-Item -LiteralPath $variantPath -Force -ErrorAction SilentlyContinue
                & $module { param($n) [void]$script:ZetaThemeCache.Remove($n) } $variantName
            }
        }
    }
    finally {
        & $module { Clear-ZetaCache }
        Remove-Item -LiteralPath $parityRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'bash and PowerShell match in the Windows temp folder' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    # Git Bash inherits a temp working directory as /tmp/...; compare the two
    # prompts there so the Windows temp path gets the same home shortcut and tail.
    $tempBase = [System.IO.Path]::GetTempPath()
    $tempBaseFull = [System.IO.Path]::GetFullPath($tempBase).TrimEnd('\', '/')
    $tempRoot = Join-Path $tempBaseFull ('zeta-temp-parity-' + [Guid]::NewGuid().ToString('N'))
    $tempDir = Join-Path $tempRoot 'alpha/beta'
    New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

    # A direct segment check proves the home shortcut even when CI TEMP is outside HOME.
    $directBody = @'
__zeta_tmp_root_posix='/c/Users/zeta/AppData/Local/Temp'
HOME='/c/Users/zeta'
ZETA_GLYPH_FOLDER='F'
PWD='/tmp'
__zeta_seg_dir
printf '%s\n' "$REPLY"
PWD='/tmp/alpha/beta'
__zeta_seg_dir
printf '%s\n' "$REPLY"
'@
    $homeFull = [System.IO.Path]::GetFullPath($HOME).TrimEnd('\', '/')
    try {
        $directLines = @(Invoke-ZetaBashProbe -ThemeName 'zeta' -Body $directBody)
        Assert-Equal 'F ~/Local/Temp' ([string]$directLines[0]) 'bash temp root did not use the home shortcut'
        Assert-Equal 'F ~/alpha/beta' ([string]$directLines[1]) 'bash nested temp path did not use the home shortcut'

        foreach ($target in @($tempBaseFull, $tempRoot, $tempDir)) {
            $result = Invoke-ZetaParityPrompt -WorkingDirectory $target -ClearSsh
            $bashPwd = $result.BashPwd
            $posixTarget = & $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $target
            $okPwd = ($bashPwd -eq '/tmp' -or $bashPwd.StartsWith('/tmp/') -or $bashPwd -eq $posixTarget -or $bashPwd.StartsWith($posixTarget.TrimEnd('/') + '/'))
            Assert-True $okPwd ("bash probe did not run in the temp folder: {0}" -f $bashPwd)
            $plainPs = $result.PlainPowerShell
            $plainBash = $result.PlainBash
            Assert-Equal $result.ComparablePowerShell $result.ComparableBash ("bash and PowerShell prompts diverged in the Windows temp folder at {0}" -f $target)

            $targetFull = [System.IO.Path]::GetFullPath($target).TrimEnd('\', '/')
            $underHome = $targetFull.StartsWith($homeFull + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)
            if ($underHome) {
                Assert-True ($plainPs.Contains('~/')) ("PowerShell temp path was not home-relative: {0}" -f $plainPs)
                Assert-True ($plainBash.Contains('~/')) ("bash temp path was not home-relative: {0}" -f $plainBash)
            }
            Assert-True (-not $plainBash.Contains('/tmp')) ("bash prompt still shows /tmp: {0}" -f $plainBash)
        }
    }
    finally {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'bash and PowerShell show the same elevated admin context' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $parityRoot = Join-Path $HOME ('.zeta-admin-' + [Guid]::NewGuid().ToString('N'))
    $parityDir = Join-Path $parityRoot 'alpha/beta'
    New-Item -ItemType Directory -Path $parityDir -Force | Out-Null
    try {
        $result = Invoke-ZetaParityPrompt -WorkingDirectory $parityDir -Elevated $true -UserName 'zeta-admin' -ClearSsh
        Assert-Equal $result.ComparablePowerShell $result.ComparableBash 'bash and PowerShell admin context diverged'
        $lock = & $module { Get-ZetaGlyph 'lock' }
        Assert-True ($result.PlainPowerShell.Contains("$lock zeta-admin")) ("admin context missing lock/user: {0}" -f $result.PlainPowerShell)
        Assert-True (-not $result.PlainPowerShell.Contains('zeta-admin@')) 'admin context must not use the SSH form'
    }
    finally {
        Remove-Item -LiteralPath $parityRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'bash and PowerShell match on a non-home path with admin context' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $homeFull = [System.IO.Path]::GetFullPath($HOME).TrimEnd('\', '/')
    $nonHomeRoot = $null
    try {
        # Pick a writable root outside $HOME so the test covers non-home truncation
        # without depending on the CI user or workspace layout.
        $candidates = @()
        if ($env:PUBLIC) { $candidates += $env:PUBLIC }
        $candidates += [System.IO.Path]::GetTempPath()
        foreach ($candidate in $candidates) {
            if (-not $candidate) { continue }
            $full = [System.IO.Path]::GetFullPath($candidate).TrimEnd('\', '/')
            if ($full -eq $homeFull) { continue }
            if ($full.StartsWith($homeFull + [System.IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { continue }
            try {
                $probeRoot = Join-Path $full ('zeta-nonhome-' + [Guid]::NewGuid().ToString('N'))
                New-Item -ItemType Directory -Path $probeRoot -Force -ErrorAction Stop | Out-Null
                $nonHomeRoot = $probeRoot
                break
            }
            catch { }
        }
        Assert-True ($null -ne $nonHomeRoot) 'could not create a writable non-home test directory'
        $nonHomeName = Split-Path -Leaf $nonHomeRoot
        $parityDir = Join-Path $nonHomeRoot 'alpha/beta'
        New-Item -ItemType Directory -Path $parityDir -Force | Out-Null

        $result = Invoke-ZetaParityPrompt -WorkingDirectory $parityDir -Elevated $true -UserName 'zeta-admin' -ClearSsh
        $plainPs = $result.PlainPowerShell
        $plainBash = $result.PlainBash
        Assert-Equal $result.ComparablePowerShell $result.ComparableBash 'bash and PowerShell diverged on a non-home path'
        $lock = & $module { Get-ZetaGlyph 'lock' }
        Assert-True ($plainPs.Contains("$lock zeta-admin")) ("admin context missing lock/user: {0}" -f $plainPs)
        Assert-True (-not $plainPs.Contains('zeta-admin@')) 'admin context must not use the SSH form'
        $expectedPath = "$nonHomeName/alpha/beta"
        Assert-True ($plainPs.Contains($expectedPath)) ("non-home path not shown as expected ({0}): {1}" -f $expectedPath, $plainPs)
        Assert-True (-not $plainPs.Contains('~')) 'non-home path must not use the home shortcut'

        # A sibling whose name starts with the home folder name is not home.
        $sibling = & $module { param($p) Get-ZetaDisplayPath -Path $p -MaxSegments 3 -Shorten } ($HOME + '2/foo')
        Assert-True (-not $sibling.StartsWith('~')) ("home-prefix sibling was treated as home: {0}" -f $sibling)
        $underHome = & $module { param($p) Get-ZetaDisplayPath -Path $p -MaxSegments 3 -Shorten } (Join-Path $HOME 'alpha/beta')
        Assert-True ($underHome.StartsWith('~/')) ("home path lost its shortcut: {0}" -f $underHome)
    }
    finally {
        if ($nonHomeRoot) { Remove-Item -LiteralPath $nonHomeRoot -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

Test-Case 'bash elevation probe agrees with PowerShell' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $themeFile = & $module { Export-ZetaBashTheme -ThemeName 'zeta' }
    $runtime = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Shell/zeta.bash'
    $script = @'
unset ZETA_ELEVATED
export ZETA_THEME_FILE='__THEME__'
. '__RUNTIME__'
printf '%s' "$__zeta_elevated"
'@
    $script = $script.Replace('__THEME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themeFile))
    $script = $script.Replace('__RUNTIME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $runtime))

    $probe = Join-Path $env:TEMP ('zeta-elevated-' + [Guid]::NewGuid().ToString('N') + '.sh')
    [System.IO.File]::WriteAllText($probe, $script.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
    try {
        $bashOut = (& $bash (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $probe) 2>$null) -join ''
        $psElevated = & $module { Test-ZetaElevated -Refresh }
        Assert-Equal ([string][int]$psElevated) $bashOut 'bash elevation probe disagrees with PowerShell'
    }
    finally { Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue }
}

Test-Case 'bash renders the nova gradient pill like PowerShell' {
    $result = Invoke-ZetaParityPrompt -ThemeName 'nova' -Elevated $false -ClearSsh
    if (-not $result) { return }
    Assert-Match '48;2;' $result.PowerShell 'PowerShell nova prompt has no gradient backgrounds'
    Assert-Match '48;2;' $result.Bash 'bash nova prompt has no gradient backgrounds'
    Assert-Equal $result.ComparablePowerShell $result.ComparableBash 'nova visible prompt diverged between shells'
    # Exact channels can differ by 1 at a .NET double vs exact-rational rounding boundary, so
    # compare gradient shape/count and every non-gradient colour byte, not the interpolated RGB.
    $psGradientCount = [regex]::Matches($result.ComparableColorPowerShell, '48;2;\d+;\d+;\d+m').Count
    $bashGradientCount = [regex]::Matches($result.ComparableColorBash, '48;2;\d+;\d+;\d+m').Count
    Assert-Equal $psGradientCount $bashGradientCount 'gradient pill lengths diverged between shells'
    $psNorm = $result.ComparableColorPowerShell -replace '48;2;\d+;\d+;\d+m', '48;2;G'
    $bashNorm = $result.ComparableColorBash -replace '48;2;\d+;\d+;\d+m', '48;2;G'
    Assert-Equal $psNorm $bashNorm 'nova non-gradient colour output diverged between shells'
    & $module { Export-ZetaBashTheme -ThemeName 'zeta' | Out-Null }
}

Test-Case 'custom theme without context fg keeps the PowerShell admin tone' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $themeDir = Join-Path $env:ZETA_ROOT 'themes'
    New-Item -ItemType Directory -Path $themeDir -Force | Out-Null
    $themeName = 'no-context-fg'
    $customThemePath = Join-Path $themeDir "$themeName.json"
    $themeJson = @{
        name = $themeName
        palette = @{
            bg = '#000000'; surface = '#111111'; surface2 = '#222222'
            text = '#ffffff'; muted = '#888888'; accent = '#00ffff'
            ok = '#00ff00'; warn = '#ffcc00'; err = '#ff0000'; info = '#00aaff'
        }
        glyphs = @{}
        prompt = @{
            left = @(
                @{ segment = 'context'; style = 'plain' },
                @{ segment = 'dir'; style = 'plain' }
            )
            right = @()
        }
    } | ConvertTo-Json -Depth 6
    Set-Content -LiteralPath $customThemePath -Value $themeJson -Encoding UTF8
    try {
        $result = Invoke-ZetaParityPrompt -ThemeName $themeName -Elevated $true -UserName 'zeta-admin' -ClearSsh
        Assert-Equal $result.ComparablePowerShell $result.ComparableBash 'custom theme admin context diverged'
        $errAnsi = & $module { param($n) $t = Import-ZetaTheme -Name $n; $c = Get-ZetaToneColor -Theme $t -Tone 'err'; ConvertTo-ZetaAnsi -Hex $c -Mode 'truecolor' } $themeName
        Assert-True ($result.PowerShell.Contains($errAnsi)) 'PowerShell did not use the err tone for elevated context'
        Assert-True ($result.Bash.Contains($errAnsi)) 'bash did not use the err tone for elevated context'
    }
    finally {
        Remove-Item -LiteralPath $customThemePath -Force -ErrorAction SilentlyContinue
        Set-ZetaTheme -Name 'zeta' -Confirm:$false | Out-Null
        & $module { Export-ZetaBashTheme -ThemeName 'zeta' | Out-Null }
    }
}

Test-Case 'zeta shell bash environment carries the current elevation state' {
    $expected = '0'
    if (& $module { Test-ZetaElevated -Refresh }) { $expected = '1' }
    $session = & $module { Get-ZetaBashEnvironment -Elevation }
    Assert-Equal $expected $session['ZETA_ELEVATED'] 'session environment has the wrong elevation state'
    $profileEnv = & $module { Get-ZetaBashEnvironment }
    Assert-True (-not $profileEnv.ContainsKey('ZETA_ELEVATED')) 'profile environment must not bake the elevation state'

    $rc = & $module {
        param($envt)
        New-ZetaBashRcFile -TokenPosix '/c/temp/zeta-elevated-token.txt' -Environment $envt -RuntimePosix $envt['ZETA_RUNTIME']
    } $session
    try {
        $content = Get-Content -LiteralPath $rc -Raw
        Assert-Match ("export ZETA_ELEVATED='{0}'" -f $expected) $content
    }
    finally { Remove-Item -LiteralPath (Split-Path -Parent $rc) -Recurse -Force -ErrorAction SilentlyContinue }
}

Test-Case 'bash elevation detection handles admin group and net session fallback' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $themeFile = & $module { Export-ZetaBashTheme -ThemeName 'zeta' }
    $runtime = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Shell/zeta.bash'
    $script = @'
export ZETA_THEME_FILE='__THEME__'
. '__RUNTIME__'
fake=$(mktemp -d)
printf '#!/usr/bin/env bash\necho 544\n' > "$fake/id"
printf '#!/usr/bin/env bash\nexit 1\n' > "$fake/net"
chmod +x "$fake/id" "$fake/net"
PATH="$fake:$PATH"
unset ZETA_ELEVATED
__zeta_detect_elevated; printf 'group=%s ' "$?"
printf '#!/usr/bin/env bash\necho 197609\n' > "$fake/id"
printf '#!/usr/bin/env bash\nexit 0\n' > "$fake/net"
__zeta_detect_elevated; printf 'net=%s ' "$?"
printf '#!/usr/bin/env bash\nexit 1\n' > "$fake/net"
__zeta_detect_elevated; printf 'none=%s\n' "$?"
rm -rf "$fake"
'@
    $script = $script.Replace('__THEME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themeFile))
    $script = $script.Replace('__RUNTIME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $runtime))

    $probe = Join-Path $env:TEMP ('zeta-elevated-detect-' + [Guid]::NewGuid().ToString('N') + '.sh')
    [System.IO.File]::WriteAllText($probe, $script.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
    try {
        $out = (& $bash (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $probe) 2>$null) -join "`n"
        Assert-Match 'group=0 net=0 none=1' $out 'elevation detection branch produced the wrong result'
    }
    finally { Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue }
}

Test-Case 'bash SSH context uses the arrow and user@host form' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $arrow = & $module { Get-ZetaGlyph 'arrow' }
    $pattern = [regex]::Escape($arrow) + ' zeta-ssh@[^ ]+'

    $sshRoot = Join-Path $HOME ('.zeta-ssh-' + [Guid]::NewGuid().ToString('N'))
    $sshDir = Join-Path $sshRoot 'alpha/beta'
    New-Item -ItemType Directory -Path $sshDir -Force | Out-Null
    try {
        foreach ($auth in @(
            @{ Connection = '10.0.0.2 50000 10.0.0.1 22'; Client = $null },
            @{ Connection = $null; Client = '10.0.0.2 50000 10.0.0.1 22' }
        )) {
            $result = Invoke-ZetaParityPrompt -WorkingDirectory $sshDir -Elevated $false -UserName 'zeta-ssh' -Environment @{
                SSH_CONNECTION = $auth.Connection
                SSH_CLIENT     = $auth.Client
            }
            Assert-Equal $result.ComparablePowerShell $result.ComparableBash 'bash and PowerShell SSH context diverged'
            Assert-Match $pattern $result.ComparablePowerShell 'PowerShell SSH context missing arrow or user@host'
            Assert-Match $pattern $result.ComparableBash 'bash SSH context missing arrow or user@host'
        }
    }
    finally {
        Remove-Item -LiteralPath $sshRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'zeta exists inside bash and lists themes' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    $runtime = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Shell/zeta.bash'
    $themeFile = & $module { Export-ZetaBashTheme -ThemeName 'zeta' }
    $themesDir = Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Themes'

    $script = @'
export ZETA_THEME_FILE='__THEME__'
export ZETA_THEMES_DIR='__THEMES__'
export ZETA_WIDTH=80
. '__RUNTIME__'
type -t zeta
type -t __zeta_precmd
zeta theme list
'@
    $script = $script.Replace('__THEME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themeFile))
    $script = $script.Replace('__THEMES__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themesDir))
    $script = $script.Replace('__RUNTIME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $runtime))

    $probe = Join-Path $env:TEMP ('zeta-bashcmd-' + [Guid]::NewGuid().ToString('N') + '.sh')
    [System.IO.File]::WriteAllText($probe, $script.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
    try {
        $lines = @(& $bash (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $probe) 2>$null)
        Assert-Equal 'function' $lines[0] 'zeta is not a bash function'
        Assert-Equal 'function' $lines[1] 'prompt hook missing'
        $listed = @($lines | Where-Object { $_ -match '^  [a-z]' })
        Assert-True ($listed.Count -ge 6) ('themes listed in bash: {0}' -f $listed.Count)
    }
    finally { Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue }
}

Test-Case 'theme change republishes the bash view' {
    [void](Set-ZetaTheme -Name 'nord' -Confirm:$false)
    try {
        $themeFile = $env:ZETA_BASH_THEME_FILE
        Assert-True $themeFile 'test did not redirect the bash theme path'
        $content = Get-Content -LiteralPath $themeFile -Raw
        Assert-Match "ZETA_THEME='nord'" $content 'bash view still shows the old theme'
    }
    finally { [void](Set-ZetaTheme -Name 'zeta' -Confirm:$false) }
}

Test-Case 'generated rcfile boots the bash runtime with the theme' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }

    $rc = & $module {
        $themeFile = Export-ZetaBashTheme -ThemeName 'gruvbox-dark'
        $runtime = Join-Path $script:ModuleRoot 'Shell/zeta.bash'
        $envt = @{
            ZETA_VERSION    = $script:ZetaVersion
            ZETA_THEME_FILE = (ConvertTo-ZetaPosixPath -Path $themeFile)
            ZETA_RUNTIME    = (ConvertTo-ZetaPosixPath -Path $runtime)
            ZETA_THEMES_DIR = (ConvertTo-ZetaPosixPath -Path (Join-Path $script:ModuleRoot 'Themes'))
        }
        New-ZetaBashRcFile -TokenPosix '/c/temp/zeta-rc-token.txt' -Environment $envt -RuntimePosix $envt['ZETA_RUNTIME']
    }

    $probe = Join-Path $env:TEMP ('zeta-rc-' + [Guid]::NewGuid().ToString('N') + '.sh')
    $probeContent = @'
printf '%s|%s' "$ZETA_THEME" "$(type -t zeta)"
'@
    [System.IO.File]::WriteAllText($probe, $probeContent.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
    try {
        $previousEap = $ErrorActionPreference
        try {
            # 5.1 turns bash's job-control chatter into a terminating error when EAP=Stop.
            $ErrorActionPreference = 'Continue'
            $line = (& $bash --rcfile (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $rc) -i (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $probe) 2>$null) -join ''
        }
        finally { $ErrorActionPreference = $previousEap }
        Assert-Match '^gruvbox-dark\|function' $line
    }
    finally {
        Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
        # Put the bash view back on the active theme, otherwise the next prompt would disagree.
        & $module { Export-ZetaBashTheme | Out-Null }
    }
}

Test-Case 'bash profile hook is idempotent and keeps user lines' {
    $temp = Join-Path $env:TEMP ('bashrc-' + [Guid]::NewGuid().ToString('N') + '.sh')
    Set-Content -LiteralPath $temp -Value "# user line`nalias ll='ls -l'" -Encoding ASCII
    try {
        & $module { param($p) Install-ZetaBashProfile -Path $p | Out-Null } $temp
        $first = Get-Content -LiteralPath $temp -Raw
        & $module { param($p) Install-ZetaBashProfile -Path $p | Out-Null } $temp
        $second = Get-Content -LiteralPath $temp -Raw

        Assert-Equal $first $second 're-install rewrote the file'
        Assert-Match "alias ll='ls -l'" $second 'user lines were lost'
        Assert-Equal 1 ([regex]::Matches($second, [regex]::Escape('# >>> zeta initialize >>>')).Count) 'duplicate blocks'

        $bash = & $module { Get-ZetaBashPath }
        if ($bash) {
            & $bash -n (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $temp)
            Assert-Equal 0 $LASTEXITCODE 'bash -n rejected the hooked .bashrc'
        }
    }
    finally { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue }
}

Test-Case 'split view opens the other shell in the same directory' {
    $arguments = & $module { Get-ZetaShellSplitArguments -Name 'bash' -Path 'C:\Windows' }
    Assert-Equal 'split-pane' $arguments[2]
    Assert-Equal '-V' $arguments[3]
    Assert-Equal '-d' $arguments[4]
    Assert-Equal 'C:\Windows' $arguments[5]
    Assert-True ($arguments -contains 'Zeta Bash') 'pane title missing'

    $horizontal = & $module { Get-ZetaShellSplitArguments -Name 'pwsh' -Path 'C:\Windows' -Horizontal }
    Assert-Equal '-H' $horizontal[3]
}

Test-Case 'shell handoff diagnostic is green on this machine' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    $checks = @(Test-ZetaShellHandoff)
    Assert-True ($checks.Count -ge 5) 'too few links checked'
    $failed = @($checks | Where-Object { $_.Status -eq 'fail' })
    Assert-Equal 0 $failed.Count (($failed | ForEach-Object { "$($_.Check): $($_.Detail)" }) -join '; ')
}

Test-Case 'studio serves, saves and republishes the theme' {
    $studio = $null
    try {
        $studio = Start-ZetaThemeStudio -NoBrowser
        Assert-True ($null -ne $studio) 'studio did not start'

        $state = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/state?token={1}" -f $studio.Port, $studio.Token) -TimeoutSec 5
        Assert-True (@($state.themes).Count -ge 6) 'theme list missing'

        $themeApi = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/theme?name=nova&token={1}" -f $studio.Port, $studio.Token) -TimeoutSec 5
        Assert-Equal '#8b5cf6' ([string]$themeApi.surfaces.Completion.ListPrediction) 'studio theme API lost completion surfaces'
        Assert-Equal '#ff3b6b' ([string]$themeApi.surfaces.Formatting.Error) 'studio theme API lost formatting surfaces'
        Assert-Equal '#00e5ff' ([string]$themeApi.surfaces.Terminal.tabColor) 'studio theme API lost terminal surfaces'

        $previewBody = @{ name = 'nova'; palette = @{ accent = '#ff2e97' } } | ConvertTo-Json -Depth 5
        $preview = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/preview?token={1}" -f $studio.Port, $studio.Token) -Method Post -ContentType 'application/json' -Body $previewBody -TimeoutSec 5
        Assert-Equal '#ff2e97' ([string]$preview.surfaces.Editor.Command) 'live studio preview did not use the posted accent'
        Assert-Equal '#ff2e97' ([string]$preview.surfaces.Completion.ListPredictionSelected) 'live studio preview did not use the posted accent for completion'

        $payload = @{ name = 'studio-test'; palette = @{ accent = '#ff2e97'; bg = '#101018' } } | ConvertTo-Json -Depth 5
        $saved = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/save?token={1}" -f $studio.Port, $studio.Token) -Method Post -ContentType 'application/json' -Body $payload -TimeoutSec 5
        Assert-True $saved.ok 'save rejected'
        Assert-True (Test-Path -LiteralPath $saved.path) 'theme file not written'

        $bashTheme = Get-Content -LiteralPath $env:ZETA_BASH_THEME_FILE -Raw
        Assert-Match "ZETA_THEME='studio-test'" $bashTheme 'bash view was not recompiled'

        $themesDir = Join-Path $env:ZETA_ROOT 'themes'
        New-Item -ItemType Directory -Path $themesDir -Force | Out-Null
        $metaPath = Join-Path $themesDir 'studio-meta.json'
        $metaSeed = @{
            name = 'studio-meta'
            meta = @{ variant = 'light'; blurb = 'Keep this blurb'; author = 'Tester' }
            palette = @{ bg = '#101010'; surface = '#202020'; surface2 = '#303030'; text = '#f0f0f0'; muted = '#808080'; accent = '#00ff00'; ok = '#00cc00'; warn = '#ffcc00'; err = '#ff0000'; info = '#00ccff'; magenta = '#cc00ff'; cyan = '#00ffff' }
            prompt = @{ left = @(@{ segment = 'dir'; style = 'plain'; fg = 'accent' }); right = @() }
        } | ConvertTo-Json -Depth 8
        Set-Content -LiteralPath $metaPath -Value $metaSeed -Encoding UTF8
        & $module { if ($script:ZetaThemeCache.ContainsKey('studio-meta')) { [void]$script:ZetaThemeCache.Remove('studio-meta') } }
        $metaBody = @{ name = 'studio-meta'; palette = @{ accent = '#112233' } } | ConvertTo-Json -Depth 5
        $metaSaved = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/save?token={1}" -f $studio.Port, $studio.Token) -Method Post -ContentType 'application/json' -Body $metaBody -TimeoutSec 5
        $metaAfter = Get-Content -LiteralPath $metaSaved.path -Raw | ConvertFrom-Json
        Assert-Equal 'Keep this blurb' ([string]$metaAfter.meta.blurb) 'studio save lost the theme blurb'
        Assert-Equal 'light' ([string]$metaAfter.meta.variant) 'studio save lost the theme variant'
        Assert-Equal 'Tester' ([string]$metaAfter.meta.author) 'studio save lost the theme author'

        $activateBody = @{ name = 'studio-test' } | ConvertTo-Json
        $null = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/activate?token={1}" -f $studio.Port, $studio.Token) -Method Post -ContentType 'application/json' -Body $activateBody -TimeoutSec 5
        Assert-Equal 'studio-test' (& $module { (Get-ZetaConfig -Refresh).theme }) 'activate did not persist'
    }
    finally {
        Stop-ZetaThemeStudio
        [void](Set-ZetaTheme -Name 'zeta' -Confirm:$false)
        $themesDir = Join-Path $env:ZETA_ROOT 'themes'
        Remove-Item -LiteralPath (Join-Path $themesDir 'studio-test.json') -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath (Join-Path $themesDir 'studio-meta.json') -Force -ErrorAction SilentlyContinue
        & $module { if ($script:ZetaThemeCache.ContainsKey('studio-meta')) { [void]$script:ZetaThemeCache.Remove('studio-meta') } }
    }
}

Test-Case 'bash accepts pwsh as a way back to PowerShell' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    $themeFile = & $module { Export-ZetaBashTheme -ThemeName 'zeta' }
    $runtime = (Resolve-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Shell/zeta.bash')).Path

    $script = @'
export ZETA_THEME_FILE='__THEME__'
export ZETA_WIDTH=100
. '__RUNTIME__'
zeta shell pwsh
echo "STILL_IN_BASH"
'@
    $script = $script.Replace('__THEME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themeFile))
    $script = $script.Replace('__RUNTIME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $runtime))

    $probe = Join-Path $env:TEMP ('zeta-pwsh-' + [Guid]::NewGuid().ToString('N') + '.sh')
    [System.IO.File]::WriteAllText($probe, $script.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
    try {
        $previousEap = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            $out = (& $bash (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $probe) 2>$null) -join "`n"
        }
        finally { $ErrorActionPreference = $previousEap }
        Assert-True ($out -notmatch 'STILL_IN_BASH') 'zeta shell pwsh fell through instead of leaving bash'
        Assert-Match 'leaving bash' $out
    }
    finally { Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue }
}

Test-Case 'bash prompt inspector reports a sane PS1' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    $themeFile = & $module { Export-ZetaBashTheme -ThemeName 'zeta' }
    $runtime = (Resolve-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Shell/zeta.bash')).Path

    $script = @'
export ZETA_THEME_FILE='__THEME__'
export ZETA_WIDTH=100
export COLUMNS=100
. '__RUNTIME__'
__zeta_build_prompt
zeta shell inspect
'@
    $script = $script.Replace('__THEME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themeFile))
    $script = $script.Replace('__RUNTIME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $runtime))

    $probe = Join-Path $env:TEMP ('zeta-inspect-' + [Guid]::NewGuid().ToString('N') + '.sh')
    [System.IO.File]::WriteAllText($probe, $script.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
    try {
        $previousEap = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            $out = (& $bash (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $probe) 2>$null) -join "`n"
        }
        finally { $ErrorActionPreference = $previousEap }

        Assert-Match 'lines     : 1' $out 'PS1 should contain exactly one newline'
        # Balanced markers are what stop readline from mangling the redraw.
        $markers = [regex]::Match($out, 'markers   : (\d+) open / (\d+) close')
        Assert-True $markers.Success 'inspector did not report markers'
        Assert-Equal $markers.Groups[1].Value $markers.Groups[2].Value 'unbalanced \[ \] markers'
    }
    finally { Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue }
}

Test-Case 'bash z jumps using the shared frecency index' {
    $bash = & $module { Get-ZetaBashPath }
    if (-not $bash) { return }
    $core = & $module { Get-ZetaCorePath }
    if (-not $core) { return }

    $leaf = 'zeta-z-' + [Guid]::NewGuid().ToString('N').Substring(0, 8)
    $target = Join-Path $env:TEMP $leaf
    New-Item -ItemType Directory -Path $target -Force | Out-Null
    & $core z add --path $target | Out-Null

    $runtime = (Resolve-Path (Join-Path (Split-Path -Parent $PSScriptRoot) 'src/Shell/zeta.bash')).Path
    $themeFile = & $module { Export-ZetaBashTheme -ThemeName 'zeta' }
    $script = @'
export ZETA_CORE='__CORE__'
export ZETA_THEME_FILE='__THEME__'
export ZETA_WIDTH=80
. '__RUNTIME__'
cd /c
z __LEAF__
pwd
'@
    $script = $script.Replace('__CORE__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $core))
    $script = $script.Replace('__THEME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $themeFile))
    $script = $script.Replace('__RUNTIME__', (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $runtime))
    $script = $script.Replace('__LEAF__', $leaf)

    $probe = Join-Path $env:TEMP ('zeta-z-' + [Guid]::NewGuid().ToString('N') + '.sh')
    [System.IO.File]::WriteAllText($probe, $script.Replace("`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
    try {
        $previousEap = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            $out = (& $bash (& $module { param($p) ConvertTo-ZetaPosixPath -Path $p } $probe) 2>$null) -join "`n"
        }
        finally { $ErrorActionPreference = $previousEap }
        Assert-Match $leaf $out 'bash z did not land in the recorded directory'
    }
    finally {
        Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Test-Case 'split refuses to pretend outside Windows Terminal' {
    $arguments = Open-ZetaShellSplit -Name 'bash' -WhatIf
    Assert-Equal 'split-pane' $arguments[2]

    if (-not $env:WT_SESSION) {
        $threw = $false
        $message = ''
        try { Open-ZetaShellSplit -Name 'bash' -Confirm:$false | Out-Null }
        catch { $threw = $true; $message = $_.Exception.Message }
        Assert-True $threw 'split silently did nothing outside Windows Terminal'
        Assert-Match 'Windows Terminal' $message 'error does not say what to do'
    }
}

Test-Case 'studio supports save-as, info and delete' {
    $studio = $null
    try {
        $studio = Start-ZetaThemeStudio -NoBrowser -Theme 'nord'
        Assert-Match 'theme=nord' $studio.Url 'theme edit did not preselect the theme'

        $payload = @{ name = 'studio-as'; palette = @{ accent = '#00ff00' } } | ConvertTo-Json -Depth 5
        $saved = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/save?token={1}" -f $studio.Port, $studio.Token) -Method Post -ContentType 'application/json' -Body $payload -TimeoutSec 5
        Assert-True $saved.ok 'save-as rejected'

        $info = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/info?name=studio-as&token={1}" -f $studio.Port, $studio.Token) -TimeoutSec 5
        Assert-Equal 'user' $info.source
        $builtin = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/info?name=zeta&token={1}" -f $studio.Port, $studio.Token) -TimeoutSec 5
        Assert-Equal 'builtin' $builtin.source

        $blocked = $false
        try {
            $body = @{ name = 'zeta' } | ConvertTo-Json
            $null = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/delete?token={1}" -f $studio.Port, $studio.Token) -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 5
        }
        catch { $blocked = $true }
        Assert-True $blocked 'a built-in theme was deletable'

        $body = @{ name = 'studio-as' } | ConvertTo-Json
        $null = Invoke-RestMethod -Uri ("http://127.0.0.1:{0}/api/delete?token={1}" -f $studio.Port, $studio.Token) -Method Post -ContentType 'application/json' -Body $body -TimeoutSec 5
        Assert-True (-not (Test-Path -LiteralPath $saved.path)) 'user theme file survived delete'
    }
    finally { Stop-ZetaThemeStudio }
}

Test-Case 'zeta theme next and prev cycle through the theme list' {
    $names = @(Get-ZetaThemeList | ForEach-Object { $_.Name })
    $start = [Array]::IndexOf($names, 'zeta')
    Assert-True ($start -ge 0) 'zeta theme missing'
    $expectedNext = $names[($start + 1) % $names.Count]
    $expectedPrev = $names[($start - 1 + $names.Count) % $names.Count]
    try {
        & $module { Set-ZetaTheme -Name 'zeta' -Persist -Confirm:$false | Out-Null }
        zeta theme next
        Assert-Equal $expectedNext (& $module { (Get-ZetaConfig -Refresh).theme }) 'next did not advance'
        zeta theme prev
        Assert-Equal 'zeta' (& $module { (Get-ZetaConfig -Refresh).theme }) 'prev did not return to zeta'
        zeta theme prev
        Assert-Equal $expectedPrev (& $module { (Get-ZetaConfig -Refresh).theme }) 'prev did not wrap'
    }
    finally {
        & $module { $script:ZetaConfigCache = $null; Set-ZetaTheme -Name 'zeta' -Persist -Confirm:$false | Out-Null }
    }
}

Test-Case 'zeta config get and set read and persist values' {
    $before = zeta config get prompt.width
    Assert-Equal 0 ([int]$before) 'unexpected default prompt.width'
    try {
        zeta config set prompt.width 108
        & $module { $script:ZetaConfigCache = $null }
        Assert-Equal 108 ([int](& $module { (Get-ZetaConfig -Refresh).prompt.width })) 'config set was not applied'
        $saved = Get-Content -LiteralPath (Join-Path $env:ZETA_ROOT 'config.json') -Raw | ConvertFrom-Json
        Assert-Equal 108 ([int]$saved.prompt.width) 'config set did not persist'
    }
    finally {
        zeta config set prompt.width 0
        & $module { $script:ZetaConfigCache = $null }
    }
}

Test-Case 'segment catalog documents every segment id' {
    $catalog = @(& $module { Get-ZetaSegmentCatalog })
    $ids = @(& $module { Get-ZetaSegmentIds })
    Assert-Equal 20 $ids.Count 'segment count changed'
    foreach ($id in $ids) {
        $entry = @($catalog | Where-Object { $_.Id -eq $id })
        Assert-True ($entry.Count -eq 1) ("segment {0} missing from catalog" -f $id)
        Assert-True ($entry[0].Description.Length -gt 3) ("segment {0} has no description" -f $id)
    }
}

Test-Case 'zeta arguments complete commands, themes and shells' {
    $commands = @((TabExpansion2 'zeta ' 5).CompletionMatches | ForEach-Object { $_.CompletionText })
    Assert-True ($commands -contains 'nova') 'nova command was not completed'
    Assert-True ($commands -contains 'dash') 'dash command was not completed'
    $sub = @((TabExpansion2 'zeta theme ' 11).CompletionMatches | ForEach-Object { $_.CompletionText })
    Assert-True ($sub -contains 'set') 'theme subcommands were not completed'
    Assert-True ($sub -contains 'preview') 'theme preview subcommand was not completed'
    $dash = @((TabExpansion2 'zeta dash ' 10).CompletionMatches | ForEach-Object { $_.CompletionText })
    Assert-True ($dash -contains 'watch') 'dash actions were not completed'
    $themes = @((TabExpansion2 'zeta theme set ' 15).CompletionMatches | ForEach-Object { $_.CompletionText })
    Assert-True ($themes -contains 'tokyo-night') 'theme names were not completed'
    $shells = @((TabExpansion2 'zeta shell ' 11).CompletionMatches | ForEach-Object { $_.CompletionText })
    Assert-True ($shells -contains 'bash') 'shell names were not completed'
}

Test-Case 'zeta completion adds theme descriptions, active markers and config values' {
    $active = [string](Get-ZetaTheme).Name
    $matches = @((TabExpansion2 'zeta theme set ' 15).CompletionMatches)
    $tokyo = @($matches | Where-Object { $_.CompletionText -eq 'tokyo-night' })[0]
    Assert-True ($null -ne $tokyo) 'tokyo-night not completed'
    Assert-Match 'Tokyo' ([string]$tokyo.ToolTip) 'theme tooltip missing its description'
    $activeMatch = @($matches | Where-Object { $_.CompletionText -eq $active })[0]
    Assert-True ($null -ne $activeMatch) 'active theme was not completed'
    Assert-Match 'active' ([string]$activeMatch.ListItemText) 'active theme was not marked in the menu'
    Assert-Match 'active' ([string]$activeMatch.ToolTip) 'active theme tooltip did not say active'
    $root = @((TabExpansion2 'zeta ' 5).CompletionMatches)
    $nova = @($root | Where-Object { $_.CompletionText -eq 'nova' })[0]
    Assert-True ($null -ne $nova) 'nova command not completed'
    Assert-Equal 'Command' ([string]$nova.ResultType) 'root commands should use Command result type'
    Assert-Match 'NOVA' ([string]$nova.ToolTip) 'root command tooltip missing'
    $direct = @((TabExpansion2 'Set-ZetaTheme -Name ' 20).CompletionMatches)
    Assert-True (@($direct | Where-Object { $_.CompletionText -eq 'nord' }).Count -eq 1) 'Set-ZetaTheme -Name did not complete themes'
    $directTokyo = @($direct | Where-Object { $_.CompletionText -eq 'tokyo-night' })[0]
    Assert-Match 'Tokyo' ([string]$directTokyo.ToolTip) 'parameter completer lost theme descriptions'
    $getDirect = @((TabExpansion2 'Get-ZetaTheme -Name ' 20).CompletionMatches)
    Assert-True (@($getDirect | Where-Object { $_.CompletionText -eq 'nova' }).Count -eq 1) 'Get-ZetaTheme -Name did not complete themes'
    $keys = @((TabExpansion2 'zeta config get ' 16).CompletionMatches)
    $keyMatch = @($keys | Where-Object { $_.CompletionText -eq 'features.completion' })[0]
    Assert-True ($null -ne $keyMatch) 'config keys were not completed'
    Assert-Equal 'ParameterName' ([string]$keyMatch.ResultType) 'config keys should use ParameterName result type'
    $values = @((TabExpansion2 'zeta config set features.completion ' 36).CompletionMatches | ForEach-Object { $_.CompletionText })
    Assert-True ($values -contains 'predictive') 'config set did not complete completion modes'
    $boolValues = @((TabExpansion2 'zeta config set features.banner ' 32).CompletionMatches | ForEach-Object { $_.CompletionText })
    Assert-True ($boolValues -contains 'false' -and $boolValues -contains 'true') 'config set did not complete booleans'
}

Test-Case 'config catalog drives completion descriptions and picks up new keys' {
    $catalog = @(& $module { Get-ZetaConfigCatalog })
    Assert-True ($catalog.Count -ge 25) ('expected >= 25 config keys, found {0}' -f $catalog.Count)
    $defaultKeys = & $module {
        $found = New-Object System.Collections.ArrayList
        $walk = $null
        $walk = {
            param($node, $prefix)
            foreach ($k in @($node.Keys)) {
                $v = $node[$k]
                $p = [string]$k
                if ($prefix) { $p = '{0}.{1}' -f $prefix, $k }
                if ($v -is [hashtable]) { & $walk $v $p } else { [void]$found.Add($p) }
            }
        }
        & $walk $script:ZetaDefaults ''
        @($found | Sort-Object)
    }
    Assert-Equal ($defaultKeys -join ',') (@($catalog | ForEach-Object { $_.Key }) -join ',') 'config catalog keys drifted from defaults'
    $metaKeys = & $module { @($script:ZetaConfigKeyMeta.Keys) }
    $staleMeta = @($metaKeys | Where-Object { $defaultKeys -notcontains $_ })
    Assert-Equal 0 $staleMeta.Count ('config metadata has keys not in defaults: {0}' -f ($staleMeta -join ', '))
    $width = @($catalog | Where-Object { $_.Key -eq 'prompt.width' })[0]
    Assert-True ($null -ne $width) 'prompt.width missing from the config catalog'
    $keys = @((TabExpansion2 'zeta config get ' 16).CompletionMatches)
    $match = @($keys | Where-Object { $_.CompletionText -eq 'prompt.width' })[0]
    Assert-True ($null -ne $match) 'prompt.width was not completed'
    Assert-Equal $width.Description ([string]$match.ToolTip) 'completion description drifted from the config catalog'
    $choiceMatch = @($keys | Where-Object { $_.CompletionText -eq 'features.completion' })[0]
    Assert-True ($null -ne $choiceMatch) 'features.completion was not completed'
    Assert-Equal 'tab | menu | predictive' ([string]$choiceMatch.ToolTip) 'config key description drifted'

    try {
        & $module { $script:ZetaDefaults.features['freshKey'] = $true }
        $fresh = @((TabExpansion2 'zeta config get ' 16).CompletionMatches | Where-Object { $_.CompletionText -eq 'features.freshKey' })
        Assert-Equal 1 $fresh.Count 'a new default key did not appear in completion'
        Assert-Equal 'configuration key' ([string]$fresh[0].ToolTip) 'a new key lost its fallback description'
        $freshValues = @((TabExpansion2 'zeta config set features.freshKey ' 34).CompletionMatches | ForEach-Object { $_.CompletionText })
        Assert-True ($freshValues -contains 'true' -and $freshValues -contains 'false') 'a new boolean key did not complete true/false'
        $themeFile = & $module { Export-ZetaBashTheme -ThemeName 'zeta' }
        $bashTheme = Get-Content -LiteralPath $themeFile -Raw
        Assert-Match 'features\.freshKey' $bashTheme 'a new key did not reach the Bash completion data'
        Assert-Match "ZETA_CONFIG_BOOLEANS='.*features\.freshKey" $bashTheme 'a new boolean key did not reach the Bash boolean list'
    }
    finally {
        & $module { $script:ZetaDefaults.features.Remove('freshKey') }
        & $module { Export-ZetaBashTheme -ThemeName 'zeta' | Out-Null }
    }
}

Test-Case 'theme completion helper feeds every theme completer identically' {
    $helper = @(Get-ZetaThemeCompletion)
    Assert-True ($helper.Count -ge 7) 'theme completion helper returned too few themes'
    $zetaMatches = @((TabExpansion2 'zeta theme set ' 15).CompletionMatches)
    $paramMatches = @((TabExpansion2 'Set-ZetaTheme -Name ' 20).CompletionMatches)
    $configMatches = @((TabExpansion2 'zeta config set theme ' 22).CompletionMatches)
    foreach ($name in @('tokyo-night', 'nova')) {
        $a = @($zetaMatches | Where-Object { $_.CompletionText -eq $name })[0]
        $b = @($paramMatches | Where-Object { $_.CompletionText -eq $name })[0]
        $c = @($configMatches | Where-Object { $_.CompletionText -eq $name })[0]
        Assert-True ($null -ne $a -and $null -ne $b -and $null -ne $c) ("{0} missing from a theme completer" -f $name)
        Assert-Equal ([string]$a.ToolTip) ([string]$b.ToolTip) ("{0}: zeta and parameter tooltips differ" -f $name)
        Assert-Equal ([string]$a.ToolTip) ([string]$c.ToolTip) ("{0}: zeta and config tooltips differ" -f $name)
        Assert-Equal ([string]$a.ListItemText) ([string]$b.ListItemText) ("{0}: active marker differs" -f $name)
        Assert-Equal ([string]$a.ListItemText) ([string]$c.ListItemText) ("{0}: config active marker differs" -f $name)
    }
    $metadata = @(& $module { Get-ZetaThemeMetadata })
    Assert-True ($metadata.Count -ge 7) 'theme metadata builder returned too few themes'
    $metaRow = @($metadata | Where-Object { $_.Name -eq 'tokyo-night' })[0]
    $listed = @(Get-ZetaThemeList | Where-Object { $_.Name -eq 'tokyo-night' })[0]
    $inspected = Get-ZetaTheme -Name 'tokyo-night'
    Assert-Equal ([string]$metaRow.Blurb) ([string]$listed.Blurb) 'theme list blurb drifted from metadata'
    Assert-Equal ([string]$metaRow.Variant) ([string]$listed.Variant) 'theme list variant drifted from metadata'
    Assert-Equal ([string]$metaRow.Author) ([string]$listed.Author) 'theme list author drifted from metadata'
    Assert-Equal ([string]$metaRow.Path) ([string]$listed.Path) 'theme list path drifted from metadata'
    Assert-Equal ([string]$metaRow.Blurb) ([string]$inspected.Blurb) 'theme inspect blurb drifted from metadata'
    Assert-Equal ([string]$metaRow.Variant) ([string]$inspected.Variant) 'theme inspect variant drifted from metadata'
    Assert-Equal ([string]$metaRow.Author) ([string]$inspected.Author) 'theme inspect author drifted from metadata'
    Assert-Equal ([string]$metaRow.Path) ([string]$inspected.Path) 'theme inspect path drifted from metadata'
    $previousTheme = [string](& $module { (Get-ZetaConfig).theme })
    try {
        & $module { Set-ZetaTheme -Name 'nord' -Confirm:$false | Out-Null }
        $activeMeta = @(& $module { Get-ZetaThemeMetadata } | Where-Object { $_.Name -eq 'nord' })[0]
        $inactiveMeta = @(& $module { Get-ZetaThemeMetadata } | Where-Object { $_.Name -eq 'nova' })[0]
        Assert-True ([bool]$activeMeta.Active) 'theme metadata did not mark the active theme'
        Assert-True (-not [bool]$inactiveMeta.Active) 'theme metadata marked an inactive theme active'
        $zetaActive = @((TabExpansion2 'zeta theme set ' 15).CompletionMatches | Where-Object { $_.CompletionText -eq 'nord' })[0]
        $paramActive = @((TabExpansion2 'Set-ZetaTheme -Name ' 20).CompletionMatches | Where-Object { $_.CompletionText -eq 'nord' })[0]
        $getActive = @((TabExpansion2 'Get-ZetaTheme -Name ' 20).CompletionMatches | Where-Object { $_.CompletionText -eq 'nord' })[0]
        Assert-True ($null -ne $zetaActive -and $null -ne $paramActive -and $null -ne $getActive) 'active theme missing from a completer'
        Assert-Match '\(active\)' ([string]$zetaActive.ListItemText) 'zeta completer lost the active marker'
        Assert-Equal ([string]$zetaActive.ListItemText) ([string]$paramActive.ListItemText) 'active marker drifted between zeta and Set-ZetaTheme'
        Assert-Equal ([string]$zetaActive.ListItemText) ([string]$getActive.ListItemText) 'active marker drifted between zeta and Get-ZetaTheme'
        Assert-Equal ([string]$zetaActive.ToolTip) ([string]$paramActive.ToolTip) 'active tooltip drifted between zeta and Set-ZetaTheme'
        Assert-Equal ([string]$zetaActive.ToolTip) ([string]$getActive.ToolTip) 'active tooltip drifted between zeta and Get-ZetaTheme'
        Assert-Match 'active theme' ([string]$zetaActive.ToolTip) 'active tooltip missing'
        $inactiveZeta = @((TabExpansion2 'zeta theme set ' 15).CompletionMatches | Where-Object { $_.CompletionText -eq 'nova' })[0]
        Assert-True ([string]$inactiveZeta.ListItemText -notmatch '\(active\)') 'inactive theme kept the active marker'
    }
    finally {
        & $module { param($n) Set-ZetaTheme -Name $n -Confirm:$false | Out-Null } $previousTheme
    }
    $filtered = @(Get-ZetaThemeCompletion -WordToComplete 'tok')
    Assert-True ($filtered.Count -ge 1) 'theme completion prefix filter returned nothing'
    Assert-True (@($filtered | Where-Object { $_.CompletionText -notlike 'tok*' }).Count -eq 0) 'theme completion prefix filter leaked other themes'
}

# --- 7b. NOVA: gradients, terminal protocols, dashboard ----------------------------
Test-Case 'nova theme uses gradient pills and gradient helpers interpolate' {
    $nova = & $module { Import-ZetaTheme -Name 'nova' }
    $gradients = @($nova.prompt.left | Where-Object { $_.ContainsKey('gradient') -and @($_.gradient).Count -ge 2 })
    Assert-True ($gradients.Count -ge 1) 'nova should define a gradient pill'
    $mid = & $module { Get-ZetaGradientColor -Colors @('#000000', '#ffffff') -Fraction 0.5 }
    Assert-Equal '#808080' $mid 'gradient midpoint should be grey'
    $text = & $module { ConvertTo-ZetaGradientText -Text 'NOVA' -Colors @('#00e5ff', '#ff2bd6') -Mode 'truecolor' }
    Assert-Match '38;2;' $text 'gradient text should use 24-bit foreground colours'
    $pill = & $module { ConvertTo-ZetaGradientBackground -Text ' ~/x ' -Colors @('#00e5ff', '#ff2bd6') -Mode 'truecolor' -Foreground '#05060f' -Bold }
    $bgCount = [regex]::Matches($pill, '48;2;').Count
    Assert-True ($bgCount -ge 3) 'gradient pill should emit a background sequence per character'
    $rendered = & $module { $script:ZetaLeftCache = $null; $script:ZetaConfigCache = $null; Set-ZetaTheme -Name 'nova' -Confirm:$false | Out-Null; Write-ZetaPrompt -Capture }
    Assert-True ([regex]::Matches($rendered, '48;2;').Count -ge 10) 'rendered nova prompt has no gradient pill'
    & $module { $script:ZetaConfigCache = $null; Set-ZetaTheme -Name 'zeta' -Confirm:$false | Out-Null }
}

Test-Case 'every shipped theme paints the directory pill with a gradient' {
    $themes = @(Get-ZetaThemeList | Where-Object { $_.Source -eq 'builtin' })
    Assert-True ($themes.Count -ge 8) ("expected >= 8 shipped themes, found {0}" -f $themes.Count)
    foreach ($entry in $themes) {
        $theme = & $module { param($n) Import-ZetaTheme -Name $n } $entry.Name
        $dir = @($theme.prompt.left | Where-Object { $_.segment -eq 'dir' })[0]
        Assert-True ($null -ne $dir) ("{0}: no dir segment" -f $entry.Name)
        Assert-True ($dir.ContainsKey('gradient') -and @($dir.gradient).Count -ge 2) ("{0}: dir pill lost its gradient" -f $entry.Name)
    }
    $polar = Get-ZetaTheme -Name 'polar'
    Assert-Equal 'light' $polar.Variant 'polar should be the light theme'
}

Test-Case 'terminal protocol builders produce the expected OSC bytes' {
    $esc = [string][char]27
    $bel = [string][char]7
    $a = & $module { Get-ZetaShellIntegrationMark -Stage 'A' }
    Assert-Equal ("$esc]133;A$bel") $a 'OSC 133 A mismatch'
    $d = & $module { Get-ZetaShellIntegrationMark -Stage 'D' -ExitCode 7 }
    Assert-Equal ("$esc]133;D;7$bel") $d 'OSC 133 D mismatch'
    $clear = & $module { Get-ZetaProgressSequence -State 0 }
    Assert-Equal ("$esc]9;4;0$bel") $clear 'OSC 9;4 clear mismatch'
    $spinner = & $module { Get-ZetaProgressSequence -State 3 }
    Assert-Equal ("$esc]9;4;3$bel") $spinner 'OSC 9;4 spinner mismatch'
    $uri = & $module { ConvertTo-ZetaFileUri -Path 'C:\Users\me\my project' }
    Assert-Equal 'file:///C:/Users/me/my%20project' $uri 'file URI mismatch'
    $notify = & $module { Get-ZetaNotificationSequence -Title 'Zeta; test' -Body 'ok' }
    Assert-Equal ("$esc]777;notify;Zeta  test;ok$bel") $notify 'OSC 777 notification mismatch'
    $link = & $module { Get-ZetaHyperlinkSequence -Uri 'file:///C:/x' -Text 'x' }
    Assert-Equal ("$esc]8;;file:///C:/x$bel" + 'x' + "$esc]8;;$bel") $link 'OSC 8 hyperlink mismatch'
}

Test-Case 'live prompt emits shell integration marks and a clickable directory' {
    $previous = $env:ZETA_SHELL_INTEGRATION
    $env:ZETA_SHELL_INTEGRATION = '1'
    try {
        & $module { $script:ZetaLeftCache = $null; $script:ZetaConfigCache = $null; Set-ZetaTheme -Name 'nova' -Confirm:$false | Out-Null }
        $raw = & $module { $script:ZetaLeftCache = $null; Write-ZetaPrompt }
        $bel = [string][char]7
        Assert-Match ('\]133;A' + $bel) $raw 'OSC 133 A missing from live prompt'
        Assert-Match ('\]133;B' + $bel) $raw 'OSC 133 B missing from live prompt'
        Assert-Match '\]7;file://' $raw 'OSC 7 cwd missing from live prompt'
        Assert-Match '\]9;9;' $raw 'OSC 9;9 cwd missing from live prompt'
        Assert-Match ('\]9;4;0' + $bel) $raw 'progress reset missing from live prompt'
        Assert-Match '\]8;;file:///' $raw 'OSC 8 directory hyperlink missing from live prompt'
        $plain = Remove-ZetaAnsi $raw
        Assert-True ($plain -notmatch '\]133') 'OSC mark leaked into visible text'
        $captured = & $module { $script:ZetaLeftCache = $null; Write-ZetaPrompt -Capture }
        Assert-True ($captured -notmatch '\]133;') 'capture mode should stay free of shell marks'
    }
    finally {
        if ($null -eq $previous) { Remove-Item Env:\ZETA_SHELL_INTEGRATION -ErrorAction SilentlyContinue }
        else { $env:ZETA_SHELL_INTEGRATION = $previous }
        & $module { $script:ZetaConfigCache = $null; $script:ZetaLeftCache = $null; Set-ZetaTheme -Name 'zeta' -Confirm:$false | Out-Null }
    }
}

Test-Case 'nova dashboard and banner expose telemetry' {
    $dash = Show-ZetaDashboard
    $plainDash = Remove-ZetaAnsi $dash
    Assert-Match 'ZETA // NOVA' $plainDash 'dashboard title missing'
    Assert-Match 'ORBITAL COMMAND DECK' $plainDash 'dashboard subtitle missing'
    Assert-Match 'LATENCY PULSE' $plainDash 'dashboard pulse missing'
    Assert-Match 'COMMAND DECK' $plainDash 'dashboard commands missing'
    $data = Show-ZetaDashboard -Json
    $expectedVersion = & $module { $script:ZetaVersion }
    Assert-Equal $expectedVersion ([string]$data.Version) 'dashboard version mismatch'
    Assert-True ($data.PSObject.Properties.Name -contains 'Features') 'dashboard features missing'
    Assert-True ($data.PSObject.Properties.Name -contains 'History') 'dashboard history missing'
    $banner = & $module { Get-ZetaBannerText }
    Assert-Match 'ZETA // NOVA' (Remove-ZetaAnsi $banner) 'banner text missing'
    Assert-Equal 3 (@((Remove-ZetaAnsi $banner) -split "`n").Count) 'banner should have title, rule and hint lines'
    $plainOnly = [string](Show-ZetaDashboard -Plain)
    Assert-True ($plainOnly.IndexOf([char]27) -lt 0) 'plain dashboard emitted ANSI'
    Assert-Match 'PULSE' $plainOnly 'plain dashboard lost its box titles'
}

Test-Case 'zeta nova applies the flagship mode and persists' {
    try {
        & $module { $script:ZetaConfigCache = $null; Set-ZetaTheme -Name 'zeta' -Persist -Confirm:$false | Out-Null }
        $result = Enable-ZetaNova -NoBanner -Confirm:$false
        Assert-Equal 'nova' $result.Theme 'nova mode did not select the theme'
        & $module { $script:ZetaConfigCache = $null }
        $cfg = & $module { Get-ZetaConfig -Refresh }
        Assert-Equal 'nova' $cfg.theme 'nova theme not active'
        Assert-True ($cfg.features.shellIntegration -and $cfg.features.notifications -and $cfg.features.hyperlinks -and $cfg.features.banner) 'nova features not enabled'
        $saved = Get-Content -LiteralPath (Join-Path $env:ZETA_ROOT 'config.json') -Raw | ConvertFrom-Json
        $savedTheme = 'nova'   # empty delta means "the default", which is nova
        if ($saved.PSObject.Properties['theme'] -and $saved.theme) { $savedTheme = [string]$saved.theme }
        Assert-Equal 'nova' $savedTheme 'nova theme not persisted'
    }
    finally {
        & $module { $script:ZetaConfigCache = $null; Set-ZetaTheme -Name 'zeta' -Persist -Confirm:$false | Out-Null }
    }
}

# --- 8. terminal fragment ----------------------------------------------------------
Test-Case 'windows terminal fragment is valid JSON with a scheme' {
    $path = & $module { Write-ZetaTerminalFragment -ThemeName 'tokyo-night' }
    Assert-True (Test-Path -LiteralPath $path) 'fragment not written'
    $json = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
    Assert-Equal 'Zeta Tokyo Night' $json.schemes[0].name
    Assert-Match '^#[0-9a-fA-F]{6}$' $json.schemes[0].background
    Assert-Equal 'Zeta - tokyo-night' $json.profiles[0].name
    Assert-True ([bool]$json.profiles[0].autoMarkPrompts) 'prompt marks not enabled in the fragment'
    Assert-True ([bool]$json.profiles[0].showMarksOnScrollbar) 'scrollbar marks not enabled in the fragment'
    Assert-Equal '#7aa2f7' $json.profiles[0].tabColor 'tab colour was not themed'
    $previousSize = & $module { [int](Get-ZetaConfig).terminal.fontSize }
    try {
        & $module { Set-ZetaConfigValue -Key 'terminal.fontSize' -Value 13 | Out-Null }
        $tuned = & $module { Write-ZetaTerminalFragment -ThemeName 'tokyo-night' -FontFace 'Cascadia Mono' }
        $tunedJson = Get-Content -LiteralPath $tuned -Raw | ConvertFrom-Json
        Assert-Equal 13 ([int]$tunedJson.profiles[0].font.size) 'configured font size was not applied to the fragment'
        Assert-Equal 'Cascadia Mono' ([string]$tunedJson.profiles[0].font.face) 'font face was not applied to the fragment'
    }
    finally {
        & $module { param($v) Set-ZetaConfigValue -Key 'terminal.fontSize' -Value $v | Out-Null } $previousSize
    }
}

# --- 9. diagnostics ----------------------------------------------------------------
Test-Case 'doctor returns structured checks' {
    $activeTheme = [string](& $module { (Get-ZetaConfig).theme })
    & $module { param($n) $script:ZetaConfigCache = $null; Set-ZetaTheme -Name $n -Confirm:$false | Out-Null } $activeTheme
    $report = Invoke-ZetaDoctor -Json
    Assert-True (@($report.checks).Count -ge 8) 'too few checks'
    Assert-True ($null -ne $report.version) 'no version in report'
    $wiring = @($report.checks | Where-Object { $_.Check -eq 'Theme wiring' })
    Assert-Equal 1 $wiring.Count 'theme wiring check missing'
    Assert-Match 'editor tokens applied' ([string]$wiring[0].Detail) 'theme wiring detail did not report applied editor tokens'
    Assert-Match 'completion tokens' ([string]$wiring[0].Detail) 'theme wiring detail lost completion roles'
    Assert-Match 'tab #' ([string]$wiring[0].Detail) 'theme wiring detail lost the terminal tab colour'
}

Test-Case 'benchmark returns stable timings' {
    $result = Measure-ZetaPrompt -Count 5
    Assert-True ($result.AvgMs -ge 0) 'negative average'
    Assert-Equal 5 $result.Samples
}

# --- summary -----------------------------------------------------------------------
Write-Host ''
$color = 'Green'
if ($script:Failed -gt 0) { $color = 'Red' }
Write-Host ("{0} passed, {1} failed, {2} total" -f $script:Passed, $script:Failed, ($script:Passed + $script:Failed)) -ForegroundColor $color

if ($script:Failed -gt 0) {
    Write-Host ''
    foreach ($failure in $script:Failures) {
        Write-Host ("  {0}" -f $failure.Test) -ForegroundColor Red
        Write-Host ("    {0}" -f $failure.Error) -ForegroundColor DarkRed
    }
}

# Cleanup: only the temp directory this script created.
try { Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue } catch { }

if ($script:Failed -gt 0) { exit 1 }
exit 0


