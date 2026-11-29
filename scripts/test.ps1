param(
    [string]$DevEcoHome = 'D:\Program Files\DevEco Studio'
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$nodeExe = Join-Path $DevEcoHome 'tools\node\node.exe'
$compilerPath = Join-Path $DevEcoHome 'sdk\default\openharmony\ets\build-tools\ets-loader\node_modules\typescript'
if (-not (Test-Path -LiteralPath $nodeExe)) { throw '找不到 DevEco Node，请指定 -DevEcoHome' }
if (-not (Test-Path -LiteralPath $compilerPath)) { throw '找不到 SDK ArkTS 编译器，请先安装 HarmonyOS SDK' }
$previousCompiler = $env:YUNSHU_TYPESCRIPT
$previousSdk = $env:DEVECO_SDK_HOME
$previousTemp = $env:TEMP
$previousTmp = $env:TMP
$previousTmpDir = $env:TMPDIR
$toolTemp = 'E:\Codex\Temp'
New-Item -ItemType Directory -Path $toolTemp -Force | Out-Null
Push-Location -LiteralPath $projectRoot
try {
    $env:YUNSHU_TYPESCRIPT = $compilerPath
    $env:DEVECO_SDK_HOME = Join-Path $DevEcoHome 'sdk'
    $env:TEMP = $toolTemp
    $env:TMP = $toolTemp
    $env:TMPDIR = $toolTemp
    $testFiles = Get-ChildItem -LiteralPath (Join-Path $projectRoot 'tests') -Filter '*.test.cjs' -File
    if (-not $testFiles) { throw '找不到业务检查文件' }
    & $nodeExe --test $testFiles.FullName
    if ($LASTEXITCODE -ne 0) { throw '课表业务验证失败' }
} finally {
    $env:YUNSHU_TYPESCRIPT = $previousCompiler
    $env:DEVECO_SDK_HOME = $previousSdk
    $env:TEMP = $previousTemp
    $env:TMP = $previousTmp
    $env:TMPDIR = $previousTmpDir
    Pop-Location
}
