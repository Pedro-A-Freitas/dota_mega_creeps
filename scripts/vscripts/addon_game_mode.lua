if CAddonTemplateGameMode == nil then
    CAddonTemplateGameMode = class({})
end

-- Tabela de Bosses: [minuto] = "nome_da_unidade"
local wave_bosses = {
    [1] = "npc_dota_roshan",    -- Boss do minuto 1
    [2] = "npc_dota_roshan",   -- Boss do minuto 2 (exemplo)
    [3] = "npc_dota_roshan",              -- Boss do minuto 3 (exemplo)
    -- Adicione quantos quiser aqui...
}

-- Configurações de escalonamento dos creeps comuns
local CREEP_UPGRADE_INTERVAL = 10 -- A cada 5 minutos (300 segundos)
local HP_BONUS_PER_UPGRADE = 100    -- Ganha +50 de vida a cada 5 min
local DMG_BONUS_PER_UPGRADE = 50    -- Ganha +5 de dano a cada 5 min

function CAddonTemplateGameMode:CreateSimpleTimer(delay, callback)
    GameRules:GetGameModeEntity():SetContextThink(DoUniqueString("timer"), function()
        return callback()
    end, delay)
end

function Activate()
    GameRules.AddonTemplate = CAddonTemplateGameMode()
    GameRules.AddonTemplate:InitGameMode()
end

function CAddonTemplateGameMode:InitGameMode()
    local gameMode = GameRules:GetGameModeEntity()
    
    GameRules:SetCustomGameTeamMaxPlayers(DOTA_TEAM_GOODGUYS, 5)
    GameRules:SetCustomGameTeamMaxPlayers(DOTA_TEAM_BADGUYS, 0)
    GameRules:SetHeroSelectionTime(30)
    GameRules:SetPreGameTime(30)
    GameRules:SetStrategyTime(10)
    GameRules:SetShowcaseTime(0)
    GameRules:SetTimeOfDay(0.25)

    gameMode:SetUnseenFogOfWarEnabled(false) 

    -- TIMER 1: Waves normais de 30 em 30 segundos
    gameMode:SetContextThink("DireSpawnerTimer", function()
        local state = GameRules:State_Get()
        local nDOTATime = GameRules:GetDOTATime(false, false)

        if state == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS and nDOTATime >= 0 then 
            self:SpawnDireCustomWaves()
            return 30.0 
        end
        return 1.0 
    end, 1)

    -- TIMER 2: Bosses de 1 em 1 minuto
    gameMode:SetContextThink("DireBossTimer", function()
        local state = GameRules:State_Get()
        local nDOTATime = GameRules:GetDOTATime(false, false)

        if state == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS and nDOTATime >= 60 then 
            local currentMinute = math.floor(nDOTATime / 60)
            self:SpawnBossWave(currentMinute)
            return 60.0 -- Roda novamente no próximo minuto cheio
        end
        return 1.0 
    end, 1)
end

function CAddonTemplateGameMode:SetupCustomAI(unit, goalEntity)
    if not unit then return end
    
    local unitName = unit:GetUnitName()
    
    -- 1. Verifica se esta unidade consta na nossa tabela de Bosses
    local isBoss = false
    if wave_bosses then
        for _, name in pairs(wave_bosses) do
            if unitName == name then
                isBoss = true
                break
            end
        end
    end

    -- 2. Só aplica o buff se for do time DIRE (Bad Guys) E NÃO for um Boss
    if unit:GetTeamNumber() == DOTA_TEAM_BADGUYS and not isBoss then
        local nDOTATime = GameRules:GetDOTATime(false, false)
        
        if nDOTATime > 0 then
            -- Calcula quantos intervalos (Ex: 10s ou 60s) se passaram
            local upgrades = math.floor(nDOTATime / CREEP_UPGRADE_INTERVAL)
            
            if upgrades > 0 then
                -- Aplica Vida
                local extraHP = HP_BONUS_PER_UPGRADE * upgrades
                local newHP = unit:GetMaxHealth() + extraHP
                unit:SetBaseMaxHealth(newHP)
                unit:SetMaxHealth(newHP)
                unit:SetHealth(newHP)

                -- Aplica Dano
                local extraDmg = DMG_BONUS_PER_UPGRADE * upgrades
                unit:SetBaseDamageMin(unit:GetBaseDamageMin() + extraDmg)
                unit:SetBaseDamageMax(unit:GetBaseDamageMax() + extraDmg)
                
                print(">>> CREEP DIRE UPADO! Nivel: " .. upgrades .. " | Nome: " .. unitName)
            end
        end
    elseif isBoss then
        print(">>> BOSS NASCEU: " .. unitName .. " (Buffs automaticos ignorados)")
    end

    -- 3. Configurações de IA (Caminho e Comportamento)
    unit:SetInitialGoalEntity(goalEntity)
    unit:SetMustReachEachGoalEntity(true)
    
    unit:SetContextThink("AI_"..unit:entindex(), function()
        if not unit:IsAlive() or unit:IsNull() then return nil end

        -- Se estiver parado, força o movimento
        if unit:IsIdle() then
            unit:MoveToPositionAggressive(goalEntity:GetAbsOrigin())
        end

        -- Busca inimigos no raio de 800
        local enemies = FindUnitsInRadius(
            unit:GetTeamNumber(),
            unit:GetAbsOrigin(),
            nil,
            800,
            DOTA_UNIT_TARGET_TEAM_ENEMY,
            DOTA_UNIT_TARGET_HERO + DOTA_UNIT_TARGET_BASIC + DOTA_UNIT_TARGET_BUILDING,
            DOTA_UNIT_TARGET_FLAG_NONE,
            FIND_CLOSEST,
            false
        )

        if #enemies > 0 then
            unit:MoveToTargetToAttack(enemies[1])
        else
            -- Se não houver ninguém, continua marchando para o próximo waypoint
            unit:MoveToPositionAggressive(goalEntity:GetAbsOrigin())
        end

        return 1.5 
    end, 0.5)
end

-- Spawn de Waves Normais
function CAddonTemplateGameMode:SpawnDireCustomWaves()
    local lanes = {
        {spawner = "spawner_dire_top", waypoint = "path_dire_top_1"},
        {spawner = "spawner_dire_mid", waypoint = "path_dire_mid_1"},
        {spawner = "spawner_dire_bot", waypoint = "path_dire_bot_1"}
    }

    for _, lane in pairs(lanes) do
        local spawnPoint = Entities:FindByName(nil, lane.spawner)
        local waypoint = Entities:FindByName(nil, lane.waypoint)

        if spawnPoint and waypoint then
            local origin = spawnPoint:GetAbsOrigin()
            
            for i = 1, 3 do 
                local unit = CreateUnitByName("npc_dota_creep_badguys_melee", origin + RandomVector(RandomFloat(50, 150)), true, nil, nil, DOTA_TEAM_BADGUYS)
                self:SetupCustomAI(unit, waypoint)
            end
            
            local ranged = CreateUnitByName("npc_dota_creep_badguys_ranged", origin + RandomVector(RandomFloat(50, 150)), true, nil, nil, DOTA_TEAM_BADGUYS)
            self:SetupCustomAI(ranged, waypoint)
        end
    end
end

-- Spawn de Bosses (1 em 1 minuto)
function CAddonTemplateGameMode:SpawnBossWave(minute)
    local bossName = wave_bosses[minute]
    if not bossName then return end

    local lanes = {
        {spawner = "spawner_dire_top", waypoint = "path_dire_top_1"},
        {spawner = "spawner_dire_mid", waypoint = "path_dire_mid_1"},
        {spawner = "spawner_dire_bot", waypoint = "path_dire_bot_1"}
    }

    for _, lane in pairs(lanes) do
        local spawnPoint = Entities:FindByName(nil, lane.spawner)
        local waypoint = Entities:FindByName(nil, lane.waypoint)

        if spawnPoint and waypoint then
            local unit = CreateUnitByName(bossName, spawnPoint:GetAbsOrigin() + RandomVector(100), true, nil, nil, DOTA_TEAM_BADGUYS)
            if unit then
                unit:SetModelScale(1.5) -- Deixa o boss maior
                self:SetupCustomAI(unit, waypoint)
            end
        end
    end
end

function Precache(context)
    -- Creeps
    PrecacheUnitByNameFull("npc_dota_creep_badguys_melee", context)
    PrecacheUnitByNameFull("npc_dota_creep_badguys_ranged", context)
    
    -- Bosses (Precachear a tabela inteira)
    for _, name in pairs(wave_bosses) do
        PrecacheUnitByNameFull(name, context)
    end
end