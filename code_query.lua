-- MCP Tool: code_query
-- Run a custom Tree-sitter S-expression query against source code
-- Returns all captures with text, position, and capture name
-- Entry kind: function.lua

local json = require("json")
local treesitter = require("treesitter")
local parser = require("parser")

local function call(arguments)
    if not arguments.query or arguments.query == "" then
        return "Error: 'query' parameter is required (Tree-sitter S-expression pattern)"
    end

    local code, lang, err = parser.resolve_source(arguments)
    if err then return "Error: " .. err end

    local tree, root, parse_err = parser.parse(lang, code)
    if parse_err then return "Error: " .. parse_err end

    -- Compile query
    local query, query_err = treesitter.query(lang, arguments.query)
    if query_err then
        return "Error: Invalid query pattern: " .. tostring(query_err)
    end

    -- Set optional limits
    local limit = arguments.limit or 100
    if limit > 500 then limit = 500 end

    -- Execute
    local captures, cap_err = query:captures(root, code)
    if cap_err then
        return "Error: Query execution failed: " .. tostring(cap_err)
    end

    if not captures or #captures == 0 then
        return "No matches found for the given query."
    end

    -- Format output
    local lines = {}
    table.insert(lines, string.format(
        "# Query Results (%s) — %d captures", lang, math.min(#captures, limit)
    ))
    if #captures > limit then
        table.insert(lines, string.format(
            "Showing first %d of %d captures", limit, #captures
        ))
    end
    table.insert(lines, "")

    local count = 0
    for _, cap in ipairs(captures) do
        if count >= limit then break end
        count = count + 1

        local pos = parser.node_pos(cap.node)
        local text = cap.text or ""
        -- Trim long text
        local display = string.gsub(text, "\n", "\\n")
        if #display > 120 then
            display = string.sub(display, 1, 117) .. "..."
        end

        local range
        if pos.end_line ~= pos.start_line then
            range = string.format("L%d-%d", pos.start_line, pos.end_line)
        else
            range = string.format("L%d", pos.start_line)
        end

        table.insert(lines, string.format(
            "@%-20s %-10s %s", cap.name, range, display
        ))
    end

    return table.concat(lines, "\n")
end

return { call = call }
