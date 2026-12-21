# ============================================================
# Knownest Web Clipper 一键安装（HKCU 策略路径，通常无需管理员）
# 机制：写入 ExtensionInstallForcelist 策略，浏览器自动从 updates.xml
#       拉取 CRX 静默安装并持续自动更新。代价：浏览器显示「由贵单位管理」
#       徽章且扩展在浏览器内不可停用；卸载请运行 uninstall-clipper.ps1。
# 用法：powershell -ExecutionPolicy Bypass -File install-clipper.ps1 [-Browser chrome|edge|both]
#       若系统对策略蜂巢加固（实测某些机器 HKCU\Software\Policies 用户只读），
#       本脚本会引导一次 UAC 提权重写（同用户提权后写的仍是同一个 HKCU）。
# ============================================================
param(
  [ValidateSet('chrome', 'edge', 'both')]
  [string]$Browser = 'both',
  [string]$UpdateUrl = 'https://github.com/bugjc/knownest-releases/releases/latest/download/updates.xml',
  [switch]$Elevated
)

$ErrorActionPreference = 'Stop'
$ExtId = 'bbmhpdjeodgebananckocamcbodiddfh'
$Entry = "$ExtId;$UpdateUrl"

function Write-ForceList([string]$base, [string]$entry) {
  $keyPath = "$base\ExtensionInstallForcelist"
  if (-not (Test-Path $keyPath)) { New-Item -Path $keyPath -Force | Out-Null }

  # 安全合并：只追加/刷新本扩展条目，绝不触碰既有其他策略条目
  $already = $false
  $maxIndex = 0
  foreach ($p in (Get-ItemProperty -Path $keyPath).PSObject.Properties) {
    if ($p.Name -match '^\d+$') {
      $i = [int]$p.Name
      if ($i -gt $maxIndex) { $maxIndex = $i }
      if ($p.Value -like "$ExtId;*") {
        $already = $true
        if ($p.Value -ne $entry) { Set-ItemProperty -Path $keyPath -Name $p.Name -Value $entry }
      }
    }
  }
  if ($already) {
    Write-Host "[$base] 已安装（更新地址已刷新为 $UpdateUrl）"
  }
  else {
    $newName = [string]($maxIndex + 1)
    New-ItemProperty -Path $keyPath -Name $newName -Value $entry -PropertyType String -Force | Out-Null
    Write-Host "[$base] 已写入策略条目 $newName"
  }
}

$Targets = switch ($Browser) {
  'chrome' { , 'HKCU:\Software\Policies\Google\Chrome' }
  'edge' { , 'HKCU:\Software\Policies\Microsoft\Edge' }
  default { 'HKCU:\Software\Policies\Google\Chrome', 'HKCU:\Software\Policies\Microsoft\Edge' }
}

try {
  foreach ($base in $Targets) { Write-ForceList $base $Entry }
}
catch [System.UnauthorizedAccessException], [System.Security.SecurityException] {
  if ($Elevated) { throw }
  Write-Host '本机对注册表策略蜂巢做了加固（当前用户只读），需要一次管理员授权。'
  Write-Host '即将弹出 UAC 提权窗口，请在弹窗中点「是」……'
  $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Browser', $Browser, '-UpdateUrl', $UpdateUrl, '-Elevated')
  $proc = Start-Process powershell -Verb RunAs -ArgumentList $argList -Wait -PassThru
  if ($proc.ExitCode -ne 0) {
    Write-Host '提权后仍失败。可改用手动安装档：官网下载 zip → chrome://extensions 开发者模式加载（见下载页教程）。'
    exit 1
  }
  exit 0
}

Write-Host ''
Write-Host '完成。请完全退出并重新打开浏览器以加载扩展（策略变更在重启后生效）。'
Write-Host '预期现象：浏览器出现「由贵单位管理」提示；卸载请运行 uninstall-clipper.ps1。'
