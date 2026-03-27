
--[[

    bootstrap script — runs once on the server.
    configures ProfileService and calls AutoConnect() to handle PlayerAdded /
    playerRemoving automatically.

    cUSTOMISE THIS FILE to change your DataStore name, template, and options.
    everything else is handled by the ProfileService module.
    this script basically runs the whole data system
    if this breaks... yeah the whole game is cooked 💀
]]

--// Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--// Dependencies
local ProfileService = require(ReplicatedStorage.ProfileService)

--// Middleware (hooks before / after datastore operations)
-- this is where you do smart stuff... or break everything
ProfileService:UseMiddleware({

    -- runs before saving data
    BeforeSave = function(data, player)
        -- remove runtime junk (if any)
        -- data.TempStuff = nil

        -- future me: don't forget this exists
        return data
    end,

    -- runs after loading data
    AfterLoad = function(data, player)
        -- place for migrations (aka fixing past mistakes)

        -- example:
        -- if data.OldCoins then
        --     data.Coins = data.OldCoins
        --     data.OldCoins = nil
        -- end

        return data
    end,

    -- runs before profile is released (player leaving)
    BeforeRelease = function(data, player)
        -- nothing here for now... looks important tho
    end,

    -- error handler (you WILL see this at some point)
    OnError = function(err, player)
        warn(string.format(
            "[ProfileService][Error] %s | Player: %s",
            err,
            player and player.Name or "N/A"
            ))
    end,
})

--// Configuration (the real important part)
ProfileService:Configure({

    -- datastore name (change version to wipe everything)
    DataStoreName = "PlayerData_v1",
    Scope         = "global",

    -- default data template (every new player starts here)
    Template = {
        -- money money money
        Coins = 0,
        Gems  = 0,

        -- inventory stuff
        Inventory = {},

        -- progression
        Level = 1,
        XP    = 0,

        -- stats (for flexing later)
        Wins   = 0,
        Losses = 0,

        -- settings (players will still complain btw)
        Settings = {
            MusicVolume = 1,
            SFXVolume   = 1,
        },
    },

    -- auto save (just in case something goes wrong... which it will)
    AutoSaveInterval = 60,

    -- retry system (because roblox datastore be acting weird sometimes)
    MaxRetries = 5,
    RetryDelay = 3,

    -- session lock (prevents data stealing / duplication)
    SessionLockTimeout = 1800,

    -- debug stuff
    DebugMode       = false,
    LeaderStatsSync = false,

    -- backup system (future me might need this)
    BackupEnabled   = false,
    BackupStoreName = "PlayerData_v1_Backup",

    -- rate limit (so roblox doesn't get mad)
    RateLimitPerMinute = 6,
})

--// Auto connect (handles PlayerAdded / PlayerRemoving)
-- this line carries the whole system btw
ProfileService:AutoConnect()

--// Events (just logging for now)
ProfileService.ProfileLoaded:Connect(function(player: Player, _profile: any)
    print(string.format(
        "[ProfileService] loaded %s (%d)",
        player.Name,
        player.UserId
        ))
end)

ProfileService.ProfileReleased:Connect(function(player: Player)
    print(string.format(
        "[ProfileService] released %s (%d)",
        player.Name,
        player.UserId
        ))
end)

-- note to self: don't break this file.
-- seriously.