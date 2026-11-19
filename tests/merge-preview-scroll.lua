-- Run: nvim -n --headless -u NONE -i NONE -l tests/merge-preview-scroll.lua
-- Actual unmerged index, native three-pane preview and ]x/[x mappings.
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
local ui = dofile(root .. '/tests/helpers/embedded-ui.lua').start(root)
local directory = assert(vim.uv.fs_mkdtemp((vim.env.TEST_TMPDIR or '/tmp/opencode') .. '/merge-preview-scroll-XXXXXX'))
local ok, err = pcall(function()
  ui.call('nvim_ui_try_resize', { 190, 48 })
  ui.lua([=[
    local root, directory = ...
    local api = vim.api
    vim.o.laststatus = 3
    vim.g.mapleader = ' '
    local documents = { base = {}, ours = {}, theirs = {}, work = {} }
    local function common(label, count)
      for i = 1, count do
        for _, lines in pairs(documents) do lines[#lines + 1] = ('%s %03d'):format(label, i) end
      end
    end
    local function conflict(label, base_count, ours_count, theirs_count)
      local sides = {}
      for side, count in pairs({ base = base_count, ours = ours_count, theirs = theirs_count }) do
        sides[side] = {}
        for i = 1, count do sides[side][i] = ('%s %s %03d'):format(label, side, i) end
        vim.list_extend(documents[side], sides[side])
      end
      for _, item in ipairs({ { '<<<<<<< ours', 'ours' }, { '||||||| base', 'base' }, { '=======', 'theirs' } }) do
        documents.work[#documents.work + 1] = item[1]
        vim.list_extend(documents.work, sides[item[2]])
      end
      documents.work[#documents.work + 1] = '>>>>>>> theirs'
    end
    common('prefix', 100)
    conflict('SMALL', 5, 7, 9)
    common('between', 8)
    conflict('TALL', 65, 68, 60)
    common('middle', 80)
    conflict('FINAL', 24, 28, 20)
    common('tail', 100)
    local function git(args, input)
      local command = { 'git', '-C', directory }
      vim.list_extend(command, args)
      local result = vim.system(command, { text = true, stdin = input }):wait(5000)
      assert(result.code == 0, result.stderr)
      return vim.trim(result.stdout)
    end
    git({ 'init', '-q' })
    local entries = {}
    for stage, side in ipairs({ 'base', 'ours', 'theirs' }) do
      local hash = git({ 'hash-object', '-w', '--stdin' }, table.concat(documents[side], '\n') .. '\n')
      entries[#entries + 1] = ('100644 %s %d\tmerge.txt\n'):format(hash, stage)
    end
    git({ 'update-index', '--index-info' }, table.concat(entries))
    vim.fn.writefile(documents.work, directory .. '/merge.txt')
    vim.cmd.edit(directory .. '/merge.txt')
    _G.merge_scroll_work = api.nvim_get_current_buf()
    _G.merge_scroll_original = vim.deepcopy(documents.work)
    local scroll = require('merge_preview.scroll')
    local attach = scroll.attach
    scroll.attach = function(s, group)
      _G.merge_scroll_session = s
      attach(s, group)
    end
    require('merge_preview').open()
    local s = assert(_G.merge_scroll_session, 'The actual merge preview opened')
    _G.merge_scroll_ids = {}
    for _, block in ipairs(s.model.blocks) do
      if block.kind == 'conflict' then _G.merge_scroll_ids[#_G.merge_scroll_ids + 1] = block.id end
    end
    assert(#_G.merge_scroll_ids == 3, 'Fixture exposes three separate conflicts')
    _G.merge_scroll_height = function(win) return vim.fn.getwininfo(win)[1].height end
    _G.merge_scroll_check = function(index)
      local s, id = _G.merge_scroll_session, _G.merge_scroll_ids[index]
      assert(api.nvim_get_current_win() == s.windows.result, 'Only RESULT keeps focus')
      assert(api.nvim_win_get_cursor(0)[1] == s.ranges.result[id].first + 1, 'The requested conflict is selected')
      vim.cmd('redraw!')
      for kind, win in pairs(s.windows) do
        local first, last = require('merge_preview.visual').visible_range(s.ranges[kind][id], api.nvim_buf_line_count(s.buffers[kind]))
        local height = _G.merge_scroll_height(win)
        local offset = math.min(math.floor(height / 3), math.max(0, height - (last - first)))
        local expected = math.max(0, math.min(math.max(0, api.nvim_buf_line_count(s.buffers[kind]) - height), first - offset))
        local origin = api.nvim_win_call(win, vim.fn.winsaveview).topline - 1
        assert(origin == expected, 'Conflict navigation prefers the upper third while fitting the full block: '
          .. vim.inspect({ index = index, kind = kind, expected = expected, actual = origin }))
        if last - first <= height then
          local bottom = vim.fn.screenpos(win, last, 1)
          local top = api.nvim_win_get_position(win)[1] + vim.fn.getwininfo(win)[1].winbar
          assert(first >= origin and last <= origin + height and bottom.row > top and bottom.row <= top + height,
            'Every fitting conflict is fully visible in each actual pane')
        else
          assert(origin == first, 'A tall conflict starts at the viewport top')
        end
      end
      assert(vim.v.errmsg == '', vim.v.errmsg)
    end
  ]=], { root, directory })
  -- Two visible conflicts straddle the old midpoint and the new upper third.
  -- The side lengths differ, so the chosen correspondence is observable.
  ui.lua([=[
    local api, s = vim.api, _G.merge_scroll_session
    local result = s.windows.result
    api.nvim_win_call(result, function() vim.fn.winrestview({ topline = 89, lnum = 89 }) end)
    local view = api.nvim_win_call(result, vim.fn.winsaveview)
    require('merge_preview.scroll').align(s, result)
    assert(vim.deep_equal(view, api.nvim_win_call(result, vim.fn.winsaveview)), 'Alignment leaves the RESULT driver untouched')
    for kind, win in pairs(s.windows) do
      assert(api.nvim_win_call(win, vim.fn.winsaveview).topline == 89,
        'Prefer SMALL near the upper third, not TALL near the old midpoint: ' .. kind)
    end
    assert(api.nvim_get_current_win() == result, 'Alignment preserves focus')
    api.nvim_win_set_cursor(result, { 1, 0 })
  ]=])
  for _, index in ipairs({ 1, 2, 3, 1 }) do
    ui.call('nvim_input', { ']x' })
    ui.lua('vim.wait(60, function() return false end)')
    ui.lua('merge_scroll_check(...)', { index })
  end
  ui.call('nvim_input', { '[x' })
  ui.lua('vim.wait(60, function() return false end)')
  ui.lua('merge_scroll_check(3)')
  ui.lua([=[
    local api, s = vim.api, _G.merge_scroll_session
    local id = _G.merge_scroll_ids[3]
    assert(vim.deep_equal(api.nvim_buf_get_lines(_G.merge_scroll_work, 0, -1, false), _G.merge_scroll_original),
      'Navigation never edits the original conflict-marked working buffer')
    assert(not vim.bo[_G.merge_scroll_work].modified, 'Navigation leaves the working buffer clean')
    _G.merge_scroll_before_choice = api.nvim_buf_get_lines(s.result, 0, -1, false)
    _G.merge_scroll_before_views = {}
    for kind, win in pairs(s.windows) do
      _G.merge_scroll_before_views[kind] = api.nvim_win_call(win, vim.fn.winsaveview)
    end
    _G.merge_scroll_check_choice = function(accepted)
      vim.cmd('redraw!')
      assert(api.nvim_get_current_win() == s.windows.result, 'Choice and undo retain RESULT focus')
      assert(not not s.resolved[id] == accepted, 'Choice and undo restore the conflict decision')
      local range = s.ranges.result[id]
      local actual = api.nvim_buf_get_lines(s.result, range.first, range.last, false)
      assert(vim.deep_equal(actual, accepted and s.model.blocks[id].ours or s.model.blocks[id].base),
        'The real choice/undo changes RESULT to the requested variant')
      if not accepted then
        assert(vim.deep_equal(api.nvim_buf_get_lines(s.result, 0, -1, false), _G.merge_scroll_before_choice),
          'Undo restores the entire preview text')
      end
      for kind, win in pairs(s.windows) do
        local current = api.nvim_win_call(win, vim.fn.winsaveview)
        assert(current.topline == _G.merge_scroll_before_views[kind].topline,
          'Choice/undo/redo preserve the conflict screen position: ' .. kind)
      end
      assert(api.nvim_win_get_cursor(s.windows.result)[1] == range.first + 1, 'Cursor stays at the selected conflict')
      assert(vim.v.errmsg == '', vim.v.errmsg)
    end
  ]=])
  for _, operation in ipairs({ { ' co', true }, { 'u', false }, { '<C-r>', true }, { 'u', false } }) do
    local keys = ui.call('nvim_replace_termcodes', { operation[1], true, false, true })
    ui.call('nvim_input', { keys })
    ui.lua('vim.wait(60, function() return false end)')
    ui.lua('merge_scroll_check_choice(...)', { operation[2] })
  end
  ui.lua([=[
    local api, s = vim.api, _G.merge_scroll_session
    -- Geometry changes retain the same navigation contract.
    assert(vim.deep_equal(api.nvim_buf_get_lines(_G.merge_scroll_work, 0, -1, false), _G.merge_scroll_original),
      'Undo restores the conflict-marked working buffer too')
    assert(vim.deep_equal(vim.fn.readfile(api.nvim_buf_get_name(_G.merge_scroll_work)), _G.merge_scroll_original),
      'Navigation and choices never write the working file without a save')
    assert(not vim.bo[s.buffers.ours].modifiable and not vim.bo[s.buffers.theirs].modifiable)
  ]=])
  ui.call('nvim_ui_try_resize', { 160, 40 })
  ui.call('nvim_input', { '[x' })
  ui.lua('vim.wait(60, function() return false end)')
  ui.lua('merge_scroll_check(2)')
  ui.call('nvim_input', { 'q' })
  ui.lua('vim.wait(60, function() return false end)')
  ui.lua('assert(vim.api.nvim_get_current_buf() == _G.merge_scroll_work, "Closing returns to the original editor")')
end)
ui.stop()
vim.fn.delete(directory, 'rf')
assert(ok, err)
print('PASS: real merge upper-third correspondence, ]x/[x, fitting/tall conflicts, choice/undo/redo viewport, resize and unchanged working file')
vim.cmd('qa!')
