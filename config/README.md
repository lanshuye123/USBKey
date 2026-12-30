# 品牌配置文件

USB 安全令牌不再在源码里写死机构名、产品名、标识图案或 USB 描述符。构建时用 `--config` 选择一份 JSON，生成器把这些内容注入固件和屏幕界面。

仓库自带两份示例：

- `default.json`：中性示例身份，标识为生成器绘制的占位盾形，可直接构建。
- `example-acme.json`：虚构的 ACME 机构，用来演示切换配置后界面与 USB 名称如何整体变化。

## 字段

| 字段 | 必填 | 说明 |
| --- | --- | --- |
| `organization` | 否 | 待机首页与上电动画中显示的机构名。默认 `Example Organization`。 |
| `product` | 否 | 待机首页顶部与预览标题使用的产品名。默认 `USB Security Token`。 |
| `tagline` | 否 | 上电动画的副标题。默认 `USB Security Token · FIDO2 · CCID`。 |
| `link_page_title` | 否 | 待机页第四页（链路/雷达）的标题。 |
| `usb_manufacturer` | 否 | USB 描述符的制造商字符串。默认 `DIY`。 |
| `usb_product` | 否 | USB 描述符的产品字符串。 |
| `usb_vid` | 否 | 四位十六进制 USB 厂商 ID，如 `0x1D50`。 |
| `usb_pid` | 否 | 四位十六进制 USB 产品 ID，如 `0x619B`。 |
| `emblem` | 否 | 机构标识图片路径（PNG 等）。省略或 `null` 时使用内置占位盾形。 |
| `font` | 否 | 生成 16px 字库用的 TTF/OTF 字体路径。默认使用 `firmware/assets/` 内的字体。 |
| `extra_glyphs` | 否 | 额外烘焙进字库的字符（UTF-8 字符串）。 |
| `extra_glyphs_file` | 否 | 额外字符文件路径，每行可写任意字符；默认 `firmware/assets/font-extra.txt`。 |

图片、字体和字符文件的相对路径都以**配置文件所在目录**为基准。字符串字段不能包含双引号、反斜杠、控制字符，长度不超过 96 个字符。

## 标识图片

`emblem` 省略时，生成器绘制一枚中性的盾形占位图标。换成自己的标识时：

- 优先使用透明背景的 PNG，脚本以 alpha 通道作为图案；
- 不透明的图片则把深色像素视为前景；
- 生成器会把图案统一阈值化成 96/80/64/24 像素四种单色掩码。

使用任何标识、徽记、商标或机构名称前，请自行确认你拥有相应的使用权。仓库本身不附带任何现实机构或受保护的标识。建议把本地私有配置和图片放在 `config/local/`，该目录已被 `.gitignore` 忽略。

## 换一份配置

```bash
./build.sh --config config/example-acme.json
./preview.sh --config config/example-acme.json
```

也可以在 CMake 里直接传路径：

```bash
cmake -S firmware -B firmware/build -DSHIELD_BRAND_CONFIG=/abs/path/my-brand.json ...
```

改了界面里显示的动态字符（例如机构名里有生僻字）后，重新构建会重新扫描配置字符串并把缺的字形烘焙进字库；字体里没有的字符会显示为 `?`。
