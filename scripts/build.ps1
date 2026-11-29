param(
    [ValidateSet('debug', 'release')]
    [string]$BuildMode = 'debug',
    [string]$DevEcoHome = 'D:\Program Files\DevEco Studio',
    [string]$CodexWorkspace = 'E:\Codex\Workspace\YunshuTime-harmony',
    [switch]$Clean
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$nodeExe = Join-Path $DevEcoHome 'tools\node\node.exe'
$ohpmCli = Join-Path $DevEcoHome 'tools\ohpm\bin\pm-cli.js'
$hvigorCli = Join-Path $DevEcoHome 'tools\hvigor\bin\hvigorw.js'
foreach ($toolPath in @($nodeExe, $ohpmCli, $hvigorCli)) {
    if (-not (Test-Path -LiteralPath $toolPath -PathType Leaf)) {
        throw "缺少 DevEco 工具：$toolPath。请通过 -DevEcoHome 指定安装目录。"
    }
}
$previousSdk = $env:DEVECO_SDK_HOME
$previousJava = $env:JAVA_HOME
$previousTemp = $env:TEMP
$previousTmp = $env:TMP
$previousTmpDir = $env:TMPDIR
$previousHvigorHome = $env:HVIGOR_USER_HOME
$toolTemp = 'E:\Codex\Temp'
$buildState = Join-Path $CodexWorkspace 'build-state'
$hvigorHome = Join-Path $buildState 'hvigor-home'
$ohpmCache = Join-Path $buildState 'ohpm-cache'
$logRoot = Join-Path $CodexWorkspace 'logs'
New-Item -ItemType Directory -Path $toolTemp, $hvigorHome, $ohpmCache, $logRoot -Force | Out-Null
Push-Location -LiteralPath $projectRoot
try {
    $env:DEVECO_SDK_HOME = Join-Path $DevEcoHome 'sdk'
    $env:JAVA_HOME = Join-Path $DevEcoHome 'jbr'
    $env:TEMP = $toolTemp
    $env:TMP = $toolTemp
    $env:TMPDIR = $toolTemp
    $env:HVIGOR_USER_HOME = $hvigorHome
    & $nodeExe $ohpmCli install --cache $ohpmCache
    if ($LASTEXITCODE -ne 0) { throw 'ohpm 依赖安装失败' }
    if ($Clean) {
        & $nodeExe $hvigorCli --mode module -p module=entry@default -p product=default -p "buildMode=$BuildMode" clean --no-daemon
        if ($LASTEXITCODE -ne 0) { throw '鸿蒙构建缓存清理失败' }
    }
    $buildLog = Join-Path $logRoot ("build-{0}-{1}.log" -f $BuildMode, (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
    & $nodeExe $hvigorCli --mode module -p module=entry@default -p product=default -p "buildMode=$BuildMode" assembleHap --no-daemon 2>&1 |
        Tee-Object -FilePath $buildLog
    if ($LASTEXITCODE -ne 0) { throw '鸿蒙 HAP 构建失败' }
    if ((Test-Path -LiteralPath (Join-Path $projectRoot '.local\signing.json') -PathType Leaf) -and
        (Select-String -LiteralPath $buildLog -SimpleMatch 'No signingConfig found' -Quiet)) {
        throw 'SDK 未识别本机签名配置；既有签名文件不能代替本次签名构建。'
    }
    $hapFiles = Get-ChildItem -LiteralPath 'entry\build\default\outputs\default' -Filter '*.hap' -File
    if (-not $hapFiles) { throw '构建结束但未找到 HAP 产物' }
    if ((Test-Path -LiteralPath (Join-Path $projectRoot '.local\signing.json') -PathType Leaf) -and
        -not @($hapFiles | Where-Object { $_.Name.EndsWith('-signed.hap') }).Count) {
        throw '已提供本机签名配置，但 SDK 未生成签名 HAP；请检查签名钩子与真实材料，不能将未签名产物作为签名构建成功。'
    }
    foreach ($hapFile in $hapFiles) {
        Get-FileHash -LiteralPath $hapFile.FullName -Algorithm SHA256
        if ($hapFile.Name -like '*unsigned*') {
            Write-Warning ("同时输出的文件 {0} 为未签名 HAP；请与本次签名产物区分。该文件的安装能力以实际结果为准，构建成功不代表已运行。" -f $hapFile.Name)
        }
    }
} finally {
    $env:DEVECO_SDK_HOME = $previousSdk
    $env:JAVA_HOME = $previousJava
    $env:TEMP = $previousTemp
    $env:TMP = $previousTmp
    $env:TMPDIR = $previousTmpDir
    $env:HVIGOR_USER_HOME = $previousHvigorHome
    Pop-Location
}
