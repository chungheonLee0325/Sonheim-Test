#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$EngineRoot = $env:UE_ROOT,
    [switch]$CheckOnly,
    [switch]$PrepareOnly,
    [switch]$NoOpen
)
$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot 'Sonheim/Sonheim.uproject'
$required = '5.5'
$sourceBuild = $false

function Assert-ProjectInput([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Missing project file $Path" }
    $file = Get-Item -LiteralPath $Path
    if (!$file.Length) { throw "Empty file $Path" }
    if ($file.Length -lt 1024 -and (Get-Content -LiteralPath $Path -TotalCount 1) -like 'version https://git-lfs*') {
        throw "Unresolved LFS pointer $Path. Check access and quota before downloading."
    }
}

function Find-Unreal {
    if ($EngineRoot) {
        $options = @($EngineRoot)
    } else {
        $options = @()
        $key = Get-Item 'HKCU:\Software\Epic Games\Unreal Engine\Builds' -ErrorAction SilentlyContinue
        if ($key) {
            foreach ($name in $key.GetValueNames()) { $options += $key.GetValue($name) }
        }
        $installed = Get-ItemProperty "HKLM:\SOFTWARE\EpicGames\Unreal Engine\$required" -ErrorAction SilentlyContinue
        if ($installed.InstalledDirectory) { $options += $installed.InstalledDirectory }
        $index = "$env:ProgramData\Epic\UnrealEngineLauncher\LauncherInstalled.dat"
        if (Test-Path -LiteralPath $index) {
            $catalog = Get-Content -LiteralPath $index -Raw | ConvertFrom-Json
            foreach ($item in $catalog.InstallationList) {
                if ($item.AppName -eq "UE_$required") { $options += $item.InstallLocation }
            }
        }
        foreach ($disk in [IO.DriveInfo]::GetDrives()) {
            if ($disk.DriveType -ne 'Fixed' -or !$disk.IsReady) { continue }
            foreach ($dir in @("UE_$required", "Program Files\Epic Games\UE_$required", 'UE_5.8.4_Source')) {
                $options += Join-Path $disk.RootDirectory.FullName $dir
            }
        }
    }
    $compatible = foreach ($path in ($options | Select-Object -Unique)) {
        if (!$path) { continue }
        $versionFile = Join-Path $path 'Engine\Build\Build.version'
        if (!(Test-Path -LiteralPath $versionFile -PathType Leaf)) { continue }
        $v = Get-Content -Raw -LiteralPath $versionFile | ConvertFrom-Json
        if ("$($v.MajorVersion).$($v.MinorVersion)" -ne $required) { continue }
        $installedBuild = Test-Path -LiteralPath (Join-Path $path 'Engine\Build\InstalledBuild.txt')
        if ($sourceBuild -and ($installedBuild -or $v.PatchVersion -ne 4)) { continue }
        if (!$EngineRoot -and !$sourceBuild -and !$installedBuild) { continue }
        if ($required -eq '5.8' -and $v.PatchVersion -lt 4) { continue }
        if (!(Test-Path -LiteralPath (Join-Path $path 'Engine\Binaries\Win64\UnrealEditor.exe'))) { continue }
        if (!(Test-Path -LiteralPath (Join-Path $path 'Engine\Build\BatchFiles\Build.bat'))) { continue }
        (Get-Item -LiteralPath $path).FullName
    }
    $choices = @($compatible | Sort-Object -Unique)
    if ($choices.Count -eq 0) { throw 'Install UE 5.5 with C++ tools, then rerun with -EngineRoot <engine directory>.' }
    if ($choices.Count -gt 1) { throw "Multiple compatible engines. Select one with -EngineRoot. $choices" }
    return $choices[0]
}

Assert-ProjectInput $project
$projectDir = Split-Path -Parent $project
$descriptor = Get-Content -Raw -LiteralPath $project | ConvertFrom-Json
if (!$descriptor.Modules) { throw "Missing modules in $project" }
foreach ($file in @('Content/_Maps/GameMap.umap', 'Content/_Maps/LobbyMap.umap', 'Plugins/GameUIFramework/GameUIFramework.uplugin', 'Source/SonheimEditor.Target.cs')) { Assert-ProjectInput (Join-Path $projectDir $file) }
if (!$PrepareOnly -or $CheckOnly) {
    $engine = Find-Unreal
    Write-Host "Engine $engine"
}

if ($CheckOnly -or $PrepareOnly) { Write-Host "Project files ready: $project"; return }
$build = Join-Path $engine 'Engine\Build\BatchFiles\Build.bat'
$editor = Join-Path $engine 'Engine\Binaries\Win64\UnrealEditor.exe'
if ($project -match '[!%]' -or $engine -match '[!%]') { throw 'Choose paths without ! or % for Unreal batch files.' }
Push-Location -LiteralPath $projectDir
try {
    & $build -ProjectFiles "-Project=$project" -Game -Engine -Progress
    if ($LASTEXITCODE -ne 0) { throw "Project generation failed ($LASTEXITCODE)." }
    & $build SonheimEditor Win64 Development "-Project=$project" -WaitMutex -NoHotReloadFromIDE
    if ($LASTEXITCODE -ne 0) { throw "Editor build failed ($LASTEXITCODE). See the UnrealBuildTool log." }
} finally { Pop-Location }
Write-Host "Editor build succeeded: $project"
if (!$NoOpen) { Start-Process -FilePath $editor -ArgumentList ('"' + $project + '"') -WorkingDirectory $projectDir }
