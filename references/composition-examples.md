# 构图案例与工具操作

## 官方公开页面参考索引

怕被 Anthropic 搞（懂的都懂），本仓库不直接打包或分发任何官方插画原图文件。下表精选 9 个高频典型案例做构图拆解；完整的几百枚官方公开来源总索引（覆盖 562 份官方 SVG 来源页）见 [`official-sources-index.md`](official-sources-index.md)，需要时直接访问原页或让自己的 AI 顺着链接去学即可。

| 官方图形 | 观察 | 换题材时的用法 |
|---|---|---|
| [苹果](https://claude.com/resources/articles/claude-for-teachers-now-available-for-schools-and-districts) | 叶柄连接上下两处凹口，白面基本留空 | 静物只保留一个辨识部件，先试着去掉描边 |
| [声波气泡](https://claude.com/resources/articles) | 波形局限在气泡内，左右都留有底面 | 表示容纳时收回线端，表达传出时只让一端探出 |
| [建筑](https://claude.com/resources/collections/top-claude-enterprise-ai-articles) | 前楼是空心墨线，后楼是实面 | 多个对象重叠时用不同表现手法分前后 |
| [礼物盒](https://claude.com/resources/webinar-series/claude-code) | 纸面和丝带共享中心结点，两侧环形大小不同 | 先确定交点，再画绕过物件的线 |
| [等高线](https://claude.com/resources/articles/how-anthropic-uses-claude-marketing) | 嵌套轮廓有疏密，内孔保持可见 | 抽象层次可用负空间区分，缩小后糊成一团就减一圈 |
| [手与折线](https://claude.com/resources/enterprise-announcements) | 下手托住基线，上手捏住末端节点 | 先画出动作两端的支点，图表装饰最后决定 |

### 手势参考来源（官方公开页）

- [托秒表](https://claude.com/resources/perspectives)的拇指与其余手指形成斜折，观察白块下缘怎样靠在手上。
- [扯线团](https://claude.com/resources/agents)的线尾进入指环。画「拉紧」时先定牵引方向，别让线在指尖前中断。
- [握钥匙](https://claude.com/resources/agents)的虎口呈宽弧。先让手顺着物件包围，避免把所有虎口都改成尖角。

## 原创推演

「找回上次读到的位置」若指继续阅读，用一条书签沿书页中缝落下，在下缘露出分叉。若指搜索某句话，用镜片圈住一行短线，让手柄伸出页边。缩小后检查能否区分这两件事。

「把零散意见整理成结论」可让两三圈松线在一处夹口汇聚，出来时只有一根短直线。先画夹口处的负空间，删掉输入端多余的线圈。若读成划掉纸张，缩短贯穿的横线。

复杂手势的生成提示可按下例替换动作与物件。参考图只用于概括造型语言。

> 单幅方形插画。手从左侧伸来，拇指和食指捏住一张暖白纸条的一角，纸条下端自然垂下。手腕开放，手掌露出底色，手指用扁平变宽墨线概括，指间留空。纸角被一根手指遮住，另一根在纸后。省去掌纹、指甲、体积阴影、文字和外框。整张纯橙底 #D97757，墨线 #141413，纸面 #FAF9F5。四周留约一成底色。

英文手势模板。替换方括号中的动作与道具。粗细倍数用于强调局部落笔差异，按手势调整。

> Draw one square editorial illustration of [a hand doing what, with which object], seen from [viewpoint].  
> Show [contact and overlap] with a flat, hollow 2D hand, an open wrist and clear gaps between uneven fingers.  
> Vary ink width by roughly 2–3× from light connecting strokes to firm turns, with blunt rounded ends. No palm creases, nails, uniform tubes or heavy black blocks.  
> Use solid #D97757 edge to edge, #141413 ink and one unoutlined #FAF9F5 paper shape. Keep the subject inside the central 80%. No text or shadows.

## macOS 工具操作

在本 Skill 根目录运行，需 Swift、AppKit、Python 3 和系统 Quick Look。输入选用有权处理的本地稿。以下命令在同一终端依次执行。工作目录由 mktemp 创建，输出不会覆盖原图。先将 raw.png 放入本 Skill 根目录，或把 input 设为实际绝对路径。

### 位图转双层 SVG

输入为整幅方形彩底稿。工具按亮度区分近黑和暖白，忽略外缘 5%，会把主体外接框长边归一到画布的约 85%。先去掉文字、边框和邻图。浅纸或深底应先换成中亮度彩底，避免把背景识别成主体。

```sh
work="$(mktemp -d)"
input="$PWD/raw.png"
swiftc -O scripts/vectorize_anthropic.swift -o "$work/vectorize"
"$work/vectorize" "$input" "$work/art.svg" 0
```

末位参数从 0 开始。负一收细，正一增粗。墨线平滑一次，色块两次。检查两层路径非空，再看细线是否断裂、孔洞是否消失、裁边是否损坏构图。不要反复矢量化已转好的 SVG。

### 测量 SVG

使用上一步的输出。直写 SVG 可在创建临时目录后将 svg 改为已有文件路径。下例只处理与工具输出同结构的方形 SVG，根下为两类独立纯色填充路径，无变换、样式表或遮罩。按图层角色填写 ink 和 shape，勿按亮度排序。浅纸可用 #141413 和 #E3DACC，深底可用 #FAF9F5 和 #D97757。容器底色不参与测量。复杂文件先从绘图工具分别导出同尺寸白底黑墨和黑底白块两张不透明掩膜，再从编译检测工具开始执行。

```sh
svg="$work/art.svg"
ink='#141413'
shape='#FAF9F5'
python3 - "$svg" "$work" "$ink" "$shape" <<'PY'
import sys
from pathlib import Path
import xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
assert root.get("viewBox") in ("0 0 1000 1000", "0 0 500 500")
assert all(p.tag.split("}")[-1] == "path" and not {"transform","style","mask"} & p.attrib.keys() for p in root)
ink, shape = (color.upper() for color in sys.argv[3:5])
if ink == shape or {p.get("fill","").upper() for p in root} != {ink, shape}:
    sys.exit("请核对墨线与色块的两种填色，并移除背景层")
for name, color, bg, fg in [("ink",ink,"white","black"),("shape",shape,"black","white")]:
    out = ET.Element("svg", xmlns="http://www.w3.org/2000/svg", width="500", height="500", viewBox=root.get("viewBox"))
    ET.SubElement(out, "rect", width="100%", height="100%", fill=bg)
    for p in root:
        if p.get("fill").upper() == color:
            assert p.get("d","").strip()
            ET.SubElement(out, "path", d=p.get("d"), fill=fg, **{"fill-rule":p.get("fill-rule","nonzero")})
    ET.ElementTree(out).write(Path(sys.argv[2]) / ("art_"+name+".svg"))
PY
qlmanage -t -s 500 -o "$work" "$work/art_ink.svg" "$work/art_shape.svg"
swiftc -O scripts/edt_audit.swift -o "$work/audit"
"$work/audit" "$work" "$work/result.json" art
python3 - "$work/result.json" <<'PY'
import json, sys
row, = json.load(open(sys.argv[1]))
assert row["ridgeSamples"] > 0 and row["shapeAreaPct"] > 0
print({k: round(row[k], 2) for k in ("strokeMedian1000","strokeSpreadRatio","shapeToInkRatio")})
PY
```

检测工具读取 art_ink.svg.png 和 art_shape.svg.png。若结果为空或断言失败，先检查两份掩膜的文件名、尺寸、黑白极性和实际内容。保留需要交付的成图，再按本机约定清理临时目录。
