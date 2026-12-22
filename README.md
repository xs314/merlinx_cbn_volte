# 广电 VoLTE 守护 · merlinx

KernelSU Next 模块：面向 **Redmi Note 9（merlinx，ArrowOS Extended 13 / kt4.19 S-Vendor）** 的中国广电（46015）IMS 守护。

安装不更换内核、管理器或基带，不改 APN、首选网络、默认卡和漫游；恢复请求只针对卡 1。

## 它做什么

- 每 30 秒在设备清醒时检查联发科无线进程（`mtkfusionrild`）和 VoLTE 状态位；
- 正常时约每 120 秒复查一次实际 IMS、语音和短信能力（`app_process` 调 `ITelephony.isImsRegistered` / `isAvailable`）；
- 基带重启、卡 1 VoLTE 位关闭时会提早检查；
- 确认三项都不可用时：短暂修改内存中的 `persist.vendor.mtk_dynamic_ims_switch`（置 0），向卡 1 请求启用 VoLTE（MTK `IMtkImsService.setFeatureValue`），随后立刻还原为 1；
- 失败自动退避：成功 5 分钟、失败 15 分钟、再失败 30 分钟；连续数据中断则暂停本次开机的自动恢复；
- 双卡保护：支持「广电单卡」或「广电 + Club(45400)」，Club 数据/漫游须关闭；通话中、飞行模式、换卡、无服务时跳过。

## 安装

1. KernelSU Next 管理器 → 模块 → 从本地安装 `merlinx_cbn_volte-v1.2.0.zip`（或 Releases 里的 zip）。
2. 重启（或点模块「操作」立即启动）。

要求：

- 设备 merlinx，Android 13（SDK 33）
- 基带 `MOLY.LR12A.R3.MP.V98.1.P24`
- KernelSU Next 的 `/data/adb/ksu/bin/{resetprop,busybox}` 存在

## 使用

安装后自动运行。点模块「操作」可查看最近事件、启动守护并检查注册。

日志位于 `/data/adb/modules/merlinx_cbn_volte/`：`watch.log`（约 16 KiB 轮换）、`last.log`。

## 文件

| 文件 | 说明 |
|---|---|
| `module.prop` | 模块信息 |
| `customize.sh` | 安装校验（设备 / 系统 / 基带 / KSU 工具） |
| `service.sh` | 开机启动 `watch.sh` |
| `watch.sh` | 30 秒轮询主循环 |
| `run.sh` | 检查 / 恢复逻辑、冷却与保护 |
| `common.sh` | 公共函数 |
| `action.sh` | 「操作」按钮入口 |
| `src/Cbn.java`、`classes.dex` | `app_process` 调 Telephony / MTK IMS 接口 |
| `skip_mount` | 不挂载 |

## 构建

`src/Cbn.java` 用 `javac --release 8` 编译，再用 Android D8（`--min-api 30`）转成 `classes.dex`；其余为 shell 脚本，直接打包成 zip 即可（根目录形态与安装包一致）。

## 说明与限制

- 不换内核、不换管理器，不改 APN / 首选网络 / 默认卡 / 漫游，不改基带；
- 不改 `persist.vendor.mtk_dynamic_ims_switch` 的持久值（只临时改内存并还原）；
- 不会主动重置基带、切飞行模式或重启；
- 信号覆盖、运营商限制或基带自身故障无法通过本模块解决。

## 许可证

[MIT](LICENSE)