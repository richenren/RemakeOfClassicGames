# 《镇邪录》sprite-gen 使用与 Agent 接力

本项目已经用 `sprite-gen 4.4.0` 和 Codex 生成并取回一张透明 PNG。后续从普通行尸单方向动画开始，先交付待机和行走预览，再按用户确认的质量扩到四向。样本规格和验收项以 [AI 美术资产生产技术验证 Spec](../镇魔录_AI美术资产生产技术验证Spec_v1.1.md) 为准。

## 开工前确认

| 风险 | 处理方式 | 是否阻塞 |
| --- | --- | --- |
| 高 · 账号计费与参考图外传 | 使用已验证的 ChatGPT 登录，显式指定 `--provider codex`。现有项目图只有在确认允许上传后才作为云端参考。额度或权限不足时保留报错，等待处理。 | 阻塞相关生成 |
| 中 · 工程与产物覆盖 | 每次生成使用 `art_poc/` 下的新版本目录。Godot 验证使用独立场景，正式资产接入等用户确认。 | 独立 PoC 可继续 |
| 中 · 动画质量与性能 | 先验收单方向的步态、造型和锚点。透明特效在深浅底上观察，性能数据按实测设备记录。 | 样本未通过时暂缓扩批 |

## 1. 当前环境和实测记录

| 项目 | 实测环境 |
| --- | --- |
| 工作区 | `D:\E\project_codes\LLM\myGames\llm-games` |
| sprite-gen 源码 | `D:\E\project_codes\LLM\myGames\开源工具\sprite-gen` |
| 固定版本 | `4.4.0`，commit `18e8d74fb9635bfa928109838d539728e4325929` |
| 启动入口 | 工作区内 `.venv-sprite-gen\sprite-gen.ps1`，Python 3.13.13、Pillow 13.0.0、NumPy 2.5.5 |
| Godot | `D:\D\worktool\godot\Godot_v4.5.1-stable_win64_console.exe`，已验证版本命令 |

2026-12-03 的静态图实测使用纯文字提示，经 Codex 返回一张 1312×1199 的 RGBA PNG。命令耗时约 55 秒，文件可解码，四角 alpha 均为 0。 [实测图片](../art_poc/sprite-gen-smoke/smoke.png) · [原始生成报告](../art_poc/sprite-gen-smoke/generation.json)

动画的 `prepare` 已用本地示例验证，可以产出 192×192、待机 4 帧、行走 8 帧的请求和布局。行尸图集、火球爆炸、净化法坛、独立 Godot 场景及 A1–D3 验收仍待实测。`framemill` 是条件备用路线，启用时需要 Blender 4.2+ 和已有的合规带动画模型。

## 2. 启动与单张出图

先在项目根目录检查 CLI 和登录类型。启动脚本仅在当前进程优先查找原生 `codex.exe`，用来避开本机 PATH 里返回 126 的 Volta 启动器。

```powershell
Set-Location -LiteralPath 'D:\E\project_codes\LLM\myGames\llm-games'
$sprite = '.\.venv-sprite-gen\sprite-gen.ps1'
& $sprite gen --help

$nativeCodex = (Get-Command codex.exe -CommandType Application -ErrorAction Stop).Source
$loginStatus = (& $nativeCodex login status 2>&1 | Out-String)
if ($LASTEXITCODE -ne 0 -or $loginStatus -notmatch 'logged in (using|with) ChatGPT') {
    throw '需要可用的 Codex ChatGPT 登录。'
}
```

要新做一张静态素材时，替换提示词和文件名，使用新目录。需要复核时可以先查看上一节的产物。

```powershell
$out = "art_poc\item_$(Get-Date -Format 'yyyyMMdd-HHmmss')"
New-Item -Path $out -ItemType Directory -ErrorAction Stop | Out-Null

& $sprite gen --provider codex --transparent --keep-session `
  --prompt 'A single bronze ritual bell, stylized 2D game sprite, fully visible, centered, transparent background, no text or shadow.' `
  --workdir "$out\codex-work" `
  --out "$out\bell.png" --report "$out\generation.json"
```

打开 PNG 检查透明边缘，并查看报告的 `provider`、`extra.auth_source`、耗时和 alpha 数据。需要基于参考图生成时，用 `--ref` 传入已获准的图片路径。

## 3. 普通行尸单方向动画

选一张已确认的全身正面参考图。脚底完整入画，姿态和俯视倾角与游戏一致。将下面的配置保存为 `art_poc/walker-request.json`。帧率供试播时调整。

```json
{
  "cell": {"width": 192, "height": 192},
  "fit": {"align_y": "bottom"},
  "states": {
    "idle": {"frames": 4, "fps": 4, "loop": true, "action": "Front view at the reference angle. Subtle torso sway, feet fixed."},
    "walk": {"frames": 8, "fps": 8, "loop": true, "action": "Front view at the reference angle. Alternating footsteps, steady stride."}
  }
}
```

替换参考图路径并检查输出目录尚未使用，然后从项目根目录逐条运行。每一步成功后继续下一步。

```powershell
$base = 'D:\素材\行尸正面参考.png'
$run = 'art_poc\walker-front-v01'

& $sprite prepare --out-dir $run --character-id walker `
  --base-image $base --request 'art_poc\walker-request.json'
& $sprite gen-set --run-dir $run --provider codex --concurrency 1
& $sprite extract --run-dir $run
& $sprite compose-atlas --run-dir $run
& $sprite compose-gif --run-dir $run --out-dir "$run\previews"
```

`gen-set` 每个状态生成一条图带，因此这个例子通常有两次图像生成。已有合格图带和报告时，同一任务目录可以继续处理。要改参考或配置时创建新版本目录，便于比较和回退。

- 交付参考图及其来源、`sprite-request.json`、`sprite-sheet-alpha.png`、`manifest.json`、预览 GIF 和生成报告。
- 检查待机循环、行走时左右脚交替、足底锚点、服装和比例一致性。单方向通过后再做其余三个方向。四向分别制作，保留装备的左右差异。
- Godot 测试场景可放在独立的 `game/art_poc/`。从 `manifest.json.frame_layout` 读取帧矩形，按实际循环类型播放。分别记录 headless 导入、GUI 观察和压力档结果，Android 真机数据单独记录。

火球样本使用 8–12 帧并播放一次。法坛样本用稳定底图与 8–12 帧循环发光层。两者分别记录深底、浅底和战场底色中的透明边沿和可读性。 [样本与验收要求](../镇魔录_AI美术资产生产技术验证Spec_v1.1.md#3-执行步骤)

## 4. 缺少本地环境时恢复

`.venv-sprite-gen` 是本地环境。另一台机器或新的工作区需要重新创建。先确认源码路径和待安装的 commit，使用新建环境单独安装依赖。若已有完整的环境和启动脚本，直接运行第 2 节的检查。

```powershell
$repo = (Get-Location).Path
$source = 'D:\E\project_codes\LLM\myGames\开源工具\sprite-gen'
$commit = '18e8d74fb9635bfa928109838d539728e4325929'
$envDir = Join-Path $repo '.venv-sprite-gen'
$archive = Join-Path $envDir 'source-18e8d74.zip'
$stage = Join-Path $envDir 'source-18e8d74'

if (Test-Path -LiteralPath $envDir) { throw '目标环境目录已存在，请使用新目录。' }
python -I -B -m venv $envDir
if ($LASTEXITCODE -ne 0) { throw '无法创建独立环境。' }

Push-Location -LiteralPath $source
try {
    git archive --format=zip "--output=$archive" $commit
    if ($LASTEXITCODE -ne 0) { throw '无法导出固定版本的源码。' }
} finally {
    Pop-Location
}
Expand-Archive -LiteralPath $archive -DestinationPath $stage -ErrorAction Stop

$pythonExe = Join-Path $envDir 'Scripts\python.exe'
& $pythonExe -I -B -m pip --isolated --disable-pip-version-check --no-cache-dir install `
  --only-binary=:all: --index-url https://pypi.org/simple `
  'setuptools==84.2.1' 'Pillow==13.0.0' 'numpy==2.5.5'
if ($LASTEXITCODE -ne 0) { throw '依赖安装失败。' }

& $pythonExe -I -B -m pip --isolated --disable-pip-version-check install `
  --no-index --no-build-isolation --no-deps $stage
if ($LASTEXITCODE -ne 0) { throw 'sprite-gen 安装失败。' }
& $pythonExe -I -B -m pip --isolated --disable-pip-version-check check
```

将以下内容保存为新环境根目录下的 `sprite-gen.ps1`，随后按第 2 节验证。

```powershell
$codexExecutable = Get-Command codex.exe -CommandType Application -ErrorAction Stop
$originalPath = $env:Path

try {
    $codexDirectory = Split-Path -Parent $codexExecutable.Source
    $env:Path = "$codexDirectory;$originalPath"
    & (Join-Path $PSScriptRoot 'Scripts\sprite-gen.exe') @args
    $spriteGenExitCode = $LASTEXITCODE
} finally {
    $env:Path = $originalPath
}

exit $spriteGenExitCode
```

如果沙箱内切换到外部源码目录失败，将 `git archive` 那条命令的工作目录直接设为源码目录，ZIP 仍输出到项目内。遇到 PyPI DNS 失败时，只为官方 PyPI 依赖下载申请所需权限。Codex 生成需要联网并写入自己的会话和图片缓存。若遇到 `cannot create Codex generated-images dir`，只为这次生成请求所需的权限。遇到账户额度或登录错误，记录状态并暂停生成。

## 5. 给接手 Agent 的说明

> 在同一工作区接手《镇邪录》素材 PoC。先读取本说明、Spec 和当前仓库指令，用 `git status --short` 核对已有改动，再用 `.venv-sprite-gen\sprite-gen.ps1 gen --help` 检查现有环境。查看 `art_poc/sprite-gen-smoke/generation.json` 继承静态图实测证据。将已有产物留在原目录。
>
> 下一步只做普通行尸正面待机 4 帧和行走 8 帧。用我提供或确认可以上传的全身参考图，通过现有 ChatGPT 登录生成。产物放入 `art_poc` 的新目录，交付图集、manifest、GIF 和逐项验收记录。先给我看预览，确认后再扩到四向。额度或权限不足时保留报错，继续可独立执行的本地检查。

每次交接记录所用参考和使用权限、工具 commit、生成后端、命令、产物目录、验收证据和下一条可执行步骤。按 Spec 记录 `PASS`、`FAIL` 或 `NOT TESTED`。
