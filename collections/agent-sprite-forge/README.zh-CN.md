# 2D 精灵与分层地图全栈工坊

![2D 精灵与分层地图全栈工坊](cover.webp)

涵盖 2D 角色与多阶段 Boss 图集、视频抽帧转无缝循环精灵、以及可行走分层像素地图与 HD-2D 光影战斗舞台（直出 Tiled、Godot 4、LDtk、Phaser、Aseprite）的 5 个联动技能合集。

| 技能 | 用途 |
| --- | --- |
| [generate2dsprite](generate2dsprite/SKILL.md) | 生成并打包 2D 角色、可断肢多阶段 Boss、道具包、图标网格与分层法术弹道特效，支持护描边抠图、脚底对齐与多引擎图集导出 |
| [video2dsprite](video2dsprite/SKILL.md) | 从 1 张主设定图生成动作视频片段，自动软抠像去背、稳定脚底锚点、截取无缝循环帧并导出跨端透明序列帧 |
| [generate2dmap](generate2dmap/SKILL.md) | 从路线草图生成带前后 Y 轴遮挡、随人分开的长草、水光灯火与碰撞连通性校验的 2D 可行走分层像素地图、横版景深街景及 HD-2D 舞台，直出 Tiled/Godot 4/LDtk |
| [generate2dmedia](generate2dmedia/SKILL.md) | 统一生图与图生视频路由底座（原生对接 `omg gen`）、环境能力自检（`forge_doctor.py`）与调用台账 |
| [codeart2d](codeart2d/SKILL.md) | 无生图模型或指定纯代码作画时的兜底渲染器：生成 PixelSpec 像素精灵、SVG 图标、无缝自动拼接瓦片（Autotiles）与带碰撞俯视角布局 |

这些技能互相引用，安装合集时会一并装入。

## 环境要求

OhMyGame 内置 `omg gen image` / `omg gen video`（或已配置的生图/视频路由），以及含 `numpy` 与 `Pillow` 的 Python 3.10+（可通过 `uv run --with numpy --with pillow python3 ...` 运行；其中 `generate2dsprite/scripts/sprite_forge.py` 也支持零依赖裸 Python 3 直接切帧导图集）。

## 试一试

> $generate2dmap 从平面路线草图开始，做一张可以在浏览器里走进去的俯视角像素瀑布小村地图：包含木桥、走过去会分开的长草、按 Y 轴前后遮挡的树木小屋、碰撞可达性检查，并导出 Tiled 地图文件。

> $generate2dsprite 为石头灯笼巨人 Boss 锁定一张主设定图，制作待机、挥柱砸地与断臂后喷吐蓝火的序列帧，并导出 Phaser 与 Godot 4 图集。
