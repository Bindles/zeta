<#
.SYNOPSIS
    Build distributable Zeta release artifacts: bundle zip, checksums, gallery module
    folder and .nupkg. Works on PowerShell 5.1 and 7.

.DESCRIPTION
    Outputs to dist/:
      Zeta-<version>.zip   complete offline bundle (install.ps1 + src + docs)
      Zeta.zip             same zip with a stable name for the one-line installer
      Zeta.<version>.nupkg PowerShell Gallery package (when Compress-PSResource is present)
      stage/Zeta/          module folder ready for Publish-PSResource
      Zeta.sha256          SHA256 checksums for the release assets
      install.ps1          bootstrap installer asset

.EXAMPLE
    .\package.ps1

.EXAMPLE
    .\package.ps1 -SkipTests -SkipBuild
#>
[CmdletBinding()]
param(
    [string]$Version,
    [switch]$SkipBuild,
    [switch]$SkipTests,
    [switch]$SkipNupkg,
    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$manifestPath = Join-Path $root 'src/Zeta.psd1'
$manifest = Import-PowerShellDataFile -LiteralPath $manifestPath
if (-not $Version) { $Version = [string]$manifest.ModuleVersion }
if ($Version -ne [string]$manifest.ModuleVersion) {
    throw ("version {0} does not match the manifest version {1}" -f $Version, $manifest.ModuleVersion)
}

Write-Host ("== Zeta package {0} ==" -f $Version) -ForegroundColor Cyan

# --- 1. Build / parse check ---------------------------------------------------------
if ($SkipBuild) {
    & (Join-Path $root 'build.ps1') -SkipRust
}
else {
    & (Join-Path $root 'build.ps1')
}

# --- 2. Verify ----------------------------------------------------------------------
if (-not $SkipTests) {
    $hostExe = (Get-Process -Id $PID).Path
    Write-Host '  running tests/Verify.ps1' -ForegroundColor DarkGray
    & $hostExe -NoProfile -File (Join-Path $root 'tests/Verify.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'verification suite failed' }
}

# --- 3. Paths -----------------------------------------------------------------------
$out = $OutputDirectory
if (-not $out) { $out = Join-Path $root 'dist' }
if (-not (Test-Path -LiteralPath $out)) { New-Item -ItemType Directory -Path $out -Force | Out-Null }
$out = (Resolve-Path -LiteralPath $out).Path

# --- 4. Offline bundle + zips -------------------------------------------------------
$bundleName = "Zeta-$Version"
$zipStage = Join-Path $out '_zipstage'
if (Test-Path -LiteralPath $zipStage) { Remove-Item -LiteralPath $zipStage -Recurse -Force }
$bundle = Join-Path $zipStage $bundleName
New-Item -ItemType Directory -Path $bundle -Force | Out-Null

Copy-Item -LiteralPath (Join-Path $root 'src') -Destination $bundle -Recurse -Force
foreach ($file in @('install.ps1', 'README.md', 'LICENSE', 'CHANGELOG.md')) {
    $source = Join-Path $root $file
    if (Test-Path -LiteralPath $source) { Copy-Item -LiteralPath $source -Destination $bundle -Force }
}
$docsSource = Join-Path $root 'docs'
if (Test-Path -LiteralPath $docsSource) {
    $docsTarget = Join-Path $bundle 'docs'
    New-Item -ItemType Directory -Path $docsTarget -Force | Out-Null
    foreach ($doc in @('BLOG.md', 'MEASURED.md', 'PLAN.md')) {
        $docFile = Join-Path $docsSource $doc
        if (Test-Path -LiteralPath $docFile) { Copy-Item -LiteralPath $docFile -Destination $docsTarget -Force }
    }
}

$zipVersioned = Join-Path $out "Zeta-$Version.zip"
$zipLatest = Join-Path $out 'Zeta.zip'
foreach ($zip in @($zipVersioned, $zipLatest)) {
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
}
Compress-Archive -Path (Join-Path $zipStage '*') -DestinationPath $zipVersioned -CompressionLevel Optimal -Force
Copy-Item -LiteralPath $zipVersioned -Destination $zipLatest -Force
Remove-Item -LiteralPath $zipStage -Recurse -Force
Write-Host ("  bundle   {0} ({1:N0} KB)" -f $zipVersioned, ((Get-Item -LiteralPath $zipVersioned).Length / 1KB)) -ForegroundColor Green

# --- 5. PowerShell Gallery module folder --------------------------------------------
$stageRoot = Join-Path $out 'stage'
if (Test-Path -LiteralPath $stageRoot) { Remove-Item -LiteralPath $stageRoot -Recurse -Force }
$galleryRoot = Join-Path $stageRoot 'Zeta'
New-Item -ItemType Directory -Path $galleryRoot -Force | Out-Null
Copy-Item -Path (Join-Path $root 'src/*') -Destination $galleryRoot -Recurse -Force

$validated = Test-ModuleManifest -Path (Join-Path $galleryRoot 'Zeta.psd1') -ErrorAction Stop
if ([string]$validated.Version -ne $Version) { throw 'staged manifest version mismatch' }
$staged = Import-Module (Join-Path $galleryRoot 'Zeta.psd1') -Force -PassThru
if ($staged.Version.ToString() -ne $Version) { throw 'staged module version mismatch' }
Remove-Module -Name Zeta -Force
Write-Host ("  gallery  {0}" -f $galleryRoot) -ForegroundColor Green

# --- 6. .nupkg (compressed module package, no publish) ------------------------------
$nupkg = Join-Path $out ("Zeta.{0}.nupkg" -f $Version)
if (Test-Path -LiteralPath $nupkg) { Remove-Item -LiteralPath $nupkg -Force }
if (-not $SkipNupkg) {
    $compress = Get-Command -Name 'Compress-PSResource' -ErrorAction SilentlyContinue
    if (-not $compress) {
        # Fresh CI runners may not have PSResourceGet imported yet. Try to load or install it.
        try { Import-Module Microsoft.PowerShell.PSResourceGet -ErrorAction Stop } catch { }
        $compress = Get-Command -Name 'Compress-PSResource' -ErrorAction SilentlyContinue
    }
    if (-not $compress) {
        try {
            Install-Module Microsoft.PowerShell.PSResourceGet -Scope CurrentUser -Force -ErrorAction Stop
            Import-Module Microsoft.PowerShell.PSResourceGet -ErrorAction Stop
            $compress = Get-Command -Name 'Compress-PSResource' -ErrorAction SilentlyContinue
        }
        catch { Write-Verbose ("PSResourceGet install failed: {0}" -f $_.Exception.Message) }
    }
    if ($compress) {
        $nupkgTemp = Join-Path $out '_nupkg'
        if (Test-Path -LiteralPath $nupkgTemp) { Remove-Item -LiteralPath $nupkgTemp -Recurse -Force }
        New-Item -ItemType Directory -Path $nupkgTemp -Force | Out-Null
        try {
            & $compress -Path $galleryRoot -DestinationPath $nupkgTemp -ErrorAction Stop | Out-Null
            $produced = Get-ChildItem -LiteralPath $nupkgTemp -Filter '*.nupkg' -File | Select-Object -First 1
            if (-not $produced) { throw 'Compress-PSResource produced no file' }
            Move-Item -LiteralPath $produced.FullName -Destination $nupkg -Force
            Write-Host ("  nupkg    {0} ({1:N0} KB)" -f $nupkg, ((Get-Item -LiteralPath $nupkg).Length / 1KB)) -ForegroundColor Green
        }
        catch {
            Write-Warning ("nupkg not built: {0}" -f $_.Exception.Message)
        }
        finally {
            if (Test-Path -LiteralPath $nupkgTemp) { Remove-Item -LiteralPath $nupkgTemp -Recurse -Force }
        }
    }
    else {
        Write-Warning 'Compress-PSResource not found - skipping .nupkg (install Microsoft.PowerShell.PSResourceGet).'
    }
}

# --- 7. Installer asset + checksums -------------------------------------------------
$installerAsset = Join-Path $out 'install.ps1'
if ($installerAsset -ne (Join-Path $root 'install.ps1')) { Copy-Item -LiteralPath (Join-Path $root 'install.ps1') -Destination $installerAsset -Force }

$checksums = New-Object System.Collections.Generic.List[string]
foreach ($asset in @($zipLatest, $zipVersioned, $nupkg)) {
    if (Test-Path -LiteralPath $asset) {
        $hash = (Get-FileHash -LiteralPath $asset -Algorithm SHA256).Hash
        $checksums.Add(("{0}  {1}" -f $hash, (Split-Path -Leaf $asset)))
    }
}
Set-Content -LiteralPath (Join-Path $out 'Zeta.sha256') -Value ($checksums -join "`n") -Encoding ASCII

Write-Host ''
Write-Host 'Release artifacts:' -ForegroundColor Cyan
Get-ChildItem -LiteralPath $out -File | Sort-Object Name | ForEach-Object {
    Write-Host ("  {0,-24} {1,8:N0} KB" -f $_.Name, ($_.Length / 1KB)) -ForegroundColor DarkGray
}
