# Stamps file hashes into each mod's .modinfo and copies the mods into the Civ V MODS folder.
# Usage:  powershell -ExecutionPolicy Bypass -File .\install.ps1
$ErrorActionPreference = 'Stop'

$modsRoot = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "My Games\Sid Meier's Civilization 5\MODS"

foreach ($template in Get-ChildItem $PSScriptRoot -Recurse -Filter '*.modinfo.template') {
    $src     = $template.DirectoryName
    $modinfo = Get-Content $template.FullName -Raw
    $name    = [regex]::Match($modinfo, '<Name>([^<]+)</Name>').Groups[1].Value
    $version = [regex]::Match($modinfo, '<Mod [^>]*version="(\d+)"').Groups[1].Value
    $modName = "$name (v $version)"
    $dest    = Join-Path $modsRoot $modName

    $modinfo = [regex]::Replace($modinfo, '\{\{MD5:([^}]+)\}\}', {
        param($m)
        (Get-FileHash (Join-Path $src $m.Groups[1].Value) -Algorithm MD5).Hash
    })

    New-Item -ItemType Directory -Force $dest | Out-Null
    Get-ChildItem $src -File | Where-Object { $_.Name -notlike '*.template' } | Copy-Item -Destination $dest -Force
    [IO.File]::WriteAllText((Join-Path $dest "$modName.modinfo"), $modinfo, (New-Object Text.UTF8Encoding $false))

    "Installed $modName to $dest"
}
