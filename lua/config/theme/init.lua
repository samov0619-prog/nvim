local M = {}
local api = vim.api
local palettes = require('config.theme.palettes')
local display = require('config.diagnostic-display')
local profile, mode

local function highlights()
  -- Restore normal cursor styling even if Sonokai was reloaded from a diff.
  local config = vim.fn['sonokai#get_configuration']()
  local palette = vim.fn['sonokai#get_palette'](config.style, config.colors_override)
  local set_hl = vim.fn['sonokai#highlight']
  set_hl('CursorLine', palette.none, palette.bg1)
  set_hl('CursorLineNr', palette.fg, palette.none)
  -- Sonokai also changes the global target of LspReference* in diff windows.
  if vim.wo.diff and config.current_word == 'grey background' then
    set_hl('CurrentWord', palette.none, palette.bg2)
  end

  local ui = palettes[mode]
  api.nvim_set_hl(0, 'MiniIndentscopeSymbol', { fg = ui.indent })
  api.nvim_set_hl(0, 'MiniIndentscopeSymbolOff', { fg = palettes.indent_off })
  api.nvim_set_hl(0, 'IndentLineCurrent', { fg = palettes.indent_line })
  for group, bg in pairs(ui.native_diff or {}) do api.nvim_set_hl(0, group, { bg = bg }) end
  if profile == 'candidate' then
    api.nvim_set_hl(0, 'DiagnosticSignError', { fg = ui.error, bold = true })
    api.nvim_set_hl(0, 'DiagnosticUnderlineError', { sp = ui.error, undercurl = true })
    api.nvim_set_hl(0, 'SpellBad', { sp = ui.spelling, underdotted = true })
  end
end

function M.set_mode(value)
  if value == mode or (value ~= 'dark' and value ~= 'light') then return end
  mode = value
  vim.cmd.colorscheme('sonokai')
end

local function select_profile(value)
  if value ~= 'baseline' and value ~= 'candidate' then
    error('Expected ThemeProfile baseline or candidate')
  end
  if value == profile then return end
  profile = value
  vim.cmd.colorscheme('sonokai')
  display.apply(profile)
end

function M.setup(initial_mode, source)
  mode = initial_mode == 'light' and 'light' or 'dark'
  vim.g.sonokai_enable_italic = true
  local group = api.nvim_create_augroup('UserSonokai', { clear = true })
  api.nvim_create_autocmd('ColorSchemePre', {
    group = group, pattern = 'sonokai',
    callback = function() vim.g.sonokai_colors_override = palettes.sonokai(mode, profile) end,
  })
  api.nvim_create_autocmd('ColorScheme', { group = group, pattern = 'sonokai', callback = highlights })
  api.nvim_create_user_command('ThemeProfile', function(cmd)
    if cmd.args ~= '' then select_profile(cmd.args) end
    print(('Sonokai: %s / %s (%s)'):format(profile, mode, source or 'current_theme'))
  end, { nargs = '?', complete = function() return { 'baseline', 'candidate' } end })
  profile = vim.g.theme_profile == 'baseline' and 'baseline' or 'candidate'
  vim.cmd.colorscheme('sonokai')
  display.apply(profile)
end

return M
