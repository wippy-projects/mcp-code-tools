-- MCP Tool: code_diagnostics
-- Detect syntax errors in source code using Tree-sitter
-- Walks the tree to find ERROR and MISSING nodes with positions
-- Entry kind: function.lua

local json = require("json")
local treesitter = require("treesitter")
local parser = require("parser")

--- Recursively find all error/missing nodes
local function collect_errors(node, code, errors, max_errors)
    if #errors >= max_errors then return end

    if node:is_error() then
        local pos = parser.node_pos(node)
        local text = node:text()
        if #text > 80 then text = string.sub(text, 1, 77) .. "..." end
        text = string.gsub(text, "\n", "\\n")

        table.insert(errors, {
            kind     = "error",
            line     = pos.start_line,
            col      = pos.start_col,
            end_line = pos.end_line,
            end_col  = pos.end_col,
            text     = text,
            context  = node:parent() and node:parent():kind() or nil,
        })
    elseif node:is_missing() then
        local pos = parser.node_pos(node)
        table.insert(errors, {
            kind     = "missing",
            line     = pos.start_line,
            col      = pos.start_col,
            expected = node:kind(),
            context  = node:parent() and node:parent():kind() or nil,
        })
    end

    -- Recurse into children
    local count = node:child_count()
    for i = 0, count - 1 do
        if #errors >= max_errors then return end
        local child = node:child(i)
        if child and child:has_error() then
            collect_errors(child, code, errors, max_errors)
        end
    end
end

local function call(arguments)
    local code, lang, err = parser.resolve_source(arguments)
    if err then return "Error: " .. err end

    local tree, root, parse_err = parser.parse(lang, code)
    if parse_err then return "Error: " .. parse_err end

    if not parser.has_errors(root) then
        local total_lines = 1
        for _ in string.gmatch(code, "\n") do
            total_lines = total_lines + 1
        end
        return string.format(
            "✓ No syntax errors found (%s, %d lines)", lang, total_lines
        )
    end

    -- Collect errors
    local max_errors = arguments.limit or 50
    if max_errors > 200 then max_errors = 200 end

    local errors = {}
    collect_errors(root, code, errors, max_errors)

    -- Format output
    local lines = {}
    table.insert(lines, string.format(
        "# Syntax Diagnostics (%s) — %d issues", lang, #errors
    ))
    table.insert(lines, "")

    for i, e in ipairs(errors) do
        if e.kind == "error" then
            local range = string.format("L%d:%d", e.line, e.col)
            if e.end_line ~= e.line then
                range = string.format("L%d:%d - L%d:%d",
                    e.line, e.col, e.end_line, e.end_col)
            end
            table.insert(lines, string.format(
                "%d. ERROR at %s", i, range
            ))
            if e.text and e.text ~= "" then
                table.insert(lines, "   Text: " .. e.text)
            end
            if e.context then
                table.insert(lines, "   In: " .. e.context)
            end
        elseif e.kind == "missing" then
            table.insert(lines, string.format(
                "%d. MISSING '%s' at L%d:%d", i, e.expected, e.line, e.col
            ))
            if e.context then
                table.insert(lines, "   In: " .. e.context)
            end
        end
        table.insert(lines, "")
    end

    return table.concat(lines, "\n")
end

return { call = call }
