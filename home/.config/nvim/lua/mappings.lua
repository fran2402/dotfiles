require "nvchad.mappings"

-- add yours here

local map = vim.keymap.set

map("n", ";", ":", { desc = "CMD enter command mode" })
map("i", "jk", "<ESC>")

-- disable arrow-key movement
for _, key in ipairs { "<Up>", "<Down>", "<Left>", "<Right>" } do
  map({ "n", "i", "v", "o" }, key, "<Nop>")
end

-- block repeated/held hjkl without a count (use w/e/b or 5j/5k instead)
local last_key, last_time = nil, 0
for _, key in ipairs { "h", "j", "k", "l" } do
  map({ "n", "v" }, key, function()
    if vim.v.count > 0 then
      last_key = nil
      return key
    end
    local now = vim.uv.hrtime()
    local repeated = key == last_key and (now - last_time) < 1e9 -- 1s
    last_key, last_time = key, now
    return repeated and "" or key
  end, { expr = true })
end

-- map({ "n", "i", "v" }, "<C-s>", "<cmd> w <cr>")
