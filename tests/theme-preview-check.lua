-- nvim --headless -u NONE -i NONE -n -l tests/theme-preview-check.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
dofile(root .. '/tests/theme-preview.lua')
local api = vim.api
local function key(k)
  api.nvim_feedkeys(k, 'mx', false)
  assert(vim.v.errmsg == '', vim.v.errmsg)
end
local function invalid()
  return vim.treesitter.get_parser():parse()[1]:root():has_error()
end
local function hl(name)
  return api.nvim_get_hl(0, { name = name, link = false })
end
local function decorations()
  local result = {}
  for _, mark in ipairs(api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
    local opts = mark[4]
    if opts.virt_text then result[mark[2]] = vim.trim(opts.virt_text[#opts.virt_text][1]) end
    if opts.hl_group then result[opts.hl_group] = true end
    if opts.sign_text then result[vim.trim(opts.sign_text)] = opts.priority end
  end
  return result
end
assert(hl('Normal').bg == 0x0a0a0a and vim.opt.listchars:get().eol == '¬')
assert(not invalid() and not decorations()[11] and not decorations().DiagnosticUnderlineWarn)
key('b')
assert(invalid() and vim.diagnostic.count(0)[vim.diagnostic.severity.ERROR] == 2)
local issues = vim.diagnostic.get(0)
local quiet = decorations()
assert(quiet.DiagnosticUnderlineError and not quiet.DiagnosticUnderlineWarn and not quiet.DiagnosticUnderlineHint)
assert(quiet.E > quiet.W and quiet.H and not quiet[7] and not quiet[11] and quiet[21] == "'}' expected")
assert(hl('DiagnosticVirtualTextError').fg == 0x7f8490 and hl('DiagnosticUnderlineError').sp == 0xff5252)
key(' dw')
assert(decorations()[11]:match('Formatting differs') and not decorations()[7])
assert(not decorations().DiagnosticUnderlineWarn and decorations()[21] == quiet[21])
key(' dd')
key(' dw')
assert(not next(decorations()), 'Warning toggle cannot enable disabled diagnostics')
key(' dd')
assert(vim.deep_equal(quiet, decorations()))

-- Compare against pre-refactor references, including plugins loaded after startup.
for _, plugin in ipairs({ 'render-markdown.nvim', 'lualine.nvim' }) do
  vim.opt.rtp:append(vim.fn.stdpath('data') .. '/lazy/' .. plugin)
end
require('config.completion').setup()
require('config.markdown-zebra').setup()
require('config.diffview-presentation').setup()
require('merge_preview.visual').setup()
local function snapshot(mode)
  local theme = dofile(vim.fn.stdpath('data') .. '/lazy/sonokai/lua/lualine/themes/sonokai.lua')
  local config = vim.diagnostic.config()
  local syntax = {}
  for _, line in ipairs(vim.fn.readfile(root .. '/tests/fixtures/theme/baseline-' .. mode .. '.txt')) do
    local name = line:match('^(%S+) |') or line:match('^(%S+) %->')
    local expected
    if not name then
      local option = line:match('^diagnostic%.(%w[%w_]*)=')
      local value = option and config[option]
      if not option then value = vim.o[line:match('^(%w+)=')] end
      expected = line:match('^[^=]+=') .. tostring(value)
    elseif name:match('^lualine%.') then
      local item = theme.normal[name:sub(-1)]
      expected = name .. ' | fg=' .. item.fg .. ' bg=' .. item.bg .. (item.gui and ' ' .. item.gui or '')
    else
      local attrs = hl(name)
      local link = api.nvim_get_hl(0, { name = name, link = true }).link
      local fields = {}
      for _, attr in ipairs({ 'fg', 'bg', 'sp', 'bold', 'italic', 'underline', 'undercurl', 'reverse',
        'strikethrough', 'nocombine', 'underdotted', 'underdashed', 'underdouble', 'standout' }) do
        local value = attrs[attr]
        if value then fields[#fields + 1] = type(value) == 'number' and ('%s=#%06x'):format(attr, value) or attr end
      end
      expected = name .. (link and ' -> ' .. link or '') .. ' | ' .. table.concat(fields, ' ')
      if name:sub(1, 1) == '@' then syntax[name] = attrs end
    end
    assert(line == expected, mode .. ': ' .. line .. ' vs ' .. expected)
  end
  return syntax
end

local reloads = 0
api.nvim_create_autocmd('ColorScheme', { pattern = 'sonokai', callback = function() reloads = reloads + 1 end })
for _, mode in ipairs({ 'light', 'dark' }) do
  local before = reloads
  key(mode == 'light' and 'l' or 'h')
  assert(reloads == before + 1 and vim.o.background == mode, 'One native colorscheme reload per mode change')
  assert(hl('Normal').bg == (mode == 'dark' and 0x0a0a0a or 0xffffff), 'Switch without reselecting a profile')
  assert(vim.deep_equal(quiet, decorations()))
  key('1')
  local syntax = snapshot(mode)
  assert(decorations().DiagnosticUnderlineWarn and decorations()[7])
  key('3')
  assert(hl('Normal').bg == (mode == 'dark' and 0x0a0a0a or 0xffffff))
  assert(hl('FloatBorder').bg == hl('NormalFloat').bg)
  for name, attrs in pairs(syntax) do assert(vim.deep_equal(attrs, hl(name)), name) end
  assert(vim.deep_equal(quiet, decorations()))
end
key('1')
key('l')
assert(hl('Normal').bg == 0xffffff)
vim.cmd.colorscheme('sonokai')
key('h')
assert(hl('Normal').bg == 0x2c2e34 and decorations().DiagnosticUnderlineWarn, 'Native changes retain baseline')
key('3')
assert(vim.deep_equal(issues, vim.diagnostic.get(0)))

local review = require('config.code-review')
local ns = api.nvim_create_namespace('theme.preview')
local mask = { bufnr = api.nvim_get_current_buf(), ns_id = ns }
local reference = hl('LspReferenceRead')
vim.wo.diff = true
review.sync()
key(' dw')
key('1')
key('3')
assert(not vim.diagnostic.is_enabled(mask) and not next(decorations()))
vim.wo.diff = false
review.sync()
assert(decorations()[11] and hl('CursorLine').bg == 0x141414)
assert(vim.deep_equal(reference, hl('LspReferenceRead')), 'No diff highlight leakage')
key(' dw')
assert(vim.deep_equal(quiet, decorations()))
key('b')
assert(not invalid() and not decorations().DiagnosticUnderlineError)
print('PASS: two snapshots, four appearances, brace recovery, warning text, diagnostics and review masks')
