function love.conf(t)
    t.identity = "parry-testbed"
    t.version = "11.5"
    t.window.title = "Parry Testbed"
    -- Real size is chosen in src/display.lua (fullscreen, or 80% of the desktop).
    t.window.width = 960
    t.window.height = 540
    t.window.resizable = true
    t.window.minwidth = 480
    t.window.minheight = 270
    t.window.highdpi = true
    t.window.usedpiscale = false
    t.window.vsync = 0 -- spec §7: V-Sync disabled
    t.modules.physics = false
    t.modules.video = false
end
