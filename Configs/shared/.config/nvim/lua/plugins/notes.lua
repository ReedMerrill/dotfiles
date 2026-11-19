return {
	-- to do plugin with metadata, archiving, group check-offs
	{
		"bngarren/checkmate.nvim",
		ft = "markdown", -- Lazy loads for Markdown files matching patterns in 'files'
		opts = {
			files = { "*.md", "todo.md", "*.todo.md" },
			keys = {
				["<leader>tt"] = {
					rhs = "<cmd>Checkmate toggle<CR>",
					desc = "Toggle todo item",
					modes = { "n", "v" },
				},
				["<leader>tc"] = {
					rhs = "<cmd>Checkmate check<CR>",
					desc = "Set todo item as checked (done)",
					modes = { "n", "v" },
				},
				["<leader>tu"] = {
					rhs = "<cmd>Checkmate uncheck<CR>",
					desc = "Set todo item as unchecked (not done)",
					modes = { "n", "v" },
				},
				["<leader>tc="] = {
					rhs = "<cmd>Checkmate cycle_next<CR>",
					desc = "Cycle todo item(s) to the next state",
					modes = { "n", "v" },
				},
				["<leader>tn"] = {
					rhs = "<cmd>Checkmate create<CR>",
					desc = "Create todo item",
					modes = { "n", "v" },
				},
				["<leader>tr"] = {
					rhs = "<cmd>Checkmate remove_all_metadata<CR>",
					desc = "Remove all metadata from a todo item",
					modes = { "n", "v" },
				},
				["<leader>ta"] = {
					rhs = "<cmd>Checkmate archive<CR>",
					desc = "Archive checked/completed todo items (move to bottom section)",
					modes = { "n" },
				},
				["<leader>tv"] = {
					rhs = "<cmd>Checkmate metadata select_value<CR>",
					desc = "Update the value of a metadata tag under the cursor",
					modes = { "n" },
				},
				["<leader>tq"] = {
					rhs = function()
						local bufnr = vim.api.nvim_get_current_buf()
						local items = {}
						for lnum, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
							local col, date = line:find("@due%(([^)]*)%)")
							-- the buffer shows the checked marker (✔); [x] is a fallback for unconverted lines
							local checked = line:match("^%s*[-*+]%s+✔") or line:match("^%s*[-*+]%s+%[[xX]%]")
							if col and not checked then
								date = line:match("@due%(([^)]*)%)")
								table.insert(items, {
									bufnr = bufnr,
									lnum = lnum,
									col = col,
									text = vim.trim(line),
									due = date,
								})
							end
						end
						-- soonest first; YY-MM-DD sorts correctly as a string
						table.sort(items, function(a, b)
							return a.due < b.due
						end)
						vim.fn.setqflist({}, " ", { title = "Due todos", items = items })
						if #items > 0 then
							vim.cmd("copen")
						else
							vim.notify("No @due items in this buffer")
						end
					end,
					desc = "Due todos to quickfix (soonest first)",
					modes = { "n" },
				},
				["<leader>t]"] = {
					rhs = "<cmd>Checkmate metadata jump_next<CR>",
					desc = "Move cursor to next metadata tag",
					modes = { "n" },
				},
				["<leader>t["] = {
					rhs = "<cmd>Checkmate metadata jump_previous<CR>",
					desc = "Move cursor to previous metadata tag",
					modes = { "n" },
				},
			},
			default_list_marker = "-",
			enter_insert_after_new = false,
			todo_states = {
				-- we don't need to set the `markdown` field for `unchecked` and `checked` as these can't be overriden
				---@diagnostic disable-next-line: missing-fields
				unchecked = {
					marker = "□",
					order = 1,
				},
				---@diagnostic disable-next-line: missing-fields
				checked = {
					marker = "✔",
					order = 2,
				},
				in_progress = {
					marker = "◐",
					markdown = ".",
					type = "incomplete",
					order = 50,
				},
				cancelled = {
					marker = "✗",
					markdown = "c",
					type = "complete",
					order = 2,
				},
				on_hold = {
					marker = "⏸",
					markdown = "/",
					type = "inactive",
					order = 100,
				},
			},
			metadata = {
				started = {
					aliases = { "init" },
					style = { fg = "#9fd6d5" },
					get_value = function()
						return tostring(os.date("%y-%m-%d %H:%M"))
					end,
					key = "<leader>ts",
					sort_order = 20,
				},
				-- Example: A @done tag that also sets the todo item state when it is added and removed
				done = {
					aliases = { "completed", "finished" },
					style = { fg = "#96de7a" },
					get_value = function()
						return tostring(os.date("%y-%m-%d %H:%M"))
					end,
					key = "<leader>td",
					on_add = function(todo)
						require("checkmate").set_todo_state(todo, "checked")
					end,
					on_remove = function(todo)
						require("checkmate").set_todo_state(todo, "unchecked")
					end,
					sort_order = 10,
				},
				due = {
					style = function(context)
						local y, m, d = context.value:match("^(%d%d)-(%d%d)-(%d%d)")
						if not y then
							return { fg = "#ff79c6" }
						end
						local due_t = os.time({ year = 2000 + tonumber(y), month = tonumber(m), day = tonumber(d), hour = 23, min = 59 })
						if due_t < os.time() then
							return { fg = "#ff5555", bold = true } -- overdue
						end
						return { fg = "#ff79c6" }
					end,
					get_value = function()
						return tostring(os.date("%y-%m-%d", os.time() + 7 * 24 * 60 * 60))
					end,
					key = "<leader>tD",
					sort_order = 15,
					jump_to_on_insert = "value",
					select_on_insert = true,
				},
				priority = {
					style = function(context)
						local value = context.value:lower()
						if value == "high" then
							return { fg = "#ff5555", bold = true }
						elseif value == "medium" then
							return { fg = "#ffb86c" }
						elseif value == "low" then
							return { fg = "#8be9fd" }
						else -- fallback
							return { fg = "#8be9fd" }
						end
					end,
					get_value = function()
						return "medium" -- Default priority
					end,
					choices = function()
						return { "low", "medium", "high" }
					end,
					key = "<leader>Tp",
					sort_order = 10,
					jump_to_on_insert = "value",
					select_on_insert = true,
				},
			},
		},
		archive = {
			heading = {
				title = "Archive",
				level = 1, -- e.g. ##
			},
			parent_spacing = 0, -- no extra lines between archived todos
		},
	},
	-- obsidian
	{
		"obsidian-nvim/obsidian.nvim",

		lazy = true,
		ft = "markdown",
		dependencies = {
			"nvim-lua/plenary.nvim",
		},
		keys = {
			-- jumps straight to the note when there's a single backlink, otherwise opens a picker
			{ "<leader>o", "<cmd>Obsidian backlinks<cr>", ft = "markdown", desc = "Obsidian Backlinks (up one level)" },
		},
		opts = {
			ui = {
				enable = true,
				reference_text = { hl_group = "ObsidianRefText" },
				hl_groups = {
					ObsidianRefText = { fg = "#7daea3", underline = true },
				},
			},
			legacy_commands = false,
			-- no {{words}}: obsidian counts <!-- comments --> (plain vim.fn.wordcount()),
			-- so the word count lives in lualine instead (see plugins/init.lua)
			footer = {
				format = "{{backlinks}} backlinks  {{properties}} properties",
			},
			statusline = {
				format = "{{backlinks}} backlinks  {{properties}} properties",
			},
			workspaces = {
				{
					name = "work",
					path = "~/Can. Mun. Barometer Dropbox/Reed Merrill/3-resources/obsidian/CMB",
				},
				{
					name = "book-project",
					path = "/Users/reed/Dropbox (Personal)/obsidian-vaults/book-projects/the-experience",
				},
				{
					name = "notes",
					path = "/Users/reed/Dropbox (Personal)/obsidian-vaults/main",
				},
			},
			-- customize how note IDs are generated given an optional title.
			---@param title string|?
			---@return string
			note_id_func = function(title)
				if title ~= nil then
					-- Transform title into a valid file name.
					title = title:gsub(" ", "-"):gsub("[^A-Za-z0-9-_]", ""):lower()
				else
					-- If title is nil, return an error.
					error("No file name argument provided.")
				end
				return title
			end,
			-- completion is provided by the built-in obsidian-ls LSP server
			-- `gf` on links works natively via the includeexpr obsidian sets on note buffers
			completion = {
				create_new = true,
				min_chars = 2,
			},
			callbacks = {
				-- follow [[data.csv]] links into the file with csvview on, instead of
				-- offering to create a note called "data.csv"
				post_setup = function()
					require("misc.obsidian_csv").patch()
				end,
			},
		},
	},
}
