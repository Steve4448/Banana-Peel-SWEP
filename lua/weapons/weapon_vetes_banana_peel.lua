if SERVER then
    AddCSLuaFile()
    SWEP.MaxEntities = CreateConVar("banana_peel_max_entities", "3", FCVAR_ARCHIVE, "The maximum amount of bananas a player can have spawned at once.")
elseif CLIENT then
    SWEP.WepSelectIcon = surface.GetTextureID("weapons/vetes/weapon_banana_peel.vtf")
    SWEP.IconOverride = "weapons/vetes/weapon_banana_peel.vtf"
    SWEP.Icon = "weapons/vetes/weapon_banana_peel.vtf"
    killicon.Add("vetes_banana_peel", "weapons/vetes/killicon_banana_peel", Color(255, 255, 255, 255))
end

SWEP.PrintName = "Banana Peel Thrower"
SWEP.Author = "Vetes"
SWEP.Purpose = "Throws a banana peel on the ground to make people slip!"
SWEP.Instructions = "Primary to throw a banana peel."
SWEP.ViewModel = Model("models/vetes/banana_peel.mdl")
SWEP.WorldModel = Model("models/vetes/banana_peel.mdl")
SWEP.Weight = 5
SWEP.Slot = 0
SWEP.SlotPos = 10
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true
SWEP.Category = "Vetes' SWeps"
SWEP.Spawnable = true
SWEP.AdminSpawnable = true
SWEP.HoldType = "grenade"
SWEP.UseHands = true

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"
SWEP.Primary.Delay = 3

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"
SWEP.Secondary.Delay = 3

-- ttt support
if engine.ActiveGamemode() == "terrortown" then
    SWEP.Base = "weapon_tttbase"
    SWEP.Kind = WEAPON_EQUIP
    SWEP.WeaponID = AMMO_NONE
    SWEP.CanBuy = {ROLE_TRAITOR}
    SWEP.EquipMenuData = {
        type = "Weapon",
        desc = "Allows you to plant some bananas for players to slip\non and take damage."
    }
    SWEP.LimitedStock = true
    SWEP.AutoSpawnable = false
    SWEP.InLoadoutFor = nil
    SWEP.AllowDrop = true
    SWEP.IsSilent = false
    SWEP.NoSights = true
end

function SWEP:Initialize()
    self:SetHoldType(self.HoldType)
end

function SWEP:PrimaryAttack()
    self:SetNextPrimaryFire(CurTime() + self.Primary.Delay)
    if CLIENT then return end
    local owner = self:GetOwner()
    if not IsValid(owner) then return end
    local bananaPeel = ents.Create("vetes_banana_peel")
    if not IsValid(bananaPeel) then return end
    self:SendWeaponAnim(ACT_VM_PULLBACK_LOW) -- TODO

    local activeBananas = owner:GetVar("active_banana_peels")
    if not activeBananas then activeBananas = {} end
    local bananaPos = 1
    local oldestSpawnTime = CurTime()
    for idx = 1, self.MaxEntities:GetInt() do
        local banana = activeBananas[idx]
        if not IsValid(banana) or not banana.SpawnTime then
            bananaPos = idx
            break
        end
        if banana.SpawnTime < oldestSpawnTime then
            oldestSpawnTime = banana.SpawnTime
            bananaPos = idx
        end
    end
    if IsValid(activeBananas[bananaPos]) then
        activeBananas[bananaPos]:Remove()
    end
    local ownerEyeAngles = owner:EyeAngles()
    bananaPeel.SpawnedBy = owner
    bananaPeel:SetAngles(ownerEyeAngles)
    bananaPeel:SetPos(owner:EyePos() - Vector(0, 0, 20) + ownerEyeAngles:Forward() * 10 + Vector(0, 0, 20))
    bananaPeel:Spawn()
    local bananaPhys = bananaPeel:GetPhysicsObject()
    if IsValid(bananaPhys) then
        bananaPhys:SetMass(25)
        bananaPhys:SetVelocity((self:GetAngles()):Forward() * 500)
        bananaPhys:Wake()
    end
    activeBananas[bananaPos] = bananaPeel
    owner:SetVar("active_banana_peels", activeBananas)
end

function SWEP:SecondaryAttack()
    self:SetNextSecondaryFire(CurTime() + self.Secondary.Delay)
end

if CLIENT then // some hacky stuff to make a regular model into a viewmodel/worldmodel
    local bananaBS = Vector(0.35, 0.35, 0.35) // Scale (1,1,1 is default size)
    local bananaBP = Vector(12, -6, -4) // Offset (x, y, z position)
    local bananaBA = Angle(0, 0, 0) // Rotation (x, y, z angles)
    function SWEP:PreDrawViewModel(vm)
        if vm:GetManipulateBoneScale(0).x != bananaBS.x then
            self:ManipulateBoneScaleH(vm, 0, bananaBS)
            self:ManipulateBonePositionH(vm, 0, bananaBP)
            self:ManipulateBoneAnglesH(vm, 0, bananaBA)
        end
    end

    function SWEP:ManipulateBoneScaleH(vm, bone, scale)
        if vm:GetBoneCount() <= bone then return end
        vm:ManipulateBoneScale(bone, scale)
    end

    function SWEP:ManipulateBonePositionH(vm, bone, pos)
        if vm:GetBoneCount() <= bone then return end
        vm:ManipulateBonePosition(bone, pos)
    end

    function SWEP:ManipulateBoneAnglesH(vm, bone, ang)
        if vm:GetBoneCount() <= bone then return end
        vm:ManipulateBoneAngles(bone, ang)
    end

    local bananaOffsetVec = Vector(5, -1, 6)
    local bananaOffsetAng = Angle(180, 0, 0)
    function SWEP:DrawWorldModel()
        local owner = self:GetOwner()
        if not IsValid(owner) then self:DrawModel() return end
        
        local boneid = owner:LookupBone("ValveBiped.Bip01_R_Hand")
        if not boneid then return end

        local matrix = owner:GetBoneMatrix(boneid)
        if not matrix then return end

        local newPos, newAng = LocalToWorld(bananaOffsetVec, bananaOffsetAng, matrix:GetTranslation(), matrix:GetAngles())

        if not IsValid(self.BananaWorldModel) then
            self.BananaWorldModel = ClientsideModel(self.WorldModel)
            self.BananaWorldModel:SetNoDraw(true)
            self.BananaWorldModel:SetupBones()
        end
        self.BananaWorldModel:SetPos(newPos)
        self.BananaWorldModel:SetAngles(newAng)

        self.BananaWorldModel:DrawModel()
    end

    function SWEP:OnRemove()
        if self.BananaWorldModel and IsValid(self.BananaWorldModel) then
            self.BananaWorldModel:Remove()
        end
        self:Holster()
    end

    function SWEP:Holster()
        if IsValid(self:GetOwner()) then
            local vm = self:GetOwner():GetViewModel()
            if IsValid(vm) then
                self:ManipulateBoneScaleH(vm, 0, Vector(1, 1, 1))
                self:ManipulateBonePositionH(vm, 0, Vector(0, 0, 0))
                self:ManipulateBoneAnglesH(vm, 0, Angle(0, 0, 0))
                --[[for i = 0, vm:GetBoneCount() do
                    vm:ManipulateBoneScale(i, Vector(1, 1, 1))
                    vm:ManipulateBoneAngles(i, Angle(0, 0, 0))
                    vm:ManipulateBonePosition(i, Vector(0, 0, 0))
                end]]
            end
        end

        return true
    end
end