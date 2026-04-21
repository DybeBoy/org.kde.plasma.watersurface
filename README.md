# Water Surface — KDE Plasma 6 Wallpaper

An interactive water surface simulation wallpaper for KDE Plasma 6. Ripples respond to mouse movement and clicks in real time. The physics run entirely on the GPU via Qt Quick `ShaderEffect`.

---

## Features

- **GPU physics** — ping-pong height-field simulation compiled to `.qsb` (Vulkan GLSL 440, OpenGL, OpenGL ES)
- **Mouse interaction** — hover trails and clicks disturb the surface
- **Random droplets** — configurable rate of ambient raindrops
- **Specular highlights** — Phong shading on the water surface
- **Smart pause** — automatically pauses when a maximised or fullscreen window covers the desktop, with a per-app exclusion list
- **Standby mode** — drops to a low FPS after a configurable idle delay, wakes instantly on interaction
- **CFL-safe physics** — wave speed stays constant regardless of FPS via a Courant–Friedrichs–Lewy stability bound
- **Configurable background** — any image, or a built-in dark-blue fallback

---

## Requirements

| Dependency | Version |
|---|---|
| KDE Plasma | 6.0 or later |
| Qt | 6.x |
| Qt Quick / Qt RHI | bundled with Qt 6 |

To **rebuild shaders** from source you also need:

- CMake ≥ 3.20
- `qsb` (the Qt shader compiler, usually in `/usr/lib/qt6/bin/` or `/usr/lib64/qt6/bin/`)

Pre-compiled `.qsb` files are included in the repository so rebuilding is not required for normal installation.

---

## Installation

### Option A — kpackagetool (recommended)

```bash
kpackagetool6 --type Plasma/Wallpaper --install .
```

Run from inside the `org.kde.plasma.watersurface/` directory. Then right-click the desktop → *Configure Desktop and Wallpaper…* → choose **Water Surface**.

### Option B — manual copy

```bash
cp -r org.kde.plasma.watersurface \
    ~/.local/share/plasma/wallpapers/
```

### Uninstall

```bash
kpackagetool6 --type Plasma/Wallpaper --remove org.kde.plasma.watersurface
```

---

## Building Shaders

The compiled `.qsb` files are already checked in. Only rebuild if you modify the GLSL sources.

```bash
cmake -B build
cmake --build build
```

CMake will locate `qsb` automatically in common Qt 6 installation paths. Pass `-DQT6_DIR=…` if it is installed somewhere non-standard.

---

## Configuration

All options are exposed in the wallpaper settings dialog (*right-click desktop → Configure Desktop and Wallpaper…*).

### Background

| Setting | Default | Description |
|---|---|---|
| Background Image | *(none)* | Path to any image file. Leave empty for the dark-blue built-in fallback. |

### Water Physics

| Setting | Default | Range | Description |
|---|---|---|---|
| Wave Speed | 0.5 | 0.1 – 1.0 | Propagation speed of ripples across the surface. |
| Damping | 0.999 | 0.95 – 0.999 | Energy retained per frame. Higher = waves travel farther. |
| Distortion Strength | 0.04 | 0.0 – 0.05 | How strongly the height field warps the background image. |

### Visual Quality

| Setting | Default | Range | Description |
|---|---|---|---|
| Specular Intensity | 0.6 | 0.0 – 1.0 | Brightness of the Phong specular highlight on the water. |
| Distortions Strenght | 0.040 | 0.000 - 0.050 | How much the backround is distorted by the irregularities in the water. |

### Water Droplets

| Setting | Default | Range | Description |
|---|---|---|---|
| Enable Water Droplets | Off | — | Toggle ambient random droplets. |
| Droplets per Minute | 120 | 1 – 1920 | Rate of random droplets hitting the surface. |

### Performance

| Setting | Default | Description |
|---|---|---|
| Smart Pause | On | Pause simulation when a maximised or fullscreen window covers the desktop. |
| Smart-pause exclusion list | *(empty)* | Comma-separated app IDs that are ignored by smart pause (e.g. `org.kde.konsole` for a transparent terminal). App IDs are shown in the live window list in the settings dialog. |
| Simulation FPS | 60 | Active simulation frame rate cap (30 / 60 / 120). |
| Standby FPS | 10 | FPS used when the wallpaper has been idle (no mouse interaction). |
| Standby Delay | 5 s | Seconds of inactivity before dropping to standby FPS. |

---

## License

[LGPL-2.1-or-later](LICENSE)
