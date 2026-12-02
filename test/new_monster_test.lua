-- New monster battle (debug ROM): patch battle formation 0 so its first
-- monster is MONSTER (hex, e.g. 19F = Kaiser Dragon), start the battle,
-- screenshot it and log the monster's battle stats; let the battle run.
-- Env: BOOT_OUT, MONSTER, FORMATIONS (ROM offset of BattleMonsters), FRAMES.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local W = emu.memType.snesWorkRam
local ROM = emu.memType.snesPrgRom
local mon = tonumber(os.getenv("MONSTER") or "19F", 16)
local form = tonumber(os.getenv("FORMATIONS") or "0F2000", 16)
local total = tonumber(os.getenv("FRAMES") or "2400")
local frame = 0
local log = io.open(dir .. "/new_monster_log.txt", "w")
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 200 then
    emu.write(form + 2, mon & 0xFF, ROM)
    local top = emu.read(form + 14, ROM)
    if mon >= 0x100 then top = top | 1 else top = top & 0xFE end
    emu.write(form + 14, top, ROM)
    log:write(string.format("formation 0 patched: monster %03X (bytes %02X .. top %02X)\n", mon,
      emu.read(form + 2, ROM), emu.read(form + 14, ROM)))
  elseif frame == 242 then
    emu.write(0x11E0, 0, W); emu.write(0x11E1, 0, W); emu.write(0x11E2, 0, W); emu.write(0x11E3, 0, W)
    emu.write(0x56, 1, W)
  elseif frame == 520 or frame == 1200 or frame == total then
    local fh = io.open(string.format("%s/newmon_%d.png", dir, frame), "wb"); fh:write(emu.takeScreenshot()); fh:close()
    -- monster slot 0 = target 8: current hp, max hp, level
    log:write(string.format("[%d] monster hp=%d max=%d level=%d status=%02X\n", frame,
      emu.read(0x3BF4 + 8, W) + 256 * emu.read(0x3BF5 + 8, W),
      emu.read(0x3C1C + 8, W) + 256 * emu.read(0x3C1D + 8, W),
      emu.read(0x3B18 + 8, W), emu.read(0x3EE4 + 8, W)))
    log:flush()
    if frame == total then log:close(); emu.stop() end
  end
end, emu.eventType.endFrame)
