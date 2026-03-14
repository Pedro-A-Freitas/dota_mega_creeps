if CAddonTemplateGameMode == nil then
    CAddonTemplateGameMode = class({})
end

-- Tabela de Bosses
local wave_bosses = {
    [1] = {"npc_dota_neutral_golem_melee_wave4"},
    [2] = {"npc_dota_neutral_summuner_range_wave5"},
    [3] = {"npc_dota_neutral_creep_melee_wave8"},
    [4] = {"npc_dota_neutral_satyr_range_wave9"},
    [5] = {"npc_dota_neutral_golem_melee_wave12"},
    [6] = {"npc_dota_neutral_ghost_range_wave13"},
    [7] = {"npc_dota_neutral_centaur_melee_wave16"},
    [8] = {"npc_dota_neutral_frog_range_wave17"},
    [9] = {"npc_dota_neutral_furbolg_melee_wave22"},
    [10] = {"npc_dota_neutral_dragonspawn_range_wave23"},
    [11] = {"npc_dota_neutral_satyr_melee_wave24"},
    [12] = {"npc_dota_neutral_spawn_range_wave25"},
    [13] = {"npc_dota_neutral_ogre_melee_wave26"},
    [14] = {"npc_dota_neutral_lizard_range_wave27"},
    [15] = {"npc_dota_neutral_vulture_melee_wave28"},
}

-- Configurações de Upgrade
local CREEP_UPGRADE_INTERVAL = 300
local HP_BONUS_PER_UPGRADE = 250
local DMG_BONUS_PER_UPGRADE = 50
local ARMOR_BONUS_PER_UPGRADE = 10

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
    
    self.bossWaveCount = 0

    -- 1. Timer de Gold (1 gold por segundo)
    gameMode:SetContextThink("GoldTimer", function()
        if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
            for i = 0, DOTA_MAX_TEAM_PLAYERS - 1 do
                if PlayerResource:IsValidPlayerID(i) then
                    PlayerResource:ModifyGold(i, 1, true, DOTA_ModifyGold_GameTick)
                end
            end
        end
        return 1.0 
    end, 1)

    -- 2. Timer de Waves Comuns (A cada 30s)
    gameMode:SetContextThink("DireSpawnerTimer", function()
        if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then 
            self:SpawnDireCustomWaves()
            return 30.0 
        end
        return 1.0 
    end, 1)

    -- 3. Timer de Bosses (A cada 120s / 2 minutos)
    gameMode:SetContextThink("DireBossTimer", function()
        if GameRules:State_Get() >= DOTA_GAMERULES_STATE_PRE_GAME then 
            local nDOTATime = GameRules:GetDOTATime(false, false)
            
            if nDOTATime >= 120 then
                self.bossWaveCount = self.bossWaveCount + 1
                self:SpawnBossWave(self.bossWaveCount)
                return 120.0 
            end
        end
        return 1.0 
    end, 1)
end

function CAddonTemplateGameMode:ApplyUpgrades(unit)
    if not unit or unit:IsNull() then return end
    local nDOTATime = GameRules:GetDOTATime(false, false)
    local upgrades = math.floor(nDOTATime / CREEP_UPGRADE_INTERVAL)
    
    if upgrades > 0 then
        local extraHP = HP_BONUS_PER_UPGRADE * upgrades
        unit:SetBaseMaxHealth(unit:GetMaxHealth() + extraHP)
        unit:SetMaxHealth(unit:GetMaxHealth() + extraHP)
        unit:SetHealth(unit:GetMaxHealth())
        
        local extraDmg = DMG_BONUS_PER_UPGRADE * upgrades
        unit:SetBaseDamageMin(unit:GetBaseDamageMin() + extraDmg)
        unit:SetBaseDamageMax(unit:GetBaseDamageMax() + extraDmg)
        unit:SetPhysicalArmorBaseValue(unit:GetPhysicalArmorBaseValue() + (ARMOR_BONUS_PER_UPGRADE * upgrades))
    end
end

function CAddonTemplateGameMode:SpawnDireCustomWaves()
    local lanes = {
        {s = "spawner_dire_top", w = "path_dire_top_1"},
        {s = "spawner_dire_mid", w = "path_dire_mid_1"},
        {s = "spawner_dire_bot", w = "path_dire_bot_1"}
    }

    for _, lane in pairs(lanes) do
        local sp = Entities:FindByName(nil, lane.s)
        local wp = Entities:FindByName(nil, lane.w)

        if sp and wp then
            for i = 1, 4 do
                local name = (i == 4) and "npc_dota_creep_badguys_ranged" or "npc_dota_creep_badguys_melee"
                local unit = CreateUnitByName(name, sp:GetAbsOrigin() + RandomVector(100), true, nil, nil, DOTA_TEAM_BADGUYS)
                if unit then
                    self:ApplyUpgrades(unit)
                    unit:SetInitialGoalEntity(wp)
                end
            end
        end
    end
end

function CAddonTemplateGameMode:SpawnBossWave(waveIndex)
    local bossesInThisWave = wave_bosses[waveIndex]
    if not bossesInThisWave then return end

    local sp = Entities:FindByName(nil, "spawner_dire_mid")
    local wp = Entities:FindByName(nil, "path_dire_mid_1")

    if sp and wp then
        -- Mensagem no chat para debug
        GameRules:SendCustomMessage("BOSS WAVE " .. waveIndex .. " NASCEU!", 0, 0)

        for _, bossName in pairs(bossesInThisWave) do
            local unit = CreateUnitByName(bossName, sp:GetAbsOrigin() + RandomVector(150), true, nil, nil, DOTA_TEAM_BADGUYS)
            if unit then
                -- O seu loop de skills (Mantido original)
                local skills = {"tidehunter_kraken_shell", "axe_counter_helix", "antimage_mana_break", "roshan_bash", "troll_warlord_fervor", "juggernaut_blade_dance", "dawnbreaker_luminosity", "spirit_breaker_greater_bash", "sniper_headshot", "slardar_bash", "faceless_void_time_lock", "shredder_reactive_armor", "dragon_knight_dragon_blood", "spectre_dispersion", "skeleton_king_mortal_strike", "sven_great_cleave", "abyssal_underlord_atrophy_aura", "chaos_knight_chaos_strike", "phantom_assassin_immaterial", "legion_commander_moment_of_courage", "elder_titan_natural_order", "venomancer_poison_sting", "medusa_mana_shield", "alchemist_corrosive_weaponry", "riki_backstab", "bristleback_bristleback", "enchantress_untouchable", "pangolier_lucky_shot", "skeleton_king_spectral_blade", "necrolyte_heartstopper_aura", "nevermore_dark_lord", "bloodseeker_thirst", "broodmother_incapacitating_bite", "life_stealer_feast", "naga_siren_rip_tide", "phantom_assassin_coup_de_grace", "ursa_fury_swipes"}

                for _, sName in pairs(skills) do
                    local ab = unit:FindAbilityByName(sName)
                    if ab then
                        local level = 4
                        if sName == "roshan_bash" or sName == "medusa_mana_shield" then level = 1 end
                        if sName == "riki_backstab" or sName == "enchantress_untouchable" or sName == "phantom_assassin_coup_de_grace" then level = 3 end
                        ab:SetLevel(level)
                    end
                end
                
                unit:SetInitialGoalEntity(wp)
            else
                -- Isso vai aparecer no console se o nome estiver errado no seu .txt
                print("ERRO: Nao foi possivel criar a unidade " .. bossName)
            end
        end
    end
end

function Precache(context)
    PrecacheUnitByNameFull("npc_dota_creep_badguys_melee", context)
    PrecacheUnitByNameFull("npc_dota_creep_badguys_ranged", context)
    for i, bossTable in pairs(wave_bosses) do
        for _, name in pairs(bossTable) do
            PrecacheUnitByNameFull(name, context)
        end
    end
end