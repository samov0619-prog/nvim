-- Renderer extmarks belong to buffers, not windows. Suspend globally while a
-- review tab is active so a background window cannot redecorate a shared file.
-- Use public renderer APIs only; do not mutate its buffer config/cache.
-- Upstream's global disable/enable resets per-buffer enablement overrides;
-- this preserves global on/off intent, not individual buf_disable settings.
local M = {}
local api = vim.api
local suspended = false

function M.ignore(buf)
  local name = api.nvim_buf_get_name(buf)
  return name:match('^diffview://') ~= nil
      or name:match('^merge%-preview[^:]*://') ~= nil
      or name:match('^merge%-draft://') ~= nil
end

function M.active()
  local tools = require('config.code-tools')
  for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
    if tools.in_review(api.nvim_win_get_buf(win)) then return true end
  end
  return false
end

function M.sync()
  local md = package.loaded['render-markdown']
  if not md or not md.initialized then return end
  if M.active() then
    if md.get() then
      suspended = true
      md.disable()
    end
  elseif suspended then
    suspended = false
    md.enable()
  end
end

function M.setup()
  local group = api.nvim_create_augroup('MarkdownReview', { clear = true })
  api.nvim_create_autocmd({ 'TabEnter', 'WinEnter', 'BufWinEnter', 'FileType' }, {
    group = group, callback = M.sync,
  })
  api.nvim_create_autocmd('OptionSet', { group = group, pattern = 'diff', callback = M.sync })
  api.nvim_create_autocmd({ 'WinClosed', 'TabClosed' }, {
    group = group, callback = function() vim.schedule(M.sync) end,
  })
  M.sync()
end

return M
