# 十全十美

自制的安卓手机小游戏，用 Godot 4.6 + GDScript 写的凑十消除。已经导出 APK 装到安卓手机上跑过，身边几个同学也玩过一阵子，比较容易一玩就停不下来，所以顺手开源出来。

![预览](docs/preview.png)

## 玩法

- 棋盘 10 列 × 16 行，每格是 1–9 的随机数字。
- 手指按住一个数字拖到另一格，框出一个矩形（松手的位置就是矩形的对角）。
- 框里所有非空数字加起来刚好等于 10 就能消，每消掉一个数字得 1 分；空格当 0，可以跨过去，但不计分。
- 消掉的位置留空，其他数字不动，不会下落也不会补新数字。
- 一局 90 秒，时间到了弹结算，最高分存在本地。
- 每局有 3 次提示、2 次洗牌。提示会用绿框标出一个面积最小的可行矩形，洗牌只重排剩下的数字。
- 拖动过程中下方会实时显示当前框里的和：黄框不够 10，红框超了，绿框刚好，松手即消。

## 在电脑上运行

1. 装 Godot 4.6 标准版：<https://godotengine.org/download/windows/>
2. 项目管理器里导入根目录的 `project.godot`，按 F5。
3. 电脑上会开一个 405×720 的竖窗口，鼠标拖动就等于手指拖动。

实测环境是 Godot 4.6.stable，GL Compatibility 渲染。

## 打包 APK

`export_presets.cfg` 里已经配好 Android 预设：竖屏、只打 arm64-v8a、包名 `com.zijun.maketen`，导出路径 `build/maketen.apk`。

本机需要准备 JDK 17、Android SDK（Platform-Tools、Build-Tools、Command-line Tools）和对应版本的导出模板，并在编辑器设置 → Export → Android 里填好 Java SDK 和 Android SDK 路径。然后项目 → 导出 → Android 导出即可。

- debug 签名就能装上手机正常玩：`adb install -r build/maketen.apk`，或者直接把 apk 发到手机点开安装。
- 要长期覆盖升级的话自己用 `keytool` 生成一个 keystore，在导出窗口的 Options 里填上。keystore 和密码别提交（`.gitignore` 已忽略）。
- 官方文档：<https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html>

## 代码结构

```
project.godot          工程配置，竖屏 720×1280，GL Compatibility
main.tscn              主场景，只挂了一个 main.gd
icon.svg               应用图标
scripts/
  main.gd              主流程：组装界面、计时计分、提示/洗牌按钮的触摸判断、存档
  board_model.gd       棋盘逻辑（纯数据，不含任何节点）：网格、二维前缀和、找解、消除、洗牌
  board_view.gd        棋盘显示：拖拽框选、选框绘制、消除粒子、抖动动画
  hud.gd               顶部得分/最高分/提示语/时间条，以及中间的轻提示
  home_screen.gd       起始页
  over_screen.gd       结算页
  ui_style.gd          系统字体主题、Label/Button/StyleBox 的统一样式
  game_audio.gd        背景音乐循环和消除音效
assets/
  bgm.ogg              背景音乐，程序合成，76.8 秒，无缝循环
  pop.wav              消除音效，程序合成，0.17 秒
  cell.png             数字背后的圆角方块贴图
  *.import             Godot 资源导入配置
tools/
  make_audio.py        重新生成 bgm.ogg / pop.wav
docs/                  预览截图
```

棋盘逻辑和界面是分开的。`BoardModel` 继承 `RefCounted`，不碰节点也不碰绘制，`BoardView` 只负责把 model 的数据画出来和接收触摸。这样逻辑可以脱离窗口单独跑，改规则也不用动界面代码。

## 几个实现上的点

- 框选求和用二维前缀和。`BoardModel` 每次盘面变化后重建一次前缀和表，拖动时任意矩形的和、空格数都是 O(1) 查表得到，不然手指每移一格都要重扫整个矩形。
- 提示的找解 `find_solution()` 按矩形面积从小到大枚举所有宽度和位置，返回找到的第一个，所以提示给的是最不占地方的那种解。面积从 2 开始枚举，单格最大是 9 凑不出 10。
- 按钮点击没走 Button 的信号。最早在手机上用 Button 的点击总觉得不太跟手，后来统一改成在各层自己判断触摸坐标落在不在按钮矩形里，同时用 0.3~0.4 秒的冷却避免手指触摸和系统模拟出来的鼠标事件重复触发。
- 计时有细微的帧误差就直接用 `_process(delta)` 累加，时间条按剩余比例换颜色（>33% 绿，>16% 黄，再低红）。
- 界面全部用代码生成，没有摆场景文件。`ui_style.gd` 里把字体、按钮三态样式、圆角 StyleBox 收在一起，各页面直接调。
- 音频在 `game_audio.gd` 里加载，BGM 选了 ogg 自动循环，消除音效每次随机 0.94~1.14 的音高，连续消除听起来不会太机械。

## 踩过的坑

- 最早背景音乐是网上找的曲子，后来考虑到版权问题删掉了，改成用 Python（numpy + soundfile）程序合成，脚本留在 `tools/make_audio.py`，旋律和音色都是自己定的。
- 起始页和结算页一开始把全屏遮罩设成拦截触摸，结果按钮点不动——遮罩层把事件吃掉了，改成 IGNORE 让父节点自己处理才正常。
- 导出预设里原来指向几张不存在的启动图标，导出时会报错，清空后走默认图标。
- 同一个包名换了签名再装，手机会提示「应用未安装」，要先卸载旧版（存档也会一起清掉），所以签名最好一开始就固定下来。
- 手机上顶部容易被状态栏/刘海挡住一部分，目前是把 HUD 的 top 留得比较大，没做安全区适配。

## 已知的不足

- 没有处理安卓返回键和切后台：按返回键会直接退出，切后台时计时还会继续走。后面想补上回首页/暂停。
- 平板和折叠屏没专门适配，主要是按手机竖屏比例写的。
- 棋盘上没有可消的矩形时不会自动洗牌，得自己点洗牌或者等时间结束。
- 提示和洗牌次数固定，没有设置项。

## 音频与许可

- `assets/bgm.ogg` 和 `assets/pop.wav` 由 `tools/make_audio.py` 合成，是本项目的原创内容。要改旋律可以改脚本重跑：

  ```bash
  pip install numpy scipy soundfile
  python tools/make_audio.py
  ```

- `icon.svg` 是手写的 SVG，`cell.png` 是项目自带的贴图；中文使用系统字体，没有打包字体文件。
- 代码和素材以 MIT 许可发布，见 [LICENSE](LICENSE)。
