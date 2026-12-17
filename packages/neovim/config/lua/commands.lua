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

vim.api.nvim_create_user_command('VimPackUpdate', function()
    vim.pack.update()
end, {})

vim.api.nvim_create_user_command('VimPackExplore', function()
    vim.pack.update(nil, { offline = true })
end, {})

vim.api.nvim_create_user_command('TreetagsDrop', function()
    require('treetags.database').__drop_db()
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
