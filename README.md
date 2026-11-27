# TinyFarmRPG

**TinyFarmRPG** 是一个使用 EnTT, SDL3, OpenGL, RmlUi, Lua (Sol2), Effekseer, MiniAudio, FreeType, glm, ImGui, nlohmann-json 和 Tiled 开发的跨平台 C++ 农场 JRPG 游戏demo。

## 操作说明

- 移动：`W/A/S/D` 或方向键 `↑/←/↓/→`
- 使用工具/物品：`鼠标左键`
- 取消工具/物品选择：`鼠标右键`
- 交互（对话/调查）：`F`
- 角色灯光切换（夜晚有效）：`L`
- 暂停：`P` 或 `Esc`
- 菜单（物品栏）：`I`；直达页签：`C` 装备 / `J` 任务 / `M` 地图 / `O` 设置
- 快捷栏：`Tab`
- 快捷栏选槽：`1` ~ `0`（对应 1~10）
- 菜单确认/取消：`Enter`/`Space`、`Esc`
- 操作提示栏开关：`F1`
- 镜头缩放/重置：`鼠标滚轮/中键`
- 引擎层调试UI：`F5`
- 游戏层调试UI：`F6`
- 支持手柄操作：左摇杆/十字键移动，`A` 确认/使用，`B` 取消，`X` 交互，`Y` 快捷栏，`LB/RB` 切换快捷栏槽位，`Start` 暂停，`Back` 菜单

## 游戏截图

<img src="https://theorhythm.top/gamedev/TFR/screen_shot_tfr1.webp" style='width: 640px;'/>
<img src="https://theorhythm.top/gamedev/TFR/screen_shot_tfr2.webp" style='width: 640px;'/>
<img src="https://theorhythm.top/gamedev/TFR/screen_shot_tfr3.webp" style='width: 640px;'/>
<img src="https://theorhythm.top/gamedev/TFR/screen_shot_tfr4.webp" style='width: 640px;'/>

## 第三方库

- [EnTT](https://github.com/skypjack/entt)
- [SDL3](https://github.com/libsdl-org/SDL)
- [RmlUi](https://github.com/mikke89/RmlUi)
- [Lua](https://www.lua.org/)
- [Sol2](https://github.com/ThePhD/sol2)
- [Effekseer](https://github.com/effekseer/Effekseer)
- [MiniAudio](https://miniaud.io/)
- [FreeType](https://github.com/freetype/freetype)
- [HarfBuzz](https://github.com/harfbuzz/harfbuzz)
- [glm](https://github.com/g-truc/glm)
- [ImGui](https://github.com/ocornut/imgui)
- [stb](https://github.com/nothings/stb)
- [nlohmann-json](https://github.com/nlohmann/json)
- [spdlog](https://github.com/gabime/spdlog)
- [GoogleTest](https://github.com/google/googletest)

## 构建指南

项目使用 CMake 预设构建（需要 CMake 3.21+ 与支持 C++20 的编译器，推荐安装 [Ninja](https://ninja-build.org/)）。缺失的依赖项将在首次配置时通过 CMake FetchContent 自动下载（需要联网）：

```bash
git clone https://github.com/WispSnow/TinyFarmRPG.git
cd TinyFarmRPG
cmake --preset debug
cmake --build --preset debug
```

> **本仓库不提交依赖源码。** 刚克隆下来时 `external/` 里只有内置的 `glad` / `imgui` / `miniaudio` / `stb`，请先通过 GitHub 镜像把固定版本的依赖预取到本地——`github.com` 直连不通时同样可用：
>
> ```powershell
> powershell -ExecutionPolicy Bypass -File tools/dev/fetch-deps.ps1
> ```
>
> 脚本按 `cmake/Dependencies.cmake` 里声明的 tag 填充 `external/<LOCAL_PATH>`，会校验 Effekseer 包的 SHA256，可重复执行（`-Force` 强制重下，`-Only <名称>` 只取单个依赖）。

> 游戏素材（`assets/`）单独分发、不进版本库，运行游戏前请先放回 `assets/`；缺失素材时构建仍能成功，但游戏无法正常显示。

然后从构建目录运行可执行文件：

```bash
./build/debug/TinyFarmRPG-Darwin     # macOS
./build/debug/TinyFarmRPG-Linux      # Linux
build\debug\TinyFarmRPG-Windows.exe  # Windows
```

> 如果没有安装 Ninja，可改用 `debug-fallback` / `release-fallback` 预设，它们会回退到系统默认生成器（Windows 上为 Visual Studio，Linux/macOS 上为 Unix Makefiles）。
