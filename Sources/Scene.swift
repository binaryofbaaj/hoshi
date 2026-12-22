import Foundation

struct Star { let ra: Double, dec: Double, mag: Double, bv: Double }
struct Named { let ra: Double, dec: Double, name: String, ja: String }
struct Constellation { let ra: Double, dec: Double, name: String, ja: String, rank: Int }

enum Stars {
    static let all: [Star] = Catalog.stars.split(separator: ";").map {
        let f = $0.split(separator: ",").map { Double($0)! }
        return Star(ra: f[0], dec: f[1], mag: f[2], bv: f[3])
    }
    static let named: [Named] = Catalog.names.split(separator: ";").map {
        let f = $0.split(separator: ",", omittingEmptySubsequences: false)
        return Named(ra: Double(f[0])!, dec: Double(f[1])!, name: String(f[2]), ja: f.count > 3 ? String(f[3]) : "")
    }
    static let lines: [[(Double, Double)]] = Catalog.lines.split(separator: ";").map {
        $0.split(separator: " ").map { let p = $0.split(separator: ","); return (Double(p[0])!, Double(p[1])!) }
    }
    static let constellations: [Constellation] = Catalog.constellations.split(separator: ";").map {
        let f = $0.split(separator: ",", omittingEmptySubsequences: false)
        return Constellation(ra: Double(f[0])!, dec: Double(f[1])!, name: String(f[2]), ja: String(f[3]), rank: Int(f[4]) ?? 3)
    }
}

// A stereographic view: centred `facing` degrees round from north, looking a little up.
struct View {
    let w: Int, h: Int, facing: Double, lookUp = 30.0, horizonRow: Int, k: Double, cy: Double

    init(w: Int, h: Int, facing: Double, fov: Double = 120) {
        self.w = w; self.h = h; self.facing = facing
        horizonRow = h - max(4, h / 6)
        let edge = View.project(alt: 0, daz: fov / 2, lookUp: lookUp)
        k = Double(w) / 2 / edge.x
        let ground = View.project(alt: 0, daz: 0, lookUp: lookUp)
        cy = Double(horizonRow) + ground.y * k / 2
    }

    static func project(alt: Double, daz: Double, lookUp a0: Double) -> (x: Double, y: Double, ok: Bool) {
        let a = rad(alt), z = rad(daz), c = rad(a0)
        let cosc = sin(c) * sin(a) + cos(c) * cos(a) * cos(z)
        guard cosc > -0.6 else { return (0, 0, false) }
        let kk = 2 / (1 + cosc)
        return (kk * cos(a) * sin(z), kk * (cos(c) * sin(a) - sin(c) * cos(a) * cos(z)), true)
    }

    func screen(alt: Double, az: Double) -> (x: Int, y: Int)? {
        var daz = az - facing
        daz = daz.truncatingRemainder(dividingBy: 360); if daz > 180 { daz -= 360 }; if daz < -180 { daz += 360 }
        let p = View.project(alt: alt, daz: daz, lookUp: lookUp)
        guard p.ok else { return nil }
        let x = Int((Double(w) / 2 + p.x * k).rounded()), y = Int((cy - p.y * k / 2).rounded())
        return x >= 0 && x < w && y >= 0 && y < h ? (x, y) : nil
    }

    // Which way a screen cell looks.
    func sky(_ x: Int, _ y: Int) -> (alt: Double, az: Double) {
        let X = (Double(x) - Double(w) / 2) / k, Y = (cy - Double(y)) * 2 / k
        let rho = max(1e-9, hypot(X, Y)), c = 2 * atan(rho / 2), a0 = rad(lookUp)
        let alt = asin(max(-1, min(1, cos(c) * sin(a0) + Y * sin(c) * cos(a0) / rho)))
        let az = facing + deg(atan2(X * sin(c), rho * cos(a0) * cos(c) - Y * sin(a0) * sin(c)))
        return (deg(alt), norm360(az))
    }
}

struct Settings { var labels = true, lines = true }

enum Scene {
    static let compass = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

    static func direction(_ az: Double) -> String { compass[Int((norm360(az) + 22.5) / 45) % 8] }

    static func draw(w: Int, h: Int, date: Date, latitude: Double, longitude: Double, facing: Double,
                     settings: Settings, t: Double, meteor: (Double, Double, Double)?) -> Canvas {
        var c = Canvas(w, h, background: 16)
        let obs = Observer(latitude: latitude, longitude: longitude, date: date)
        let view = View(w: w, h: h, facing: facing)
        let sunEq = Planets.sunPosition(date), sun = obs.horizontal(ra: sunEq.ra, dec: sunEq.dec)
        // How dark it is: 0 in daylight, 1 in full night.
        let night = max(0, min(1, (-sun.alt - 2) / 14))
        let limit = -1.5 + 6.7 * night // faintest magnitude that shows

        // ---------------------------------------------------- sky: colour, airglow, twilight, the Milky Way
        let ridge: [Int] = (0..<w).map { x in
            let az = view.sky(x, view.horizonRow).az
            let hills = fbm(az / 14, 3.7, 11, octaves: 3) * 2.6 + fbm(az / 4, 1.3, 12, octaves: 2) * 0.9
            return view.horizonRow - Int(hills.rounded()) + 1
        }
        for y in 0..<h { for x in 0..<w where y < ridge[x] {
            let s = view.sky(x, y)
            let low = max(0, 1 - s.alt / 25) // near the horizon
            var away = abs(s.az - sun.az).truncatingRemainder(dividingBy: 360); if away > 180 { away = 360 - away }
            let towardSun = max(0, 1 - away / 110)
            // A real colour for this bit of sky, dithered into the terminal's 256 colours.
            let zenith = mix3(night < 0.5 ? mix3((62, 112, 186), (24, 38, 88), night * 2) : mix3((24, 38, 88), (4, 5, 11), (night - 0.5) * 2))
            let horizon = night < 0.5 ? mix3((176, 204, 232), (92, 88, 122), night * 2) : mix3((92, 88, 122), (22, 24, 32), (night - 0.5) * 2)
            var rgb = mix3(horizon, zenith, pow(max(0, s.alt) / 90, 0.45))
            let glowStrength = night > 0.85 ? 0 : max(0, 1 - abs(night - 0.25) / 0.6)
            let glow = pow(towardSun, 1.6) * pow(low, 1.4) * glowStrength
            rgb = (rgb.0 + 190 * glow, rgb.1 + 82 * glow, rgb.2 + 30 * glow)
            c.paint(x, y, r: rgb.0, g: rgb.1, b: rgb.2, fallback: xterm(rgb, x, y))
            if night > 0.6 && settings.lines { // the Milky Way, as faint dust
                let eq = obs.equatorial(alt: s.alt, az: s.az), g = galactic(ra: eq.ra, dec: eq.dec)
                let core = 0.55 + 0.45 * cos(rad(g.l))                  // brightest toward Sagittarius
                let band = exp(-pow(g.b / (7 + 4 * core), 2)) * core
                let dust = fbm(g.l / 6, g.b / 3, 21, octaves: 3) - (abs(g.b) < 3 ? fbm(g.l / 3, g.b, 22) * 0.5 : 0)
                let v = band * (0.4 + dust) * (night - 0.6) / 0.4 * (1 - low * 0.6)
                if v > 0.2 {
                    let bright = hash(x, y, 7)
                    if bright < v * 0.3 { c.put(x, y, bright < v * 0.06 ? ":" : "·", v > 0.5 ? 103 : 60) }
                }
            }
        }}

        // ---------------------------------------------------- constellation lines
        if settings.lines && night > 0.5 {
            for line in Stars.lines {
                var last: (x: Int, y: Int)?
                for (ra, dec) in line {
                    let hz = obs.horizontal(ra: ra, dec: dec)
                    let p = hz.alt > -2 ? view.screen(alt: hz.alt, az: hz.az) : nil
                    if let a = last, let b = p, abs(a.x - b.x) < w / 2 {
                        let steps = max(abs(b.x - a.x), abs(b.y - a.y) * 2)
                        if steps > 1 { for i in 1..<steps {
                            let u = Double(i) / Double(steps)
                            let x = Int((Double(a.x) + Double(b.x - a.x) * u).rounded()), y = Int((Double(a.y) + Double(b.y - a.y) * u).rounded())
                            if c.inside(x, y), y < ridge[x], i % 2 == 0, c.glyph[y * c.w + x] == " " { c.put(x, y, "·", 60) }
                        }}
                    }
                    last = p
                }
            }
        }

        // ---------------------------------------------------- stars
        for s in Stars.all {
            let hz = obs.horizontal(ra: s.ra, dec: s.dec)
            guard hz.alt > 0 else { continue }
            let airmass = 1 / max(0.08, sin(rad(hz.alt + 244 / (165 + 47 * pow(hz.alt, 1.1)))))
            let mag = s.mag + 0.25 * (airmass - 1)
            guard mag < limit, let p = view.screen(alt: hz.alt, az: hz.az), p.y < ridge[p.x] else { continue }
            // Twinkling grows toward the horizon.
            let tw = sin(t * (3 + hash(p.x, p.y, 3) * 5) + hash(p.x, p.y, 4) * 6.28) * (0.15 + 0.5 * min(1, airmass / 4))
            let m = mag + tw * (s.mag < 2.5 ? 0.6 : 0.3)
            let glyph: Unicode.Scalar = m < 0.6 ? "✦" : m < 1.7 ? "*" : m < 2.8 ? "+" : m < 3.9 ? "·" : "."
            let tint: UInt8 = s.bv < 0 ? 153 : s.bv < 0.3 ? 195 : s.bv < 0.6 ? 255 : s.bv < 1.0 ? 230 : s.bv < 1.4 ? 223 : 216
            let color: UInt8 = m < 2.8 ? tint : m < 3.9 ? (s.bv > 1.0 ? 180 : 250) : 244
            c.put(p.x, p.y, glyph, night < 0.5 && m > 1 ? 252 : color)
        }

        // ---------------------------------------------------- names (never on top of each other)
        var taken = [Bool](repeating: false, count: w * h)
        func label(_ x: Int, _ y: Int, _ text: String, _ color: UInt8) {
            let n = Canvas.width(text)
            guard y > 0, y < h, x >= 0, x + n < w else { return }
            for i in max(0, x - 1)..<min(w, x + n + 1) where taken[y * w + i] { return }
            for i in max(0, x - 1)..<min(w, x + n + 1) { taken[y * w + i] = true }
            c.text(x, y, text, color)
        }
        // ---------------------------------------------------- planets, Moon, Sun
        var up: [(String, Double, Double)] = []
        for b in Planets.all(date) {
            let hz = obs.horizontal(ra: b.ra, dec: b.dec)
            guard hz.alt > 0, night > 0.12, b.mag < limit + 1.5 else { continue }
            up.append((b.name, hz.alt, hz.az))
            guard let p = view.screen(alt: hz.alt, az: hz.az), p.y < ridge[p.x] else { continue }
            c.put(p.x, p.y, "●", b.color); taken[p.y * w + p.x] = true
            if settings.labels { label(p.x + 2, p.y, b.name + " " + b.ja, b.color) }
        }
        let moon = Sky(date)
        let mhz = obs.horizontal(ra: moon.ra, dec: moon.dec)
        if mhz.alt > -0.5 {
            up.append(("Moon", mhz.alt, mhz.az))
            if let p = view.screen(alt: mhz.alt, az: mhz.az), p.y < ridge[p.x] {
                // A tiny lit disc: which side is lit follows the phase.
                let lit = moon.illumination, waxing = moon.waxing
                let left: Unicode.Scalar = lit > 0.65 || !waxing ? "(" : " ", right: Unicode.Scalar = lit > 0.65 || waxing ? ")" : " "
                c.put(p.x - 1, p.y, left, 230); c.put(p.x, p.y, lit > 0.35 ? "@" : lit > 0.1 ? "o" : ".", 230); c.put(p.x + 1, p.y, right, 230)
                for (dx, ch) in [(-2, "-"), (2, "-")] where lit > 0.5 && night > 0.4 { c.put(p.x + dx, p.y, Unicode.Scalar(ch)!, 238) }
                if settings.labels { label(p.x + 3, p.y, String(format: "Moon 月 %d%%", Int(lit * 100)), 187) }
            }
        }
        if sun.alt > -1, let p = view.screen(alt: sun.alt, az: sun.az), p.y < ridge[p.x] {
            c.text(p.x - 1, p.y, "(O)", 227)
        }

        if settings.labels && night > 0.45 {
            for con in Stars.constellations where con.rank == 1 {
                let hz = obs.horizontal(ra: con.ra, dec: con.dec)
                guard hz.alt > 8, let p = view.screen(alt: hz.alt, az: hz.az) else { continue }
                let text = con.name.uppercased() + (con.ja.isEmpty ? "" : " " + con.ja)
                if p.y > 1, p.y < ridge[max(0, min(w - 1, p.x))] - 1 { label(p.x - Canvas.width(text) / 2, p.y, text, 61) }
            }
            for s in Stars.named {
                let hz = obs.horizontal(ra: s.ra, dec: s.dec)
                guard hz.alt > 2, let p = view.screen(alt: hz.alt, az: hz.az) else { continue }
                label(p.x + 2, p.y, s.ja.isEmpty ? s.name : s.name + " " + s.ja, 245)
            }
        }

        // ---------------------------------------------------- a meteor now and then
        if let (start, angle, along) = meteor, night > 0.7 {
            for k in 0..<7 {
                let u = along - Double(k) * 0.8
                let x = Int(start * Double(w) + cos(angle) * u * 2), y = Int(2 + Double(h) * 0.1 + sin(angle) * u)
                if c.inside(x, y), y < ridge[x] { c.put(x, y, k == 0 ? "*" : k < 3 ? "-" : ".", k == 0 ? 231 : k < 3 ? 250 : 240) }
            }
        }

        // ---------------------------------------------------- the ground and the compass
        let groundBg: UInt8 = night > 0.6 ? 16 : night > 0.2 ? 233 : 236
        for x in 0..<w {
            for y in max(0, ridge[x])..<h { c.paint(x, y, groundBg); c.put(x, y, " ", 16) }
            let az = view.sky(x, view.horizonRow).az
            if hash(Int(az * 2), 5, 31) > 0.985 { // a pine on the ridge
                let top = ridge[x]
                c.put(x, top - 1, "^", 232); c.put(x, top - 2, "^", 232)
                if night < 0.6 { c.put(x, top - 1, "^", 235); c.put(x, top - 2, "^", 235) }
            }
        }
        for (i, name) in compass.enumerated() {
            guard let p = view.screen(alt: 0, az: Double(i) * 45) else { continue }
            let y = min(h - 1, max(ridge[max(0, min(w - 1, p.x))], view.horizonRow) + 1)
            c.text(p.x - name.count / 2, y, name, i == 0 ? 131 : 241)
        }
        lastUp = up.sorted { $0.1 > $1.1 }
        return c
    }

    nonisolated(unsafe) static var lastUp: [(String, Double, Double)] = []
}

// ---------------------------------------------------------------- colour

func mix3(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double) -> (Double, Double, Double) {
    let u = max(0, min(1, t)); return (a.0 + (b.0 - a.0) * u, a.1 + (b.1 - a.1) * u, a.2 + (b.2 - a.2) * u)
}
func mix3(_ a: (Double, Double, Double)) -> (Double, Double, Double) { a }

private let xtermColours: [(UInt8, Double, Double, Double)] = {
    var out: [(UInt8, Double, Double, Double)] = []
    let level: [Double] = [0, 95, 135, 175, 215, 255]
    for r in 0..<6 { for g in 0..<6 { for b in 0..<6 { out.append((UInt8(16 + r * 36 + g * 6 + b), level[r], level[g], level[b])) } } }
    for i in 0..<24 { let v = Double(8 + i * 10); out.append((UInt8(232 + i), v, v, v)) }
    return out
}()
nonisolated(unsafe) private var colourCache: [Int: UInt8] = [:]

// Nearest xterm colour, keeping the hue.
func xterm(_ rgb: (Double, Double, Double), _ x: Int, _ y: Int) -> UInt8 {
    let nudge = 0.0
    let r = max(0, min(255, rgb.0 + nudge)), g = max(0, min(255, rgb.1 + nudge)), b = max(0, min(255, rgb.2 + nudge))
    let key = Int(r) / 3 << 16 | Int(g) / 3 << 8 | Int(b) / 3
    if let hit = colourCache[key] { return hit }
    var best: UInt8 = 16, bestD = Double.infinity
    for (code, cr, cg, cb) in xtermColours {
        let d = (r - cr) * (r - cr) + (g - cg) * (g - cg) + (b - cb) * (b - cb)
        if d < bestD { bestD = d; best = code }
    }
    colourCache[key] = best
    return best
}
