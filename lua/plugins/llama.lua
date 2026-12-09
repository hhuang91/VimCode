-- Inline completion from a llama.cpp server. llama.vim does the editing side;
-- lua/config/llamaserver.lua knows where the server is and decides when to
-- talk to it. Replaces GitHub Copilot. See README, "Local AI completion".

-- The parts of llama.vim's config that say where its requests go. llama.vim
-- reads them on every request, so changing them switches servers.
local function server_settings()
  local server = require("config.llamaserver")
  return {
    endpoint_fim = server.url .. "/infill",
    endpoint_inst = server.url .. "/v1/chat/completions",
    api_key = server.api_key or "",
  }
end

return {
  {
    "ggml-org/llama.vim",
    event = "VeryLazy",
    -- llama.vim shells out to curl for every request and complains at startup
    -- without it. `cond`, not `enabled`, so the plugin keeps its
    -- lazy-lock.json pin either way.
    cond = function()
      return vim.fn.executable("curl") == 1
    end,
    init = function()
      vim.g.llama_config = vim.tbl_extend("force", server_settings(), {
        -- Turned on from `config` below, and only once the server has answered.
        enable_at_startup = false,
        show_info = 0, -- no timing stats after the ghost text

        -- <Tab> accepts the whole suggestion, but through blink.cmp's keymap
        -- (see `config` below). llama.vim's own mapping is buffer-local and
        -- un-mapped whenever the hint hides, which would take blink's <Tab>
        -- down with it.
        keymap_fim_accept_full = "",
        keymap_fim_accept_line = "<M-l>",
        keymap_fim_accept_word = "<M-w>",
        -- The default is <leader>llf *in insert mode*, which makes every
        -- space wait out 'timeoutlen'.
        keymap_fim_trigger = "<M-\\>",
        -- Only one candidate is requested (n_cmpl = 1); nothing to cycle.
        keymap_fim_next = "",
        keymap_fim_prev = "",

        -- Instruct mode needs a chat model the server is not running, and its
        -- defaults claim normal-mode <Tab> and <Esc> globally.
        keymap_inst_trigger = "",
        keymap_inst_rerun = "",
        keymap_inst_continue = "",
        keymap_inst_accept = "",
        keymap_inst_cancel = "",
        keymap_debug_toggle = "",
      })

      -- The plugin's default hint colour is bright orange; make it read as
      -- ghost text in every colorscheme.
      local function dim_hint()
        vim.api.nvim_set_hl(0, "llama_hl_fim_hint", { link = "Comment" })
      end
      dim_hint()
      vim.api.nvim_create_autocmd("ColorScheme", { callback = dim_hint })
    end,
    config = function()
      local server = require("config.llamaserver")

      local function enable()
        vim.fn["llama#enable"]()
      end

      local function disable()
        -- llama#disable() throws unless llama#enable() has run at some point.
        if vim.fn.exists("#llama") == 1 then
          vim.fn["llama#disable"]()
        end
      end

      -- Re-read the NVIM_LLAMA_* variables, after setting NVIM_LLAMA_URL to the
      -- command's argument if it has one. On a new address or key, suggestions
      -- go off until the new server answers, and :LlamaServerStart/Stop act on
      -- the new address from then on.
      local function use(args)
        if args.args ~= "" then
          vim.env.NVIM_LLAMA_URL = args.args
        end
        if server.reload() then
          disable()
          vim.g.llama_config = vim.tbl_extend("force", vim.g.llama_config, server_settings())
        end
      end

      -- Whether accepting the hint would insert anything. llama.vim reports a
      -- hint as shown even for an empty or blank response, which it refuses
      -- to accept; claiming <Tab> for one would swallow the key. Its verdict
      -- is script-local, so read what it drew: the first line as virt_text
      -- (with the rest of the current line appended), more as virt_lines.
      local function hint_acceptable()
        if not vim.fn["llama#is_fim_hint_shown"]() then
          return false
        end
        local ns = vim.api.nvim_get_namespaces().vt_fim
        local first, rest, row, col
        for _, mark in ipairs(ns and vim.api.nvim_buf_get_extmarks(0, ns, 0, -1, { details = true }) or {}) do
          local details = mark[4]
          if details.virt_text then
            first, row, col = (details.virt_text[1] or {})[1] or "", mark[2], mark[3]
          elseif details.virt_lines then
            rest = vim.tbl_map(function(line)
              return (line[1] or {})[1] or ""
            end, details.virt_lines)
          end
        end
        if not first then
          return true -- drawn some other way (a newer llama.vim?): trust the flag
        end
        rest = rest or {}
        local after = (vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1] or ""):sub(col + 1)
        if #rest == 0 and first == after then
          return false -- an empty response: only the existing rest of the line
        end
        return table.concat(vim.list_extend({ first }, rest), "\n"):find("%S") ~= nil
      end

      -- LazyVim's blink.cmp <Tab> runs this after "accept the menu item" and
      -- before falling back to a literal tab.
      LazyVim.cmp.actions.ai_accept = function()
        if hint_acceptable() then
          LazyVim.create_undo()
          -- blink's mappings are <expr>, where the buffer cannot be changed.
          vim.schedule(function()
            vim.fn["llama#fim_accept"]("full")
          end)
          return true
        end
      end

      vim.api.nvim_create_user_command("LlamaConnect", function(args)
        use(args)
        server.connect(enable)
      end, {
        nargs = "?",
        desc = "Turn suggestions on if the llama.cpp server at NVIM_LLAMA_URL (or the URL given) answers",
      })
      vim.api.nvim_create_user_command("LlamaServerStart", function(args)
        use(args)
        server.start(enable)
      end, {
        nargs = "?",
        desc = "Launch a local llama.cpp server unless one answers already, then turn suggestions on",
      })
      vim.api.nvim_create_user_command("LlamaServerStop", function()
        disable()
        server.stop()
      end, { desc = "Turn suggestions off and stop the local llama.cpp server, freeing its memory" })

      -- Never from a headless run: scripts/install-* must not go looking for
      -- a server, let alone launch one.
      if #vim.api.nvim_list_uis() > 0 then
        server.startup(enable)
      end
    end,
  },
}
