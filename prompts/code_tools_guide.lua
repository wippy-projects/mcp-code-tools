-- MCP Prompt: code_tools_guide (dynamic)
-- Teaches LLM clients how to use Tree-sitter code analysis tools effectively.

local function get(arguments)
    local focus = arguments.focus or "all"

    local sections = {}

    -- Always include context
    table.insert(sections, [[You have access to Tree-sitter-powered code analysis tools through MCP. These tools parse source code into concrete syntax trees and let you extract structure, find patterns, and detect errors across 11 programming languages.

## Key Concepts

- **Tree-sitter**: An incremental parsing framework that produces concrete syntax trees. It's error-tolerant — it can parse broken code and still return a partial tree.
- **Syntax tree**: A hierarchical representation of source code. Every token (keyword, identifier, operator) is a node. Nodes have a `kind` (e.g., `function_declaration`), position (line/column), and child nodes.
- **S-expression queries**: Tree-sitter's pattern language for matching nodes. Like CSS selectors but for code structure. Example: `(function_declaration name: (identifier) @name)` captures all function names.
- **Captures**: When a query matches, the parts marked with `@name` are "captured" — you get their text, position, and node reference.
- **Named vs anonymous nodes**: Named nodes represent significant grammar elements (`function_declaration`, `identifier`). Anonymous nodes are punctuation/keywords (`{`, `return`, `,`).

## Input Modes

All analysis tools accept code in two ways:

**Direct code** — for quick analysis of snippets:
```json
{"code": "func hello() { return 42 }", "language": "go"}
```

**From project file** — language auto-detected from extension:
```json
{"path": "src/handlers/user.go", "project": "my-app"}
```

When using `path`, language is inferred from the file extension (`.go` → Go, `.py` → Python, `.lua` → Lua, etc.). Override with explicit `language` if needed.]])

    if focus == "all" or focus == "tools" then
        table.insert(sections, [[## Available Tools

### Discovery
| Tool | Purpose |
|------|---------|
| `code_languages` | List all supported languages, file extensions, and whether they have query patterns for symbol extraction |

### Analysis (read-only, all languages)
| Tool | Purpose |
|------|---------|
| `code_parse` | Parse code into a syntax tree (AST). Control depth (0-20) to zoom in or get overview. Works with any supported language, even broken code. |
| `code_diagnostics` | Find syntax errors: ERROR nodes (unexpected tokens) and MISSING nodes (tokens the parser expected but didn't find). Reports positions and context. |

### Symbol Extraction (languages with query patterns)
| Tool | Purpose |
|------|---------|
| `code_outline` | Structural overview organized by category: Functions, Types, Imports, Variables. Best for "what's in this file?" |
| `code_symbols` | Flat list of all symbols with line numbers. Supports filtering by `kind` (function/type/import/variable) and `filter` (name pattern). Best for searching. |

### Advanced
| Tool | Purpose |
|------|---------|
| `code_query` | Run custom Tree-sitter S-expression queries. Maximum flexibility — find any pattern the grammar can express. Returns captures with text and positions. |

### Language Support Matrix

| Feature | Go | Python | JS/TS | Lua | PHP | C# | HTML | Markdown | SQL |
|---------|----|----|-------|-----|-----|----|----|----------|-----|
| `code_parse` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `code_diagnostics` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| `code_outline` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | | | |
| `code_symbols` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | | | |
| `code_query` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |]])
    end

    if focus == "all" or focus == "patterns" then
        table.insert(sections, [=[## Common Workflows

### "What's in this file?" — Quick structural overview
```
code_outline(path="src/server.go")
```
Returns organized sections: Functions (with line numbers), Types, Imports, Variables.

### "Find all functions in this file"
```
code_symbols(path="src/handlers/api.py", kind="function")
```
Returns a flat list filtered to functions only.

### "Find functions matching a pattern"
```
code_symbols(path="src/app.lua", kind="function", filter="handle")
```
Returns only functions whose name contains "handle".

### "Is this code syntactically valid?"
```
code_diagnostics(code="func main() { x := ", language="go")
```
Returns error positions with context. Useful before writing code to files.

### "Show me the structure of this code"
```
code_parse(path="src/config.ts", depth=2)
```
Returns indented tree: node kinds, positions, leaf text. Increase depth for more detail.

### "Find all error handling blocks in Go"
```
code_query(
    path="src/server.go",
    query="(if_statement condition: (binary_expression left: (identifier) @err (#match? @err \"err\") operator: \"!=\") @error_check)"
)
```

### "Find all require() calls in Lua"
```
code_query(
    code="local json = require('json')\nlocal sql = require('sql')",
    language="lua",
    query="(function_call name: (identifier) @fn arguments: (arguments (string) @mod) (#match? @fn \"require\"))"
)
```

### "Find all class definitions in Python"
```
code_query(
    path="src/models.py",
    query="(class_definition name: (identifier) @class_name body: (block) @body)"
)
```

### Analyze a code snippet inline
```
code_outline(
    code="export const fetchUser = async (id) => { ... }\nexport function deleteUser(id) { ... }",
    language="javascript"
)
```

### Validate code before writing to file
1. Write the code with `file_write`
2. `code_diagnostics(path="src/new_handler.lua")` — check for syntax errors
3. `code_outline(path="src/new_handler.lua")` — verify structure looks right]=])
    end

    if focus == "all" or focus == "queries" then
        table.insert(sections, [=[## Tree-sitter Query Syntax Reference

S-expression queries match patterns in the syntax tree. Here's a practical reference:

### Basic patterns
```
; Match any node of a type
(function_declaration)

; Match with a field name
(function_declaration name: (identifier))

; Capture a node with @name
(function_declaration name: (identifier) @func_name)
```

### Fields
Fields are named child slots defined by the grammar:
```
; Go function with name and parameters
(function_declaration
    name: (identifier) @name
    parameters: (parameter_list) @params
    body: (block) @body
)
```

### Alternation
```
; Match either function or method
[
    (function_declaration name: (identifier) @name)
    (method_declaration name: (field_identifier) @name)
]
```

### Predicates
```
; Match identifiers starting with "handle"
((identifier) @name
    (#match? @name "^handle"))

; Match exact string
((identifier) @name
    (#eq? @name "main"))
```

### Wildcards
```
(_)               ; any single named node
```

### Tips for writing queries
1. Start with `code_parse(depth=3)` to see the actual node kinds in your code
2. Use exact node kind names from the tree — they vary by language
3. Field names (like `name:`, `body:`, `parameters:`) are grammar-specific
4. `@name` captures are what you get back — name them meaningfully
5. Use `#match?` for regex filtering on captured text
6. Queries that don't match simply return empty results (no error)

### Common node kinds by language

**Go**: `function_declaration`, `method_declaration`, `type_declaration`, `type_spec`, `var_declaration`, `const_declaration`, `import_spec`, `if_statement`, `for_statement`, `call_expression`

**Python**: `function_definition`, `class_definition`, `import_statement`, `import_from_statement`, `assignment`, `if_statement`, `for_statement`, `call`

**JavaScript/TypeScript**: `function_declaration`, `arrow_function`, `class_declaration`, `import_statement`, `variable_declarator`, `method_definition`, `call_expression`

**Lua**: `function_declaration`, `function_definition`, `assignment_statement`, `variable_declaration`, `function_call`, `if_statement`, `for_statement`]=])
    end

    if focus == "all" or focus == "rules" then
        table.insert(sections, [[## Important Rules

### Input resolution
- Provide EITHER `code`+`language` OR `path` (with optional `project`) — never mix both
- When using `path`, language is auto-detected from file extension
- If auto-detection fails (unusual extension), pass `language` explicitly
- The `project` parameter uses the same multi-project system as `fs_tools` — omit it for the default project

### Language names
- Use canonical names: `go`, `python`, `javascript`, `typescript`, `tsx`, `lua`, `php`, `csharp`, `html`, `markdown`, `sql`
- Common aliases work too: `js`, `ts`, `py`, `cs`, `md`

### code_parse
- Default depth is 3 — usually enough for an overview
- Use depth 0 to see only the root node
- Use depth 5-10 for detailed inspection of specific constructs
- Maximum depth is 20 — large files at high depth produce very long output

### code_outline and code_symbols
- Only work with languages that have query patterns: Go, Python, JS/TS, Lua, PHP, C#
- For other languages (HTML, Markdown, SQL), use `code_parse` instead
- `code_symbols` with `kind="function"` is more efficient than `code_outline` when you only need functions

### code_query
- Works with ALL languages (queries run against the raw syntax tree)
- If your query has no matches, check node kind names with `code_parse(depth=2)` first
- Invalid query syntax returns a clear error message
- Default capture limit is 100, max is 500 — set `limit` for large files

### code_diagnostics
- "No errors" means Tree-sitter parsed successfully — it does NOT guarantee semantic correctness
- Tree-sitter is error-tolerant: even broken code produces a partial tree with ERROR nodes
- MISSING nodes mean the parser expected a token (like a closing brace) that wasn't there
- ERROR nodes mean the parser encountered unexpected tokens

### Performance
- Parsing is fast (~milliseconds for typical files)
- Very large files (10K+ lines) with deep tree traversal may be slow — limit depth
- `code_symbols` with `filter` is more efficient than getting all symbols and filtering yourself]])
    end

    local full_content = table.concat(sections, "\n\n")

    return {
        messages = {
            {
                role = "user",
                content = {
                    type = "text",
                    text = full_content,
                },
            },
        },
    }
end

return { get = get }
