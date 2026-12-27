# Package the existing Release build, including the app-local MSVC runtime.
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $release = (Resolve-Path 'build\windows\x64\runner\Release').Path
    $programs = ${env:ProgramFiles(x86)}
    $vswhere = Join-Path $programs 'Microsoft Visual Studio\Installer\vswhere.exe'
    $vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if (!$vs) { throw 'Visual Studio C++ x64 tools missing.' }
    $runtime = Get-ChildItem "$vs\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT" -Directory |
        Sort-Object { [version]$_.Parent.Parent.Name } -Descending | Select-Object -First 1
    if (!$runtime) { throw 'x64 Visual C++ runtime missing.' }
    foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
        Copy-Item (Join-Path $runtime.FullName $dll) $release -Force
    }
    foreach ($component in 'flutter_windows.dll', 'data\app.so', 'data\flutter_assets', 'vinhhung_app.exe') {
        if (!(Test-Path (Join-Path $release $component))) { throw "Missing $component" }
    }
    $info = (Get-Item "$release\vinhhung_app.exe").VersionInfo
    $version = "$($info.FileMajorPart).$($info.FileMinorPart).$($info.FileBuildPart).$($info.FilePrivatePart)"
    $manifest = Get-Content pubspec.yaml -Raw
    if ($manifest -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$') { throw 'Invalid pubspec version.' }
    if ($version -ne "$($Matches[1]).$($Matches[2])") { throw "EXE version mismatch ($version)." }
    if ($info.ProductName -ne 'Viettel Khu Vực') { throw 'Check Runner.rc branding.' }
    # Create branded installer artwork from the same vetted icon as the EXE.
    & "$PSScriptRoot\wizard-art.ps1"
    $iscc = Join-Path $programs 'Inno Setup 6\ISCC.exe'
    & $iscc "/DVersionNumber=$version" 'windows\installer.iss'
    if ($LASTEXITCODE -ne 0) { throw 'Inno Setup failed.' }
    $file = Get-Item 'installer_output\Viettelkhuvuc-Setup.exe'
    $digest = (Get-FileHash $file.FullName -Algorithm SHA256).Hash
    "$digest  $($file.Name)" | Set-Content "$($file.FullName).sha256" -Encoding ascii
    Write-Output "Windows x64 $version SHA256 $digest"
} finally {
    Pop-Location
}
