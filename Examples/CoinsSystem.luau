
--[[
    Coins System (Server)

    Handles:
    • Coin storage via ProfileService
    • Client ↔ Server communication
    • Real-time updates (leaderstats + UI)

    if something breaks... it was probably me 👍
]]

--// Services (the usual suspects)
local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Dependencies
local ProfileService = require(ReplicatedStorage.ProfileService)

--// helper function
-- creates instance if it doesn't exist (because roblox likes chaos)
local function getOrCreate(parent: Instance, class: string, name: string): Instance
    local obj = parent:FindFirstChild(name)

    if not obj then
        obj = Instance.new(class)
        obj.Name = name
        obj.Parent = parent
    end

    return obj -- works. don't question it.
end

--// Remotes setup (yeah everything goes here for now)
local remotes = getOrCreate(ReplicatedStorage, "Folder", "Remotes")

-- client: "gimme coins pls"
local GetCoinsRemote   = getOrCreate(remotes, "RemoteFunction", "GetCoins")  :: RemoteFunction
-- client: "lemme spend bro trust me"
local SpendCoinsRemote = getOrCreate(remotes, "RemoteEvent",   "SpendCoins") :: RemoteEvent
-- server: "here's your coins stop asking"
local CoinsUpdated     = getOrCreate(remotes, "RemoteEvent",   "CoinsUpdated") :: RemoteEvent

--// system table
local CoinsSystem = {}

-- gives coins (legal money printing 🤑)
function CoinsSystem.Award(player: Player, amount: number)
    local profile = ProfileService:WaitForProfile(player, 5)

    if not profile then
        warn("[CoinsSystem] bro has no profile???", player.Name)
        return
    end

    local newTotal = profile:Increment("Coins", amount)

    print("[CoinsSystem]", player.Name, "just got richer (+", amount, ") now has", newTotal or 0)
end

-- tries to spend coins (sometimes works, sometimes skill issue)
function CoinsSystem.Spend(player: Player, amount: number): boolean
    local profile = ProfileService:GetProfile(player)

    if not profile then
        return false -- bro left or something idk
    end

    local balance = profile:Get("Coins") :: number

    -- imagine being broke 💀
    if balance < amount then
        return false
    end

    profile:Increment("Coins", -amount)
    return true
end

--// when profile loads (this is where things start happening)
local function onProfileLoaded(player: Player, profile: any)

    -- leaderstats (because roblox said so)
    local leaderstats = player:FindFirstChild("leaderstats")
    if not leaderstats then
        leaderstats = Instance.new("Folder")
        leaderstats.Name = "leaderstats"
        leaderstats.Parent = player
    end

    local coinStat = Instance.new("IntValue")
    coinStat.Name = "Coins"
    coinStat.Value = profile:Get("Coins")
    coinStat.Parent = leaderstats

    -- keep everything in sync (hopefully)
    profile:Listen("Coins", function(newValue: any)
        coinStat.Value = newValue

        -- update client so they stop spamming remote
        CoinsUpdated:FireClient(player, newValue)
    end)

    -- cleanup
    profile:OnRelease(function()
        -- nothing to clean but looks important so we keep it
        print("[CoinsSystem] player dipped:", player.Name)
    end)

    -- send initial coins (before client starts crying)
    CoinsUpdated:FireClient(player, profile:Get("Coins"))
end

-- connect profile loading
ProfileService.ProfileLoaded:Connect(onProfileLoaded)

-- studio bug fix thing (idk but it works)
for _, player in Players:GetPlayers() do
    local profile = ProfileService:GetProfile(player)

    if profile then
        task.spawn(onProfileLoaded, player, profile)
    end
end

--// remotes

-- client asking for coins (again...)
GetCoinsRemote.OnServerInvoke = function(player: Player): number
    local profile = ProfileService:GetProfile(player)

    if not profile then
        return 0 -- sad life
    end

    return profile:Get("Coins") :: number
end

-- client tries to spend coins (suspicious activity detector)
SpendCoinsRemote.OnServerEvent:Connect(function(player: Player, amount: number)

    -- NEVER trust client. like ever.
    if type(amount) ~= "number"
        or amount <= 0
        or amount ~= math.floor(amount) then

        warn("[CoinsSystem] bro tried something illegal:", player.Name, amount)
        return
    end

    local success = CoinsSystem.Spend(player, amount)

    if success then
        print(player.Name, "spent", amount, "coins. rip.")
    else
        warn(player.Name, "tried to spend", amount, "but is broke 💀")
    end
end)

--// demo loop (free money every 2 min because why not)
task.spawn(function()
    while true do
        task.wait(120)

        for _, player in Players:GetPlayers() do
            CoinsSystem.Award(player, 10)
        end
    end
end)

return CoinsSystem

-- future me if you're reading this... good luck.