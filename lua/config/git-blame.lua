local M = {}
local tools = require("config.code-tools")

local function warn(message)
  vim.notify("Blame: " .. message, vim.log.levels.WARN)
end

local function allowed()
  if not tools.is_file_buffer() or tools.in_review() then
    warn("unavailable in this viewer. Return to the working file buffer.")
    return false
  end
  local path = vim.api.nvim_buf_get_name(0)
  if vim.fn.isdirectory(vim.fs.dirname(path)) ~= 1 then
    warn("the working file's directory no longer exists.")
    return false
  end
  return true
end

local function run(callback)
  if not allowed() then return end
  local ok, err = pcall(callback)
  if not ok then warn("could not open blame: " .. tostring(err)) end
end

function M.line()
  run(function()
    if vim.b.gitsigns_head == nil then
      warn("line blame is not available for this file (Gitsigns is not attached).")
      return
    end
    require("gitsigns").blame_line({ full = true })
  end)
end

function M.file()
  run(function() vim.cmd("BlameToggle virtual") end)
end

return M
