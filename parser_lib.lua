-- Shared library for Tree-sitter code analysis tools
-- Handles language detection, parsing, and common utilities
-- Entry kind: library.lua

local fs = require("fs")
local registry = require("registry")
local treesitter = require("treesitter")
local json = require("json")

---------------------------------------------------------------------------
-- Language detection from file extension
---------------------------------------------------------------------------

local ext_to_lang = {
    go    = "go",
    js    = "javascript",
    mjs   = "javascript",
    cjs   = "javascript",
    ts    = "typescript",
    mts   = "typescript",
    tsx   = "tsx",
    py    = "python",
    lua   = "lua",
    php   = "php",
    cs    = "csharp",
    htm   = "html",
    html  = "html",
    md    = "markdown",
    sql   = "sql",
}

--- Detect language from file path extension
-- @param path string  File path
-- @return string|nil  Language name or nil
local function detect_language(path)
    local ext = string.match(path, "%.([^%.]+)$")
    if not ext then return nil end
    return ext_to_lang[string.lower(ext)]
end

---------------------------------------------------------------------------
-- Project resolution (mirrors fs-tools pattern)
---------------------------------------------------------------------------

local function discover_projects()
    local entries, err = registry.find({kind = "fs.directory"})
    if err then return nil, err end

    local projects = {}
    for _, entry in ipairs(entries) do
        local meta = entry.meta
        if meta and meta["mcp.project"] == true then
            local name = meta["mcp.project.name"] or entry.id
            projects[name] = {
                entry_id = entry.id,
                name = name,
                is_default = meta["mcp.project.default"] == true,
            }
        end
    end
    return projects, nil
end

local function resolve_project(project_name)
    local projects, err = discover_projects()
    if err then return nil, err end

    local target
    if project_name and project_name ~= "" then
        target = projects[project_name]
        if not target then
            local names = {}
            for name, _ in pairs(projects) do
                table.insert(names, name)
            end
            table.sort(names)
            return nil, "Unknown project: " .. project_name
                .. ". Available: " .. table.concat(names, ", ")
        end
    else
        for _, p in pairs(projects) do
            if p.is_default then target = p; break end
        end
        if not target then
            for _, p in pairs(projects) do target = p; break end
        end
        if not target then return nil, "No projects configured" end
    end

    local vol, fs_err = fs.get(target.entry_id)
    if fs_err then
        return nil, "Failed to access project: " .. tostring(fs_err)
    end
    return vol, nil
end

---------------------------------------------------------------------------
-- Source resolution: code+language OR path+project
---------------------------------------------------------------------------

--- Resolve source code from arguments.
-- Accepts either {code, language} or {path, project} (reads file, detects lang)
-- @param args table  Tool arguments
-- @return string code, string language, error
local function resolve_source(args)
    -- Direct code input
    if args.code and args.code ~= "" then
        if not args.language or args.language == "" then
            return nil, nil, "language is required when providing code directly"
        end
        return args.code, args.language, nil
    end

    -- File-based input
    if args.path and args.path ~= "" then
        local vol, err = resolve_project(args.project)
        if err then return nil, nil, err end

        local content, read_err = vol:readfile(args.path)
        if read_err then
            return nil, nil, "Failed to read file: " .. tostring(read_err)
        end

        local lang = args.language
        if not lang or lang == "" then
            lang = detect_language(args.path)
            if not lang then
                return nil, nil, "Cannot detect language for '"
                    .. args.path .. "'. Provide 'language' explicitly."
            end
        end

        return content, lang, nil
    end

    return nil, nil, "Provide either 'code'+'language' or 'path' (with optional 'project')"
end

---------------------------------------------------------------------------
-- Parse helper
---------------------------------------------------------------------------

--- Parse source code into a tree
-- @param language string  Language name
-- @param code string  Source code
-- @return tree, root_node, error
local function parse(language, code)
    local tree, err = treesitter.parse(language, code)
    if err then
        return nil, nil, "Parse failed: " .. tostring(err)
    end
    return tree, tree:root_node(), nil
end

---------------------------------------------------------------------------
-- Node helpers
---------------------------------------------------------------------------

--- Get position info as a table (1-based for human readability)
local function node_pos(node)
    local sp = node:start_point()
    local ep = node:end_point()
    return {
        start_line = sp.row + 1,
        start_col  = sp.column + 1,
        end_line   = ep.row + 1,
        end_col    = ep.column + 1,
    }
end

--- Check if node has errors
local function has_errors(node)
    return node:has_error()
end

---------------------------------------------------------------------------
-- Supported languages
---------------------------------------------------------------------------

local function supported_languages()
    return treesitter.supported_languages()
end

return {
    detect_language     = detect_language,
    resolve_source      = resolve_source,
    resolve_project     = resolve_project,
    parse               = parse,
    node_pos            = node_pos,
    has_errors          = has_errors,
    supported_languages = supported_languages,
    ext_to_lang         = ext_to_lang,
}
