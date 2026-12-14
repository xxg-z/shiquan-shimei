# 十全十美 · 自制的安卓手机小游戏

[![Platform](https://img.shields.io/badge/platform-Android%20%E6%89%8B%E6%9C%BA-3ddc84?logo=android&logoColor=white)](#)
[![Engine](https://img.shields.io/badge/engine-Godot%204.6-478cbf?logo=godotengine&logoColor=white)](#)
[![Language](https://img.shields.io/badge/language-GDScript-f7a41d)](#)
[![License](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

一个**个人独立制作的安卓手机小游戏**：只装一个 APK 就能在手机上玩，竖屏、单指触屏操作。在 10×16 的数字盘上框出一个矩形，让框里所有数字加起来**刚好等于 10**，松手就能把它们全部消掉。90 秒一局，比拼谁消掉的数字多。

策划、程序、界面、图标、音效、背景音乐全部由我自己完成：用 **Godot 4.6 + GDScript** 开发，不依赖任何第三方插件，界面和音频全部由代码生成，仓库里不包含任何从网上下载的素材。

![游戏预览](docs/preview.png)

## 为什么说它是「自制安卓小游戏」

- **为安卓手机而做**：720×1280 竖屏设计，开启 `pointing/emulate_touch_from_mouse` 与触摸事件，按住拖动即可框选；适配全面屏沉浸式显示，消除和结束时调用手机震动反馈。
- **能直接装到手机**：仓库自带配好的 Android 导出预设（竖屏、只打包 `arm64-v8a`、包名 `com.zijun.maketen`），在 Godot 里点导出就能得到 `build/maketen.apk`，发到手机上安装即可游玩。
- **一个人完成全部内容**：玩法与程序、起始页 / 游戏 / 结算界面、粒子与抖动动画、存档、背景音乐与音效合成、应用图标，全部是原创自制。
- **零第三方依赖**：只用 Godot 标准版，没有外部插件、没有打包字体、没有任何下载素材，克隆下来就能跑、能导出。

## 玩法

- 棋盘是 **10 列 × 16 行**，每格是 1–9 的随机数字。
- 手指按住一个数字，拖到另一个格子，框出一个**长方形或正方形**（松手位置就是矩形的右下角 / 左上角）。
- 框里**所有非空数字的和刚好等于 10** → 松手后全部消除，每个数字得 **1 分**。
  - 已经消掉的位置是空位，相当于 0，框选时可以跨过，也可以框进矩形里；空格不计分。
  - 消除后数字消失、原地留空，其它数字**不会下落，也不会补新数字**。
- 拖动时下方会实时显示当前框内数字之和，选框颜色也会变：
  - 黄色 = 和还不够 10；
  - 红色 = 已经超过 10；
  - 绿色 = 刚好等于 10，松手即可消除。
- 框选不合法时松手会抖动一下并轻微震动（真机）。
- **一局 90 秒**，顶部时间条会从绿色 → 黄色 → 红色。时间到弹出结算面板，显示本局得分；打破纪录会提示「新纪录！」。
- 最高分自动保存在本地（`user://maketen.save`），下次打开还在。
- 消除时有粒子飞散 + 音效，全程有可循环的背景音乐。

## 在电脑上先跑起来

1. 下载 **Godot 4.6 标准版**（不需要 .NET 版）：<https://godotengine.org/download/windows/>
2. 打开 Godot 项目管理器 → **导入** → 选择本仓库根目录的 `project.godot` → **导入并编辑**。
3. 按 **F5** 运行。电脑上会打开一个 405×720 的竖窗口，用鼠标拖动就等于手指拖动。

> 实测环境：Godot 4.6.stable，GL Compatibility 渲染，Windows。用更新的 4.x 版本打开时如果提示版本不同，点确定继续一般也能跑。

## 打包成安卓 APK 装到手机

仓库里的 `export_presets.cfg` 已经配好一个 Android 预设：竖屏、只打包 arm64-v8a、包名 `com.zijun.maketen`、导出到 `build/maketen.apk`，导出后就是可以直接装到安卓手机上的安装包。

导出前需要在本机准备三样东西（只需配置一次）：

1. **JDK 17**；
2. **Android SDK**：SDK Manager 里装 Android SDK Platform-Tools、Build-Tools、Command-line Tools；
3. **Godot 导出模板**：编辑器 → 编辑器 → 管理导出模板 → 下载安装。

然后在 **编辑器 → 编辑器设置 → Export → Android** 里填好 `Java SDK Path` 和 `Android SDK Path`，再打开 **项目 → 导出 → Android → 导出项目**，保存为 `build/maketen.apk`。

- 首次导出用 debug 签名就能装到手机（`adb install -r build/maketen.apk`，或把 apk 发到手机点开允许「安装未知应用」）。
- 想长期升级不丢存档，建议自己用 `keytool` 生成一个 keystore，在导出窗口的 Options 里填好。**keystore 和密码不要提交到仓库**（`.gitignore` 已忽略 `*.keystore` / `*.jks`）。
- 更多细节见官方文档：<https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html>

## 项目结构

```
project.godot            工程配置（竖屏 720×1280、GL Compatibility、应用名「十全十美」）
main.tscn                主场景，只有一个挂了 main.gd 的 Control
icon.svg                 应用图标（项目自绘）
scripts/
  main.gd                起始页 / 游戏 / 结算界面、HUD、计时、存档、音频
  board.gd               棋盘：绘制、拖拽框选、求和判定、消除粒子、提示求解
assets/
  bgm.ogg                背景音乐（程序合成，76.8 秒，可无缝循环）
  pop.wav                消除音效（程序合成，0.17 秒）
  cell.png               数字背后的圆角方块贴图
  *.import               Godot 资源导入配置（需要提交）
tools/
  make_audio.py          重新生成 bgm.ogg / pop.wav 的脚本
docs/                    预览截图
```

界面没有用场景文件摆节点，全部由 `main.gd` 的 `_layout()` 用代码生成，想调布局直接改数字即可。

应用名在 `project.godot` 的 `config/name`，安装到手机后桌面显示的名字在 `export_presets.cfg` 的 `package/name`。

## 自定义

| 想改什么 | 改哪里 |
|---|---|
| 起始页标题 | `scripts/main.gd` 的 `GAME_TITLE`（应用名在 `project.godot` 的 `config/name` 和 `export_presets.cfg` 的 `package/name`） |
| 一局时长 | `scripts/main.gd` 的 `ROUND_TIME`（现在 90.0 秒） |
| 行列数 | `scripts/board.gd` 的 `COLS` / `ROWS`（现在 10 / 16） |
| 目标数（比如凑 15） | `scripts/board.gd` 的 `TARGET`，同时把 `_rand_num()` 的范围调大 |
| 数字范围 | `scripts/board.gd` 的 `_rand_num()`，现在是 `randi_range(1, 9)` |
| 背景 | 在 `assets/` 放一张 `bg.jpg` / `bg.png`，`main.gd` 会自动加载并压暗（起始页背景是 `home.jpg` / `home.png`）；都没有时用内置的浅色渐变 |
| 数字背后的样子 | `scripts/board.gd` 的 `CELL_TEX_PATH`（格子贴图）、`CELL_TEX_SCALE`、`CELL_ROUND`、`DRAW_CELLS` |
| 选中 / 数字配色 | `scripts/board.gd` 顶部的 `C_SEL` `C_SEL_OK` `C_SEL_BAD` `C_NUM_ON_BG` 等 |
| 得分规则 | `scripts/main.gd` 的 `_on_solved()`，现在是 `score += count` |
| 音量 | `scripts/main.gd` 的 `BGM_VOLUME_DB` / `SFX_VOLUME_DB` |
| 音效音高抖动 | `scripts/main.gd` 的 `_play_pop()` |
| 震动反馈 | `scripts/main.gd` 的 `Input.vibrate_handheld(...)` |
| 替换音乐 / 音效 | 把同名文件覆盖到 `assets/bgm.ogg`、`assets/pop.wav` 即可 |

## 音频与版权说明

本仓库内的全部素材均为项目原创或由项目代码生成，**不包含任何从网络下载的音乐、图片或字体**：

- `assets/bgm.ogg`、`assets/pop.wav`：由 [`tools/make_audio.py`](tools/make_audio.py) 使用 `numpy` / `scipy` / `soundfile` 从零合成（背景音乐为原创的 C 大调五声音阶小曲，100 BPM、32 小节、首尾无缝循环；消除音效为合成的短促「叮」声）。脚本随仓库一起开源，可随时复现或改成你喜欢的旋律：

  ```bash
  pip install numpy scipy soundfile
  python tools/make_audio.py
  ```

- `icon.svg`：纯手写 SVG。
- `assets/cell.png`：项目自带的纯白圆角方块贴图。
- 界面中文使用系统字体（`SystemFont`），不打包任何字体文件。

以上原创素材与代码一起按 **MIT License** 发布，可自由使用、修改和分发。如果你要替换成自己的音乐或图片，请确认素材的授权允许你公开分发。

> 历史说明：早期版本曾使用一首从网上下载的曲子作为背景音乐，为避免版权风险已彻底移除，替换为上面的原创合成音乐。

## 说明与可扩展方向

- `scripts/board.gd` 里已经写好了 `show_hint()`（高亮一个面积最小的可行矩形）和 `reshuffle_remaining()`（重排剩余数字），目前界面上还没有放对应按钮，想加的话在 `main.gd` 里加两个按钮调用即可。
- 没有失败条件，时间到就结算；一直有数字可消时可以一直拿分。
- 消到没有可行解时目前只能等时间结束，或自行接入 `reshuffle_remaining()`。

## License

[MIT](LICENSE)
