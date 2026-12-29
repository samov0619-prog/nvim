-- Isolated experiment. Start via -u NONE, without lazy.nvim, LSP or project hooks.
-- See tests/fixtures/theme/README.md. Never source in a working editor.
local api = vim.api
assert(not vim.g.colors_name and vim.fn.argc() == 0 and not vim.bo.modified,
  'Start a fresh nvim -u NONE -i NONE -n with no files')
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
vim.opt.rtp:prepend(root)
for _, plugin in ipairs({ 'sonokai', 'statuscol.nvim' }) do
  vim.opt.rtp:append(vim.fn.stdpath('data') .. '/lazy/' .. plugin)
end
vim.o.termguicolors = true
require('config')
require('config.theme').setup('dark', 'preview')
require('config.mapping')
require('statuscol').setup(require('plugins.statuscol-nvim')[1].opts())

local broken = false
local buf = api.nvim_get_current_buf()
local lines = vim.fn.readfile(root .. '/tests/fixtures/theme/inbox.ts')
local brace = vim.fn.index(lines, '  }') + 2
assert(brace > 1 and lines[brace] == '}')
api.nvim_buf_set_lines(buf, 0, -1, false, lines)
vim.bo.buftype = 'nofile'
vim.bo.filetype = 'typescript'
vim.bo.modifiable = false
vim.treesitter.start(buf, 'typescript')
api.nvim_win_set_cursor(0, { brace - 1, 2 })
local ns = api.nvim_create_namespace('theme.preview')
local severity = vim.diagnostic.severity

-- Synthetic ranges exercise display policy, not TypeScript error recovery.
local function diagnostics()
  local items = {
    { lnum = 7, col = 6, end_col = 10, severity = severity.HINT, message = 'Example hint' },
    { lnum = 11, col = 0, end_lnum = 15, end_col = #lines[16], severity = severity.WARN, code = 'format',
      message = 'Formatting differs from project settings; use <leader>cf' },
  }
  if broken then
    table.insert(items, { lnum = 15, col = 2, end_col = 6, severity = severity.ERROR, message = 'Example scope error' })
    table.insert(items, { lnum = brace + 1, col = 0, end_col = 6, severity = severity.ERROR, message = "'}' expected" })
  end
  vim.diagnostic.set(ns, buf, items)
  vim.o.statusline = (broken and ' Missing }' or ' Valid')
    .. ' %= 1:baseline  3:candidate  b:brace  Space dw:warnings  Space dd:all  q:quit '
end

local function map(key, action)
  vim.keymap.set('n', key, action, { buffer = buf, nowait = true })
end
map('1', '<cmd>ThemeProfile baseline<CR>')
map('3', '<cmd>ThemeProfile candidate<CR>')
map('l', function() require('config.theme').set_mode('light') end)
map('h', function() require('config.theme').set_mode('dark') end)
map('b', function()
  broken = not broken
  vim.bo.modifiable = true
  api.nvim_buf_set_lines(buf, brace - 1, brace, false, { broken and '' or '}' })
  vim.bo.modifiable = false
  diagnostics()
end)
map('q', function() vim.cmd.quit() end)
diagnostics()
