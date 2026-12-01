-- Fight animation test (debug ROM): Apocalypse in Terra's weapon slot; in
-- battle, press A repeatedly so characters Fight; log the weapon animation
-- numbers passed to InitWeaponAnim (and the hand items behind them).
-- Env: BOOT_OUT, INIT_ANIM (hex addr of InitWeaponAnim), FRAMES.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local addr = tonumber(os.getenv("INIT_ANIM") or "C19D7F", 16)
local total = tonumber(os.getenv("FRAMES") or "3000")
local frame, n = 0, 0
local log = io.open(dir .. "/fight_anim_log.txt", "w")
emu.addMemoryCallback(function()
  if n >= 12 then return end
  n = n + 1
  local s = emu.getState()
  log:write(string.format("[%d] InitWeaponAnim a=%02X  (mon flag %02X)\n", frame, s["cpu.a"] & 0xFF,
    emu.read(0x7EECBB - 0x7E0000, W)))
  log:flush()
  if n <= 6 then
    local fh = io.open(string.format("%s/fight_%d.png", dir, n), "wb"); fh:write(emu.takeScreenshot()); fh:close()
  end
end, emu.callbackType.exec, addr, addr, emu.cpuType.snes, emu.memType.snesMemory)
emu.addEventCallback(function()
  if frame > 400 and frame % 16 < 4 then emu.setInput({ a = true }, 0) end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 200 then
    emu.write(0x161F, 0x00, W); emu.write(0x1E70, 0x01, W)        -- Terra: Apocalypse
    log:write(string.format("terra weapon %02X, locke %02X, cyan %02X, edgar %02X\n",
      emu.read(0x161F, W), emu.read(0x1644, W), emu.read(0x1669, W), emu.read(0x168E, W)))
  elseif frame == 242 then
    emu.write(0x11E0, 0, W); emu.write(0x11E1, 0, W); emu.write(0x11E2, 0, W); emu.write(0x11E3, 0, W)
    emu.write(0x56, 1, W)
  elseif frame >= 300 and frame < total and frame % 60 == 0 then
    emu.write(0x3BF4 + 8, 0xFF, W); emu.write(0x3BF5 + 8, 0x7F, W)  -- keep the monster alive
  elseif frame >= total then
    log:close(); emu.stop()
  end
end, emu.eventType.endFrame)
