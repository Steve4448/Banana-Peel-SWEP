if SERVER then
    AddCSLuaFile()
    ENT.Lifespan = CreateConVar("banana_peel_lifespan", "300", FCVAR_ARCHIVE, "The lifespan of the banana before it despawns in seconds.")
    ENT.CanNPCSSlip = CreateConVar("banana_peel_allow_npcs_slip", "1", FCVAR_ARCHIVE, "Set wether or not NPCs can slip as well.")
    ENT.SlipGoesThirdperson = CreateConVar("banana_peel_slip_goes_thirdperson", "1", FCVAR_ARCHIVE, "Set wether or not the camera goes 3rd person when a player slips.")
    ENT.BananaSlipRagdollTime = CreateConVar("banana_peel_ragdoll_time", "3", FCVAR_ARCHIVE, "The amount of seconds the player spends ragdolled after slipping.")
    ENT.SlipImmunityTime = CreateConVar("banana_peel_slip_immunity_time", "3", FCVAR_ARCHIVE, "The amount of seconds before the player can slip again.")
    ENT.SlipDamage = CreateConVar("banana_peel_slip_damage", "25", FCVAR_ARCHIVE, "The amount of damage slipping on the peel causes. Set to 0 to cause no damage.")
    util.AddNetworkString("banana_slipping_status")
    util.AddNetworkString("banana_do_npc_ragdoll")
end
--ENT.Base = "base_gmodentity"
ENT.Type = "anim"
ENT.PrintName = "Banana Peel"
ENT.Spawnable = true
ENT.Category = "Vetes' SEnts"
ENT.IconOverride = "weapons/vetes/weapon_banana_peel.vtf"
ENT.AdminSpawnable = true
ENT.PhysgunDisabled = true
ENT.DoNotDuplicate = true
ENT.DisableDuplicator = true
ENT.Model = Model("models/vetes/banana_peel.mdl")
ENT.SpawnSlipDelay = 0.3 -- .3 seconds before a player/npc can actually slip on the banana (prevents them immediately running into it when throwing it)
ENT.SlipSound = Sound("weapons/vetes/banana_peel_slip_noise.wav")
ENT.SlipSoundLevel = 60
ENT.SlipSoundPitchMin = 90
ENT.SlipSoundPitchMax = 120
ENT.SlipSoundVolume = 1

function ENT:Initialize()
    self.SpawnTime = CurTime()
    if CLIENT then return end
    self:SetModel(self.Model)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_BBOX)
    self:PhysicsInit(SOLID_VPHYSICS)
    local phys = self:GetPhysicsObject()
    if not IsValid(phys) then self:Remove() return false end
end

local function BananaApplyRagdollPhysics(ragdoll)
    if not IsValid(ragdoll) then return end
    if CLIENT then
        ragdoll:SetupBones()
    end
    local phys = ragdoll:GetPhysicsObject()
    if IsValid(phys) then
        local boneIndex = ragdoll:LookupBone("ValveBiped.Bip01_L_Foot") -- Left foot
        if boneIndex then
            local physBone = ragdoll:TranslateBoneToPhysBone(boneIndex)
            local physObj = ragdoll:GetPhysicsObjectNum(physBone)
            if IsValid(physObj) then
                physObj:ApplyForceCenter(Vector(0, 0, 10000) + ragdoll:GetForward() * 15000) -- Forward and upwards
            end
        else
            phys:ApplyForceOffset(Vector(0, 0, 10000), ragdoll:GetPos() + ragdoll:GetForward() * 5)
        end
    end
end

if SERVER then
    function ENT:Touch(ent)
        if IsValid(ent) and (ent:IsPlayer() or (ent:IsNPC() and self.CanNPCSSlip:GetBool())) and CurTime() - self.SpawnTime >= self.SpawnSlipDelay then
            if ent.LastSlipTime and CurTime() - ent.LastSlipTime < self.SlipImmunityTime:GetInt() then return end
            self:TriggerSlip(ent)
        end
    end
    
    local function SetPlayerSlipping(ply, slipping, goThirdPerson)
        net.Start("banana_slipping_status")
            net.WriteBool(slipping)
            net.WriteBool(goThirdPerson)
        net.Send(ply)
    end
    
    function ENT:TriggerSlip(target)
        if not IsValid(target) or target:GetNW2Bool("BananaIsSlipping", false) or target:GetNoDraw() or not target:IsSolid() then return end
        if target:IsNPC() and (target:GetCurrentSchedule() == SCHED_NPC_FREEZE) then return end -- don't mess with frozen npcs.
        target:EmitSound(self.SlipSound, self.SlipSoundLevel, math.random(self.SlipSoundPitchMin, self.SlipSoundPitchMax), self.SlipSoundVolume)
        local phys = target:GetPhysicsObject()
        local originalPlayerMoveType = nil
        local originalPlayerWeapon = nil
        local originalNPCSchedule = nil
        local originalNPCWeapons = {}
        if target:IsPlayer() then
            originalPlayerMoveType = target:GetMoveType()
            originalPlayerWeapon = target:GetActiveWeapon()
            target:SetMoveType(MOVETYPE_NONE)
            target:SetActiveWeapon(NULL)
        elseif target:IsNPC() and IsValid(phys) then
            phys:ApplyForceCenter(target:GetForward() * 300 + Vector(0, 0, 50))
            originalNPCSchedule = target:GetCurrentSchedule()
            if target:GetWeapons() ~= nil then
                for idx, key in ipairs(target:GetWeapons()) do
                    originalNPCWeapons[key] = key:GetNoDraw()
                    key:SetNoDraw(true)
                end
            end
            target:SetSchedule(SCHED_NPC_FREEZE)
        end

        target:SetNW2Bool("BananaIsSlipping", true) -- prevent multiple slips
        target:SetNW2Bool("BananaIsExtreme", false)

        if self.SlipDamage:GetInt() ~= 0 then -- take some damage
            local dmgInfo = DamageInfo()
            dmgInfo:SetDamage(self.SlipDamage:GetInt())
            dmgInfo:SetMaxDamage(self.SlipDamage:GetInt())
            dmgInfo:SetDamageType(DMG_REMOVENORAGDOLL)
            if IsValid(self.SpawnedBy) then
                dmgInfo:SetAttacker(self.SpawnedBy)
            elseif self.CPPIGetOwner and IsValid(self:CPPIGetOwner()) then
                dmgInfo:SetAttacker(self:CPPIGetOwner())
            end
            dmgInfo:SetInflictor(self)
            dmgInfo:SetDamageForce(Vector(0, 0, 0))
            target:TakeDamageInfo(dmgInfo)
        end
        
        if target:IsPlayer() then
            if not IsValid(target.tttCorpse) then -- don't create ragdoll if they're dead on ttt
                target:CreateRagdoll()
                local ragdoll = target:GetRagdollEntity()
                if target:Alive() then
                    timer.Simple(self.BananaSlipRagdollTime:GetInt(), function()
                        if not IsValid(ragdoll) then return end
                        ragdoll:Remove()
                    end)
                end
            end
            target:SetNoDraw(true)
            target:SetNotSolid(true)
            SetPlayerSlipping(target, true, self.SlipGoesThirdperson:GetBool())
        elseif target:IsNPC() then
            target:SetNoDraw(true)
            target:SetNotSolid(true)

            net.Start("banana_do_npc_ragdoll")
                net.WriteEntity(target)
                net.WriteUInt(self.BananaSlipRagdollTime:GetInt(), 6)
                net.WriteBool(false)
            net.Broadcast()
        end

        timer.Simple(self.BananaSlipRagdollTime:GetInt(), function()
            if IsValid(target) and target:GetNW2Bool("BananaIsSlipping", false) then
                target:SetNoDraw(false)
                if target:Alive() then
                    target:SetNotSolid(false)
                end
                target.LastSlipTime = CurTime()
                target:SetNW2Bool("BananaIsSlipping", false)
                if target:IsPlayer() then
                    SetPlayerSlipping(target, false, false)
                    target:SetMoveType(originalPlayerMoveType)
                    target:SetVelocity(-target:GetVelocity())
                    if IsValid(originalPlayerWeapon) then
                        target:SelectWeapon(originalPlayerWeapon)
                    end
                elseif target:IsNPC() then
                    if target:Health() <= 0 then
                        target:Remove()
                    else
                        target:SetSchedule(originalNPCSchedule)
                        if target:GetWeapons() ~= nil then
                            for idx, key in ipairs(target:GetWeapons()) do
                                if originalNPCWeapons[key] ~= nil then -- restore original nodraw values (just incase)
                                    key:SetNoDraw(originalNPCWeapons[key])
                                end
                            end
                        end
                    end
                end
            end
            if IsValid(self) then
                self:Remove()
            end
        end)
    end

    function ENT:Think()
        if CurTime() - self.SpawnTime >= self.Lifespan:GetInt() then
            self:Remove()
            return
        end
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then
            local vel = phys:GetVelocity()
            local angles = phys:GetAngles()
            if not phys:IsMotionEnabled() or vel:LengthSqr() <= 30 then return false end
            phys:SetAngles(Angle(0, angles.y, 0)) -- Keep it upright
            phys:SetVelocity(vel)
        end
        self:NextThink(CurTime())
        return true
    end

    hook.Add("PlayerSwitchWeapon", "BananaPlayerSwitchWeapon", function(player)
        if player:GetNW2Bool("BananaIsSlipping", false) then
            return true -- prevent weapon switching while slipping
        end
    end)

    hook.Add("Move", "BananaMove", function(ply, mv)
        if ply:GetNW2Bool("BananaIsSlipping", false) then -- this prevents players gaining velocity and clipping into areas.
            mv:SetVelocity(vector_origin)
            mv:SetMaxSpeed(0)
            mv:SetMaxClientSpeed(0)
            return true
        end
    end)

    hook.Add("PlayerSpawn", "BananaPlayerSpawn", function(ply)
        if ply:GetNW2Bool("BananaIsSlipping", false) then
            ply:SetNW2Bool("BananaIsSlipping", false)
            SetPlayerSlipping(ply, false, false)
        end
    end)

    hook.Add("TTTOnCorpseCreated", "BananaTTTOnCorpseCreated", function(rag, ply)
        if IsValid(rag) then
            if IsValid(ply) then
                ply.tttCorpse = rag
            end
            if not ply:GetNW2Bool("BananaIsExtreme", false) then
                BananaApplyRagdollPhysics(rag)
            end
        end
    end)
elseif CLIENT then
    hook.Add("CreateClientsideRagdoll", "BananaCreateClientsideRagdoll", function(target, ragdoll)
        if not IsValid(target) or not target:IsPlayer() or not IsValid(ragdoll) or not target:GetNW2Bool("BananaIsSlipping", false) or target:GetNW2Bool("BananaIsExtreme", false) then return end
        BananaApplyRagdollPhysics(ragdoll)
    end)

    local offset3rdPerson = Vector(0, 0, 10)
    net.Receive("banana_slipping_status", function(len, ply)
        local slipping = net.ReadBool()
        local thirdPersonEnabled = net.ReadBool()
        if slipping then
            if thirdPersonEnabled then
                hook.Add("CalcView", "BananaCalcView", function(ply, pos, angles, fov)
                    if IsValid(ply) then
                        local view = {
                            origin = pos - angles:Forward() * 100 + offset3rdPerson,
                            angles = angles,
                            fov = fov
                        }
                        return view
                    end
                end)
                hook.Add("CalcViewModelView", "BananaCalcViewModelView", function(weapon, vm, oldPos, oldAng, pos, ang)
                    return vector_origin, angle_zero -- Move viewmodel offscreen
                end)
                hook.Add("PrePlayerDraw", "BananaPrePlayerDraw", function(ply)
                    if ply == LocalPlayer() then
                        return true -- hide the player client sided
                    end
                end)
            end
            hook.Add("ShouldDisableLegs", "BananaShouldDisableLegs", function() -- Compatability with the addon Gmod Legs 3
                return true
            end)
        else
            hook.Remove("CalcView", "BananaCalcView")
            hook.Remove("CalcViewModelView", "BananaCalcViewModelView")
            hook.Remove("PrePlayerDraw", "BananaPrePlayerDraw")
            hook.Remove("ShouldDisableLegs", "BananaShouldDisableLegs")
        end
    end)

    net.Receive("banana_do_npc_ragdoll", function()
        local target = net.ReadEntity()
        local ragdollTime = net.ReadUInt(6)
        local ragdollExtreme = net.ReadBool()
        if not IsValid(target) or not target:IsNPC() then return end
        local ragdoll = target:BecomeRagdollOnClient()
        ragdoll:SetupBones()
        timer.Simple(ragdollTime, function()
            if not IsValid(ragdoll) or not IsValid(target) then return end
            if target:Health() > 0 then
                ragdoll:Remove()
            end
        end)
        if not IsValid(ragdoll) then return end
        local phys = ragdoll:GetPhysicsObject()
        if not IsValid(phys) then return end
        local boneIndex = ragdoll:LookupBone("ValveBiped.Bip01_L_Foot") -- Left foot
        if boneIndex then
            local physBone = ragdoll:TranslateBoneToPhysBone(boneIndex)
            local physObj = ragdoll:GetPhysicsObjectNum(physBone)
            if IsValid(physObj) then
                if ragdollExtreme then
                    physObj:ApplyForceCenter(Vector(0, 0, 200000) + target:GetForward() * 15000) -- Forward and upwards
                else
                    physObj:ApplyForceCenter(Vector(0, 0, 10000) + target:GetForward() * 15000) -- Forward and upwards
                end
            end
        end
        if ragdollExtreme then
            phys:ApplyForceOffset(Vector(0, 0, 200000), target:GetPos() + target:GetForward() * 5)
        else
            phys:ApplyForceOffset(Vector(0, 0, 10000), target:GetPos() + target:GetForward() * 5)
        end
    end)
end