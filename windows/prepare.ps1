# Run from an ordinary PowerShell terminal at the repository root, before
# flutter pub get / flutter build windows. Generated files stay local.
$ErrorActionPreference = 'Stop'
$env:CMAKE_POLICY_VERSION_MINIMUM = '3.5'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$temp = Join-Path ([IO.Path]::GetTempPath()) ("vkv_" + [guid]::NewGuid().ToString('N'))
Push-Location $root
try {
    flutter create --platforms=windows --no-pub --project-name vinhhung_app $temp
    if ($LASTEXITCODE -ne 0) { throw 'Cannot generate Windows runner.' }
    $source = Join-Path $temp 'windows'
    $managed = @('runner\main.cpp', 'runner\Runner.rc', 'runner\resources\app_icon.ico')
    foreach ($item in $managed) {
        if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot $item))) { throw "Missing $item" }
    }
    Get-ChildItem -Force -File -Recurse $source | ForEach-Object {
        $relative = $_.FullName.Substring($source.Length + 1)
        $dest = Join-Path $PSScriptRoot $relative
        if ($managed -notcontains $relative -and !(Test-Path -LiteralPath $dest)) {
            [IO.Directory]::CreateDirectory((Split-Path $dest)) | Out-Null
            Copy-Item -LiteralPath $_.FullName -Destination $dest
        }
    }
    # Scope legacy WebView2 compatibility to this project. Never rewrite
    # files in the global Flutter SDK or the pub cache.
    $cmake = Join-Path $PSScriptRoot 'CMakeLists.txt'
    $body = [IO.File]::ReadAllText($cmake)
    if ($body -notmatch 'set\(BINARY_NAME\s+"vinhhung_app"\)' -or
        $body -notmatch 'include\(flutter/generated_plugins.cmake\)') {
        throw 'Flutter Windows template changed. Review the runner integration.'
    }
    if (!$body.Contains('include(vkv.cmake)')) {
        [IO.File]::AppendAllText($cmake, [Environment]::NewLine + 'include(vkv.cmake)' + [Environment]::NewLine)
    }
} finally {
    Pop-Location
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force -Recurse }
}
