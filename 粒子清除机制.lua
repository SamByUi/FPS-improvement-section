local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local CONFIG = {
    ENABLED = true,
    AGGRESSIVE_MODE = true,
    AUTO_CLEANUP = true,
    CLEANUP_INTERVAL = 2,
    PERFORMANCE_MONITOR = true,
    FPS_THRESHOLD = 30,
    MAX_PARTICLES = 50,
    DEBUG_MODE = false,
}

local ESSENTIAL_EFFECTS = {
    ["Explosion"] = true,
    ["PointLight"] = true,
    ["SurfaceLight"] = true,
    ["SpotLight"] = true,
    ["Fire"] = true,
    ["Sparkles"] = true,
    ["TeamCheck"] = true,
    ["SelectionBox"] = true,
    ["Highlight"] = true,
}

local HIGH_IMPACT_EFFECTS = {
    ["ParticleEmitter"] = true,
    ["Trail"] = true,
    ["Beam"] = true,
    ["Smoke"] = true,
    ["Cloud"] = true,
    ["Spray"] = true,
}

local MONITORED_PARENTS = {
    workspace,
    workspace:FindFirstChild("Effects") or workspace,
    workspace:FindFirstChild("Particles") or workspace,
    workspace:FindFirstChild("VFX") or workspace,
}

local performanceStats = {
    totalCleaned = 0,
    lastCleanupTime = 0,
    averageCleanupTime = 0,
    currentFPS = 60,
}

local function getCurrentFPS()
    local performanceStats = Stats:FindFirstChild("PerformanceStats")
    if performanceStats then
        local fps = performanceStats:FindFirstChild("FPS")
        if fps then
            return math.floor(fps:GetValue())
        end
    end
    return 60
end

local function deepCleanParticles()
    if not CONFIG.ENABLED then return 0 end
    
    local startTime = tick()
    local cleanedCount = 0
    local preservedCount = 0
    
    performanceStats.currentFPS = getCurrentFPS()
    local isLowFPS = performanceStats.currentFPS < CONFIG.FPS_THRESHOLD
    
    local cleanupIntensity = isLowFPS and 2 or 1
    if CONFIG.AGGRESSIVE_MODE then
        cleanupIntensity = cleanupIntensity * 1.5
    end
    
    for _, parent in ipairs(MONITORED_PARENTS) do
        if parent and parent:IsDescendantOf(game) then
            local descendants = parent:GetDescendants()
            
            for _, obj in ipairs(descendants) do
                local isEffect = false
                local effectType = nil
                
                for _, className in ipairs({
                    "ParticleEmitter", "Trail", "Beam", 
                    "Explosion", "Fire", "Smoke", "Sparkles",
                    "PointLight", "SurfaceLight", "SpotLight"
                }) do
                    if obj:IsA(className) then
                        isEffect = true
                        effectType = className
                        break
                    end
                end
                
                if isEffect and effectType then
                    local shouldPreserve = ESSENTIAL_EFFECTS[effectType]
                    
                    if not shouldPreserve then
                        local ancestor = obj
                        while ancestor do
                            if ancestor:IsA("Model") and ancestor:FindFirstChild("Humanoid") then
                                shouldPreserve = true
                                break
                            end
                            ancestor = ancestor.Parent
                        end
                    end
                    
                    if CONFIG.AGGRESSIVE_MODE and HIGH_IMPACT_EFFECTS[effectType] then
                        shouldPreserve = false
                    end
                    
                    if isLowFPS and effectType == "Smoke" then
                        shouldPreserve = false
                    end
                    
                    if shouldPreserve then
                        preservedCount = preservedCount + 1
                        
                        if CONFIG.AGGRESSIVE_MODE and obj:IsA("ParticleEmitter") then
                            pcall(function()
                                obj.Rate = math.min(obj.Rate, 20)
                            end)
                        end
                    else
                        if RunService:IsClient() then
                            pcall(function()
                                if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
                                    obj.Enabled = false
                                end
                                
                                local success = pcall(function()
                                    obj.Visible = false
                                end)
                                
                                if success then
                                    obj:Destroy()
                                end
                            end)
                        else
                            pcall(function()
                                obj:Destroy()
                            end)
                        end
                        
                        cleanedCount = cleanedCount + 1
                        
                        if CONFIG.DEBUG_MODE then
                            print("[清理] " .. obj.Name .. " (" .. effectType .. ")")
                        end
                    end
                end
            end
        end
    end
    
    local cleanupTime = tick() - startTime
    performanceStats.totalCleaned = performanceStats.totalCleaned + cleanedCount
    performanceStats.lastCleanupTime = cleanupTime
    performanceStats.averageCleanupTime = 
        (performanceStats.averageCleanupTime * 0.7 + cleanupTime * 0.3)
    
    if CONFIG.PERFORMANCE_MONITOR and cleanedCount > 0 then
        print(string.format(
            "粒子清理: 移除了 %d 个特效 | 保留了 %d 个特效 | FPS: %d | 耗时: %.3f秒",
            cleanedCount, preservedCount, performanceStats.currentFPS, cleanupTime
        ))
    end
    
    return cleanedCount
end

local function smartCleanupScheduler()
    if not CONFIG.AUTO_CLEANUP then return end
    
    local lastCleanup = tick()
    local consecutiveLowFPS = 0
    
    while CONFIG.ENABLED and wait(CONFIG.CLEANUP_INTERVAL) do
        local currentFPS = getCurrentFPS()
        local dynamicI
        
        local function setupPlayerCleanup()
    local player = Players.LocalPlayer
    if not player then return end
    
    player.CharacterAdded:Connect(function(character)
        wait(1)
        
        for _, child in ipairs(character:GetDescendants()) do
            if child:IsA("ParticleEmitter") and not ESSENTIAL_EFFECTS["ParticleEmitter"] then
                pcall(function()
                    child.Enabled = false
                    child.Visible = false
                end)
            end
        end
    end)
    
    if player.Character then
        player.Character:WaitForChild("Humanoid").Died:Connect(function()
            wait(0.5)
            deepCleanParticles()
        end)
    end
end

local function initializeOptimizer()
    print("=== 粒子特效优化器已启动 ===")
    print("模式: " .. (CONFIG.AGGRESSIVE_MODE and "激进模式" or "平衡模式"))
    print("目标FPS: " .. CONFIG.FPS_THRESHOLD)
    print("清理间隔: " .. CONFIG.CLEANUP_INTERVAL .. "秒")
    print("================================")
    
    wait(3)
    
    deepCleanParticles()
    
    if CONFIG.AUTO_CLEANUP then
        coroutine.wrap(smartCleanupScheduler)()
    end
    
    setupPlayerCleanup()
    
    game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
        if not processed and input.KeyCode == Enum.KeyCode.F10 then
            print("手动触发深度清理...")
            deepCleanParticles()
        end
    end)
end

if RunService:IsClient() then
    coroutine.wrap(initializeOptimizer)()
else
    initializeOptimizer()
end

local ParticleOptimizer = {}

function ParticleOptimizer.setEnabled(state)
    CONFIG.ENABLED = state
    return state
end

function ParticleOptimizer.setAggressiveMode(state)
    CONFIG.AGGRESSIVE_MODE = state
    return state
end

function ParticleOptimizer.forceCleanup()
    return deepCleanParticles()
end

function ParticleOptimizer.getStats()
    return {
        totalCleaned = performanceStats.totalCleaned,
        currentFPS = performanceStats.currentFPS,
        lastCleanupTime = performanceStats.lastCleanupTime,
        averageCleanupTime = performanceStats.averageCleanupTime
    }
end

return ParticleOptimizer