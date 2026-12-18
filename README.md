# ISLA · 81920

为《可塑性记忆》里的艾拉制作的 3D 同人展馆。工程使用 Godot 和 GDScript，包含十个相连的展厅，以及人物鉴赏、换装、表情切换、摄影和摩天轮等功能。

## 目录结构

- `godot/`：展馆工程。场景、交互脚本和运行所需的模型、贴图、音乐都在这里。
- `build/`：Windows 导出与打包脚本、启动器源码，以及构建检查。
- `Notices/`：工程所用组件的许可文件。

## 展馆代码

工程入口是 `godot/project.godot`。主场景 `godot/main.tscn` 由 `godot/main.gd` 驱动，负责切换展厅和处理展品交互。

| 想修改的内容 | 对应文件 |
| --- | --- |
| 建筑布局和展厅连接 | `godot/cliff.gd` |
| 室内展品、纸上艾拉和记忆回廊 | `godot/interiors.gd`、`godot/paper_gallery.gd`、`godot/memories.gd` |
| 海岸、海面和摩天轮 | `godot/coast.gd`、`godot/wheel_coach.gd` |
| 行走和第一、第三人称镜头 | `godot/walk_controller.gd` |
| 人物鉴赏、衣装与摄影 | `godot/viewer.gd`、`godot/assets/viewer/` |
| 角色模型、服装和姿势目录 | `godot/assets/character/` |
| 展厅导览和界面 | `godot/visitor_ui.gd`、`godot/assets/interface/` |

Windows 打包入口是 `build/build.py`，启动器源码在 `build/windows/`。
