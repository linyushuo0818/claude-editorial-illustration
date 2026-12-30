import AppKit
import Foundation

// Exact 1D Felzenszwalb-Huttenlocher squared Euclidean distance transform
func edt1d(_ f: [Float], _ n: Int) -> [Float] {
    var d = [Float](repeating: 0, count: n)
    var v = [Int](repeating: 0, count: n)
    var z = [Float](repeating: 0, count: n + 1)
    var k = 0
    v[0] = 0
    z[0] = -Float.infinity
    z[1] = Float.infinity
    for q in 1..<n {
        var s = ((f[q] + Float(q * q)) - (f[v[k]] + Float(v[k] * v[k]))) / Float(2 * q - 2 * v[k])
        while s <= z[k] {
            k -= 1
            s = ((f[q] + Float(q * q)) - (f[v[k]] + Float(v[k] * v[k]))) / Float(2 * q - 2 * v[k])
        }
        k += 1
        v[k] = q
        z[k] = s
        z[k + 1] = Float.infinity
    }
    k = 0
    for q in 0..<n {
        while z[k + 1] < Float(q) { k += 1 }
        let dx = Float(q - v[k])
        d[q] = dx * dx + f[v[k]]
    }
    return d
}

func edt2d(_ mask: [Bool], _ w: Int, _ h: Int) -> [Float] {
    let inf: Float = 1e12
    var grid = [Float](repeating: 0, count: w * h)
    for i in 0..<(w * h) {
        grid[i] = mask[i] ? inf : 0
    }
    // columns
    var col = [Float](repeating: 0, count: h)
    for x in 0..<w {
        for y in 0..<h { col[y] = grid[y * w + x] }
        let out = edt1d(col, h)
        for y in 0..<h { grid[y * w + x] = out[y] }
    }
    // rows
    var row = [Float](repeating: 0, count: w)
    for y in 0..<h {
        let base = y * w
        for x in 0..<w { row[x] = grid[base + x] }
        let out = edt1d(row, w)
        for x in 0..<w { grid[base + x] = sqrt(out[x]) }
    }
    return grid
}

func loadMask(_ path: String, darkIsForeground: Bool) -> (mask: [Bool], w: Int, h: Int)? {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
          let rep = NSBitmapImageRep(data: data) else { return nil }
    let w = rep.pixelsWide
    let h = rep.pixelsHigh
    var mask = [Bool](repeating: false, count: w * h)
    guard let cg = rep.cgImage else { return nil }
    var rgba = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(data: &rgba, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    for i in 0..<(w * h) {
        let r = Int(rgba[i * 4])
        let g = Int(rgba[i * 4 + 1])
        let b = Int(rgba[i * 4 + 2])
        let lum = (r + g + b) / 3
        mask[i] = darkIsForeground ? (lum < 128) : (lum > 128)
    }
    return (mask, w, h)
}

func percentile(_ sorted: [Float], _ p: Float) -> Float {
    if sorted.isEmpty { return 0 }
    let idx = min(sorted.count - 1, max(0, Int(Float(sorted.count - 1) * p)))
    return sorted[idx]
}

// Usage: edt_audit <dir> <out_json> <id1> <id2> ...
let args = CommandLine.arguments
let dir = args[1]
let outPath = args[2]
let ids = Array(args[3...])

var results: [[String: Any]] = []

for id in ids {
    let inkPath = "\(dir)/\(id)_ink.svg.png"
    let shapePath = "\(dir)/\(id)_shape.svg.png"
    guard let ink = loadMask(inkPath, darkIsForeground: true) else { continue }
    let w = ink.w, h = ink.h
    let scaleTo1000: Float = 1000.0 / Float(max(w, h))

    let dt = edt2d(ink.mask, w, h)
    var inkPixels = 0
    var minX = w, maxX = 0, minY = h, maxY = 0
    var sumX: Double = 0, sumY: Double = 0
    var ridgeWidths: [Float] = []

    for y in 1..<(h - 1) {
        let row = y * w
        for x in 1..<(w - 1) {
            let idx = row + x
            if !ink.mask[idx] { continue }
            inkPixels += 1
            if x < minX { minX = x }; if x > maxX { maxX = x }
            if y < minY { minY = y }; if y > maxY { maxY = y }
            sumX += Double(x); sumY += Double(y)
            let d = dt[idx]
            if d < 1.2 { continue }
            // Check if local ridge maximum along either horizontal, vertical, or diagonal axis
            let hMax = d >= dt[idx - 1] && d >= dt[idx + 1]
            let vMax = d >= dt[idx - w] && d >= dt[idx + w]
            let d1Max = d >= dt[idx - w - 1] && d >= dt[idx + w + 1]
            let d2Max = d >= dt[idx - w + 1] && d >= dt[idx + w - 1]
            if (hMax && vMax) || (d1Max && d2Max) || (hMax && d >= 1.5 && (dt[idx - 1] < d || dt[idx + 1] < d)) || (vMax && d >= 1.5 && (dt[idx - w] < d || dt[idx + w] < d)) {
                let width1000 = 2.0 * d * scaleTo1000
                // Exclude giant solid ink blobs (> 75/1000) when measuring stroke thickness
                if width1000 >= 4.0 && width1000 <= 75.0 {
                    ridgeWidths.append(width1000)
                }
            }
        }
    }

    var shapePixels = 0
    if let shp = loadMask(shapePath, darkIsForeground: false) {
        for y in 0..<shp.h {
            let row = y * shp.w
            for x in 0..<shp.w {
                if shp.mask[row + x] {
                    shapePixels += 1
                    if x < minX { minX = x }; if x > maxX { maxX = x }
                    if y < minY { minY = y }; if y > maxY { maxY = y }
                    sumX += Double(x); sumY += Double(y)
                }
            }
        }
    }

    ridgeWidths.sort()
    let totalCanvas = Float(w * h)
    let totalFg = inkPixels + shapePixels
    let comX = totalFg > 0 ? Float(sumX / Double(totalFg)) * scaleTo1000 : 500
    let comY = totalFg > 0 ? Float(sumY / Double(totalFg)) * scaleTo1000 : 500
    let med = percentile(ridgeWidths, 0.50)
    let p10 = percentile(ridgeWidths, 0.10)
    let p25 = percentile(ridgeWidths, 0.25)
    let p75 = percentile(ridgeWidths, 0.75)
    let p90 = percentile(ridgeWidths, 0.90)

    results.append([
        "id": id,
        "inkAreaPct": round(Float(inkPixels) / totalCanvas * 10000) / 100,
        "shapeAreaPct": round(Float(shapePixels) / totalCanvas * 10000) / 100,
        "shapeToInkRatio": inkPixels > 0 ? round(Float(shapePixels) / Float(inkPixels) * 100) / 100 : 0,
        "strokeMedian1000": round(med * 10) / 10,
        "strokeP10": round(p10 * 10) / 10,
        "strokeP25": round(p25 * 10) / 10,
        "strokeP75": round(p75 * 10) / 10,
        "strokeP90": round(p90 * 10) / 10,
        "strokeSpreadRatio": med > 0 ? round((p90 - p10) / med * 100) / 100 : 0,
        "ridgeSamples": ridgeWidths.count,
        "bboxLeft1000": round(Float(minX) * scaleTo1000),
        "bboxRight1000": round(Float(maxX) * scaleTo1000),
        "bboxTop1000": round(Float(minY) * scaleTo1000),
        "bboxBottom1000": round(Float(maxY) * scaleTo1000),
        "comX1000": round(comX * 10) / 10,
        "comY1000": round(comY * 10) / 10,
    ])
}

let jsonData = try JSONSerialization.data(withJSONObject: results, options: [.prettyPrinted, .sortedKeys])
try jsonData.write(to: URL(fileURLWithPath: outPath))
print("Audited \(results.count) SVGs -> \(outPath)")
