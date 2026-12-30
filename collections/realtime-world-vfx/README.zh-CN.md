# 实时环境与视觉表现套件

![实时环境与视觉表现套件](cover.webp)

面向 2D 像素世界、卡牌立绘与 3D Three.js 游戏的 10 个动态环境、实时着色器渲染与高规格视觉表现技能。

从 `$realtime-world-vfx` 开始：它会诊断场景的视觉层次，并按需调度对应的 2D/3D 动态天气、地形昼夜、水体光学、法线重打光、程序化材质、战争迷雾与元素战斗特效模块。

| 技能 | 用途 |
| --- | --- |
| [realtime-world-vfx](realtime-world-vfx/SKILL.md) | 统筹 2D/3D 动态环境、实时光照后处理与战斗视觉表现路由 |
| [animated-pixel-backgrounds](animated-pixel-backgrounds/SKILL.md) | 让 2D/像素背景活起来：三层景深风雨、破碎水面倒影、摇曳植被、呼吸光柱与全场景闪电 |
| [pixel-game-shaders](pixel-game-shaders/SKILL.md) | 2D 游戏即插即用 WebGL2 后处理链（`post.js`）：冲击波涟漪、像素光照图、热浪折射与有序抖动雾 |
| [relight-painted-surfaces](relight-painted-surfaces/SKILL.md) | 基于法线、深度与粗糙度贴图的 2D 立绘、精灵与全息卡牌实时动态打光 |
| [threejs-weather](threejs-weather/SKILL.md) | 视锥锚定 3D 雨幕、暴风倾角、距离延迟雷电、持续积雪变白与四季平滑过渡 |
| [threejs-landscape](threejs-landscape/SKILL.md) | 极坐标高度场地形、零 CPU 开销 GPU 随风草海、天穹体积光柱与平滑昼夜流转 |
| [threejs-water-optics](threejs-water-optics/SKILL.md) | 实时 Gerstner 频谱海浪与尾迹、浅溪折射、港湾倒影及水下焦散体积光 |
| [threejs-elemental-vfx](threejs-elemental-vfx/SKILL.md) | 四大 Three.js 实时元素特效引擎：浮力火焰烟雾、树突冰霜碎冰、阶梯闪电链与水球晶簇爆裂 |
| [threejs-procedural-materials](threejs-procedural-materials/SKILL.md) | 零贴图纯程序化超写实 PBR 材质：年轮木纹、真导体拉丝包浆金属、经纬透光织物与和纸纤维 |
| [implement-fog-of-war](implement-fog-of-war/SKILL.md) | Three.js 障碍物视线遮挡（LOS）感知与单通道软边缘战争迷雾着色器 |

这些技能互相引用，建议整包安装。

## 试一试

> $realtime-world-vfx 把当前静态的海崖要塞战场升级为动态暴风雨场景：加入随风倾泻的雨幕、海浪浮沫、照亮全场景的闪电，以及火焰与冰霜技能的实时落地特效。

## 原仓库与开发者

- [MengTo/Skills](https://github.com/MengTo/Skills)（MIT）— Meng To（[MengTo](https://github.com/MengTo)）
