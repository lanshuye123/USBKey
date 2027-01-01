# RP2350-GEEK USB 安全令牌（配置化 DIY 项目）

把 pico-fido2 的 FIDO2/CCID 固件，与微雪 RP2350-GEEK 板载的 1.14 寸 LCD、点阵中文界面合在一起，做成一个带屏幕、按键确认的 USB 安全令牌。机构名、产品名、标识图案、界面配色和 USB 描述符全部来自构建时选择的一份 JSON 配置，换一份配置就能为任意架空部门或真实公司定制。

> 固件基于 AGPLv3 的 pico-fido2 社区版修改，新增部分沿用 AGPLv3。

![全部界面预览](preview/overview.png)

上电动画（GIF，主机渲染）：

![上电动画](preview/boot.gif)

## 获取源码

固件是 [lanshuye123/pico-fido2](https://github.com/lanshuye123/pico-fido2) 仓库 `usb-shield` 分支上的 submodule，挂载在 `firmware/`；其中的 `pico-fido`、`pico-openpgp`、`pico-keys-sdk` 又各自指向对应的 fork 分支。克隆时请一并取得子模块：

```bash
git clone --recurse-submodules https://github.com/lanshuye123/USBKey.git
```

已克隆但 `firmware/` 为空时：

```bash
git submodule update --init --recursive
```

分叉仓库：

- [pico-fido2](https://github.com/lanshuye123/pico-fido2)（`usb-shield` 分支）
- [pico-fido](https://github.com/lanshuye123/pico-fido)
- [pico-openpgp](https://github.com/lanshuye123/pico-openpgp)
- [pico-keys-sdk](https://github.com/lanshuye123/pico-keys-sdk)

## 已实现的内容

### 上电动画

上电后先显示约 5 秒动画，再初始化 USB：

- 黑底星点、旋轨、主题色标识从 96px 缩到 64px；
- 配置中的机构名从左到右揭示，副标题淡入；
- 屏幕底部进度条走完，背光在前 800ms 内渐亮。

### 银行 U 盾式二次确认

当固件本来就需要“用户在场”时，LCD 会拦截到确认页，而不是静默通过：

| 协议 | 触发场景 | 请求方显示 | 凭据显示 |
| --- | --- | --- | --- |
| FIDO2 | MakeCredential / GetAssertion（需 UP） | RP ID | 注册时的用户显示名/用户名，或“新建通行密钥”；验证时为“指定/常驻通行密钥” |
| FIDO2 | 客户端选择、恢复出厂 | FIDO 客户端 | 此安全密钥 / 全部 FIDO 凭据 |
| U2F | Register / Authenticate（enforce） | U2F 应用 ID 的前 8 字节十六进制 | 新建 U2F 密钥 / U2F 密钥 |
| OpenPGP | PSO 签名、PSO 解密、AES 加解密、内部认证 | OpenPGP 主机 | 签名密钥 (SIG) / 解密密钥 (DEC) / 对称管理密钥 / 认证密钥 (AUT) |
| PIV | GENERAL AUTHENTICATE 的挑战应答私钥操作 | PIV 主机 | PIV 私钥 |
| OTP | 由按钮触发的挑战应答 | OTP 客户端 | OTP 挑战密钥 |

确认页结构：

1. 顶部显示协议徽标、动作名和“长按取消”；
2. “请求方”下显示 RP ID、OpenPGP/PIV 主机或 U2F appId 摘要；
3. “凭据”下显示本次被请求的凭据描述；
4. 底部显示固定文案 **“请按下按钮以确认”**，上方有一条随 15 秒超时缩短的进度条。

按下（短按）**BOOTSEL** 确认；按住约 1.2 秒取消；15 秒不按则超时。结果页区分“已确认”“已取消”“已超时”，1.6–2.2 秒后回到待机。

CCID 协议本身不会把发起程序的名字传给智能卡，所以 OpenPGP/PIV 的“请求方”显示为“OpenPGP 主机”“PIV 主机”。

### 待机模式

空闲时每 9 秒轮换四个页面：

| 页面 | 内容 |
| --- | --- |
| 机构标识 | 配置的标识、完整机构名、“等待安全请求”、USB 状态和本次上电值守时间 |
| 运行状态 | FIDO 请求、CCID 请求、OTP 请求、已确认、已取消、已超时计数 |
| 操作指引 | 短按确认、长按 1.2 秒取消、30 秒调暗、60 秒熄屏、BOOTSEL 唤醒 |
| 链路（标题可配置） | 动态雷达扫描、信道、未决数、值守状态 |

空闲 30 秒后降背光，60 秒后熄屏；按 BOOTSEL 唤醒并重置空闲计时，但不会自动替主机确认任何请求。

开机动画结束进入待机时会先绘制一帧首页；在 USB 尚未枚举完成时，待机页面的定时重绘最多暂停约 10 秒，避免界面重绘占用主循环而影响电脑识别，USB 挂载后恢复正常轮播。

![待机四页](preview/idle-pages.png)

### 兼容的协议功能

- FIDO2 / CTAP 2.1 / U2F / WebAuthn
- CCID 下的 OpenPGP 智能卡与 PIV
- OATH、OTP（挑战应答）
- 原有 PIN 校验、常驻凭据、HMAC-Secret、largeBlob、credential management 等能力
- EdDSA 默认不启用，与原有可跑通的构建保持一致；MinSizeRel 构建。

## 品牌配置

界面显示的身份与配色来自构建时的 JSON 配置，源码里不再写死机构名、产品名、标识、颜色或 USB 字符串。仓库提供：

- `config/default.json`：中性示例身份与占位标识；
- `config/example-acme.json`：虚构 ACME 机构的示例，用来演示换配置后的效果；
- `config/README.md`：字段、路径和标识图片规则。

常用字段：

| 字段 | 作用 |
| --- | --- |
| `organization` | 上电动画与待机首页显示的机构名 |
| `product` | 待机首页标题与预览标题 |
| `tagline` | 上电动画副标题 |
| `link_page_title` | 待机第四页（链路/雷达）标题 |
| `usb_manufacturer` / `usb_product` | USB 描述符字符串 |
| `usb_vid` / `usb_pid` | USB 厂商/产品 ID |
| `emblem` | 标识图片；省略或 `null` 时使用内置占位盾形 |
| `colors` | 界面配色方案；只写需要覆盖的键，其余沿用默认值 |
| `font` | 生成 16px 位图字库的字体 |

图片、字体路径相对配置文件所在目录解析。默认配置可以直接构建；换成自己的配置：

```bash
./build.sh --config /path/to/my-brand.json
./preview.sh --config /path/to/my-brand.json
```

配置里出现的动态中文会一起烘焙进字库；字体缺少的字形会显示为 `?`。使用任何标识、徽记、商标或机构名称前，请自行确认你有相应的使用权。请把本地私有配置和标识放在 `config/local/`（已被 `.gitignore` 忽略）或自己的目录中。

## 硬件与接线

目标板是 `waveshare_rp2350_geek`，不是原版 Pico 2。主要用到的板级资源：

| 功能 | 引脚/资源 |
| --- | --- |
| MCU | RP2350A，2× Cortex-M33，板级头文件默认 16MB Flash |
| RAM | RP2350A 自带 520KB SRAM（不是 16MB RAM） |
| LCD | 1.14 寸 ST7789，240×135，SPI1；MADCTL=0xB0，相对微雪例程的横向画面旋转 180° |
| LCD DC / CS / SCK / MOSI / RST | GPIO8 / 9 / 10 / 11 / 12 |
| LCD 背光 | GPIO25（PWM） |
| 用户确认键 | 板载 BOOTSEL（QSPI CS） |

引脚取自 Pico SDK 2.2.0 的 `waveshare_rp2350_geek.h`，LCD 背光为 GPIO25。显示方向按实机观察确定：`0x36 MADCTL` 取 `0xB0`（翻转 MY/MX 两位，即整幅画面旋转 180°）；MX 清零后窗口偏移改为 X+40 / Y+52。

板级头文件标注 16MB Flash，原理图标注 W25Q32（4MB）。固件运行时通过 JEDEC 指令读取真实容量；镜像约 0.7MB，两种容量均可容纳。实际容量以芯片丝印和 `picotool` 读取结果为准。

## 构建

环境要求：

- Pico SDK 2.x
- CMake、arm-none-eabi GCC
- picotool（构建脚本优先查找已安装版本，避免配置时联网抓取）
- Python 3（生成品牌层与 UI 资源；需要 Pillow、fontTools）

```bash
./build.sh --clean
# 或指定配置
./build.sh --config config/example-acme.json
```

产物在 `dist/`：

- `USB-Shield-rp2350-geek.uf2`（烧录用，当前未烧录）
- `.elf`、`.bin`、`.map`
- `build-info.txt`（含所用品牌配置路径）、`SHA256SUMS`

构建脚本要求 Pico SDK 路径可通过 `PICO_SDK_PATH` 指定；可选使用 `PICOTOOL_DIR` 指向 `picotoolConfig.cmake` 所在目录。直接调用 CMake 时用 `-DSHIELD_BRAND_CONFIG=/abs/path/config.json` 选择配置；`SHIELD_UI=OFF` 时只生成 USB 名称等 CMake 配置，不需要 Pillow。

### 主机预览

```bash
./preview.sh
# 或
./preview.sh --config config/example-acme.json
```

它会按所选配置重新生成品牌层、字库和标识，编译主机渲染器、渲染 72 个状态/动画帧，并更新 `preview/`。该渲染器链接的是固件同一份 `shield_ui.c`、`shield_gfx.c` 和生成的品牌/字体/标识数据，只替换了显示/按键/时间后端。生成的图片与 GIF 是**主机渲染图，不是实机照片**。

### 字体与图形资源

```bash
cd firmware
python3 tools/gen_ui_assets.py --config ../config/default.json
```

需要 Python、Pillow、fontTools（`--cmake-only` 只需要 Python 标准库）。生成器只嵌入 UI 源码、配置字符串和挂接文件中实际出现的非 ASCII 字符以及完整可打印 ASCII，并生成 4 个尺寸的标识数据：单色标识是 1 位掩码，多色标识是调色板加 4 位 alpha 索引。这样是为了适应 RP2350 的 SRAM：固件在 RAM 中运行，完整 3 万字形和整屏 64KB 帧缓冲都会挤占关键内存。生成物放在构建目录，不进入源码树。

如果动态显示的中文名字不在字库中，会显示为 `?`。可在配置的 `extra_glyphs` 或 `firmware/assets/font-extra.txt` 中追加字符，然后重新构建。

## 目录

| 路径 | 说明 |
| --- | --- |
| `config/` | 品牌配置文件与说明 |
| `firmware/` | 指向 lanshuye123/pico-fido2 `usb-shield` 分支的 submodule |
| `firmware/src/shield/` | UI、图形、显示驱动、硬件后端 |
| `firmware/tools/` | 品牌/资源生成器、主机预览渲染器、预览图生成器 |
| `firmware/assets/` | 字体与可选的额外字形表 |
| `preview/` | 主机渲染的 GIF/PNG 预览 |
| `docs/` | 交互设计、固件集成、构建与验证记录 |

文档：

- [交互与待机模式](docs/交互与待机模式.md)
- [固件集成说明](docs/固件集成说明.md)
- [构建与验证](docs/构建与验证.md)

## 已知限制

- 没有触屏、键盘：PIN 仍在主机侧输入，屏幕不提供 PIN 键盘。
- 屏幕确认用于本设备的用户在场判断；PIN 校验、浏览器来源校验与安全启动按原有路径执行。
- FIDO2 只在协议本来要求 UP 的操作点弹出确认；`getInfo`、凭据管理、PIN 校验等不要求 UP 的请求不会被错误地拦截。OpenPGP/PIV 的私钥操作则在构建时强制要求确认，即使原 UIF 配置写的是“无需按键”。
- `SHIELD_FORCE_CONFIRM=ON` 会忽略已经配置的 `up_btn=0`，避免通过配置静默绕过屏幕确认。
- 固件在 RAM 中运行，界面使用 16 行分带的轻量渲染器，未引入 LVGL。
- 从插电到 USB 出现约有 5 秒的上电动画延迟。按住 BOOTSEL 再上电会进入 RP2350 的 USB Bootloader，而不会进入本固件。

## 许可证与素材

- 本项目整体：AGPLv3；完整许可证文本见顶层 `LICENSE`。
- pico-fido2 及其子组件：AGPLv3，见 `firmware/LICENSE` 和各子目录许可证；子模块及 fork 仓库保留了上游版权与许可证声明。
- 新增 UI/工具代码：AGPL-3.0-or-later。
- WenQuanYi Bitmap Song 字体：GPLv2 加文档嵌入条款，许可证正文在 `firmware/assets/WQY-LICENSE.txt`。字体路径可在配置中替换。
- 仓库只包含生成器绘制的占位标识；使用自备标识或名称时，请自行确认其版权、商标及使用规定。

## 参考

- pico-fido2 社区版核心、pico-keys-sdk 及 OpenPGP 实现（在 `firmware/` 中带来源注释和许可证）。
- Raspberry Pi Pico SDK 2.2.0，`waveshare_rp2350_geek` 板级定义。
