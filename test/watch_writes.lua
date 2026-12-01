-- Log any CPU write to the candidate free RAM ranges. Env: BOOT_OUT, FRAMES,
-- BATTLE (hex, debug ROM: start a battle at frame 400), A_EVERY (press A every N frames).
local dir = os.getenv("BOOT_OUT") or "/tmp"
local total = tonumber(os.getenv("FRAMES") or "6000")
local every = tonumber(os.getenv("A_EVERY") or "0")
local battle = os.getenv("BATTLE")
local frame, hits = 0, 0
local log = io.open(dir .. "/watch_log.txt", "w")
local seen = {}
local function watch(lo, hi)
  emu.addMemoryCallback(function(addr, value)
    local key = addr
    if not seen[key] then
      seen[key] = true
      hits = hits + 1
      local pc = emu.getState()["cpu.pc"]
      local k = emu.getState()["cpu.k"]
      log:write(string.format("[%6d] write $%06X = %02X  pc=%02X%04X\n", frame, addr, value, k, pc)); log:flush()
    end
  end, emu.callbackType.write, lo, hi, emu.cpuType.snes, emu.memType.snesMemory)
end
-- low RAM is reached through bank $00/$80 mirrors as well as $7E
for _, bank in ipairs({ 0x000000, 0x7E0000, 0x800000 }) do
  if os.getenv("CONTROL") then watch(bank + 0x1869, bank + 0x1870) end  -- inventory: must be written
  watch(bank + 0x1E1D, bank + 0x1E3F)
  watch(bank + 0x1E70, bank + 0x1E7F)
end
emu.addEventCallback(function()
  if every > 0 and frame % every < 6 then emu.setInput({ a = true }, 0) end
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if battle and frame == 400 then
    local WRAM = emu.memType.snesWorkRam
    local g = tonumber(battle, 16)
    emu.write(0x11E0, g & 0xFF, WRAM); emu.write(0x11E1, g >> 8, WRAM)
    emu.write(0x11E2, 0, WRAM); emu.write(0x11E3, 0, WRAM); emu.write(0x56, 1, WRAM)
  end
  if frame >= total then
    log:write(string.format("done: %d distinct addresses written\n", hits)); log:close(); emu.stop()
  end
end, emu.eventType.endFrame)
