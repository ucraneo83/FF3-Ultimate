-- Movie test: screenshot at the frames listed in SHOTS (comma separated) and
-- press START for 6 frames at each frame listed in PRESS_START. Output: BOOT_OUT.
local dir = os.getenv("BOOT_OUT") or "/tmp"
local shots, last = {}, 0
for n in string.gmatch(os.getenv("SHOTS") or "600", "%d+") do
  n = tonumber(n); shots[n] = true; if n > last then last = n end
end
local presses = {}
for n in string.gmatch(os.getenv("PRESS_START") or "", "%d+") do presses[#presses + 1] = tonumber(n) end
local frame = 0

emu.addEventCallback(function()
  for _, p in ipairs(presses) do
    if frame >= p and frame < p + 6 then emu.setInput({ start = true }, 0) end
  end
  local every = tonumber(os.getenv("A_EVERY") or "0")   -- press A every N frames
  if every > 0 and frame % every < 6 then emu.setInput({ a = true }, 0) end
end, emu.eventType.inputPolled)

emu.addEventCallback(function()
  frame = frame + 1
  if shots[frame] then
    local fh = io.open(string.format("%s/mv_%06d.png", dir, frame), "wb")
    fh:write(emu.takeScreenshot()); fh:close()
  end
  if frame >= last then emu.stop() end
end, emu.eventType.endFrame)
