-- Grid management
-- Ported from Grid.java

local Tile = require("tile")

local Grid = {}
Grid.__index = Grid

function Grid.new(sizeX, sizeY)
    local self = setmetatable({}, Grid)
    self.sizeX = sizeX or 4
    self.sizeY = sizeY or 4
    self.cells = {}
    self:clear()
    return self
end

function Grid:clear()
    self.cells = {}
    for x = 1, self.sizeX do
        self.cells[x] = {}
        for y = 1, self.sizeY do
            self.cells[x][y] = nil
        end
    end
end

function Grid:getAvailableCells()
    local available = {}
    for x = 1, self.sizeX do
        for y = 1, self.sizeY do
            if self.cells[x][y] == nil then
                table.insert(available, {x = x, y = y})
            end
        end
    end
    return available
end

function Grid:randomAvailableCell(rng)
    local cells = self:getAvailableCells()
    if #cells > 0 then
        if rng and rng.random then
            return cells[rng:random(#cells)]
        else
            return cells[love.math.random(#cells)]
        end
    end
    return nil
end

function Grid:cellsAvailable()
    for x = 1, self.sizeX do
        for y = 1, self.sizeY do
            if self.cells[x][y] == nil then
                return true
            end
        end
    end
    return false
end

function Grid:hasAnyTile()
    for x = 1, self.sizeX do
        for y = 1, self.sizeY do
            if self.cells[x][y] ~= nil then
                return true
            end
        end
    end
    return false
end

function Grid:cellAvailable(x, y)
    return self:withinBounds(x, y) and self.cells[x][y] == nil
end

function Grid:cellOccupied(x, y)
    return self:withinBounds(x, y) and self.cells[x][y] ~= nil
end

function Grid:cellContent(x, y)
    if self:withinBounds(x, y) then
        return self.cells[x][y]
    end
    return nil
end

function Grid:withinBounds(x, y)
    return x >= 1 and x <= self.sizeX and y >= 1 and y <= self.sizeY
end

function Grid:insertTile(tile)
    self.cells[tile.x][tile.y] = tile
end

function Grid:removeTile(tile)
    self.cells[tile.x][tile.y] = nil
end

-- Save compact value-only state for undo snapshots
function Grid:saveUndoState()
    local parts = {}
    local idx = 0
    for x = 1, self.sizeX do
        local col = self.cells[x]
        for y = 1, self.sizeY do
            idx = idx + 1
            local tile = col[y]
            if not tile then
                parts[idx] = "0"
            elseif tile.value == "goose" then
                parts[idx] = "g"
            else
                parts[idx] = tostring(tile.value)
            end
        end
    end
    return table.concat(parts, ",")
end

function Grid:compactState(state_tbl)
    if type(state_tbl) ~= "table" then return state_tbl end
    local parts = {}
    local idx = 0
    for x = 1, self.sizeX do
        local col = state_tbl[x]
        for y = 1, self.sizeY do
            idx = idx + 1
            local st = col and col[y]
            if not st then
                parts[idx] = "0"
            elseif st.value == "goose" then
                parts[idx] = "g"
            else
                parts[idx] = tostring(st.value)
            end
        end
    end
    return table.concat(parts, ",")
end

-- Save current state for undo
function Grid:saveState()
    local state = {}
    for x = 1, self.sizeX do
        state[x] = {}
        for y = 1, self.sizeY do
            local tile = self.cells[x][y]
            if tile then
                local saved_tile = {
                    value = tile.value,
                    isNew = tile.isNew,
                    isMerged = tile.isMerged,
                    previousPosition = tile.previousPosition and {x = tile.previousPosition.x, y = tile.previousPosition.y} or nil,
                    undoSourcePosition = tile.undoSourcePosition and {x = tile.undoSourcePosition.x, y = tile.undoSourcePosition.y} or nil
                }
                if tile.mergedFrom and tile.mergedFrom[1] and tile.mergedFrom[2] then
                    local p1 = tile.mergedFrom[1].previousPosition or (tile.mergedFrom[1].x and tile.mergedFrom[1].y and {x = tile.mergedFrom[1].x, y = tile.mergedFrom[1].y})
                    local p2 = tile.mergedFrom[2].previousPosition or (tile.mergedFrom[2].x and tile.mergedFrom[2].y and {x = tile.mergedFrom[2].x, y = tile.mergedFrom[2].y})
                    saved_tile.mergedFrom = {
                        { previousPosition = p1 and {x = p1.x, y = p1.y} or nil },
                        { previousPosition = p2 and {x = p2.x, y = p2.y} or nil }
                    }
                end
                state[x][y] = saved_tile
            else
                state[x][y] = nil
            end
        end
    end
    return state
end

-- Restore from saved state
function Grid:restoreState(state)
    for x = 1, self.sizeX do
        for y = 1, self.sizeY do
            self.cells[x][y] = nil
        end
    end

    if type(state) == "string" then
        local x, y = 1, 1
        for tok in state:gmatch("[^,]+") do
            if tok == "0" then
                self.cells[x][y] = nil
            elseif tok == "g" then
                self.cells[x][y] = Tile.new(x, y, "goose")
            else
                local v = tonumber(tok)
                self.cells[x][y] = (v and v > 0) and Tile.new(x, y, v) or nil
            end
            y = y + 1
            if y > self.sizeY then
                y = 1
                x = x + 1
                if x > self.sizeX then break end
            end
        end
        return
    end

    if type(state) ~= "table" then
        return
    end

    for x = 1, self.sizeX do
        local col = type(state[x]) == "table" and state[x] or nil
        for y = 1, self.sizeY do
            local s_tile = col and col[y] or nil
            if type(s_tile) == "table" and s_tile.value ~= nil then
                local tile = Tile.new(x, y, s_tile.value)
                tile.isNew = s_tile.isNew or false
                tile.isMerged = s_tile.isMerged or false
                tile.previousPosition = type(s_tile.previousPosition) == "table" and {x = s_tile.previousPosition.x, y = s_tile.previousPosition.y} or nil
                tile.undoSourcePosition = type(s_tile.undoSourcePosition) == "table" and {x = s_tile.undoSourcePosition.x, y = s_tile.undoSourcePosition.y} or nil
                if type(s_tile.mergedFrom) == "table" and type(s_tile.mergedFrom[1]) == "table" and type(s_tile.mergedFrom[2]) == "table" then
                    local p1 = type(s_tile.mergedFrom[1].previousPosition) == "table" and s_tile.mergedFrom[1].previousPosition or nil
                    local p2 = type(s_tile.mergedFrom[2].previousPosition) == "table" and s_tile.mergedFrom[2].previousPosition or nil
                    tile.mergedFrom = {
                        { previousPosition = p1 and {x = p1.x, y = p1.y} or nil },
                        { previousPosition = p2 and {x = p2.x, y = p2.y} or nil }
                    }
                end
                self.cells[x][y] = tile
            else
                self.cells[x][y] = nil
            end
        end
    end
end

-- Iterate over all tiles for rendering
function Grid:eachCell(callback)
    for x = 1, self.sizeX do
        for y = 1, self.sizeY do
            callback(x, y, self.cells[x][y])
        end
    end
end

return Grid
