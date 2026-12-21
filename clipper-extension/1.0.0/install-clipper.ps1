# ============================================================
# Knownest Web Clipper 一键安装（HKLM 机器级策略）
# 机制：写 HKLM ExtensionInstallForcelist，浏览器自动从 updates.xml
#       拉取 CRX 静默安装并持续自动更新。代价：浏览器显示「由贵单位管理」
#       徽章且扩展在浏览器内不可停用；卸载请运行 uninstall-clipper.ps1。
# 为何必须管理员：Chromium/Edge 的第三方策略缓解会把「用户级（HKCU）」
#       强装策略标记 [BLOCKED] 拒绝安装（浏览器安全设计），机器级（HKLM）
#       是唯一受支持的静默强装通道——UAC 一次授权是机制固有成本。
# 用法：powershell -ExecutionPolicy Bypass -File install-clipper.ps1 [-Browser chrome|edge|both]
#       非管理员运行会自动弹 UAC 提权重跑（提权后写的是机器级 HKLM）。
# 顺带清理：旧版本（v1.0.0 初版）写入的 HKCU 残留条目一并移除。
# ============================================================
param(
  [ValidateSet('chrome', 'edge', 'both')]
  [string]$Browser = 'both',
  [string]$UpdateUrl = 'https://github.com/bugjc/knownest-releases/releases/latest/download/updates.xml',
  [switch]$Elevated
)

$ExtId = 'bbmhpdjeodgebananckocamcbodiddfh'
$Entry = "$ExtId;$UpdateUrl"

function Test-IsAdmin {
  ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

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

function Remove-LegacyHkcu([string]$base) {
  # 清理初版误写 HKCU 的残留（被浏览器 [BLOCKED] 标记的无效条目）
  $keyPath = "$base\ExtensionInstallForcelist"
  if (-not (Test-Path $keyPath)) { return }
  foreach ($p in (Get-ItemProperty -Path $keyPath).PSObject.Properties) {
    if ($p.Name -match '^\d+$' -and $p.Value -like "$ExtId;*") {
      Remove-ItemProperty -Path $keyPath -Name $p.Name
      Write-Host "[$base] 已清理 HKCU 残留条目 $($p.Name)"
    }
  }
}

if (-not $Elevated -and -not (Test-IsAdmin)) {
  Write-Host '需要一次管理员授权（机器级策略写 HKLM——用户级策略会被浏览器标记 [BLOCKED] 拒装）。'
  Write-Host '即将弹出 UAC 提权窗口，请在弹窗中点「是」……'
  $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Browser', $Browser, '-UpdateUrl', $UpdateUrl, '-Elevated')
  $proc = Start-Process powershell -Verb RunAs -ArgumentList $argList -Wait -PassThru
  # 提权子进程输出不可见——回读其转录日志保持可观测
  $log = Join-Path $env:TEMP 'clipper-install-elevated.log'
  if (Test-Path $log) { Get-Content $log | ForEach-Object { Write-Host "  [elevated] $_" } }
  if ($proc.ExitCode -ne 0) {
    Write-Host '提权未完成或失败。可改用手动安装档：官网下载 zip → chrome://extensions 开发者模式加载（见下载页教程）。'
    exit 1
  }
  exit 0
}

if (-not (Test-IsAdmin)) { Write-Host '错误：-Elevated 运行但仍无管理员权限，检查环境。'; exit 1 }

# 提权子进程全程转录（黑盒→可观测）
Start-Transcript -Path (Join-Path $env:TEMP 'clipper-install-elevated.log') -Force | Out-Null

$MachineTargets = switch ($Browser) {
  'chrome' { , 'HKLM:\SOFTWARE\Policies\Google\Chrome' }
  'edge' { , 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' }
  default { 'HKLM:\SOFTWARE\Policies\Google\Chrome', 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' }
}
$UserTargets = switch ($Browser) {
  'chrome' { , 'HKCU:\Software\Policies\Google\Chrome' }
  'edge' { , 'HKCU:\Software\Policies\Microsoft\Edge' }
  default { 'HKCU:\Software\Policies\Google\Chrome', 'HKCU:\Software\Policies\Microsoft\Edge' }
}

foreach ($base in $MachineTargets) { Write-ForceList $base $Entry }
foreach ($base in $UserTargets) { Remove-LegacyHkcu $base }

# 策略完整性加固：Chromium 校验敏感策略键「非管理主体不可写」，继承的宽松 ACE
# （Authenticated Users 可写）会让策略值被标记 [BLOCKED] 拒装——收紧浏览器策略
# 子树 ACL（只动本键子树，不动整个 Policies 树）：非管理主体降为只读。
try {
  function Harden-PolicyKey([string]$path) {
    if (-not (Test-Path $path)) { return }
    # 整表重建 DACL（SID 构造零名字翻译——逐条手术会撞 capability SID 的
    # 「未能转换部分或所有标识引用」，转录实证）。保留：SYSTEM/Admins 全控、
    # 认证用户只读、ALL APPLICATION PACKAGES 只读；其余（含受限 capability SID）放弃。
    $sidSystem = New-Object System.Security.Principal.SecurityIdentifier('S-1-5-18')
    $sidAdmins = New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-544')
    $sidAuthUsers = New-Object System.Security.Principal.SecurityIdentifier('S-1-5-11')
    $sidApps = New-Object System.Security.Principal.SecurityIdentifier('S-1-15-2-1')
    $newAcl = New-Object System.Security.AccessControl.RegistrySecurity
    foreach ($sid in @($sidSystem, $sidAdmins)) {
      [void]$newAcl.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule($sid, 'FullControl', 'ContainerInherit', 'None', 'Allow')))
    }
    foreach ($sid in @($sidAuthUsers, $sidApps)) {
      [void]$newAcl.AddAccessRule((New-Object System.Security.AccessControl.RegistryAccessRule($sid, 'ReadKey', 'ContainerInherit', 'None', 'Allow')))
    }
    $newAcl.SetAccessRuleProtection($true, $false) # 独立 ACL，不再继承宽松父链
    Set-Acl -Path $path -AclObject $newAcl
    # 子键（ExtensionInstallForcelist 等）沿用独立 ACL，不再继承父链宽松 ACE
    Get-ChildItem -Path $path -Recurse 2>$null | ForEach-Object { Set-Acl -Path $_.PSPath -AclObject $newAcl }
    Write-Host "[$path] 策略键 ACL 已整表重建（SYSTEM/Admins 全控·其余只读·断继承）"
  }

  foreach ($base in $MachineTargets) { Harden-PolicyKey $base }
}
catch {
  Write-Host "加固失败: $($_.Exception.GetType().Name): $($_.Exception.Message)"
  Stop-Transcript | Out-Null
  exit 2
}

Stop-Transcript | Out-Null
Write-Host ''
Write-Host '完成。请完全退出并重新打开浏览器以加载扩展（策略变更在重启后生效）。'
Write-Host '预期现象：浏览器出现「由贵单位管理」提示；卸载请运行 uninstall-clipper.ps1。'
