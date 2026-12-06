vim.api.nvim_create_user_command('ToggleStatusLine', function()
    vim.o.showmode = not vim.o.showmode
    vim.o.ruler = not vim.o.ruler
    vim.o.showcmd = not vim.o.showcmd
    vim.o.laststatus = vim.o.laststatus == 2 and 0 or 2
end, {})

vim.api.nvim_create_user_command('BufRemoveTrailingSpaces', function()
    vim.cmd([[:%s/\s\+$//e]])
end, {})

vim.api.nvim_create_user_command('BufSetUnixFileFormat', function()
    vim.cmd([[:set fileformat=unix]])
end, {})

vim.api.nvim_create_user_command('BufCopyPath', function()
    local path = vim.fs.relpath(vim.fn.getcwd(), vim.fn.expand('%:p'))
    vim.fn.setreg('+', path)
    vim.notify('copied to clipboard ' .. path)
end, {})

vim.api.nvim_create_user_command('BufCopyPathFull', function()
    local path = vim.fn.expand('%:p')
    vim.fn.setreg('+', path)
    vim.notify('copied to clipboard ' .. path)
end, {})

vim.api.nvim_create_user_command('HopcsharpInitDatabase', function()
    require('hopcsharp').__init_database()
    vim.wait(600000, function()
        return vim.g.hopcsharp_processing == false
    end)
end, {})

vim.api.nvim_create_user_command('HopcsharpIncrementalInitDatabase', function()
    require('hopcsharp').init_database(true)
    vim.wait(600000, function()
        return vim.g.hopcsharp_processing == false
    end)
end, {})

vim.api.nvim_create_user_command('HopcsharpInitDatabaseAsync', function()
    require('hopcsharp').init_database()
end, {})

vim.api.nvim_create_user_command('HopcsharpIncrementalInitDatabaseAsync', function()
    require('hopcsharp').init_database(true)
end, {})

vim.api.nvim_create_user_command('HopcsharpDropDebugLog', function()
    local debug = require('hopcsharp.debug')
    local db = debug.__get_db()

    db:eval([[ delete from logs where project = :project ]], { project = vim.fn.getcwd() })
end, {})

vim.api.nvim_create_user_command('HopcsharpShowDebugLog', function()
    local buf_name = 'hopcsharp://debug'
    local buffers = vim.api.nvim_list_bufs()

    -- check if debug log is already open in any buffer
    for _, buf in ipairs(buffers) do
        if vim.api.nvim_buf_is_loaded(buf) and vim.api.nvim_buf_get_name(buf) == buf_name then
            -- if the buffer is already open - kill it
            vim.api.nvim_buf_delete(buf, { force = true })
        end
    end

    local debug = require('hopcsharp.debug')
    local db = debug.__get_db()

    local messages =
        db:eval([[ select l.date, l.message from logs l where project = :project ]], { project = vim.fn.getcwd() })

    if type(messages) ~= 'table' then
        return
    end

    local buffer_lines = {}
    for _, message in ipairs(messages) do
        table.insert(buffer_lines, string.format('[%s] %s', message.date, message.message:gsub('[\n\r]', '')))
    end

    local buf = vim.api.nvim_create_buf(true, true)

    vim.api.nvim_buf_set_name(buf, buf_name)
    vim.api.nvim_buf_set_lines(buf, 0, -1, true, buffer_lines)
    vim.api.nvim_set_option_value('modifiable', false, { buf = buf })
    vim.api.nvim_set_current_buf(buf)
end, {})

vim.api.nvim_create_user_command('VimPackUpdate', function()
    vim.pack.update()
end, {})

vim.api.nvim_create_user_command('VimPackExplore', function()
    vim.pack.update(nil, { offline = true })
end, {})

vim.api.nvim_create_user_command('TreetagsInit', function()
    local is_headless = #vim.api.nvim_list_uis() == 0

    if is_headless then
        vim.g.treetags_debug_level = vim.log.levels.DEBUG
    end

    require('treetags').init_database({ incremental = true, extensions = { 'cs', 'js', 'ps1', 'lua' } })

    if is_headless then
        vim.wait(600000, function()
            return vim.g.treetags_processing == false
        end)
    end
end, {})

vim.api.nvim_create_user_command('TreetagsDrop', function()
    require('treetags.database').__drop_db()
end, {})

vim.api.nvim_create_user_command('TabJump', function()
    -- TODO refactor
    local tabs = {}
    for i = 1, vim.fn.tabpagenr('$') do
        local buflist = vim.fn.tabpagebuflist(i)
        local winnr = vim.fn.tabpagewinnr(i)
        local bufname = vim.fn.bufname(buflist[winnr])
        local name = bufname ~= '' and vim.fn.fnamemodify(bufname, ':t') or '[No Name]'
        table.insert(tabs, { index = i, label = i .. ': ' .. name })
    end
    vim.ui.select(tabs, {
        prompt = 'Jump to tab:',
        format_item = function(item)
            return item.label
        end,
    }, function(choice)
        if choice then
            vim.cmd(choice.index .. 'tabnext')
        end
    end)
end, {})
