local mod = RegisterMod("Heritage", 1)
local martenitsa = Isaac.GetItemIdByName("Martenitsa")
local martenitsaLuck = 1
local martenitsaTransformThreshold = 3
local martenitsaTransformSpeed = 0.2

local kukerMask = Isaac.GetItemIdByName("Kuker mask")
local kukerMaskDamage = 1

local goldenApple = Isaac.GetItemIdByName("Golden Apple")
local isGoldenAppleActive = false
local activeAppleCurse = 0

-- EID Integration
if EID then
    EID:addCollectible(martenitsa, "Increases Luck by 1#Collect 3 for the Baba Marta transformation (+1 Health & Speedup)")
    EID:addCollectible(kukerMask, "Increases Damage by 1#Shoots 2 tears at once#Decreases fire rate")
    EID:addCollectible(goldenApple, "One time use - gives the player 1 golden heart#After using, you're guaranteed to get a curse on every next floor")
end

-- Reset Golden Apple run-state on fresh runs
function mod:OnGameStart(isSave)
    if not isSave then
        isGoldenAppleActive = false
        activeAppleCurse = 0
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
    if cacheFlags & CacheFlag.CACHE_SPEED == CacheFlag.CACHE_SPEED then
        if data.hasMartenitsaTransform then
            player.MoveSpeed = player.MoveSpeed + martenitsaTransformSpeed
        end
    end

    -- Fire Rate Cache
    if cacheFlags & CacheFlag.CACHE_FIREDELAY == CacheFlag.CACHE_FIREDELAY then
        local itemCount = player:GetCollectibleNum(kukerMask)
        if itemCount > 0 then
            player.MaxFireDelay = player.MaxFireDelay * 1.5 --fire rate reduction. higher value = slower fire rate
        end
    end
end
mod:AddCallback(ModCallbacks.MC_EVALUATE_CACHE, mod.EvaluateCache)

function mod:OnPlayerUpdate(player)
    local data = player:GetData()

    -- === BABA MARTA TRANSFORMATION TRACKER ===
    local martenitsaCount = player:GetCollectibleNum(martenitsa)
    if martenitsaCount >= martenitsaTransformThreshold and not data.hasMartenitsaTransform then
        data.hasMartenitsaTransform = true

        player:AddMaxHearts(2)
        player:AddHearts(2)

        player:AddCacheFlags(CacheFlag.CACHE_SPEED)
        player:EvaluateItems()

        SFXManager():Play(SoundEffect.SOUND_POWERUP1, 1, 0, false, 1)
        Game():GetHUD():ShowItemText("Baba Marta!", "May you be healthy and prosperous!")
    end

    -- === KUKER MASK CHARGE TRACKER ===
    local kukerCount = player:GetCollectibleNum(kukerMask)
    local prevKukerCount = 0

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

    -- === GOLDEN APPLE OVERRIDES BLACK CANDLE ===
    if isGoldenAppleActive and activeAppleCurse ~= 0 then
        local currentLevel = Game():GetLevel()
        if (currentLevel:GetCurses() & activeAppleCurse) == 0 then
            currentLevel:AddCurse(activeAppleCurse, false)
        end
    end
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
    activeAppleCurse = 1 << math.random(0, 6)
    currentLevel:AddCurse(activeAppleCurse, false)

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
        local activeAppleCurse = 1 << math.random(0, 6)
        currentLevel:AddCurse(activeAppleCurse, false)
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
