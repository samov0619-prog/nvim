local M = {}

-- Only override surfaces in the dark theme. Syntax and links belong to Sonokai.
local original = { none = { 'NONE', 'NONE' } }
local near_black = {
  bg_dim = { '#050505', '232' },
  bg0 = { '#0a0a0a', '232' },
  bg1 = { '#141414', '233' },
  bg2 = { '#1e1e1e', '234' },
  bg3 = { '#262626', '235' },
  bg4 = { '#343434', '236' },
}
local light = {
  black = { '#181819', '255' },
  bg_dim = { '#f8f8f8', '254' },
  bg0 = { '#ffffff', '231' },
  bg1 = { '#f0f0f0', '255' },
  bg2 = { '#e8e8e8', '255' },
  bg3 = { '#e0e0e0', '254' },
  bg4 = { '#d8d8d8', '254' },
  bg_red = { '#ff6077', '203' },
  diff_red = { '#ffebee', '203' },
  bg_green = { '#a7df78', '107' },
  diff_green = { '#d9ffcf', '107' },
  bg_blue = { '#7091ff', '110' },
  diff_blue = { '#e6fdff', '110' },
  diff_yellow = { '#ffffdc', '179' },
  fg = { '#303030', '236' },
  red = { '#e61616', '203' },
  orange = { '#dd8500', '215' },
  yellow = { '#00b0b0', '179' },
  green = { '#009f00', '107' },
  blue = { '#4255ff', '110' },
  purple = { '#c900c9', '176' },
  grey = { '#7f8490', '246' },
  grey_dim = { '#595f6f', '240' },
  none = { 'NONE', 'NONE' },
}

function M.sonokai(mode, profile)
  if mode == 'light' then return light end
  return profile == 'baseline' and original or near_black
end

M.dark = {
  error = '#ff5252', spelling = '#8295a7', indent = '#595f6f', completion = '#56d4dd',
  diff = {
    DiffAdd = '#2E3D32', DiffChange = '#303844', DiffText = '#4A617D',
    DiffTextAdd = '#3E5B43', DiffDelete = '#292B30', CursorLine = '#33353F',
  },
  merge_focus = '#29394D',
}
M.light = {
  error = '#c00030', spelling = '#66788a', indent = '#d8d8d8', completion = '#008b8b',
  native_diff = { DiffChange = '#cdd8fe', DiffAdd = '#d5f0c1', DiffDelete = '#ffb3bd' },
  diff = {
    DiffAdd = '#E6F2E6', DiffChange = '#EEF1F7', DiffText = '#B8CCE6',
    DiffTextAdd = '#B8DEB8', DiffDelete = '#F5F5F5', CursorLine = '#F0F0F0',
  },
  merge_focus = '#DFEAF8',
}
M.indent_off = '#ff9900'
M.indent_line = '#414550'
M.merge_fallback = { Pending = '#C99B39', Resolved = '#70A85A' }
M.statusline = {
  ahead_behind = '#FF8800', client = '#c678dd', progress = '#008080',
  author = '#888888', session = 'grey', no_session = 'black',
}

-- The file-driven light palette can render while 'background' still says dark.
function M.is_light()
  local bg = vim.api.nvim_get_hl(0, { name = 'Normal', link = false }).bg
  if not bg then return vim.o.background == 'light' end
  local r, g, b = math.floor(bg / 65536), math.floor(bg / 256) % 256, bg % 256
  return (299 * r + 587 * g + 114 * b) / 1000 > 128
end

function M.current()
  return M.is_light() and M.light or M.dark
end

return M
