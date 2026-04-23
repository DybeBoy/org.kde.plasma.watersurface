import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root

    // -------------------------------------------------------------------------
    // Configuration shortcuts
    // -------------------------------------------------------------------------
    readonly property int    simRes:              wallpaper.configuration.SimulationResolution
    // Height of the physics grid: simRes wide, aspect-ratio-scaled tall so each
    // texel covers the same physical area in both axes (isotropic simulation).
    readonly property int    simHeight:           Math.max(1, Math.round(simRes / Math.max(1.0, root.width / root.height)))
    readonly property real   texelSz:             1.0 / simRes
    readonly property real   cfgWaveSpeed:        wallpaper.configuration.WaveSpeed
    readonly property real   cfgDamping:          wallpaper.configuration.Damping
    readonly property real   cfgDistortion:       wallpaper.configuration.DistortionStrength
    readonly property real   cfgSpecular:         wallpaper.configuration.SpecularIntensity
    readonly property bool   cfgDroplets:         wallpaper.configuration.DropletsEnabled
    readonly property int    cfgDropletsRate:     wallpaper.configuration.DropletsRate
    readonly property string cfgImagePath:        wallpaper.configuration.ImagePath
    readonly property bool   cfgSmartPause:      wallpaper.configuration.SmartPause
    readonly property int    cfgFPS:              wallpaper.configuration.SimulationFPS
    readonly property int    cfgStandbyFPS:       wallpaper.configuration.StandbyFPS
    readonly property int    cfgStandbyDelay:     wallpaper.configuration.StandbyDelay
    readonly property string cfgPauseExcludeList: wallpaper.configuration.PauseExcludeList

    // Derived: true when the simulation should be paused
    readonly property bool simPaused: root.cfgSmartPause && windowModel.shouldPause

    // Standby mode: true after cfgStandbyDelay seconds of no interaction.
    // The simulationTimer runs at cfgFPS when false, cfgStandbyFPS when true.
    property bool inStandby: false

    // Minimum physics FPS to keep the CFL stability limit from being hit.
    // The wave shader clamps dtScale ≤ cMax/waveSpeed; if dtScale (= interval × 0.06)
    // exceeds that limit, the per-second propagation distance shrinks and waves
    // visually slow down.  Enforcing fps ≥ physicsMinFPS keeps dtScale ≤ CFL.
    // cMax = 1/sqrt(2): Von Neumann stability bound for isotropic 2-D leapfrog
    // (equal stencil coefficients; valid because the physics grid is aspect-ratio-matched)
    readonly property int physicsMinFPS: {
        var cMax = 1.0 / Math.sqrt(2.0)
        return Math.ceil(root.cfgWaveSpeed * 60.0 / cMax)
    }

    // Droplet slot alternator (cycles 0→1→0→…)
    property int dropletSlot: 0

    // Interpolated hover trail: CPU-side path interpolation enqueues positions
    // at fixed UV spacing; the sim tick flushes them into 16 shader slots.
    property var  hoverQueue:  []
    property real hoverLastU: -1.0   // UV of last queued stamp; -1 = unset
    property real hoverLastV: -1.0

    // Pre-computed constants — allocated once at startup, reused every tick.
    // Avoids per-tick GC pressure that causes Alt+Tab stutter at high FPS.
    readonly property var      hoverSlotNames:         ["hover0","hover1","hover2","hover3","hover4","hover5",
                                                        "hover6","hover7","hover8","hover9","hover10","hover11",
                                                        "hover12","hover13","hover14","hover15"]
    readonly property vector4d zeroVec4:               Qt.vector4d(0, 0, 0, 0)
    // How many slots were written last tick — only those need zeroing this tick.
    property int               hoverSlotsWrittenLastTick: 0

    // -------------------------------------------------------------------------
    // Background: dark-blue fallback (always available, not shown directly)
    // -------------------------------------------------------------------------
    Rectangle {
        id: bgFallback
        width:  root.width
        height: root.height
        color:  "#080F2E"
        visible: false
    }

    // -------------------------------------------------------------------------
    // Background: user image (not shown directly, captured into a texture)
    // -------------------------------------------------------------------------
    Image {
        id: bgImage
        anchors.fill: parent
        source:       root.cfgImagePath !== "" ? root.cfgImagePath : ""
        fillMode:     Image.PreserveAspectCrop
        asynchronous: true
        visible:      false
    }

    // Captures whichever background is active into a sampler2D for the render
    // shader.  Switches automatically when the image finishes loading.
    ShaderEffectSource {
        id: bgCapture
        sourceItem: (bgImage.status === Image.Ready) ? bgImage : bgFallback
        live:       true
        visible:    false
    }

    // -------------------------------------------------------------------------
    // Physics pass — runs the wave simulation
    //
    // This item is never shown on screen; it renders only into waterStateSrc
    // via ShaderEffectSource below.  The ping-pong loop is:
    //   physicsShader reads waterStateSrc → ShaderEffectSource captures output
    //   → waterStateSrc feeds physicsShader on the next frame.
    // -------------------------------------------------------------------------
    ShaderEffect {
        id:       physicsShader
        width:    root.simRes
        height:   root.simHeight
        visible:  false
        blending: false          // raw data output — never alpha-blend

        // Ping-pong: reads the ShaderEffectSource that captures this shader's
        // own previous output (recursive: true makes this legal in Qt Quick).
        property var  prevState: waterStateSrc

        // Physics uniforms — matched by name to GLSL UBO members
        property real waveSpeed:   root.cfgWaveSpeed
        property real damping:     root.cfgDamping
        property real texelSize:   root.texelSz
        property real aspectRatio: root.width / root.height
        // dtScale = actualInterval / (1000/60). Using a fixed 60fps reference
        // means the wave propagation speed is independent of cfgFPS — changing
        // the FPS setting only affects smoothness, not simulation speed.
        property real dtScale: simulationTimer.interval * 0.06

        // Hover trail: 16 slots, flushed from the interpolation queue each tick
        property vector4d hover0:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover1:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover2:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover3:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover4:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover5:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover6:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover7:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover8:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover9:  Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover10: Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover11: Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover12: Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover13: Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover14: Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d hover15: Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        // ripple1: mouse click
        // ripple2/3: random droplets
        property vector4d ripple1: Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d ripple2: Qt.vector4d(0.0, 0.0, 0.0, 0.0)
        property vector4d ripple3: Qt.vector4d(0.0, 0.0, 0.0, 0.0)

        fragmentShader: "shaders/water_physics.frag.qsb"
        vertexShader:   "shaders/water_physics.vert.qsb"
    }

    // Ping-pong render target: captures physicsShader's output each frame and
    // feeds it back as prevState for the next frame.
    ShaderEffectSource {
        id:          waterStateSrc
        sourceItem:  physicsShader
        recursive:   true
        live:        false          // driven manually by simulationTimer below
        textureSize: Qt.size(root.simRes, root.simHeight)
        hideSource:  true
    }

    // Drives the simulation at the configured FPS (or standby FPS when idle).
    // Calling scheduleUpdate() triggers exactly one capture of physicsShader.
    Timer {
        id:       simulationTimer
        // In standby the FPS is clamped to physicsMinFPS so the CFL stability
        // bound (cMax/waveSpeed) is never hit and wave speed stays constant.
        interval: root.inStandby
                  ? Math.round(1000.0 / Math.max(root.physicsMinFPS, root.cfgStandbyFPS))
                  : Math.round(1000.0 / Math.max(1, root.cfgFPS))
        running:  !root.simPaused
        repeat:   true
        onTriggered: {
            // Flush up to 16 queued hover stamps into shader slots.
            // Only zero the slots that were written last tick (not always 16)
            // and skip the slice when the queue is already empty — eliminating
            // all JS heap allocations at idle (fixes Alt+Tab GC stutter).
            var q     = root.hoverQueue
            var n     = Math.min(q.length, 16)
            var names = root.hoverSlotNames
            var zero  = root.zeroVec4
            var prev  = root.hoverSlotsWrittenLastTick

            for (var i = 0; i < n; i++)
                physicsShader[names[i]] = Qt.vector4d(q[i].x, q[i].y, 0.18, 0.025)
            for (var j = n; j < prev; j++)
                physicsShader[names[j]] = zero

            root.hoverSlotsWrittenLastTick = n
            if (n > 0) root.hoverQueue = q.slice(n)
            waterStateSrc.scheduleUpdate()
        }
    }

    // -------------------------------------------------------------------------
    // Smart-pause: monitors maximised/fullscreen windows on this screen
    // -------------------------------------------------------------------------
    WindowModel {
        id: windowModel
        // Read Screen.* here at the WallpaperItem root level — this is the only
        // context in which Screen reliably reflects the containment's actual
        // screen rather than the application's primary screen.
        screenRect:  Qt.rect(Screen.virtualX, Screen.virtualY, Screen.width, Screen.height)
        excludeList: root.cfgPauseExcludeList
    }

    // -------------------------------------------------------------------------
    // Render pass — composites water effect over the background image
    //
    // Reads the current wave heights (waterStateSrc), distorts the background
    // UV, adds a specular highlight, and fills the screen.
    // -------------------------------------------------------------------------
    ShaderEffect {
        id:           renderShader
        anchors.fill: parent
        blending:     false         // fully opaque wallpaper, skip blend stage

        property var  waterState:         waterStateSrc
        property var  bgSource:           bgCapture
        property real distortionStrength: root.cfgDistortion
        property real specularIntensity:  root.cfgSpecular
        property real texelSize:          root.texelSz

        fragmentShader: "shaders/water_render.frag.qsb"
        vertexShader:   "shaders/water_render.vert.qsb"
    }

    // -------------------------------------------------------------------------
    // Mouse interaction
    // -------------------------------------------------------------------------

    // HoverHandler uses Qt 6's low-level pointer event system and directly
    // requests hover tracking from the window, unlike MouseArea.hoverEnabled
    // which relies on the parent item accepting hover events. This makes it
    // work on non-primary screens in Plasma 6 where the containment window
    // may not forward hover events to a MouseArea.
    HoverHandler {
        id: hoverHandler

        onPointChanged: {
            if (root.inStandby) {
                root.inStandby = false
                simulationTimer.stop()
                simulationTimer.start()
            }
            standbyTimer.restart()

            var cx = hoverHandler.point.position.x / root.width
            var cy = hoverHandler.point.position.y / root.height

            // First event after entering/re-entering — seed start point only.
            if (root.hoverLastU < 0.0) {
                root.hoverLastU = cx
                root.hoverLastV = cy
                return
            }

            // Walk from the last stamped UV to the current cursor, enqueuing
            // one position every 'spacing' UV units. This gives a uniform dot
            // density regardless of mouse speed or OS polling rate.
            var dx      = cx - root.hoverLastU
            var dy      = cy - root.hoverLastV
            var dist    = Math.sqrt(dx * dx + dy * dy)
            var spacing = 0.015
            if (dist < spacing * 0.5) return  // cursor barely moved

            var nx = root.hoverLastU
            var ny = root.hoverLastV
            var q  = root.hoverQueue
            while (dist >= spacing && q.length < 64) {
                nx   += (dx / dist) * spacing
                ny   += (dy / dist) * spacing
                q.push({x: nx, y: ny})
                dx    = cx - nx
                dy    = cy - ny
                dist  = Math.sqrt(dx * dx + dy * dy)
            }
            root.hoverLastU = nx
            root.hoverLastV = ny
        }

        onHoveredChanged: {
            if (!hovered) {
                // Reset so the next entry doesn't interpolate across the gap.
                root.hoverLastU = -1.0
                root.hoverLastV = -1.0
            }
        }
    }

    // Click handler — hoverEnabled false so it doesn't interfere with HoverHandler.
    MouseArea {
        id:           mouseArea
        anchors.fill: parent
        hoverEnabled: false

        onPressed: function(mouse) {
            if (root.inStandby) {
                root.inStandby = false
                simulationTimer.stop()
                simulationTimer.start()
            }
            standbyTimer.restart()
            // Randomise size so each click feels unique and distinct from droplets.
            var clickStrength = 0.55 + Math.random() * 0.5    // 0.55 – 1.05
            var clickRadius   = 0.035 + Math.random() * 0.04  // 0.035 – 0.075 (always bigger than droplets)
            physicsShader.ripple1 = Qt.vector4d(
                mouse.x / width,
                mouse.y / height,
                clickStrength,
                clickRadius
            )
            clickDecayTimer.restart()
        }
    }

    // Standby timer: drop to cfgStandbyFPS after cfgStandbyDelay seconds of
    // no hover or click interaction. Restarted on every interaction event.
    Timer {
        id:       standbyTimer
        interval: root.cfgStandbyDelay * 1000
        running:  !root.simPaused
        repeat:   false
        onTriggered: {
            root.inStandby = true
            simulationTimer.stop()
            simulationTimer.start()
        }
    }

    // Zero out the click ripple — slightly longer so the splash feels punchy.
    Timer {
        id:       clickDecayTimer
        interval: 80
        onTriggered: physicsShader.ripple1 = Qt.vector4d(
                         physicsShader.ripple1.x, physicsShader.ripple1.y, 0.0, 0.0)
    }

    // -------------------------------------------------------------------------
    // Random water droplets
    // -------------------------------------------------------------------------
    Timer {
        id:       dropletTimer
        interval: Math.round(60000.0 / root.cfgDropletsRate)
        running:  root.cfgDroplets && !root.simPaused
        repeat:   true

        onTriggered: {
            var x        = Math.random()
            var y        = Math.random()
            var strength = 0.2 + Math.random() * 0.4   // 0.2 – 0.6  (lighter than clicks)
            var radius   = 0.007 + Math.random() * 0.02 // 0.007 – 0.027 (always smaller than clicks)

            if (root.dropletSlot % 2 === 0) {
                physicsShader.ripple2 = Qt.vector4d(x, y, strength, radius)
            } else {
                physicsShader.ripple3 = Qt.vector4d(x, y, strength, radius)
            }
            root.dropletSlot++
            dropletDecayTimer.restart()
        }
    }

    // Zero out both droplet slots after 200 ms (the impulse has been injected
    // by then; keeping it active would add energy every frame).
    Timer {
        id:       dropletDecayTimer
        interval: 200
        onTriggered: {
            physicsShader.ripple2 = Qt.vector4d(
                physicsShader.ripple2.x, physicsShader.ripple2.y, 0.0, 0.0)
            physicsShader.ripple3 = Qt.vector4d(
                physicsShader.ripple3.x, physicsShader.ripple3.y, 0.0, 0.0)
        }
    }
}
