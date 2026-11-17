-- Run: nvim -n --headless -u NONE -i NONE -l tests/git-blame.lua
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
vim.opt.rtp:prepend(root)
vim.o.hidden, vim.o.swapfile = true, false
vim.g.mapleader = ' '
local api = vim.api
local notices, calls = {}, {}
vim.notify = function(message) notices[#notices + 1] = message end
local attach
package.loaded.gitsigns = {
  setup = function(opts) attach = opts.on_attach end,
  blame_line = function(opts) calls[#calls + 1] = opts end,
}
for _, name in ipairs({ 'stage_hunk', 'reset_hunk', 'stage_buffer', 'preview_hunk_inline', 'diffthis' }) do
  package.loaded.gitsigns[name] = function() end
end
package.loaded.blame = { setup = function() end }
api.nvim_create_user_command('BlameToggle', function(args) calls[#calls + 1] = args.args end, { nargs = '*' })
dofile(root .. '/lua/plugins/gitsigns-nvim.lua')[1].config()
dofile(root .. '/lua/plugins/blame-nvim.lua')[1].config()
local function invoke(key) vim.fn.maparg(' ' .. key, 'n', false, true).callback() end
local function rejected()
  local before = #calls
  for _, key in ipairs({ 'gb', 'gB' }) do
    local count = #notices
    invoke(key)
    assert(#notices == count + 1 and notices[#notices]:find('Return to the working file buffer', 1, true))
  end
  assert(#calls == before, 'Do not dispatch blame from viewer buffers')
end
rejected() -- Unnamed, unattached buffer: use the global gb fallback.
for _, name in ipairs({ 'diffview://test/HEAD/file.lua', 'merge-preview://1/result/file.lua' }) do
  vim.cmd.enew()
  api.nvim_buf_set_name(0, name)
  rejected()
end
vim.cmd.edit(vim.fn.fnameescape(root .. '/tests/git-blame.lua'))
local work, editor = api.nvim_get_current_buf(), api.nvim_get_current_win()
invoke('gb')
assert(notices[#notices]:find('Gitsigns is not attached', 1, true), 'Explain missing attachment')
attach(work)
vim.b.gitsigns_head = 'test'
invoke('gb'); invoke('gB')
assert(vim.deep_equal(calls, { { full = true }, 'virtual' }), 'Keep normal editor actions')
vim.cmd('tab split')
vim.wo.diff = true
rejected() -- Real working buffer inside a native diff viewer.
vim.cmd.tabclose()
assert(api.nvim_get_current_win() == editor)
invoke('gb')
assert(#calls == 3, 'The same working buffer is usable back in the editor')
package.loaded['diffview.lib'] = { get_current_view = function() return {} end }
rejected() -- Include panel/transition windows before diff=true.
package.loaded['diffview.lib'] = nil
package.loaded.gitsigns.blame_line = function() error('test failure') end
invoke('gb')
assert(notices[#notices]:find('could not open blame:', 1, true), 'Report plugin errors without throwing')
vim.cmd.enew()
api.nvim_buf_set_name(0, root .. '/missing-directory-for-blame/file.lua')
invoke('gB')
assert(notices[#notices]:find('directory no longer exists', 1, true), 'Never pass an invalid cwd to blame')
print('PASS: guarded line/file shortcuts, viewer rejection, shared-buffer return, and protected dispatch')
vim.cmd('qa!')
