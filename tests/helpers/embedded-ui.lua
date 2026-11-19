-- Minimal embedded Neovim UI client, using bundled MessagePack (no dependencies).
local M = {}

function M.start(root)
  local replies, events, errors = {}, {}, {}
  local unpacker, id = vim.mpack.Unpacker(), 0
  local input, output, stderr = vim.uv.new_pipe(false), vim.uv.new_pipe(false), vim.uv.new_pipe(false)
  local process = assert(vim.uv.spawn(vim.v.progpath, {
    args = { '--embed', '--headless', '-n', '-u', 'NONE', '-i', 'NONE' }, stdio = { input, output, stderr },
  }, function() end))
  output:read_start(function(error, chunk)
    assert(not error, error)
    if chunk then
      local position = 1
      while position <= #chunk do
        local previous = position
        local message
        message, position = unpacker(chunk, position)
        assert(position > previous, 'MessagePack parser must consume input')
        if message then
          if message[1] == 1 then replies[message[2]] = message
          elseif message[1] == 2 then events[#events + 1] = message end
        end
      end
    end
  end)
  stderr:read_start(function(_, data) if data then errors[#errors + 1] = data end end)
  local client = { events = events }
  function client.call(method, args, timeout)
    id = id + 1
    local request = id
    input:write(vim.mpack.encode({ 0, request, method, args or {} }))
    assert(vim.wait(timeout or 7000, function() return replies[request] ~= nil end, 5), method .. ': timed out\n' .. table.concat(errors))
    local response = replies[request]
    replies[request] = nil
    assert(response[3] == vim.NIL, vim.inspect(response[3]))
    return response[4]
  end
  function client.lua(code, args, timeout) return client.call('nvim_exec_lua', { code, args or {} }, timeout) end
  function client.wait(predicate, label)
    local deadline = vim.uv.hrtime() + 7000000000
    repeat
      if predicate() then return end
      vim.wait(10, function() return false end)
    until vim.uv.hrtime() >= deadline
    error(label .. '\n' .. table.concat(errors))
  end
  function client.stop()
    process:kill('sigterm')
    for _, handle in ipairs({ input, output, stderr, process }) do if not handle:is_closing() then handle:close() end end
  end
  client.call('nvim_get_api_info')
  client.call('nvim_ui_attach', { 160, 44, { rgb = true, ext_linegrid = true } })
  client.lua('vim.opt.rtp:prepend(...); vim.o.hidden = true; vim.o.swapfile = false; vim.o.mouse = "a"', { root })
  return client
end

return M
