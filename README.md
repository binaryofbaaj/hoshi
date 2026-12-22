# hoshi 星

**Tonight's sky over your city, in the terminal.**

hoshi shows the real sky above you right now: the stars at their real colours and brightness, the constellations, the planets, the Moon in its phase, and on dark nights the Milky Way. It looks the way it would if you stepped outside and faced one direction. Turn with the arrow keys. Fast-forward to watch Orion rise and set. At dusk, the glow on the side where the sun went down slowly fades and the stars come out.

![The winter sky over Kyoto: Orion, Sirius, Gemini and Jupiter rising](docs/preview.png)

![Dusk, the summer Milky Way over Scorpius and Sagittarius, Venus at dawn, and Orion setting in March](docs/skies.png)

## Install

**macOS 13 or later**, Apple Silicon or Intel, in Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/hoshi/main/install.sh | sh
hoshi --city Kyoto        # once, with your own city
hoshi
```

**Windows 10 or 11**, in PowerShell or Windows Terminal:

```powershell
irm https://raw.githubusercontent.com/binaryofbaaj/hoshi/main/install.ps1 | iex
```

**From source:** `git clone https://github.com/binaryofbaaj/hoshi && cd hoshi && make install` (on Windows, with [Swift](https://www.swift.org/install/windows/) installed: `.\build.ps1`)

**Uninstall:** `rm ~/.local/bin/hoshi && rm -rf ~/.config/hoshi` (on Windows: `Remove-Item -Recurse $env:LOCALAPPDATA\Programs\hoshi`)

## Use

| Key | |
| --- | --- |
| `←` `→` | Turn 15° |
| `f` | Faster: live → 1 min/s → 10 min/s → 1 hour/s |
| `t` | Back to now |
| `l` | Names on or off |
| `c` | Constellation lines and the Milky Way on or off |
| `q` | Quit |

```sh
hoshi --city "Cape Town"        # set your place by name (saved)
hoshi --here 35.0,135.8         # or by coordinates, which are never sent anywhere
hoshi --facing N                # start facing N, NE, E, SE, S, SW, W or NW
hoshi --at "2026-12-24 22:00"   # another night (in your Mac's time zone)
hoshi --once                    # print one picture
```

Before you set a place, hoshi uses the main city of your Mac's time zone, so it works straight away and offline. If you've already set a place in tsuki or kissa, hoshi uses that.

**Colour:** in terminals with 24-bit colour (iTerm2, recent Terminal, Ghostty, WezTerm, Kitty), the twilight sky is a smooth gradient. Other terminals get the nearest of the 256 standard colours.

## What's in the sky

- **2,061 stars** down to magnitude 5.2, about what you'd see from a dark village. Each is coloured by its temperature, from blue-white Rigel to orange Betelgeuse. Stars near the horizon dim and twinkle more, as they do through thicker air.
- **Constellations** with their Latin and Japanese names (ORION オリオン座), and the brightest stars with their names. Some also carry their old Japanese names: Vega 織姫星 and Altair 彦星, the weaver and the herdsman of Tanabata, and Betelgeuse 平家星 and Rigel 源氏星, the red and white of the Heike and Genji clans.
- **Planets** from Mercury to Saturn, the **Moon** with its phase, and the **Sun** by day.
- **The Milky Way**, traced along the plane of the galaxy and brightest toward its centre in Sagittarius.
- Every so often, a **meteor**.

Positions come from low-precision orbital formulas (Paul Schlyter's), good to within a degree or so. That's plenty for a sky you're looking at. The star and constellation data is from [d3-celestial](https://github.com/ofrohn/d3-celestial) by Olaf Frohn (BSD-3-Clause; see `data/LICENSE-d3-celestial`). It's built into the program by `scripts/catalog.py`.

## Build

```sh
make            # .build/hoshi
make install    # ~/.local/bin/hoshi
make dist       # universal release package: dist/hoshi-macos.tar.gz
.\build.ps1 -Package   # Windows release package: dist\hoshi-windows-x64.zip
```
