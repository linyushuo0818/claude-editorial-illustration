import AppKit
import Foundation

// 将参考生成图严格按色域分离为「暖白实块层」和「墨线层」，
// 经形态学细微校准（可选）+ Marching Squares 闭合边界追踪 + Chaikin 平滑 + 均匀重采样，
// 输出与 Anthropic 官方 1000x1000 完全同构的纯闭合填充（Outline Fill）双层 SVG。

struct Pt {
    var x: Double
    var y: Double
}

func loadRGBA(_ path: String, targetSize: Int) -> (rgba: [UInt8], w: Int, h: Int)? {
    guard let img = NSImage(contentsOfFile: path) else { return nil }
    let w = targetSize, h = targetSize
    var rgba = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(data: &rgba, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.interpolationQuality = .high
    var rect = CGRect(x: 0, y: 0, width: w, height: h)
    guard let cg = img.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return nil }
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (rgba, w, h)
}

// 3x3 morphological dilate / erode on binary mask
func morph(_ mask: [Bool], _ w: Int, _ h: Int, dilate: Bool) -> [Bool] {
    var out = [Bool](repeating: false, count: w * h)
    for y in 1..<(h - 1) {
        for x in 1..<(w - 1) {
            if dilate {
                var anyOn = false
                for dy in -1...1 {
                    for dx in -1...1 {
                        if mask[(y + dy) * w + (x + dx)] { anyOn = true; break }
                    }
                    if anyOn { break }
                }
                out[y * w + x] = anyOn
            } else {
                var allOn = true
                for dy in -1...1 {
                    for dx in -1...1 {
                        if !mask[(y + dy) * w + (x + dx)] { allOn = false; break }
                    }
                    if !allOn { break }
                }
                out[y * w + x] = allOn
            }
        }
    }
    return out
}

// Remove tiny dust speckles via connected components
func filterSmallComponents(_ mask: [Bool], _ w: Int, _ h: Int, minPixels: Int) -> [Bool] {
    var visited = [Bool](repeating: false, count: w * h)
    var out = mask
    var queue = [Int]()
    queue.reserveCapacity(4096)
    for start in 0..<(w * h) {
        if !mask[start] || visited[start] { continue }
        var comp = [Int]()
        queue.removeAll(keepingCapacity: true)
        queue.append(start)
        visited[start] = true
        var qi = 0
        while qi < queue.count {
            let cur = queue[qi]; qi += 1
            comp.append(cur)
            let cx = cur % w, cy = cur / w
            if cx > 0 { let n = cur - 1; if mask[n] && !visited[n] { visited[n] = true; queue.append(n) } }
            if cx + 1 < w { let n = cur + 1; if mask[n] && !visited[n] { visited[n] = true; queue.append(n) } }
            if cy > 0 { let n = cur - w; if mask[n] && !visited[n] { visited[n] = true; queue.append(n) } }
            if cy + 1 < h { let n = cur + w; if mask[n] && !visited[n] { visited[n] = true; queue.append(n) } }
        }
        if comp.count < minPixels {
            for p in comp { out[p] = false }
        }
    }
    return out
}

// Marching Squares contour extraction -> list of closed polygon loops (both outer & holes)
func extractContours(_ mask: [Bool], _ w: Int, _ h: Int) -> [[Pt]] {
    // Directed edge segments on cell boundaries
    // Key = packed int for vertex (x2, y2) in half-pixel coords
    @inline(__always) func key(_ x2: Int, _ y2: Int) -> Int64 { return (Int64(x2) << 20) | Int64(y2) }
    var nextEdge = [Int64: [Int64]]()

    func at(_ x: Int, _ y: Int) -> Int {
        if x < 0 || y < 0 || x >= w || y >= h { return 0 }
        return mask[y * w + x] ? 1 : 0
    }

    func addSeg(_ ax: Int, _ ay: Int, _ bx: Int, _ by: Int) {
        let ka = key(ax, ay), kb = key(bx, by)
        nextEdge[ka, default: []].append(kb)
    }

    // Standard marching squares on cells (x, y) for x in -1..<w, y in -1..<h
    // Vertices: top=(2x+1,2y), right=(2x+2,2y+1), bottom=(2x+1,2y+2), left=(2x,2y+1)
    for y in -1..<h {
        for x in -1..<w {
            let tl = at(x, y)
            let tr = at(x + 1, y)
            let br = at(x + 1, y + 1)
            let bl = at(x, y + 1)
            let idx = (tl << 3) | (tr << 2) | (br << 1) | bl
            if idx == 0 || idx == 15 { continue }
            let tx = 2 * x + 1, ty = 2 * y
            let rx = 2 * x + 2, ry = 2 * y + 1
            let bx = 2 * x + 1, by = 2 * y + 2
            let lx = 2 * x,     ly = 2 * y + 1
            // Keep foreground on the right side (consistent winding for nonzero/evenodd fill)
            switch idx {
            case 1:  addSeg(lx, ly, bx, by)
            case 2:  addSeg(bx, by, rx, ry)
            case 3:  addSeg(lx, ly, rx, ry)
            case 4:  addSeg(rx, ry, tx, ty)
            case 5:  addSeg(lx, ly, tx, ty); addSeg(rx, ry, bx, by)
            case 6:  addSeg(bx, by, tx, ty)
            case 7:  addSeg(lx, ly, tx, ty)
            case 8:  addSeg(tx, ty, lx, ly)
            case 9:  addSeg(tx, ty, bx, by)
            case 10: addSeg(tx, ty, rx, ry); addSeg(bx, by, lx, ly)
            case 11: addSeg(tx, ty, rx, ry)
            case 12: addSeg(rx, ry, lx, ly)
            case 13: addSeg(rx, ry, bx, by)
            case 14: addSeg(bx, by, lx, ly)
            default: break
            }
        }
    }

    var loops = [[Pt]]()
    while let (startK, arr) = nextEdge.first {
        guard !arr.isEmpty else { nextEdge.removeValue(forKey: startK); continue }
        var cur = startK
        var loop = [Pt]()
        while true {
            guard var outs = nextEdge[cur], !outs.isEmpty else { break }
            let nxt = outs.removeLast()
            if outs.isEmpty { nextEdge.removeValue(forKey: cur) } else { nextEdge[cur] = outs }
            let x2 = Int(cur >> 20)
            let y2 = Int(cur & 0xFFFFF)
            loop.append(Pt(x: Double(x2) * 0.5, y: Double(y2) * 0.5))
            cur = nxt
            if cur == startK { break }
        }
        if loop.count >= 6 {
            loops.append(loop)
        }
    }
    return loops
}

// Simplify closed polyline via Douglas-Peucker
func perpDist(_ p: Pt, _ a: Pt, _ b: Pt) -> Double {
    let dx = b.x - a.x, dy = b.y - a.y
    let len2 = dx * dx + dy * dy
    if len2 < 1e-9 { return hypot(p.x - a.x, p.y - a.y) }
    return abs(dy * p.x - dx * p.y + b.x * a.y - b.y * a.x) / sqrt(len2)
}

func rdp(_ pts: [Pt], _ eps: Double) -> [Pt] {
    if pts.count < 3 { return pts }
    var dmax = 0.0, idx = 0
    for i in 1..<(pts.count - 1) {
        let d = perpDist(pts[i], pts[0], pts[pts.count - 1])
        if d > dmax { dmax = d; idx = i }
    }
    if dmax > eps {
        let left = rdp(Array(pts[0...idx]), eps)
        let right = rdp(Array(pts[idx..<pts.count]), eps)
        return Array(left.dropLast()) + right
    }
    return [pts[0], pts[pts.count - 1]]
}

func smoothClosedLoop(_ pts: [Pt], iters: Int) -> [Pt] {
    var cur = pts
    for _ in 0..<iters {
        var nxt = [Pt]()
        nxt.reserveCapacity(cur.count)
        let n = cur.count
        for i in 0..<n {
            let p0 = cur[(i - 1 + n) % n]
            let p1 = cur[i]
            let p2 = cur[(i + 1) % n]
            nxt.append(Pt(x: 0.25 * p0.x + 0.5 * p1.x + 0.25 * p2.x, y: 0.25 * p0.y + 0.5 * p1.y + 0.25 * p2.y))
        }
        cur = nxt
    }
    return cur
}

func loopToCubicSVG(_ rawLoop: [Pt], scale: Double, offsetX: Double, offsetY: Double, rdpEps: Double, smoothIters: Int) -> String {
    let sm = smoothClosedLoop(rawLoop, iters: smoothIters)
    // Split closed loop at farthest pair for closed RDP
    var closed = sm
    closed.append(sm[0])
    var simp = rdp(closed, rdpEps)
    if simp.count > 1 { simp.removeLast() }
    if simp.count < 3 { return "" }

    let n = simp.count
    let mapped = simp.map { Pt(x: ($0.x - offsetX) * scale, y: ($0.y - offsetY) * scale) }
    func fmt(_ v: Double) -> String { String(format: "%.1f", v) }

    // Catmull-Rom to Cubic Bezier closed loop (matches official 90% 'C' curve feel)
    var out = "M\(fmt(mapped[0].x)) \(fmt(mapped[0].y))"
    for i in 0..<n {
        let p0 = mapped[(i - 1 + n) % n]
        let p1 = mapped[i]
        let p2 = mapped[(i + 1) % n]
        let p3 = mapped[(i + 2) % n]
        let tension = 6.0
        let c1x = p1.x + (p2.x - p0.x) / tension
        let c1y = p1.y + (p2.y - p0.y) / tension
        let c2x = p2.x - (p3.x - p1.x) / tension
        let c2y = p2.y - (p3.y - p1.y) / tension
        out += "C\(fmt(c1x)) \(fmt(c1y)) \(fmt(c2x)) \(fmt(c2y)) \(fmt(p2.x)) \(fmt(p2.y))"
    }
    out += "Z"
    return out
}

// Usage: vectorize_anthropic <input.png> <output.svg> [ink_morph_steps: int, e.g. -1, 0, +1]
let args = CommandLine.arguments
let inPath = args[1]
let outSvg = args[2]
let inkMorph = args.count > 3 ? (Int(args[3]) ?? 0) : 0
let size = 768

guard let img = loadRGBA(inPath, targetSize: size) else {
    fputs("Failed to load image\n", stderr); exit(1)
}
let w = img.w, h = img.h

// Sample corner background color (average of 4 inner-corner patches to ignore any slight rounded corners)
var bgR = 0.0, bgG = 0.0, bgB = 0.0, bgN = 0.0
for py in [40, h - 41] {
    for px in [40, w - 41] {
        let idx = (py * w + px) * 4
        bgR += Double(img.rgba[idx]); bgG += Double(img.rgba[idx+1]); bgB += Double(img.rgba[idx+2]); bgN += 1
    }
}
bgR /= bgN; bgG /= bgN; bgB /= bgN

var inkMask = [Bool](repeating: false, count: w * h)
var whiteMask = [Bool](repeating: false, count: w * h)

// Ignore outer 5% border frame in case generator drew a card border
let padBorder = Int(Double(w) * 0.05)
for y in padBorder..<(h - padBorder) {
    for x in padBorder..<(w - padBorder) {
        let idx = (y * w + x) * 4
        let r = Double(img.rgba[idx]), g = Double(img.rgba[idx+1]), b = Double(img.rgba[idx+2])
        let lum = 0.299 * r + 0.587 * g + 0.114 * b
        let maxC = max(r, max(g, b)), minC = min(r, min(g, b))
        let sat = maxC > 0 ? (maxC - minC) / maxC : 0
        // Dark ink: low luminance
        if lum < 92 {
            inkMask[y * w + x] = true
        } else if lum > 205 && sat < 0.18 {
            // Warm white paper cutout shape: bright & low saturation
            whiteMask[y * w + x] = true
        }
    }
}

// Clean 1px spikes on whiteMask via morphological opening (erode -> dilate)
whiteMask = morph(whiteMask, w, h, dilate: false)
whiteMask = morph(whiteMask, w, h, dilate: true)

// Fill tiny 1px pinholes in white shape only directly underneath ink crossings
var whiteExpanded = morph(whiteMask, w, h, dilate: true)
for i in 0..<(w * h) {
    if whiteExpanded[i] && inkMask[i] { whiteMask[i] = true }
}

if inkMorph > 0 {
    for _ in 0..<inkMorph { inkMask = morph(inkMask, w, h, dilate: true) }
} else if inkMorph < 0 {
    for _ in 0..<(-inkMorph) { inkMask = morph(inkMask, w, h, dilate: false) }
}

inkMask = filterSmallComponents(inkMask, w, h, minPixels: 35)
whiteMask = filterSmallComponents(whiteMask, w, h, minPixels: 120)

// Center the combined bounding box at an adjustable working scale.
var minX = w, maxX = 0, minY = h, maxY = 0
for y in 0..<h {
    for x in 0..<w {
        let i = y * w + x
        if inkMask[i] || whiteMask[i] {
            if x < minX { minX = x }; if x > maxX { maxX = x }
            if y < minY { minY = y }; if y > maxY { maxY = y }
        }
    }
}
let bw = max(1, maxX - minX)
let bh = max(1, maxY - minY)
let targetSpan = 850.0
let scale = targetSpan / Double(max(bw, bh))
let cx = Double(minX + maxX) * 0.5
let cy = Double(minY + maxY) * 0.5
// Shift so (cx, cy) maps to (500, 500)
let offX = cx - 500.0 / scale
let offY = cy - 500.0 / scale

let whiteLoops = extractContours(whiteMask, w, h)
let inkLoops = extractContours(inkMask, w, h)

let whiteD = whiteLoops.map { loopToCubicSVG($0, scale: scale, offsetX: offX, offsetY: offY, rdpEps: 1.5, smoothIters: 2) }.filter { !$0.isEmpty }.joined(separator: " ")
let inkD = inkLoops.map { loopToCubicSVG($0, scale: scale, offsetX: offX, offsetY: offY, rdpEps: 0.75, smoothIters: 1) }.filter { !$0.isEmpty }.joined(separator: " ")

let svg = """
<svg width="1000" height="1000" viewBox="0 0 1000 1000" fill="none" xmlns="http://www.w3.org/2000/svg">
<path fill-rule="evenodd" clip-rule="evenodd" d="\(whiteD)" fill="#FAF9F5"/>
<path fill-rule="evenodd" clip-rule="evenodd" d="\(inkD)" fill="#141413"/>
</svg>
"""
try svg.write(to: URL(fileURLWithPath: outSvg), atomically: true, encoding: .utf8)
print("Vectorized -> \(outSvg) (white loops: \(whiteLoops.count), ink loops: \(inkLoops.count), bbox: \(bw)x\(bh), scale: \(String(format: "%.3f", scale)))")
