-- !AI generated.
--
-- Diff management: <leader>dd toggles the current window; <leader>dl opens
-- the Telescope picker. Simple :diffthis / :diffoff / :diffoff! mappings
-- (<leader>dt / do / dO) live in config/keymaps.lua.
--
-- Diff is window-local and comparisons are tab-local. The picker shows all
-- tabs, with a separate row for each window displaying a buffer. [ON] / [off]
-- describe window state; [--] marks hidden buffers with no window to inspect.
-- Active diff windows appear first; previews include unsaved buffer contents.
--
-- config/opts.lua sets diffopt+=hiddenoff so hidden buffers stop participating
-- in comparisons. Showing a buffer again may restore its remembered diff
-- option. <leader>dO clears the current tab's comparison, including hidden
-- participants.
local M = {}
local api = vim.api

function M.toggle()
  vim.cmd(vim.wo.diff and 'diffoff' or 'diffthis')
end

-- Telescope is required only when opening the picker, allowing lazy.nvim to
-- load it on demand without a dependency on this module in the plugin spec.
function M.picker()
  local actions = require('telescope.actions')
  local action_state = require('telescope.actions.state')
  local finders = require('telescope.finders')
  local previewers = require('telescope.previewers')
  local conf = require('telescope.config').values
  local origin = api.nvim_get_current_win()
  local origin_tab = api.nvim_get_current_tabpage()
  local rows, visible = {}, {}

  -- Diff belongs to windows; keep separate entries for the same buffer in
  -- different windows/tabs. Hidden buffers have no window option to inspect.
  for tabnr, tab in ipairs(api.nvim_list_tabpages()) do
    for winnr, win in ipairs(api.nvim_tabpage_list_wins(tab)) do
      if api.nvim_win_get_config(win).relative == '' then
        local buf = api.nvim_win_get_buf(win)
        visible[buf] = true
        rows[#rows + 1] = { buf = buf, win = win, tabnr = tabnr, winnr = winnr }
      end
    end
  end
  for _, buf in ipairs(api.nvim_list_bufs()) do
    if vim.bo[buf].buflisted and not visible[buf] then
      rows[#rows + 1] = { buf = buf }
    end
  end

  local function active(row)
    return row.win and api.nvim_win_is_valid(row.win)
      and api.nvim_win_get_buf(row.win) == row.buf
  end

  table.sort(rows, function(a, b)
    local a_diff = active(a) and vim.wo[a.win].diff or false
    local b_diff = active(b) and vim.wo[b.win].diff or false
    if a_diff ~= b_diff then return a_diff end
    if (a.win ~= nil) ~= (b.win ~= nil) then return a.win ~= nil end
    if a.tabnr ~= b.tabnr then return (a.tabnr or 0) < (b.tabnr or 0) end
    return (a.win or a.buf) < (b.win or b.buf)
  end)

  local function finder()
    local entries = {}
    for _, row in ipairs(rows) do
      if api.nvim_buf_is_valid(row.buf) and (not row.win or active(row)) then
        local name = api.nvim_buf_get_name(row.buf)
        name = name == '' and '[No Name]' or vim.fn.fnamemodify(name, ':~:.')
        local status = row.win and (vim.wo[row.win].diff and '[ON] ' or '[off]') or '[--] '
        local location = row.win and ('tab %d / win %d'):format(row.tabnr, row.winnr) or 'hidden'
        local label = ('%s %-16s buf %-4d %s%s'):format(
          status, location, row.buf, name, vim.bo[row.buf].modified and ' [+]' or '')
        entries[#entries + 1] = { value = row, bufnr = row.buf, display = label, ordinal = label }
      end
    end
    return finders.new_table { results = entries, entry_maker = function(entry) return entry end }
  end

  require('telescope.pickers').new({}, {
    prompt_title = 'Diff buffers: C-d toggle | C-t on | C-o off | C-x reset tab',
    results_title = 'All tabs: ON / off = window diff; -- = hidden; Enter = open',
    finder = finder(),
    sorter = conf.generic_sorter({}),
    selection_strategy = 'row',
    previewer = previewers.new_buffer_previewer {
      title = 'Buffer contents (including unsaved changes)',
      define_preview = function(self, entry)
        local buf = entry.bufnr
        if not api.nvim_buf_is_valid(buf) then return end
        if api.nvim_buf_is_loaded(buf) then
          api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, api.nvim_buf_get_lines(buf, 0, -1, false))
          require('telescope.previewers.utils').highlighter(self.state.bufnr, vim.bo[buf].filetype)
        else
          conf.buffer_previewer_maker(api.nvim_buf_get_name(buf), self.state.bufnr, {})
        end
      end,
    },
    attach_mappings = function(prompt_bufnr, map)
      local function refresh()
        action_state.get_current_picker(prompt_bufnr):refresh(finder(), { reset_prompt = false })
      end

      local function selected()
        local entry = action_state.get_selected_entry()
        if not entry then return end
        local row = entry.value
        if not api.nvim_buf_is_valid(row.buf) or (row.win and not active(row)) then
          vim.notify('Diff: buffer/window is no longer available', vim.log.levels.WARN)
          refresh()
          return
        end
        return row
      end

      local function open(row, enable)
        actions.close(prompt_bufnr)
        if active(row) then
          api.nvim_set_current_win(row.win)
        elseif api.nvim_win_is_valid(origin) then
          api.nvim_set_current_win(origin)
          -- A split preserves the current file and any unsaved changes.
          vim.cmd('sbuffer ' .. row.buf)
        else
          vim.notify('Diff: original window was closed', vim.log.levels.WARN)
          return
        end
        if enable then vim.cmd.diffthis() end
      end

      local function change(mode)
        local row = selected()
        if not row then return end
        if not row.win then
          if mode ~= 'off' then open(row, true) end
          return
        end
        api.nvim_win_call(row.win, function()
          if mode == 'toggle' then
            M.toggle()
          else
            vim.cmd(mode == 'on' and 'diffthis' or 'diffoff')
          end
        end)
        refresh()
      end

      actions.select_default:replace(function()
        local row = selected()
        if row then open(row, false) end
      end)
      -- In insert and normal mode: C-d toggles, C-t enables, C-o disables.
      -- Window actions keep the picker open. For hidden buffers, C-d / C-t
      -- close it and open a split with diff enabled; C-o does nothing.
      -- Enter jumps to a window or opens a hidden buffer in a split.
      -- C-x resets only the invoking tab; standard Telescope close keys apply.
      for _, mode in ipairs({ 'i', 'n' }) do
        map(mode, '<C-d>', function() change('toggle') end)
        map(mode, '<C-t>', function() change('on') end)
        map(mode, '<C-o>', function() change('off') end)
        map(mode, '<C-x>', function()
          -- Always reset the invoking tab, never the Telescope floating window.
          if api.nvim_win_is_valid(origin) and api.nvim_win_get_tabpage(origin) == origin_tab then
            api.nvim_win_call(origin, function() vim.cmd('diffoff!') end)
            refresh()
          end
        end)
      end
      return true
    end,
  }):find()
end

vim.keymap.set('n', '<leader>dd', M.toggle, { desc = 'toggle [d]iff in this window' })
vim.keymap.set('n', '<leader>ds', M.picker, { desc = '[s]earch diff buffers and windows' })

return M
