local mod = RegisterMod("Heritage", 1)
local martenitsa = Isaac.GetItemIdByName("Martenitsa")
local martenitsaLuck = 1
local martenitsaTransformThreshold = 3
local martenitsTransformSpeed = 0.2

local kukerMask = Isaac.GetItemIdByName("Kuker mask")
local kukerMaskDamage = 1

local goldenApple = Isaac.GetItemIdByName("Golden Apple")
local isGoldenAppleActive = false

-- EID Integration
if EID then
    EID:addCollectible(martenitsa, "Increases Luck by 1#Collect 3 for the Baba Marta transofrmation (+1 Health & Speedup)")
    EID:addCollectible(kukerMask, "Increases Damage by 1#Gives you charged tears")
    EID:addCollectible(goldenApple, "One time use - gives the player 1 golden heart#After using, you're guaranteed to get a curse on every next floor")
end

-- Reset Golden Apple run-state on fresh runs
function mod:OnGameStart(isSave)
    if not isSave then
        isGoldenAppleActive = false
    end
end
mod:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, mod.OnGameStart)

function mod:EvaluateCache(player, cacheFlags)
    local data = player:GetData()

    -- Luck Cache
    if cacheFlags & CacheFlag.CACHE_LUCK == CacheFlag.CACHE_LUCK then
        local itemCount = player:GetCollectibleNum(martenitsa)
        player.Luck = player.Luck + (martenitsaLuck * itemCount)

        -- Apply the Golden Apple luck penalty here
        if data.AppleLuckPenalty and data.AppleLuckPenalty > 0 then
            player.Luck = player.Luck - data.AppleLuckPenalty
        end
    end

    -- Damage Cache
    if cacheFlags & CacheFlag.CACHE_DAMAGE == CacheFlag.CACHE_DAMAGE then
        local itemCount = player:GetCollectibleNum(kukerMask)
        player.Damage = player.Damage + (kukerMaskDamage * itemCount)
    end

    -- Tear Color Cache
    if cacheFlags & CacheFlag.CACHE_TEARCOLOR == CacheFlag.CACHE_TEARCOLOR then
        local itemCount = player:GetCollectibleNum(kukerMask)
        if itemCount > 0 then
            player.TearColor = Color(1, 0, 0, 1, 0, 0, 0)
        end
    end

    -- Speed Cache
    if cacheFlags & CacheFlag.Cache_SPEED == CacheFLag.CACHE_SPEED then
        if data.hasMartenitsaTransform then
            player.MoveSpeed = player.MoveSpeed + martenitsaTransformSpeed
        end
    end
end
mod:AddCallback(ModCallbacks.MC_EVALUATE_CACHE, mod.EvaluateCache)

function mod:OnPlayerUpdate(player)
    local data = player:GetData()

    -- === MARTENITSA HP TRACKER ===
    local martenitsaCount = player:GetCollectibleNum(martenitsa)
    local prevMartenitsaCount = data.MartenitsaCount or 0

    if martenitsaCount > prevMartenitsaCount then
        local newItems = martenitsaCount - prevMartenitsaCount
        player:AddMaxHearts(newItems * 2)
        player:AddHearts(newItems * 2)
    end
    data.MartenitsaCount = martenitsaCount

    -- === KUKER MASK CHARGE TRACKER ===
    local kukerCount = player:GetCollectibleNum(kukerMask)
    local prevKukerCount = data.KukerCount or 0

    -- Only update effects when the item count actually changes
    if kukerCount > prevKukerCount then
        local newMasks = kukerCount - prevKukerCount
        -- passing 'false' forces a cache update so the charge bar appears immediately
        -- player:GetEffects():AddCollectibleEffect(CollectibleType.COLLECTIBLE_CHOCOLATE_MILK, false, newMasks)
        player:GetEffects():AddCollectibleEffect(CollectibleType.COLLECTIBLE_20_20, false, newMasks)

    elseif kukerCount < prevKukerCount then
        -- Cleanup if player loses the item (e.g. D4, D100)
        local lostMasks = prevKukerCount - kukerCount
        -- player:GetEffects():RemoveCollectibleEffect(CollectibleType.COLLECTIBLE_CHOCOLATE_MILK, lostMasks)
        player:GetEffects():RemoveCollectibleEffect(CollectibleType.COLLECTIBLE_20_20, lostMasks)
    end
    data.KukerCount = kukerCount
end
mod:AddCallback(ModCallbacks.MC_POST_PEFFECT_UPDATE, mod.OnPlayerUpdate)

-- Golden Apple Active Item Use
function mod:OnGoldenAppleUse(itemID, rng, player, useFlags)
    local data = player:GetData()

    player:AddGoldenHearts(1)

    data.AppleLuckPenalty = (data.AppleLuckPenalty or 0) + 1
    isGoldenAppleActive = true

    -- Force the game to evaluate luck so the penalty applies instantly
    player:AddCacheFlags(CacheFlag.CACHE_LUCK)
    player:EvaluateItems()

    Game():GetHUD():ShowItemText("The Apple glows...", "A curse awakens")

    -- Add immediate curse to current floor
    local currentLevel = Game():GetLevel()
    local randomCurse = 1 << math.random(0, 6)
    currentLevel:AddCurse(randomCurse, false)

    return {
        ShowAnim = true,
        Remove = true
    }
end
mod:AddCallback(ModCallbacks.MC_USE_ITEM, mod.OnGoldenAppleUse, goldenApple)

-- Golden Apple Floor Curse Logic
function mod:OnNewFloor()
    local player = Isaac.GetPlayer(0)
    local data = player:GetData()

    if data.AppleLuckPenalty and data.AppleLuckPenalty > 0 then
        local currentLevel = Game():GetLevel()
        local randomCurse = 1 << math.random(0, 6)
        currentLevel:AddCurse(randomCurse, false)
    end
end
mod:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL, mod.OnNewFloor)

-- Framework for your future Zmei Boss Room
function mod:OnNewRoom()
    if isGoldenAppleActive then
        local room = Game():GetRoom()
        -- Example logic for later:
        -- if room:GetType() == RoomType.ROOM_BOSS and room:IsClear() then
        --     Spawn your secret trapdoor here
        -- end
    end
end
mod:AddCallback(ModCallbacks.MC_POST_NEW_ROOM, mod.OnNewRoom)
