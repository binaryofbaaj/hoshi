import Foundation

private let speeds: [(Double, String)] = [(1, "live"), (60, "1 min/s"), (600, "10 min/s"), (3600, "1 hour/s")]

private func header(_ c: inout Canvas, place: Place, date: Date, facing: Double, speed: Int, live: Bool) {
    let f = DateFormatter(); f.dateFormat = "EEE d MMM  HH:mm"
    let lat = String(format: "%.1f°%@", abs(place.latitude), place.latitude >= 0 ? "N" : "S")
    var left = "星 hoshi   \(place.name) \(lat)   \(f.string(from: date))   facing \(Scene.direction(facing))"
    if speeds[speed].0 > 1 { left += "   ⏩ " + speeds[speed].1 }
    c.text(2, 0, left, 249)
    if live {
        let keys = "← → turn  l labels  c lines  f faster  t now  q quit"
        if Canvas.width(left) + Canvas.width(keys) + 6 < c.w { c.text(c.w - keys.count - 2, 0, keys, 239) }
    }
    // What's up, written along the ground.
    let up = Scene.lastUp.prefix(5).map { String(format: "%@ %@ %d°", $0.0, Scene.direction($0.2), Int($0.1)) }
    if !up.isEmpty { c.text(2, c.h - 1, "up now: " + up.joined(separator: " · "), 243) }
    if place.guessed == true {
        let hint = "(place guessed from your time zone: hoshi --city NAME)"
        if c.w - hint.count - 2 > 60 { c.text(c.w - hint.count - 2, c.h - 1, hint, 238) }
    }
}

@main struct Hoshi {
    static let usage = """
    hoshi: tonight's sky over your city, in the terminal.

      hoshi                          The sky right now (← → turn, l labels, c lines, f faster, t now, q quit)
      hoshi --city Kyoto             Set your place by name (saved)
      hoshi --here 35.0,135.8        Set your place by coordinates (saved, never sent anywhere)
      hoshi --facing S               Start facing N, NE, E, SE, S, SW, W or NW
      hoshi --at "2026-12-24 22:00"  Another time
      hoshi --once                   Print one picture and exit
      hoshi --forget                 Forget your place
    """

    static func main() {
        Place.app = "hoshi"
        var args = Array(CommandLine.arguments.dropFirst())
        if args.contains("--help") || args.contains("-h") { print(usage); return }
        func take(_ flag: String) -> String? {
            guard let i = args.firstIndex(of: flag) else { return nil }
            guard i + 1 < args.count else { fail("\(flag) needs a value") }
            let v = args[i + 1]; args.removeSubrange(i...i + 1); return v
        }
        if args == ["--forget"] { Place.forget(); print("Forgotten."); return }
        var place = Place.load()
        if let city = take("--city") {
            guard let p = Place.find(city: city) else { fail("Couldn't find \(city). Try --here LAT,LON instead.") }
            place = p; try? place.save(); print("Saved \(p.name) (\(String(format: "%.2f, %.2f", p.latitude, p.longitude))).")
        }
        if let here = take("--here") {
            guard let p = Place.parse(coordinates: here) else { fail("Use --here LAT,LON, for example --here 35.0,135.8") }
            place = p; try? place.save(); print("Saved \(p.name).")
        }
        var facing = 180.0
        if let f = take("--facing") {
            guard let i = Scene.compass.firstIndex(of: f.uppercased()) else { fail("--facing takes N, NE, E, SE, S, SW, W or NW") }
            facing = Double(i) * 45
        } else if place.latitude < 0 { facing = 0 } // look toward the equator
        var start = Date(), fixed = false
        if let at = take("--at") {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"
            guard let d = f.date(from: at) else { fail("Use --at \"YYYY-MM-DD HH:MM\"") }
            start = d; fixed = true
        }
        let once = args.contains("--once"); args.removeAll { $0 == "--once" }
        guard args.isEmpty else { fail(usage) }

        let env = ProcessInfo.processInfo.environment
        let tty = isatty(STDOUT_FILENO) == 1
        let color = env["NO_COLOR"] == nil && (tty || env["FORCE_COLOR"] != nil)
        if once || !tty || isatty(STDIN_FILENO) != 1 {
            var (w, h) = tty ? terminalSize() : (110, 34)
            if let c = env["COLUMNS"].flatMap(Int.init), let l = env["LINES"].flatMap(Int.init) { (w, h) = (c, l) }
            var c = Scene.draw(w: w, h: h - 1, date: start, latitude: place.latitude, longitude: place.longitude, facing: facing,
                               settings: Settings(), t: 0, meteor: nil)
            header(&c, place: place, date: start, facing: facing, speed: 0, live: false)
            print(c.render(color: color))
            return
        }

        signal(SIGINT) { _ in quitFlag = 1 }
        signal(SIGTERM) { _ in quitFlag = 1 }
        signal(SIGHUP) { _ in quitFlag = 1 }
        let terminal = Terminal()
        terminal.open()
        defer { terminal.close() }
        var settings = Settings(), speed = 0, simulated = start, last = Date(), size = (0, 0)
        var meteor: (Double, Double, Double)?
        let began = Date()
        while quitFlag == 0 {
            for key in terminal.keys() {
                switch key {
                case 113, 81, 3: quitFlag = 1
                case 60, 104: facing = norm360(facing - 15)          // ← or h
                case 62: facing = norm360(facing + 15)              // →
                case 76, 108: settings.labels.toggle()              // l
                case 99, 67: settings.lines.toggle()                // c
                case 102, 70: speed = (speed + 1) % speeds.count    // f
                case 116, 84: speed = 0; simulated = fixed ? start : Date() // t
                default: break
                }
            }
            let now = Date()
            simulated += now.timeIntervalSince(last) * speeds[speed].0
            last = now
            if speed == 0 && !fixed { simulated = now }
            let t = now.timeIntervalSince(began)
            if meteor == nil, Double.random(in: 0...1) < 0.004 {
                meteor = (Double.random(in: 0.1...0.8), Double.random(in: 0.25...0.7), 0)
            }
            if let m = meteor { meteor = m.2 > 40 ? nil : (m.0, m.1, m.2 + 3.5) }
            let s = terminalSize()
            let clear = s != size ? "\u{1b}[2J" : ""
            size = s
            var c = Scene.draw(w: s.0, h: s.1, date: simulated, latitude: place.latitude, longitude: place.longitude, facing: facing,
                               settings: settings, t: t, meteor: meteor)
            header(&c, place: place, date: simulated, facing: facing, speed: speed, live: true)
            write(clear + "\u{1b}[H" + c.render(color: color))
            usleep(80_000)
        }
    }

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("hoshi: \(message)\n".utf8))
        exit(1)
    }
}
