local directory = vim.fn.tempname()
vim.fn.mkdir(directory, "p", 448)
local function check()
  require("lazy").load({ plugins = { "nvim-bqf", "fzf-lua" } })
  assert(vim.fn.maparg("<leader>sQ", "n"):find("quickfix_stack", 1, true), "sQ must open the quickfix stack")
  assert(vim.fn.maparg("<leader>fQ", "n") == "", "obsolete fQ mapping is still present")
  local plugin = assert(require("lazy.core.config").plugins["za-prompt-editor"])
  local source = vim.env.ZA_HOOKS_TEST_SOURCE or (plugin.dir .. "/packages/za-hooks")
  local module = dofile(source .. "/modules/nvim/pi/lua/za-pi-nvim/init.lua")
  local first, second = directory .. "/first.lua", directory .. "/second.lua"
  vim.fn.writefile({ "local a=1", "local b=2", "local c=3", "local d=4", "return a+b+c+d" }, first)
  vim.fn.writefile({ "local value=1", "return value" }, second)
  module.apply({ filename = first, lnum = 1, text = "write" }, "Turn 1: tree check", true)
  module.apply({ filename = second, lnum = 2, text = "edit" }, "Turn 1: tree check", false)
  module.apply({ filename = first, lnum = 3, text = "apply_patch" }, "Turn 1: tree check", false)
  local list = vim.fn.getqflist({ items = 1, context = 1 })
  assert(#list.items == 3, "tree lost real quickfix entries")
  assert(list.items[1].bufnr == list.items[2].bufnr, "same-file edits were not grouped")
  assert(list.context.za_hooks_nvim.schema == 1, "agent ownership marker is missing")
  local win = vim.api.nvim_get_current_win()
  local rows = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  assert(rows[1]:find("local a=1", 1, true), "write leaf lacks its code preview")
  assert(rows[2]:find("local c=3", 1, true), "patch leaf lacks its code preview")
  assert(vim.api.nvim_buf_get_name(list.items[1].bufnr) == first, "underlying target is not absolute")
  assert(vim.fn.getwininfo(win)[1].quickfix == 1, "agent list did not open")
  local ns = vim.api.nvim_get_namespaces().ZaNvimQuickfixTree
  assert(#vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) > 0, "tree location highlights are missing")
  assert(vim.fn.foldclosed(1) == 1 and vim.fn.foldclosed(3) == 3, "agent file groups must start collapsed")
  vim.cmd("normal zR")
  vim.api.nvim_win_set_cursor(win, { 1, 0 })
  vim.cmd("normal za")
  assert(vim.fn.foldclosed(1) == 1, "file group did not collapse with bqf enabled")
  module.apply({ filename = first, lnum = 5, text = "edit" }, "Turn 1: tree check", false)
  assert(vim.fn.foldclosed(1) == 1, "bqf refresh lost the collapsed file")
  vim.cmd("normal za")
  assert(vim.fn.foldclosed(1) == -1, "file group did not expand")
  vim.fn.setqflist({}, "a", { idx = 2 })
  vim.cmd("cc")
  assert(vim.fn.expand("%:t") == "first.lua" and vim.fn.line(".") == 3, "quickfix jump lost its source location")
  vim.fn.setqflist({}, " ", { title = "ordinary search", items = { { filename = second, lnum = 1, text = "match" } } })
  vim.cmd("copen")
  assert(
    vim.wait(1000, function()
      return #vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, {}) == 0
    end),
    "ordinary search retained agent tree decoration"
  )
  assert(
    vim.fn.getqflist({ quickfixtextfunc = 1 }).quickfixtextfunc == "",
    "ordinary search retained the agent formatter"
  )
end

local ok, failure = xpcall(check, debug.traceback)
vim.fn.delete(directory, "rf")
if ok then
  print("agent quickfix tree, bqf folds, native jumps and ordinary-list isolation verified")
  vim.cmd("cquit! 0")
else
  vim.api.nvim_err_writeln(failure)
  vim.cmd("cquit! 1")
end
