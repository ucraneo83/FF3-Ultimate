-- Force the first PlayMovie call (boot) to play movie MOVIE_ID instead, then
-- screenshot at SHOTS. Env: MOVIE_ID, SHOTS, BOOT_OUT, PLAY_ADDR (hex).
local dir = os.getenv("BOOT_OUT") or "/tmp"
local id = tonumber(os.getenv("MOVIE_ID") or "2")
local addr = tonumber(os.getenv("PLAY_ADDR") or "F00000", 16)
local shots, last = {}, 0
for n in string.gmatch(os.getenv("SHOTS") or "600", "%d+") do
  n = tonumber(n); shots[n] = true; if n > last then last = n end
end
local frame, done = 0, false
emu.addMemoryCallback(function()
  if done then return end
  done = true
  local st = emu.getState()
  emu.setState({ ["cpu.a"] = (st["cpu.a"] & 0xFF00) | id })
end, emu.callbackType.exec, addr, addr, emu.cpuType.snes, emu.memType.snesMemory)
emu.addEventCallback(function()
  frame = frame + 1
  if shots[frame] then
    local fh = io.open(string.format("%s/id%d_%06d.png", dir, id, frame), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame >= last then emu.stop() end
end, emu.eventType.endFrame)
