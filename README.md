> 警告: 该课表仅适用于统一 "平南县城南高级中学" **高一年级** 的`ClassIsland`课表,
> 非本年级/学校这份课表可能将不适用。
> 本仓库下 "apply-time-offset.ps1" 与 "time-offset.json" 用于配置时间偏移,若感兴趣可以下载下来使用

---

# ClassIsland 静态集控配置

本仓库为 ClassIsland 的静态集控配置（`ServerKind: 0`），通过 GitHub 托管课表、时间表、科目与策略，各班级端按 `ClassIdentity` 拉取对应数据。网络受限时通过公益镜像前缀访问。

## 仓库结构

```text
├── manifest.json              # 集控清单，全局索引
├── policy.json                # 集控策略（可锁定功能）
├── timelayouts.json           # 时间表（全校共用）
├── subjects.json              # 科目表（全校共用）
├── time-offset.json           # 统一时间偏移（脚本拉取）
├── apply-time-offset.ps1      # 启动脚本（时间偏移 + 启动 CI）
├── classes/
│   └── {id}/
│       └── classplans.json    # 各班课表，{id} 与 ClassIdentity 一致
└── presets/
    └── ManagementPreset-{id}.json
```

## 集控策略（`policy.json`）

策略字段全部为布尔值，**默认不限制**。按需启用以下字段后，修改 `policy.json` 并在 `manifest.json` 中递增 `PolicySource.Version`，客户端重启后生效。

| 字段 | 作用 | 默认值 |
|---|---|---|
| `AllowExitManagement` | 是否允许退出集控。改为 `false` 后客户端点击“退出集控”会提示“无法退出管理” | `true` |
| `DisableProfileEditing` | 禁止编辑整个档案（课表/时间表/科目），同时禁用 Excel 导入。**临时换课与临时课表不受影响** | `false` |
| `DisableProfileClassPlanEditing` | 仅禁止编辑课表 | `false` |
| `DisableProfileTimeLayoutEditing` | 仅禁止编辑时间表 | `false` |
| `DisableProfileSubjectsEditing` | 仅禁止编辑科目 | `false` |
| `DisableSettingsEditing` | 禁止修改应用设置。**启用前先确认各机器“学期开始时间”已设对**，锁定后无法在界面改 | `false` |
| `DisableDebugMenu` | 禁用调试菜单 | `false` |
| `DisableSplashCustomize` | 禁止自定义启动界面；已自定义的内容会被清除 | `false` |

完整字段与官方说明一致。若只想让学生不能改课表但保留临时换课，用 `DisableProfileClassPlanEditing: true` 即可，不要开 `DisableProfileEditing`。

## 集控清单（`manifest.json`）

核心字段：

- `ServerKind`：固定 `0`（静态托管）。
- `ClassPlanSource.Value`：包含 `{id}` 模板，客户端会用 `ClassIdentity` 替换后请求 `classes/{id}/classplans.json`。
- `TimeLayoutSource` / `SubjectsSource`：全校共用，不带 `{id}`。
- `PolicySource`：指向 `policy.json`。

**版本号是唯一更新开关**：`ReVersionString` 类型的源，只有 `Version` 递增客户端才会重新拉取；改了内容没加 `Version`，客户端不会更新，也不报错。

## 镜像加速

部分教室网络直连 `raw.githubusercontent.com` 不稳定。实测可用前缀：

- `https://gh-proxy.com/`（最快）
- `https://ghproxy.net/`
- `https://githubproxy.cc/`

用法是在原始地址前拼接前缀，例如：

```text
https://gh-proxy.com/https://raw.githubusercontent.com/FurryNanhan/classisland-mgmt-cfg/master/manifest.json
```

需要同时改 **`ManagementPreset.json` 的 `ManifestUrlTemplate`** 和 **`manifest.json` 内所有 `Source.Value`**。镜像更换后，`manifest.json` 中对应 `Version` 必须递增，否则客户端不会重新拉取。公益镜像随时可能失效，失效时换前缀并再次递增 `Version` 即可。

## 统一时间偏移（`time-offset.json` + 脚本）

`time-offset.json` 只存一个数字：

```json
{ "TimeOffsetSeconds": -16 }
```

`apply-time-offset.ps1` 放在 CI 根目录，由启动文件夹快捷方式调用，流程为：先停 CI → 依次试镜像拉 `time-offset.json` → 只正则替换 `data\Settings.json` 中 `TimeOffsetSeconds` 的数字 → 启动 CI。全部镜像失败时跳过修改，用现有偏移直接启动，不阻塞早读。

注意事项：

- **必须先停 CI 再改 `Settings.json`**，运行中的 CI 退出时会把内存旧值写回，导致修改无效。
- 脚本保存为 **UTF-8 with BOM**（PS 5.1 读无 BOM UTF-8 中文会吞引号报语法错误）；或把日志全改英文。
- CI 自带开机自启关闭，由启动脚本作为唯一入口。
- 改 `time-offset.json` 不需要递增 `manifest.json` 的 `Version`，它不参与集控档案拉取。

## 常见修改速查

- 禁止学生退出集控：`policy.json` → `"AllowExitManagement": false`，递增 `PolicySource.Version`。
- 禁止改课表但允许临时换课：`policy.json` → `"DisableProfileClassPlanEditing": true`，递增 `PolicySource.Version`。
- 更新某个班课表：改 `classes/{id}/classplans.json`，递增 `ClassPlanSource.Version`。
- 更换镜像：改 `ManagementPreset.json` 与 `manifest.json` 中所有 URL 前缀，递增全部 `Source.Version`。
- 调整统一时间偏移：改 `time-offset.json`，教室下次重启由脚本自动应用。
