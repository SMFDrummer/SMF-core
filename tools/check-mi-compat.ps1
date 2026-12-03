# MI 版本兼容性体检：把一个目标 MI jar 与项目源码逐项对照，报告所有会让运行时崩掉的断点。
#
# 为什么需要它：本项目的 mixin 用 refmap 之外的方式引用 MI 成员（@Shadow 字段、@At 里的
# INVOKE 描述符、硬编码的方法名），这些在 `gradlew build` 阶段完全不受校验 —— NeoForge 1.20.2+
# 不再生成 refmap，@Shadow 找不到目标时编译照样成功，只有进游戏才抛
# InvalidMixinException / NoSuchMethodError。升级 MI 后必须跑一遍这个脚本，不要等运行时。
#
# 用法：
#   $env:MI_OLD_VER = '2.5.6'      # 可选，默认 2.5.6
#   $env:MI_NEW_VER = '2.5.14'     # 可选，默认读 gradle.properties 的 modern_industrialization_version
#   .\tools\check-mi-compat.ps1
#
# 退出码：0 = 全部通过；1 = 有断点。
# 需要 javap（JDK 21+）。jar 会缓存到 %TEMP%\mi-jars\x\<version>\，重复运行不再下载。
$ErrorActionPreference = 'Stop'

$repo = Split-Path $PSScriptRoot -Parent
$cache = "$env:TEMP\mi-jars"

function Get-MiVersion {
    $p = Join-Path $repo 'gradle.properties'
    foreach ($line in (Get-Content $p)) {
        if ($line -match '^\s*modern_industrialization_version\s*=\s*(\S+)') { return $Matches[1] }
    }
    throw "modern_industrialization_version not found in gradle.properties"
}

$newVer = if ($env:MI_NEW_VER) { $env:MI_NEW_VER } else { Get-MiVersion }
$oldVer = if ($env:MI_OLD_VER) { $env:MI_OLD_VER } else { '2.5.6' }

function Get-MiTree {
    param([string]$Version)
    $dir = "$cache\x\$Version"
    if (Test-Path "$dir\aztech\modern_industrialization\MI.class") { return $dir }
    New-Item -ItemType Directory -Force -Path $cache | Out-Null
    $jar = "$cache\Modern-Industrialization-$Version.jar"
    if (-not (Test-Path $jar)) {
        Write-Host "downloading MI $Version ..."
        Invoke-WebRequest -Uri "https://modmaven.dev/aztech/Modern-Industrialization/$Version/Modern-Industrialization-$Version.jar" `
            -OutFile $jar -UseBasicParsing -TimeoutSec 300
    }
    Expand-Archive -Path $jar -DestinationPath $dir -Force
    return $dir
}

Write-Host "MI compatibility check:  old=$oldVer  new=$newVer"
Write-Host ("=" * 70)

$oldRoot = Get-MiTree $oldVer
$newRoot = Get-MiTree $newVer

$scripts = @(
    @{ Name = 'API 成员断点';      Path = '_mi-api-compat.ps1' },
    @{ Name = 'mixin 注入点';      Path = '_mi-injection-audit.ps1' },
    @{ Name = '@Shadow 成员';      Path = '_mi-shadow-audit.ps1' },
    @{ Name = 'mixin 目标方法';    Path = '_mi-mixin-targets.ps1' },
    @{ Name = 'MIText 常量';       Path = '_mi-mitext-check.ps1' },
    @{ Name = '方法描述符漂移';    Path = '_mi-descriptor-drift.ps1' }
)

$failures = @()
foreach ($s in $scripts) {
    Write-Host ""
    Write-Host "### $($s.Name)"
    $p = Join-Path $PSScriptRoot $s.Path
    if (-not (Test-Path $p)) { Write-Host "  (missing $($s.Path))"; $failures += $s.Name; continue }
    # -Version is the shared contract; probes write through Write-Host, so merge every stream.
    $out = & $p -Version $newVer *>&1 | ForEach-Object { "$_" }
    $out | ForEach-Object { "  $_" }

    $joined = $out -join "`n"
    $bad = $false
    # 探针的统一成功串是 "PROBLEMS: none" / "MISSING: none" / "DRIFT: none"。
    # 只要出现了不带 "none" 的同名前缀，或者明确列出条目，就算失败。
    if ($joined -match 'PROBLEMS:\s*(?!none)\S') { $bad = $true }
    if ($joined -match 'MISSING:\s*(?!none)\S')  { $bad = $true }
    # 描述符漂移：只有被 @At/@Shadow 直接引用的方法漂移才算硬断点。getTooltips 的漂移是
    # 2.5.14 有意为之，且已在 LargeGasGeneratorBlockEntity 改到新签名，属于已处理项。
    $driftLines = $out | Where-Object { $_ -match '^\s*DRIFT:' }
    foreach ($d in $driftLines) {
        if ($d -notmatch '#getTooltips(\s|$)') { $bad = $true }
    }
    if ($bad) { $failures += $s.Name }
}

Write-Host ""
Write-Host ("=" * 70)
if ($failures.Count -eq 0) {
    Write-Host "MI COMPAT OK ($oldVer -> $newVer)"
    exit 0
} else {
    Write-Host "MI COMPAT FAILED: $($failures -join ', ')"
    Write-Host "注意：'API 成员断点' 会列出新增/改签名/删除的成员，其中被删除的那些只要源码里没有调用点就是安全的；"
    Write-Host "      其余几项才是会让 mixin 在启动时炸掉的硬断点。"
    exit 1
}
