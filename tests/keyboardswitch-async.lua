-- nvim --headless -u NONE -i NONE -n -l tests/keyboardswitch-async.lua
-- Exercise the plugin's actual autocmds and scheduled callbacks without touching
-- the desktop keyboard. The platform, editor mode and macOS library are fixtures.
local root = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h')
local api = vim.api
local group = api.nvim_create_augroup('TestKeyboardSwitch', { clear = true })
local us, ru = 'com.apple.keylayout.ABC', 'com.apple.keylayout.Russian'
local current, mode, writes, probes
local function setup(mac, executable)
  api.nvim_clear_autocmds({ group = group })
  current, mode, writes, probes = ru, 'n', {}, {}
  local fn = {
    has = function(name) return name == 'macunix' and mac and 1 or 0 end,
    filereadable = function() return 1 end,
    exepath = function(name) assert(name == 'issw'); return executable end,
    systemlist = function(command)
      probes[#probes + 1] = command
      return { us, ru }
    end,
    mode = function() return mode end,
    libcall = function(_, name, value)
      if name == 'Xkb_Switch_getXkbLayout' then return current end
      assert(name == 'Xkb_Switch_setXkbLayout')
      writes[#writes + 1] = value
      current = value
    end,
  }
  local env = {
    os = { getenv = function(name) if not mac and name == 'XDG_CURRENT_DESKTOP' then return 'Hyprland' end end },
    vim = {
      fn = fn, schedule = vim.schedule,
      api = { nvim_create_autocmd = function(event, opts)
        opts.group = group
        api.nvim_create_autocmd(event, opts)
      end },
    },
  }
  local plugin = assert(loadfile(root .. '/lua/my-plugins/keyboardswitch-async/init.lua'))
  setfenv(plugin, setmetatable(env, { __index = _G }))().setup()
end

local function event(name, expected)
  writes = {}
  api.nvim_exec_autocmds(name, { group = group })
  -- Drain nested schedules before comparing the whole sequence, not just its end.
  local done = false
  local function drain(depth)
    if depth == 0 then done = true; return end
    vim.schedule(function() drain(depth - 1) end)
  end
  drain(5)
  assert(vim.wait(1000, function() return done end))
  assert(vim.deep_equal(writes, expected), name .. ': ' .. vim.inspect(writes))
end

setup(false, '')
assert(#probes == 0 and #api.nvim_get_autocmds({ group = group, event = 'VimEnter' }) == 1)
for _, path in ipairs({ '/Applications/Test Tools/issw', '' }) do
  setup(true, path)
  assert(vim.deep_equal(probes, { path ~= '' and { path, '-l' } or 'issw -l' }))
  event('VimEnter', { us })
  current = ru
  event('InsertLeave', { us })
  event('InsertEnter', { ru })
  event('InsertLeave', { us })
  event('FocusLost', { ru })
  event('FocusGained', { us })
  event('InsertEnter', { ru })
  mode = 'i'
  event('FocusLost', {})
  event('FocusGained', { us, ru })
end
assert(vim.v.errmsg == '', vim.v.errmsg)
print('PASS: no issw on Hyprland; macOS lookup and Normal/Insert focus sequences (mock layouts)')
