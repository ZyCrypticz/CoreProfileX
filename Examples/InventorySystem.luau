--[[
     Inventory System

    handles:
    • items
    • adding / removing
    • validation
    • syncing with client
    if something breaks... it was working before i touched it 👍
]]

--// Services (the usual)
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Dependencies
local ProfileService = require(ReplicatedStorage.ProfileService)

--// Item registry (THE source of truth, don't mess this up)
type ItemDefinition = {
    DisplayName : string,
    MaxStack    : number,
    Rarity      : string,
}

-- yes it's hardcoded... yes i might regret this later
local ITEM_REGISTRY: { [string]: ItemDefinition } = {
    ["Sword"]        = { DisplayName = "Iron Sword",      MaxStack = 1,  Rarity = "Common"    },
    ["Shield"]       = { DisplayName = "Wooden Shield",   MaxStack = 1,  Rarity = "Common"    },
    ["HealthPotion"] = { DisplayName = "Health Potion",   MaxStack = 20, Rarity = "Common"    },
    ["FireStaff"]    = { DisplayName = "Staff of Flames", MaxStack = 1,  Rarity = "Rare"      },
    ["DragonArmour"] = { DisplayName = "Dragon Armour",   MaxStack = 1,  Rarity = "Legendary" },
}

-- checks if item exists (aka prevents chaos)
local function isValidItem(itemId: string): boolean
    return ITEM_REGISTRY[itemId] ~= nil
end

-- counts how many copies exist (because players will try something 💀)
local function countInInventory(inventory: { string }, itemId: string): number
    local n = 0

    for _, id in inventory do
        if id == itemId then
            n += 1
        end
    end

    return n
end

--// Inventory API (main logic lives here)
local InventorySystem = {}

-- adds item (legally... hopefully)
function InventorySystem.AddItem(player: Player, itemId: string): (boolean, string)

    -- bro tried to spawn something that doesn't exist
    if not isValidItem(itemId) then
        return false, "Unknown item: " .. itemId
    end

    local profile = ProfileService:WaitForProfile(player, 5)

    if not profile then
        return false, "Profile not available (rip)"
    end

    local inventory = profile:Get("Inventory") :: { string }
    local def       = ITEM_REGISTRY[itemId]

    -- no infinite stacking today
    if countInInventory(inventory, itemId) >= def.MaxStack then
        return false, string.format(
            "'%s' is at max stack (%d)",
            def.DisplayName,
            def.MaxStack
        )
    end

    profile:Append("Inventory", itemId)
    return true, "OK"
end

-- removes item (if it exists... hopefully)
function InventorySystem.RemoveItem(player: Player, itemId: string): (boolean, string)
    local profile = ProfileService:GetProfile(player)

    if not profile then
        return false, "No profile (player dipped?)"
    end

    local removed = profile:Remove("Inventory", itemId)

    if removed then
        return true, "OK"
    else
        return false, string.format("'%s' not found", itemId)
    end
end

-- returns a safe copy (so we don't accidentally break everything)
function InventorySystem.GetInventory(player: Player): { string }?
    local profile = ProfileService:GetProfile(player)

    if not profile then
        return nil
    end

    -- clone = safe zone
    local snapshot = profile:Clone()

    return snapshot.Inventory :: { string }
end

-- checks if player owns item
function InventorySystem.HasItem(player: Player, itemId: string): boolean
    local profile = ProfileService:GetProfile(player)

    if not profile then
        return false
    end

    local inv = profile:Get("Inventory") :: { string }

    return table.find(inv, itemId) ~= nil
end

-- gives starter kit (free loot 😌)
function InventorySystem.GrantStarterKit(player: Player)
    local profile = ProfileService:WaitForProfile(player, 5)

    if not profile then
        return
    end

    -- don't give twice (we're nice but not THAT nice)
    if profile:Get("StarterKitGranted") then
        return
    end

    profile:SetMultiple({
        Inventory         = { "Sword", "Shield", "HealthPotion", "HealthPotion" },
        StarterKitGranted = true,
    })

    print("[InventorySystem]", player.Name, "got starter kit")
end

--// Remotes (yeah same pattern every time)
local function getOrCreate(parent: Instance, class: string, name: string): Instance
    local obj = parent:FindFirstChild(name)

    if not obj then
        obj = Instance.new(class)
        obj.Name   = name
        obj.Parent = parent
    end

    return obj -- works so we keep it
end

local remotes       = getOrCreate(ReplicatedStorage, "Folder", "Remotes")
local GetInventory  = getOrCreate(remotes, "RemoteFunction", "GetInventory")  :: RemoteFunction
local AddItemRemote = getOrCreate(remotes, "RemoteEvent",    "AddItem")       :: RemoteEvent
local InventorySync = getOrCreate(remotes, "RemoteEvent",    "InventorySync") :: RemoteEvent

-- client asking for inventory
GetInventory.OnServerInvoke = function(player: Player): { string }
    return InventorySystem.GetInventory(player) or {}
end

-- client trying to add item (very suspicious 👀)
AddItemRemote.OnServerEvent:Connect(function(player: Player, itemId: any)

    -- NEVER trust client. like ever.
    if type(itemId) ~= "string" then
        return
    end

    local ok, reason = InventorySystem.AddItem(player, itemId)

    if not ok then
        warn("[InventorySystem]", player.Name, "tried:", itemId, reason)
    end
end)

--// Player setup (things happen here)
local function onProfileLoaded(player: Player, profile: any)

    -- keep client updated (or UI will cry)
    profile:Listen("Inventory", function(newInventory: any)
        InventorySync:FireClient(player, newInventory)
    end)

    -- initial sync (important)
    InventorySync:FireClient(player, profile:Get("Inventory"))

    -- give starter kit
    InventorySystem.GrantStarterKit(player)
end

ProfileService.ProfileLoaded:Connect(onProfileLoaded)

-- studio reload fix (because roblox moment)
for _, player in Players:GetPlayers() do
    local profile = ProfileService:GetProfile(player)

    if profile then
        task.spawn(onProfileLoaded, player, profile)
    end
end

return InventorySystem

-- future me: if you're reading this... yeah idk either.