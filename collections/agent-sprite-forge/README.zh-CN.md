# 2D 精灵与分层地图全栈工坊

![2D 精灵与分层地图全栈工坊](cover.webp)

涵盖 2D 角色与多阶段 Boss 图集、无需视频模型的纯生图关键帧动作、8 方向行走小人、32 角度受光可破碎立体物件、视频转无缝循环精灵，以及可行走分层像素地图与 HD-2D 光影战斗舞台（直出 Tiled、Godot 4、LDtk、Phaser、Aseprite）的 5 个联动技能合集（`v1.2.1`）。

| 技能 | 用途 |
| --- | --- |
| [generate2dsprite](generate2dsprite/SKILL.md) | 生成 2D 角色、纯生图关键帧动作（`painted_motion.py`）、俯视角 8 方向行走小人（`eight_ways.py`）、32 方向旋转破碎物件（`solid_forms.py`）与可断肢多阶段 Boss，直出多引擎图集 |
| [video2dsprite](video2dsprite/SKILL.md) | 从 1 张主设定图生成动作视频片段，自动软抠像去背、稳定脚底锚点、重绘撕裂帧并导出跨端透明无缝循环序列帧 |
| [generate2dmap](generate2dmap/SKILL.md) | 从路线草图生成带前后 Y 轴遮挡、8 方向角色挂载、随人分开的长草与碰撞连通性校验的 2D 可行走分层地图、iOS Safari 兼容横版景深街景及 HD-2D 舞台，直出 Tiled/Godot 4/LDtk |
| [generate2dmedia](generate2dmedia/SKILL.md) | 统一生图与图生视频路由底座（代码层内置 `local:omg-cli` 原生直连 `omg gen image` / `omg gen video`）、环境能力自检（`forge_doctor.py`）与调用台账 |
| [codeart2d](codeart2d/SKILL.md) | 无生图模型或指定纯代码作画时的兜底渲染器：生成 PixelSpec 像素精灵、SVG 图标、无缝自动拼接瓦片（Autotiles）与带碰撞俯视角布局 |

这些技能互相引用，安装合集时会一并装入。

## 环境要求

OhMyGame 内置 `omg gen image` / `omg gen video`（在含 `ohmygame.json` 的项目中已由 `route_media.py` 的 `local:omg-cli` 路由原生自动调用，无需手动配置 API Key），以及含 `numpy`、`Pillow`（推荐装有 `scipy`）的 Python 3.10+（可通过 `uv run --with numpy --with pillow --with scipy python3 ...` 运行；其中 `generate2dsprite/scripts/sprite_forge.py` 也支持零依赖裸 Python 3 直接切帧导图集）。

## 试一试

> $generate2dsprite 设计一名穿深蓝长裤与护靴的像素女剑士主设定图，直接用 painted_motion.py 纯生图绘制她的跃起劈砍全套关键帧与补间动作（无需视频模型），并导出 Phaser 与 Godot 4 图集。

> $generate2dmap 从平面路线草图开始，做一张可以在浏览器里走进去的俯视角像素瀑布小村地图：挂载 8 方向行走主角，包含木桥、走过去会分开的长草、按 Y 轴前后遮挡的树木小屋与碰撞可达性检查，并导出 Tiled 地图文件。

## 原仓库与开发者

- [0x0funky/agent-sprite-forge](https://github.com/0x0funky/agent-sprite-forge)（`v1.2.1`，MIT）— [@0x0funky](https://x.com/0x0funky)（[GitHub](https://github.com/0x0funky)）
- [aldegad/sprite-gen](https://github.com/aldegad/sprite-gen)（`v4.8.1`，Apache-2.0）— [aldegad](https://github.com/aldegad) 及贡献者（`generate2dsprite` 去背与图集导出适配）
