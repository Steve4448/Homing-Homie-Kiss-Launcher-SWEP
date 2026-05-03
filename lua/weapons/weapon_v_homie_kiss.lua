if SERVER then
    AddCSLuaFile()
    CreateConVar("v_homie_kiss_range", "2000", FCVAR_ARCHIVE, "The distance that the homie-launcher can lock on to and stay locked on to.")
    CreateConVar("v_homie_kiss_lockon_time", "0.3", FCVAR_ARCHIVE, "The time in seconds (can be fractional) before the target is locked-on.")
elseif CLIENT then
    SWEP.WepSelectIcon = surface.GetTextureID("weapons/vetes/v_homie_kiss.vtf")
    SWEP.IconOverride = "weapons/vetes/v_homie_kiss.vtf"
end

SWEP.PrintName = "Homing Homie Kiss Launcher"
SWEP.Author = "Vetes"
SWEP.Purpose = "It's okay to kiss your homies."
SWEP.Instructions = "Primary to fire a homing homie kiss!\nReload to reset target."
SWEP.ViewModel = "models/weapons/v_rpg.mdl"
SWEP.WorldModel = "models/weapons/w_rocket_launcher.mdl"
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
SWEP.UseHands = true

local function ValidTarget(ent)
    return IsValid(ent) and (ent:IsPlayer() or ent:IsNPC()) and ent:Health() > 0
end

function SWEP:SetupDataTables()
    self:NetworkVar("Entity", 0, "LockedTarget")
    self:NetworkVar("Int", 0, "HomieKissRange")
    self:NetworkVar("Float", 0, "HomieKissTime")
end

function SWEP:Initialize()
    self:SetHoldType("rpg")
    self:SetLockedTarget(NULL)
    self.LookingAt = nil
    self.LookStart = nil
    if SERVER then
        self:SetHomieKissRange(GetConVar("v_homie_kiss_range"):GetInt())
        self:SetHomieKissTime(GetConVar("v_homie_kiss_lockon_time"):GetFloat())
    end
end

function SWEP:Think()
    local owner = self:GetOwner()
    if not IsValid(owner) then return end

    local tr = owner:GetEyeTrace()
    local ent = tr.Entity
    if ValidTarget(ent) and self:GetLockedTarget() ~= ent and tr.HitPos:Distance(owner:GetShootPos()) <= self:GetHomieKissRange() then
        if not self.LookStart then
            self.LookStart = CurTime()
            self.LookingAt = ent
        elseif CurTime() - self.LookStart >= self:GetHomieKissTime() then
            if SERVER then
                if self:GetLockedTarget() == NULL then
                    self:SendWeaponAnim(ACT_VM_LOWERED_TO_IDLE)
                    self:SetNextPrimaryFire(CurTime() + 0.3)
                end
                self:SetLockedTarget(ent)
                owner:ChatPrint("Target locked!")
            end
        end
    else
        self.LookStart = nil
        self.LookingAt = nil
    end
    if SERVER and IsValid(self:GetLockedTarget()) and owner:GetPos():Distance(self:GetLockedTarget():GetPos()) > self:GetHomieKissRange() then
        self:SetLockedTarget(NULL)
        self:SendWeaponAnim(ACT_VM_IDLE_LOWERED)
    end
end

function SWEP:PrimaryAttack()
    local owner = self:GetOwner()
    if not IsValid(owner) then return end
    owner:SetAnimation(PLAYER_ATTACK1)
    if not SERVER then return end
    if not ValidTarget(self:GetLockedTarget()) then
        owner:ChatPrint(string.format("No target locked! Look at a target for %.2f %s to lock on.", self:GetHomieKissTime(), self:GetHomieKissTime() == 1 and "second" or "seconds"))
        self:SetNextPrimaryFire(CurTime() + 0.5)
        return
    end
    self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
    self:SetNextPrimaryFire(CurTime() + 0.9)

    local ent = ents.Create("ent_v_homie_kiss")
    if not IsValid(ent) then return end
    ent:SetPos(owner:GetShootPos() + owner:EyeAngles():Forward() * 16)
    ent:SetAngles(owner:EyeAngles())
    ent:SetOwner(owner)
    ent:Spawn()
    ent:SetTarget(self:GetLockedTarget())
    ent:EmitSound("weapons/rpg/rocketfire1.wav", 75, 200)
end

function SWEP:SecondaryAttack()
    return
end

function SWEP:Reload()
    local owner = self:GetOwner()
    if not IsValid(owner) then return end
    if self:GetLockedTarget() ~= NULL then
        self:SetLockedTarget(NULL)
        self.LookStart = nil
        self.LookingAt = nil
        if not SERVER then return end
        self:SendWeaponAnim(ACT_VM_IDLE_LOWERED)
        owner:ChatPrint("Target reset.")
    end
end

function SWEP:Holster(wep)
    self:SetLockedTarget(NULL)
    self.LookStart = nil
    self.LookingAt = nil
    return true
end

function SWEP:Deploy()
    if not SERVER then return end
    local owner = self:GetOwner()
    if not IsValid(owner) then return end
    self:SendWeaponAnim(ACT_VM_IDLE_LOWERED)
    owner:SetNWInt("VHomieKissCount", owner:GetPData("VHomieKissCount", 0))
    return true
end

function SWEP:OnRemove()
    self:SetLockedTarget(NULL)
    self.LookStart = nil
    self.LookingAt = nil
end

if CLIENT then
    -- Draw wireframe cube around target
    local TARGET_LOCKING_COLOR = Color(255, 255, 0)
    local TARGET_LOCKED_COLOR = Color(255, 0, 0)
    hook.Add("PostDrawOpaqueRenderables", "VHomieKissPostDrawOpaqueRenderables", function()
        local ply = LocalPlayer()
        if not IsValid(ply) then return end

        local wep = ply:GetActiveWeapon()
        if not IsValid(wep) or wep:GetClass() ~= "weapon_v_homie_kiss" then return end

        local lockedTarget = wep:GetLockedTarget()
        if wep.LookingAt and wep.LookStart and IsValid(wep.LookingAt) and wep.LookingAt ~= lockedTarget then
            TARGET_LOCKING_COLOR.g = math.min(255, math.max(0, 255 - (CurTime() - wep.LookStart) * (255 / wep:GetHomieKissTime())))
            render.SetColorMaterial()
            render.DrawWireframeBox(wep.LookingAt:GetPos(), wep.LookingAt:GetAngles(), wep.LookingAt:OBBMins(), wep.LookingAt:OBBMaxs(), TARGET_LOCKING_COLOR, true)
        end

        if IsValid(lockedTarget) then
            render.SetColorMaterial()
            render.DrawWireframeBox(lockedTarget:GetPos(), lockedTarget:GetAngles(), lockedTarget:OBBMins(),lockedTarget:OBBMaxs(), TARGET_LOCKED_COLOR, true)
        end
    end)

    -- Show kiss counts
    local KISS_COLOR = Color(255,100,200)
    local KISS_COLOR_BG = Color(0, 0, 0, 150)
    local KISS_POS_OFFSET = Vector(0, 0, 50)
    function SWEP:DrawHUD()
        local ply = LocalPlayer()
        if not IsValid(ply) then return end

        draw.SimpleTextOutlined(
            "Your Homie Kisses: " .. ply:GetNWInt("VHomieKissCount", 0),
            "Trebuchet24",
            ScrW() * 0.5, ScrH() - 100,
            KISS_COLOR,
            TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER,
            1,
            KISS_COLOR_BG
        )
    end
    -- Show kiss count to people looking at them if they're holding the swep.
    hook.Add("HUDPaint", "VHomieKissHUDPaint", function()
        local ply = LocalPlayer()
        if not IsValid(ply) then return end

        local tr = ply:GetEyeTrace()
        if not IsValid(tr.Entity) or not tr.Entity:IsPlayer() then return end
        local target = tr.Entity

        local wep = target:GetActiveWeapon()
        if not (IsValid(wep) and wep:GetClass() == "weapon_v_homie_kiss") then return end

        local scr = (target:GetPos() + KISS_POS_OFFSET):ToScreen()

        draw.SimpleTextOutlined(
            "Homie Kisses: " .. target:GetNWInt("VHomieKissCount", 0),
            "Trebuchet18",
            scr.x, scr.y,
            KISS_COLOR,
            TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER,
            1,
            KISS_COLOR_BG
        )
    end)
end
