
vim.opt.runtimepath:append({"@STORE@/treesitter-queries-extends"})




-- SECTION: theme
vim.g.dracula_colorterm = 0
vim.g.dracula_italic = true

-- vim.api.nvim_set_hl(0, "Normal", { bg = "#000000" })
-- vim.api.nvim_set_hl(0, "NormalNC", { bg = "#000000" })
-- vim.api.nvim_set_hl(0, "SignColumn", { bg = "#000000" })

require('dracula').setup({
  transparent_bg = false,
});
require('dracula').load();




-- SECTION: filetype
vim.filetype.add({})


-- SECTION: globalsScript
vim.g.editorconfig = true
vim.g.mapleader = " "
vim.g.maplocalleader = ","
vim.g.shiftwidth = 4


-- SECTION: basic








vim.o.smartcase = false
vim.o.ignorecase = false



-- SECTION: optionsScript
vim.opt.autoindent = true
vim.opt.backup = false
vim.opt.cmdheight = 1
vim.opt.cursorlineopt = "line"
vim.opt.encoding = "utf-8"
vim.opt.errorbells = false
vim.opt.expandtab = true
vim.opt.hidden = true
vim.opt.mouse = "nvi"
vim.opt.number = true
vim.opt.relativenumber = true
vim.opt.scrolloff = 5
vim.opt.shiftwidth = 8
vim.opt.signcolumn = "yes"
vim.opt.splitbelow = true
vim.opt.splitright = true
vim.opt.swapfile = false
vim.opt.tabstop = 8
vim.opt.termguicolors = true
vim.opt.tm = 500
vim.opt.updatetime = 300
vim.opt.visualbell = false
vim.opt.wrap = true
vim.opt.writebackup = false


-- SECTION: lazyConfigs
require('lz.n').load({{"git-conflict-nvim",
["after"] = function()
  
  require("git-conflict").setup({["default_mappings"] = false})
  
end
,
["cmd"] = {"GitConflictRefresh",
"GitConflictListQf",
"GitConflictChooseOurs",
"GitConflictChooseTheirs",
"GitConflictChooseBoth",
"GitConflictChooseBase",
"GitConflictChooseNone",
"GitConflictNextConflict",
"GitConflictPrevConflict"},
["event"] = {"BufReadPre",
"BufNewFile"},
["keys"] = {{"<leader>co",
"<Plug>(git-conflict-ours)",
["desc"] = "Choose Ours [Git-Conflict]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>ct",
"<Plug>(git-conflict-theirs)",
["desc"] = "Choose Theirs [Git-Conflict]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>cb",
"<Plug>(git-conflict-both)",
["desc"] = "Choose Both [Git-Conflict]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>c0",
"<Plug>(git-conflict-none)",
["desc"] = "Choose None [Git-Conflict]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"]x",
"<Plug>(git-conflict-prev-conflict)",
["desc"] = "Go to the previous Conflict [Git-Conflict]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"[x",
"<Plug>(git-conflict-next-conflict)",
["desc"] = "Go to the next Conflict [Git-Conflict]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false}}},
{"gitlinker-nvim",
["after"] = function()
  
  require("gitlinker").setup({})
  
end
,
["cmd"] = {"GitLink"}},
{"gitsigns-nvim",
["after"] = function()
  
  require("gitsigns").setup({})
  
end
,
["cmd"] = {"Gitsigns"},
["event"] = {{["event"] = "User",
["pattern"] = "LazyFile"}},
["keys"] = {{"]c",
function()
  if vim.wo.diff then return "]c" end

  vim.schedule(function() package.loaded.gitsigns.next_hunk() end)

  return '<Ignore>'
end
,
["desc"] = "Next hunk [Gitsigns]",
["expr"] = true,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"[c",
function()
  if vim.wo.diff then return "[c" end

  vim.schedule(function() package.loaded.gitsigns.prev_hunk() end)

  return '<Ignore>'
end
,
["desc"] = "Previous hunk [Gitsigns]",
["expr"] = true,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>tb",
function() package.loaded.gitsigns.toggle_current_line_blame() end,
["desc"] = "Toggle blame [Gitsigns]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>td",
function() package.loaded.gitsigns.toggle_deleted() end,
["desc"] = "Toggle deleted [Gitsigns]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false}}},
{"harpoon",
["after"] = function()
  
  require("harpoon").setup({["defaults"] = {["key"] = function()
  return vim.uv.cwd()
end
,
["save_on_toggle"] = false,
["sync_on_ui_close"] = false}})
  
end
,
["cmd"] = {"Harpoon"},
["keys"] = {{"<leader>c",
"<Cmd>lua require('harpoon'):list():clear()<CR>",
["desc"] = "Clear Marks [Harpoon]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>n",
"<Cmd>lua require('harpoon'):list():add()<CR>",
["desc"] = "Mark file [Harpoon]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>m",
"<Cmd>lua require('harpoon').ui:toggle_quick_menu(require('harpoon'):list())<CR>",
["desc"] = "List marked files [Harpoon]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>h",
"<Cmd>lua require('harpoon'):list():select(1)<CR>",
["desc"] = "Go to marked file 1 [Harpoon]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>j",
"<Cmd>lua require('harpoon'):list():select(2)<CR>",
["desc"] = "Go to marked file 2 [Harpoon]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>k",
"<Cmd>lua require('harpoon'):list():select(3)<CR>",
["desc"] = "Go to marked file 3 [Harpoon]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>l",
"<Cmd>lua require('harpoon'):list():select(4)<CR>",
["desc"] = "Go to marked file 4 [Harpoon]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false}}},
{"hunk-nvim",
["after"] = function()
  
  require("hunk").setup({})
  
end
,
["cmd"] = {"DiffEditor"}},
{"nvim-web-devicons",
["after"] = function()
  
  require("nvim-web-devicons").setup({["color_icons"] = true,
["override"] = {}})
  
end
,
["event"] = {"DeferredUIEnter"}},
{"smart-splits",
["after"] = function()
  
  require("smart-splits").setup({["move"] = {["at_edge"] = "stop"},
["mux"] = {["backend"] = "smart-splits-backend-tmux"}})
  
end
,
["event"] = {"DeferredUIEnter"},
["keys"] = {{"<A-h>",
function() require('smart-splits').move_cursor_left() end,
["desc"] = "Focus Window/Pane on the Left [Smart Splits]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<A-j>",
function() require('smart-splits').move_cursor_down() end,
["desc"] = "Focus Window/Pane Below [Smart Splits]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<A-k>",
function() require('smart-splits').move_cursor_up() end,
["desc"] = "Focus Window/Pane Above [Smart Splits]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<A-l>",
function() require('smart-splits').move_cursor_right() end,
["desc"] = "Focus Window/Pane on the Right [Smart Splits]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false}}},
{"telescope",
["after"] = function()
  
  require("telescope").setup({["defaults"] = {["color_devicons"] = false,
["entry_prefix"] = "  ",
["extensions"] = {},
["file_ignore_patterns"] = {"node_modules",
"%.git/",
"dist/",
"build/",
"target/",
"result/"},
["initial_mode"] = "insert",
["layout_config"] = {["height"] = 0.800000,
["horizontal"] = {["preview_width"] = 0.550000,
["prompt_position"] = "top"},
["preview_cutoff"] = 120,
["vertical"] = {["mirror"] = false},
["width"] = 0.800000},
["layout_strategy"] = "horizontal",
["path_display"] = {"absolute"},
["pickers"] = {["find_command"] = {"@STORE@/fd/bin/fd"}},
["prompt_prefix"] = "     ",
["selection_caret"] = "  ",
["selection_strategy"] = "reset",
["set_env"] = {["COLORTERM"] = "truecolor"},
["sorting_strategy"] = "ascending",
["vimgrep_arguments"] = {"@STORE@/ripgrep/bin/rg",
"--color=never",
"--no-heading",
"--with-filename",
"--line-number",
"--column",
"--smart-case",
"--hidden",
"--no-ignore"},
["winblend"] = 0},
["pickers"] = {["find_files"] = {["find_command"] = {"@STORE@/fd/bin/fd",
"--type=file"}}}})
  local telescope = require("telescope")





end
,
["before"] = function()
  vim.g.loaded_telescope = nil

end
,
["cmd"] = {"Telescope"},
["keys"] = {{"<leader>f",
"<cmd>Telescope find_files<CR>",
["desc"] = "Find files [Telescope]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>r",
"<cmd>Telescope live_grep<CR>",
["desc"] = "Live grep [Telescope]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false},
{"<leader>b",
"<cmd>Telescope buffers<CR>",
["desc"] = "Buffers [Telescope]",
["expr"] = false,
["mode"] = "n",
["noremap"] = true,
["nowait"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false}}}})
require('lzn-auto-require').enable()


-- SECTION: pluginConfigs
-- SECTION: lsp-setup
vim.g.nvf_format_save = false;

local attach_keymaps = function(client, bufnr)
  vim.keymap.set('n', "<leader>lgD", vim.lsp.buf.declaration, {buffer=bufnr, noremap=true, silent=true, desc="Go to declaration [LSP]"})
  vim.keymap.set('n', "<leader>lgd", vim.lsp.buf.definition, {buffer=bufnr, noremap=true, silent=true, desc="Go to definition [LSP]"})
  vim.keymap.set('n', "<leader>lgt", vim.lsp.buf.type_definition, {buffer=bufnr, noremap=true, silent=true, desc="Go to type [LSP]"})
  vim.keymap.set('n', "<leader>lgi", vim.lsp.buf.implementation, {buffer=bufnr, noremap=true, silent=true, desc="List implementations [LSP]"})
  vim.keymap.set('n', "<leader>lgr", vim.lsp.buf.references, {buffer=bufnr, noremap=true, silent=true, desc="List references [LSP]"})
  vim.keymap.set('n', "<leader>lgn", function()
  vim.diagnostic.jump({
    count = 1,
    on_jump = function(_, bufnr)
      vim.diagnostic.open_float({
        scope = "cursor",
        bufnr = bufnr,
        focus = false,
      })
    end,
  })
end
, {buffer=bufnr, noremap=true, silent=true, desc="Go to next diagnostic [LSP]"})
  vim.keymap.set('n', "<leader>lgp", function()
  vim.diagnostic.jump({
    count = -1,
    on_jump = function(_, bufnr)
      vim.diagnostic.open_float({
        scope = "cursor",
        bufnr = bufnr,
        focus = false,
      })
    end,
  })
end
, {buffer=bufnr, noremap=true, silent=true, desc="Go to previous diagnostic [LSP]"})
  vim.keymap.set('n', "<leader>le", vim.diagnostic.open_float, {buffer=bufnr, noremap=true, silent=true, desc="Open diagnostic float [LSP]"})
  vim.keymap.set('n', "<leader>lH", vim.lsp.buf.document_highlight, {buffer=bufnr, noremap=true, silent=true, desc="Document highlight [LSP]"})
  vim.keymap.set('n', "<leader>lS", vim.lsp.buf.document_symbol, {buffer=bufnr, noremap=true, silent=true, desc="List document symbols [LSP]"})
  vim.keymap.set('n', "<leader>lwa", vim.lsp.buf.add_workspace_folder, {buffer=bufnr, noremap=true, silent=true, desc="Add workspace folder [LSP]"})
  vim.keymap.set('n', "<leader>lwr", vim.lsp.buf.remove_workspace_folder, {buffer=bufnr, noremap=true, silent=true, desc="Remove workspace folder [LSP]"})
  vim.keymap.set('n', "<leader>lwl", function() vim.notify(vim.inspect(vim.lsp.buf.list_workspace_folders())) end, {buffer=bufnr, noremap=true, silent=true, desc="List workspace folders [LSP]"})
  vim.keymap.set('n', "<leader>lws", vim.lsp.buf.workspace_symbol, {buffer=bufnr, noremap=true, silent=true, desc="List workspace symbols [LSP]"})
  vim.keymap.set('n', "<leader>lh", vim.lsp.buf.hover, {buffer=bufnr, noremap=true, silent=true, desc="Trigger hover [LSP]"})
  vim.keymap.set('n', "<leader>ls", vim.lsp.buf.signature_help, {buffer=bufnr, noremap=true, silent=true, desc="Signature help [LSP]"})
  vim.keymap.set('n', "<leader>ln", vim.lsp.buf.rename, {buffer=bufnr, noremap=true, silent=true, desc="Rename symbol [LSP]"})
  vim.keymap.set('n', "<leader>la", vim.lsp.buf.code_action, {buffer=bufnr, noremap=true, silent=true, desc="Code action [LSP]"})
  vim.keymap.set('n', "<leader>lf", vim.lsp.buf.format, {buffer=bufnr, noremap=true, silent=true, desc="Format [LSP]"})
  vim.keymap.set('n', "<leader>ltf", function()
  if vim.b.nvf_format_save == nil then
    vim.b.nvf_format_save = not vim.g.nvf_format_save
  else
    vim.b.nvf_format_save = not vim.b.nvf_format_save
  end
end
, {buffer=bufnr, noremap=true, silent=true, desc="Toggle format on save [LSP]"})
end

default_on_attach = function(client, bufnr)
  attach_keymaps(client, bufnr)
end

local capabilities = vim.lsp.protocol.make_client_capabilities()





-- SECTION: treesitter-autocommands
vim.api.nvim_create_augroup("nvf_treesitter", { clear = true })

-- Enable treesitter highlighting for all filetypes
vim.api.nvim_create_autocmd("FileType", {
  group = "nvf_treesitter",
  pattern = "*",
  callback = function()
    pcall(vim.treesitter.start)
  end,
})


-- Enable treesitter highlighting for all filetypes
vim.api.nvim_create_autocmd("FileType", {
  group = "nvf_treesitter",
  pattern = "*",
  callback = function(args)

    vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
  end,
})





-- SECTION: treesitter-filetype-mappings
for lang, ft in pairs({["bash"] = {"ash",
"dash"}}) do
  vim.treesitter.language.register(lang, ft)
end




-- SECTION: augroups
local nvf_autogroups = {}
for _, group in ipairs({{["clear"] = true,
["enable"] = true,
["name"] = "nvf_lazy_file_hooks"},
{["clear"] = true,
["enable"] = true,
["name"] = "nvf_lsp"}}) do
  if group.name then
    nvf_autogroups[group.name] = { clear = group.clear }
  end
end

for group_name, options in pairs(nvf_autogroups) do
  vim.api.nvim_create_augroup(group_name, options)
end


-- SECTION: autocmds
local nvf_autocommands = {{["command"] = "doautocmd User LazyFile",
["enable"] = true,
["event"] = {"BufReadPost",
"BufNewFile",
"BufWritePre"},
["group"] = "nvf_lazy_file_hooks",
["nested"] = false,
["once"] = true},
{["callback"] = function(event)
  local bufnr = event.buf
  local client = vim.lsp.get_client_by_id(event.data.client_id)
  default_on_attach(client, bufnr)

  
end
,
["desc"] = "LSP on-attach add keybinds, enable inlay hints, and other plugin integrations",
["enable"] = true,
["event"] = {"LspAttach"},
["group"] = "nvf_lsp",
["nested"] = false,
["once"] = false},
{["callback"] = function(ev)
  if vim.b.nvf_format_save == nil and not vim.g.nvf_format_save then
    return
  elseif vim.b.nvf_format_save then
    return
  end

  local bufnr = ev.buf

  

  local clients = vim.lsp.get_clients({
    bufnr = bufnr,
    method = "textDocument/formatting",
  })
  if clients[1] then
    vim.lsp.buf.format({ bufnr = bufnr, id = clients[1].id })
  end
end
,
["desc"] = "LSP on-attach create format on save autocmd",
["enable"] = true,
["event"] = {"BufWritePre"},
["group"] = "nvf_lsp",
["nested"] = false,
["once"] = false}}
for _, autocmd in ipairs(nvf_autocommands) do
  vim.api.nvim_create_autocmd(
    autocmd.event,
    {
      group     = autocmd.group,
      pattern   = autocmd.pattern,
      buffer    = autocmd.buffer,
      desc      = autocmd.desc,
      callback  = autocmd.callback,
      command   = autocmd.command,
      once      = autocmd.once,
      nested    = autocmd.nested
    }
  )
end


-- SECTION: basedpyright-util
local function basedpyright_set_python_path(server_name, command)
  local path = command.args
  local clients = vim.lsp.get_clients {
    bufnr = vim.api.nvim_get_current_buf(),
    name = server_name,
  }
  for _, client in ipairs(clients) do
    if client.settings then
      client.settings.python = vim.tbl_deep_extend('force', client.settings.python or {}, { pythonPath = path })
    else
      client.config.settings = vim.tbl_deep_extend('force', client.config.settings, { python = { pythonPath = path } })
    end
    client:notify('workspace/didChangeConfiguration', { settings = nil })
  end
end


-- SECTION: extraPluginConfigs

-- SECTION: snacks-nvim
require('snacks').setup({
  explorer = { enabled = true },
  picker   = {
    enabled = true,
    sources = {
      explorer = {
        hidden = true,
        ignored = true,
        auto_close = true,
        jump = { close = true },
      },
    },
  },
})

-- Keymap for snacks explorer
vim.keymap.set("n", "<leader>e", function()
  Snacks.explorer()
end, { desc = "Toggle file explorer" })




-- SECTION: lsp-util
-- Port of nvim-lspconfig util
local util = { path = {} }

util.default_config = {
  log_level = vim.lsp.protocol.MessageType.Warning,
  message_level = vim.lsp.protocol.MessageType.Warning,
  settings = vim.empty_dict(),
  init_options = vim.empty_dict(),
  handlers = {},
  autostart = true,
  capabilities = vim.lsp.protocol.make_client_capabilities(),
}

-- global on_setup hook
util.on_setup = nil

do
  local validate = vim.validate
  local api = vim.api
  local lsp = vim.lsp
  local nvim_eleven = vim.fn.has 'nvim-0.11' == 1

  local iswin = vim.uv.os_uname().version:match 'Windows'

  local function escape_wildcards(path)
    return path:gsub('([%[%]%?%*])', '\\%1')
  end

  local function is_fs_root(path)
    if iswin then
      return path:match '^%a:$'
    else
      return path == '/'
    end
  end

  local function traverse_parents(path, cb)
    path = vim.uv.fs_realpath(path)
    local dir = path
    -- Just in case our algo is buggy, don't infinite loop.
    for _ = 1, 100 do
      dir = vim.fs.dirname(dir)
      if not dir then
        return
      end
      -- If we can't ascend further, then stop looking.
      if cb(dir, path) then
        return dir, path
      end
      if is_fs_root(dir) then
        break
      end
    end
  end

  util.root_pattern = function(...)
    local patterns = util.tbl_flatten { ... }
    return function(startpath)
      startpath = util.strip_archive_subpath(startpath)
      for _, pattern in ipairs(patterns) do
        local match = util.search_ancestors(startpath, function(path)
          for _, p in ipairs(vim.fn.glob(table.concat({ escape_wildcards(path), pattern }, '/'), true, true)) do
            if vim.uv.fs_stat(p) then
              return path
            end
          end
        end)

        if match ~= nil then
          return match
        end
      end
    end
  end

  util.root_markers_with_field = function(root_files, new_names, field, fname)
    local path = vim.fn.fnamemodify(fname, ':h')
    local found = vim.fs.find(new_names, { path = path, upward = true })

    for _, f in ipairs(found or {}) do
      -- Match the given `field`.
      for line in io.lines(f) do
        if line:find(field) then
          root_files[#root_files + 1] = vim.fs.basename(f)
          break
        end
      end
    end

    return root_files
  end

  util.insert_package_json = function(root_files, field, fname)
    return util.root_markers_with_field(root_files, { 'package.json', 'package.json5' }, field, fname)
  end

  util.strip_archive_subpath = function(path)
    -- Matches regex from zip.vim / tar.vim
    path = vim.fn.substitute(path, 'zipfile://\\(.\\{-}\\)::[^\\\\].*$', '\\1', '')
    path = vim.fn.substitute(path, 'tarfile:\\(.\\{-}\\)::.*$', '\\1', '')
    return path
  end

  util.get_typescript_server_path = function(root_dir)
    local project_roots = vim.fs.find('node_modules', { path = root_dir, upward = true, limit = math.huge })
    for _, project_root in ipairs(project_roots) do
      local typescript_path = project_root .. '/typescript'
      local stat = vim.loop.fs_stat(typescript_path)
      if stat and stat.type == 'directory' then
        return typescript_path .. '/lib'
      end
    end
    return ''
  end

  util.search_ancestors = function(startpath, func)
    if nvim_eleven then
      validate('func', func, 'function')
    end
    if func(startpath) then
      return startpath
    end
    local guard = 100
    for path in vim.fs.parents(startpath) do
      -- Prevent infinite recursion if our algorithm breaks
      guard = guard - 1
      if guard == 0 then
        return
      end

      if func(path) then
        return path
      end
    end
  end

  util.path.is_descendant = function(root, path)
    if not path then
      return false
    end

    local function cb(dir, _)
      return dir == root
    end

    local dir, _ = traverse_parents(path, cb)

    return dir == root
  end

  util.tbl_flatten = function(t)
    --- @diagnostic disable-next-line:deprecated
    return nvim_eleven and vim.iter(t):flatten(math.huge):totable() or vim.tbl_flatten(t)
  end
end


-- SECTION: rust-analyzer
local function rust_reload_workspace(bufnr)
  local clients = vim.lsp.get_clients { bufnr = bufnr, name = 'rust-analyzer' }
  for _, client in ipairs(clients) do
    vim.notify 'Reloading Cargo Workspace'
    ---@diagnostic disable-next-line:param-type-mismatch
    client:request('rust-analyzer/reloadWorkspace', nil, function(err)
      if err then
        error(tostring(err))
      end
      vim.notify 'Cargo workspace reloaded'
    end, 0)
  end
end

local function rust_user_sysroot_src()
  return vim.tbl_get(vim.lsp.config['rust-analyzer'], 'settings', 'rust-analyzer', 'cargo', 'sysrootSrc')
end

-- Determine location of sysroot for stdlib
local function rust_default_sysroot_src()
  local sysroot = vim.tbl_get(vim.lsp.config['rust-analyzer'], 'settings', 'rust-analyzer', 'cargo', 'sysroot')
  if not sysroot then
    local rustc = os.getenv 'RUSTC' or 'rustc'
    local result = vim.system({ rustc, '--print', 'sysroot' }, { text = true }):wait()

    local stdout = result.stdout
    if result.code == 0 and stdout then
      if string.sub(stdout, #stdout) == '\n' then
        if #stdout > 1 then
          sysroot = string.sub(stdout, 1, #stdout - 1)
        else
          sysroot = ''
        end
      else
        sysroot = stdout
      end
    end
  end

  return sysroot and vim.fs.joinpath(sysroot, 'lib/rustlib/src/rust/library') or nil
end

-- Determine if a given file belongs to an external library or our own code.
local function rust_is_library(fname)
  local user_home = vim.fs.normalize(vim.env.HOME)
  local cargo_home = os.getenv 'CARGO_HOME' or user_home .. '/.cargo'
  local registry = cargo_home .. '/registry/src'
  local git_registry = cargo_home .. '/git/checkouts'

  local rustup_home = os.getenv 'RUSTUP_HOME' or user_home .. '/.rustup'
  local toolchains = rustup_home .. '/toolchains'

  local sysroot_src = rust_user_sysroot_src() or rust_default_sysroot_src()

  for _, item in ipairs { toolchains, registry, git_registry, sysroot_src } do
    if item and vim.fs.relpath(item, fname) then
      local clients = vim.lsp.get_clients { name = 'rust-analyzer' }
      return #clients > 0 and clients[#clients].config.root_dir or nil
    end
  end
end


-- SECTION: lsp-servers
-- Individual LSP configurations managed by nvf.
vim.lsp.config["*"] = {["capabilities"] = capabilities,
["enable"] = true}

vim.lsp.config["basedpyright"] = {["cmd"] = {"@STORE@/basedpyright/bin/basedpyright-langserver",
"--stdio"},
["enable"] = true,
["filetypes"] = {"python"},
["on_attach"] = function(client, bufnr)
  vim.api.nvim_buf_create_user_command(bufnr, 'LspPyrightOrganizeImports', function()
    local params = {
      command = 'basedpyright.organizeimports',
      arguments = { vim.uri_from_bufnr(bufnr) },
    }

    -- Using client.request() directly because "basedpyright.organizeimports" is private
    -- (not advertised via capabilities), which client:exec_cmd() refuses to call.
    -- https://github.com/neovim/neovim/blob/c333d64663d3b6e0dd9aa440e433d346af4a3d81/runtime/lua/vim/lsp/client.lua#L1024-L1030
    client.request('workspace/executeCommand', params, nil, bufnr)
  end, {
    desc = 'Organize Imports',
  })

  vim.api.nvim_buf_create_user_command(bufnr, 'LspPyrightSetPythonPath', basedpyright_set_python_path, {
    desc = 'Reconfigure basedpyright with the provided python path',
    nargs = 1,
    complete = 'file',
  })
end
,
["root_markers"] = {"Pipfile",
"pyproject.toml",
"requirements.txt",
"setup.cfg",
"setup.py",
".git",
"pyrightconfig.json"},
["settings"] = {["basedpyright"] = {["analysis"] = {["autoSearchPaths"] = true,
["diagnosticMode"] = "openFilesOnly",
["useLibraryCodeForTypes"] = true}}}}

vim.lsp.config["bash-language-server"] = {["cmd"] = {"@STORE@/bash-language-server/bin/bash-language-server",
"start"},
["enable"] = true,
["filetypes"] = {"bash",
"sh",
"ash",
"dash"},
["root_markers"] = {".git"},
["settings"] = {["bashIde"] = {["globPattern"] = vim.env.GLOB_PATTERN or '*@(.sh|.inc|.bash|.command)'}}}

vim.lsp.config["clangd"] = {["capabilities"] = {["offsetEncoding"] = {"utf-8",
"utf-16"},
["textDocument"] = {["completion"] = {["editsNearCursor"] = true}}},
["cmd"] = {"@STORE@/clang-tools/bin/clangd"},
["enable"] = true,
["filetypes"] = {"c",
"cpp",
"objc",
"objcpp",
"cuda",
"proto"},
["on_attach"] = function(client, bufnr)
  local function switch_source_header(bufnr)
    local method_name = "textDocument/switchSourceHeader"
    local client = vim.lsp.get_clients({ bufnr = bufnr, name = "clangd", })[1]
    if not client then
      return vim.notify(('method %s is not supported by any servers active on the current buffer'):format(method_name))
    end
    local params = vim.lsp.util.make_text_document_params(bufnr)
    client.request(method_name, params, function(err, result)
      if err then
        error(tostring(err))
      end
      if not result then
        vim.notify('corresponding file cannot be determined')
        return
      end
      vim.cmd.edit(vim.uri_to_fname(result))
    end, bufnr)
  end

  local function symbol_info()
    local bufnr = vim.api.nvim_get_current_buf()
    local clangd_client = vim.lsp.get_clients({ bufnr = bufnr, name = "clangd" })[1]
    if not clangd_client or not clangd_client:supports_method 'textDocument/symbolInfo' then
      return vim.notify('Clangd client not found', vim.log.levels.ERROR)
    end
    local win = vim.api.nvim_get_current_win()
    local params = vim.lsp.util.make_position_params(win, clangd_client.offset_encoding)
    clangd_client:request('textDocument/symbolInfo', params, function(err, res)
      if err or #res == 0 then
        -- Clangd always returns an error, there is not reason to parse it
        return
      end
      local container = string.format('container: %s', res[1].containerName) ---@type string
      local name = string.format('name: %s', res[1].name) ---@type string
      vim.lsp.util.open_floating_preview({ name, container }, "", {
        height = 2,
        width = math.max(string.len(name), string.len(container)),
        focusable = false,
        focus = false,
        border = 'single',
        title = 'Symbol Info',
      })
    end, bufnr)
  end

  vim.api.nvim_buf_create_user_command(
    bufnr,
    "ClangdSwitchSourceHeader",
    function(arg)
      switch_source_header(0)
    end,
    {desc = "Switch between source/header"}
  )

  vim.api.nvim_buf_create_user_command(
    bufnr,
    "ClangdShowSymbolInfo",
    function(arg)
      symbol_info()
    end,
    {desc = "Show symbol info"}
  )
end
,
["root_markers"] = {".git",
".clangd",
".clang-tidy",
".clang-format",
"compile_commands.json",
"compile_flags.txt",
"configure.ac"}}

vim.lsp.config["nil"] = {["cmd"] = {"@STORE@/nil/bin/nil"},
["enable"] = true,
["filetypes"] = {"nix"},
["root_markers"] = {"flake.nix",
".git"},
["settings"] = {["nil"] = {["nix"] = {["flake"] = {["autoArchive"] = true}}}}}

vim.lsp.config["rust-analyzer"] = {["before_init"] = function(init_params, config)
  if config.settings and config.settings['rust-analyzer'] then
    init_params.initializationOptions = config.settings['rust-analyzer']
  end

  -- Allow for a single run of a program
  vim.lsp.commands['rust-analyzer.runSingle'] = function(command)
    local r = command.arguments[1]
    local cmd = { 'cargo', unpack(r.args.cargoArgs) }
    if r.args.executableArgs and #r.args.executableArgs > 0 then
      vim.list_extend(cmd, { '--', unpack(r.args.executableArgs) })
    end

    local proc = vim.system(cmd, { cwd = r.args.cwd, env = r.args.environment })

    local result = proc:wait()

    if result.code == 0 then
      vim.notify(result.stdout, vim.log.levels.INFO)
    else
      vim.notify(result.stderr, vim.log.levels.ERROR)
    end
  end
end
,
["capabilities"] = {["experimental"] = {["commands"] = {["commands"] = {"rust-analyzer.showReferences",
"rust-analyzer.runSingle",
"rust-analyzer.debugSingle"}},
["serverStatusNotification"] = true}},
["cmd"] = {"@STORE@/rust-analyzer/bin/rust-analyzer"},
["enable"] = true,
["filetypes"] = {"rust"},
["on_attach"] = function(client, bufnr)
  vim.api.nvim_buf_create_user_command(bufnr, 'LspCargoReload', function()
    rust_reload_workspace(bufnr)
  end, { desc = 'Reload current cargo workspace' })
end
,
["root_dir"] = function(bufnr, on_dir)
  local fname = vim.api.nvim_buf_get_name(bufnr)
  local reused_dir = rust_is_library(fname)
  if reused_dir then
    on_dir(reused_dir)
    return
  end

  local cargo_crate_dir = vim.fs.root(fname, { 'Cargo.toml' })
  local cargo_workspace_root

  if cargo_crate_dir == nil then
    on_dir(
      vim.fs.root(fname, { 'rust-project.json' })
        or vim.fs.dirname(vim.fs.find('.git', { path = fname, upward = true })[1])
    )
    return
  end

  local cmd = {
    'cargo',
    'metadata',
    '--no-deps',
    '--format-version',
    '1',
    '--manifest-path',
    cargo_crate_dir .. '/Cargo.toml',
  }

  vim.system(cmd, { text = true }, function(output)
    if output.code == 0 then
      if output.stdout then
        local result = vim.json.decode(output.stdout)
        if result['workspace_root'] then
          cargo_workspace_root = vim.fs.normalize(result['workspace_root'])
        end
      end

      on_dir(cargo_workspace_root or cargo_crate_dir)
    else
      vim.schedule(function()
        vim.notify(('[rust_analyzer] cmd failed with code %d: %s\n%s'):format(output.code, cmd, output.stderr))
      end)
    end
  end)
end
}



-- Enable configured LSPs explicitly
vim.lsp.enable({"basedpyright",
"bash-language-server",
"clangd",
"nil",
"rust-analyzer"})


-- SECTION: mappings
vim.keymap.set("n", "<A-v>", function() if vim.env.TMUX ~= nil and vim.env.TMUX ~= "" then return end vim.cmd([[vnew]]) end, {["desc"] = "hyprmux editorPane [guarded]",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("i", "<A-v>", function() if vim.env.TMUX ~= nil and vim.env.TMUX ~= "" then return end vim.cmd([[vnew]]) end, {["desc"] = "hyprmux editorPane [guarded]",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("n", "<A-V>", function() if vim.env.TMUX ~= nil and vim.env.TMUX ~= "" then return end vim.cmd([[tabnew]]) end, {["desc"] = "hyprmux editorWindow [guarded]",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("i", "<A-V>", function() if vim.env.TMUX ~= nil and vim.env.TMUX ~= "" then return end vim.cmd([[tabnew]]) end, {["desc"] = "hyprmux editorWindow [guarded]",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("i", "<A-h>", "<Esc><Cmd>lua require('smart-splits').move_cursor_left()<CR>", {["desc"] = "Leave insert mode, then focus left [smart-splits]",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("i", "<A-j>", "<Esc><Cmd>lua require('smart-splits').move_cursor_down()<CR>", {["desc"] = "Leave insert mode, then focus down [smart-splits]",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("i", "<A-k>", "<Esc><Cmd>lua require('smart-splits').move_cursor_up()<CR>", {["desc"] = "Leave insert mode, then focus up [smart-splits]",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("i", "<A-l>", "<Esc><Cmd>lua require('smart-splits').move_cursor_right()<CR>", {["desc"] = "Leave insert mode, then focus right [smart-splits]",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("n", "<A-H>", function() if vim.fn.tabpagenr() > 1 then vim.cmd([[tabprevious]]) end end, {["desc"] = "hyprmux windowNav prev",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("n", "<A-L>", function() if vim.fn.tabpagenr() < vim.fn.tabpagenr('$') then vim.cmd([[tabnext]]) end end, {["desc"] = "hyprmux windowNav next",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("i", "<A-H>", "<Esc><Cmd>tabprevious<CR>", {["desc"] = "Leave insert mode, then previous tab page",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})
vim.keymap.set("i", "<A-L>", "<Esc><Cmd>tabnext<CR>", {["desc"] = "Leave insert mode, then next tab page",
["expr"] = false,
["noremap"] = true,
["nowait"] = false,
["remap"] = false,
["script"] = false,
["silent"] = true,
["unique"] = false})



