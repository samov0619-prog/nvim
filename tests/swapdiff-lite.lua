-- nvim --headless -u NONE -i NONE -n -l tests/swapdiff-lite.lua
-- Only touch swap files from a private test directory, never the default directory.
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
vim.opt.rtp:prepend(root)
local api, fn = vim.api, vim.fn
local dir = assert(vim.uv.fs_mkdtemp('/tmp/opencode/swapdiff-XXXXXX'))
vim.cmd.cd(dir)
vim.o.directory = dir .. '//'
vim.o.swapfile, vim.o.updatecount, vim.o.backup, vim.o.writebackup = true, 200, false, false
local notices, completed = {}, 0
vim.notify = function(message) notices[#notices + 1] = message end
require('my-plugins.swapdiff-lite').setup()
api.nvim_create_autocmd('User', {
  pattern = 'SwapDiffProcessComplete', callback = function() completed = completed + 1 end,
})

-- A separate editor creates a real, dirty swap. Preserve a copy across its exit.
local function fixture(name)
  local path = dir .. '/' .. name
  assert(fn.writefile({ 'original' }, path) == 0)
  local child = fn.jobstart({ vim.v.progpath, '-u', 'NONE', '-i', 'NONE', '--headless', '--embed' }, { rpc = true })
  local swap = vim.rpcrequest(child, 'nvim_exec_lua', [[
    local dir, path = ...
    vim.o.directory = dir .. '//'
    vim.cmd.edit(vim.fn.fnameescape(path))
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'recovered' })
    vim.cmd.preserve()
    local swap = vim.fn.swapname(0)
    assert(vim.uv.fs_copyfile(swap, dir .. '/saved'))
    return swap
  ]], { dir, path })
  fn.jobstop(child)
  assert(fn.jobwait({ child }, 3000)[1] ~= -1)
  assert(vim.startswith(swap, dir .. '/'))
  assert(vim.uv.fs_rename(dir .. '/saved', swap))
  assert(fn.swapinfo(swap).dirty == 1)
  return path, swap
end

local function open(path, after_prompt)
  local tab
  vim.ui.select = function(items, _, callback)
    callback(items[1], 1)
    tab = api.nvim_get_current_tabpage()
    if after_prompt then after_prompt() end
  end
  vim.cmd.edit(fn.fnameescape(path))
  local original = api.nvim_get_current_buf()
  local win
  assert(vim.wait(3000, function()
    if not tab then return end
    for _, w in ipairs(api.nvim_tabpage_list_wins(tab)) do
      if vim.b[api.nvim_win_get_buf(w)].swapdiff_meta then win = w end
    end
    return win ~= nil
  end, 10), vim.inspect(notices))
  local recovered = api.nvim_win_get_buf(win)
  assert(api.nvim_buf_get_lines(recovered, 0, 1, false)[1] == 'recovered')
  return original, win, tab
end

local path, swap = fixture('first.txt')
local original, win = open(path)
vim.bo[original].modifiable = false
vim.cmd.SwapDiffSaveMerge()
assert(fn.filereadable(swap) == 1 and api.nvim_win_is_valid(win) and completed == 0)
assert(fn.readfile(path)[1] == 'original')
vim.bo[original].modifiable = true
api.nvim_set_current_win(win)
api.nvim_create_autocmd('BufWritePre', {
  buffer = original, once = true, callback = function() error('test write failure') end,
})
vim.cmd.SwapDiffApply()
assert(fn.filereadable(swap) == 1 and api.nvim_win_is_valid(win) and completed == 0)
assert(fn.readfile(path)[1] == 'original')
api.nvim_set_current_win(win)
vim.cmd.SwapDiffApply()
assert(fn.readfile(path)[1] == 'recovered' and fn.filereadable(swap) == 0)
assert(completed == 1 and #api.nvim_list_tabpages() == 1, vim.inspect(notices))

path, swap = fixture('second file.txt')
local tab, other
original, win, tab = open(path, function()
  vim.cmd.tabnew()
  other = api.nvim_get_current_tabpage()
end)
assert(api.nvim_get_current_tabpage() == other and #api.nvim_tabpage_list_wins(other) == 1,
  'Asynchronous recovery cannot steal focus or split a different tab')
vim.cmd.SwapDiffSaveMerge()
assert(api.nvim_tabpage_is_valid(other) and fn.filereadable(swap) == 1)
api.nvim_set_current_tabpage(tab)
local recovered = api.nvim_win_get_buf(win)
local temp = api.nvim_buf_get_name(recovered)
local unrelated = dir .. '/unrelated.txt'
assert(fn.writefile({ 'untouched' }, unrelated) == 0)
api.nvim_buf_set_name(recovered, unrelated)
api.nvim_set_current_win(win)
vim.cmd.SwapDiffDelete()
assert(fn.readfile(unrelated)[1] == 'untouched' and fn.filereadable(swap) == 1)
api.nvim_buf_set_name(recovered, temp)
api.nvim_buf_set_lines(original, 0, -1, false, { 'merged' })
api.nvim_set_current_win(win)
vim.cmd.SwapDiffSaveMerge()
assert(fn.readfile(path)[1] == 'merged' and fn.filereadable(swap) == 0)
assert(not api.nvim_tabpage_is_valid(tab) and completed == 2, vim.inspect(notices))
vim.cmd.cd(root)
fn.delete(dir, 'rf')
print('PASS: real recovery, failed writes retain swaps, apply/merge, unrelated tab and queue completion')
