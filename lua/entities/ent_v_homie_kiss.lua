if SERVER then
    AddCSLuaFile()
    util.AddNetworkString("v_homie_kiss")
end

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Homing Homie Kiss"
ENT.Spawnable = false
ENT.AdminSpawnable = false
ENT.PhysgunDisabled = true
ENT.DoNotDuplicate = true
ENT.DisableDuplicator = true
local KISS_SOUND = "weapons/vetes/homie-kiss.mp3"
local HOMING_ACCEL = 2200
local PROJECTILE_SPEED = 600
local KISS_COLOR = Color(255,100,200)

function ENT:Initialize()
    self:DrawShadow(false)
    if SERVER then
        self:SetModel("models/hunter/blocks/cube025x025x025.mdl")
        self:PhysicsInit(SOLID_VPHYSICS)
        self:SetMoveType(MOVETYPE_VPHYSICS)
        self:SetSolid(SOLID_VPHYSICS)
        self:SetCollisionGroup(COLLISION_GROUP_PROJECTILE)
        local phys = self:GetPhysicsObject()
        if IsValid(phys) then
            phys:Wake()
            phys:SetMass(1)
            phys:EnableDrag(false)
            phys:EnableGravity(false)
            phys:SetVelocity(self:GetForward() * PROJECTILE_SPEED)
        end
        self.Target = nil
        self.SpawnTime = CurTime()
        self.NextHoming = 0
        util.SpriteTrail(self, 0, KISS_COLOR, false, 32, 64, 1, .05, "trails/love")
    end
end


function ENT:SetTarget(ent)
    if SERVER and IsValid(ent) and (ent:IsPlayer() or ent:IsNPC()) then
        self.Target = ent
    end
end


local function ValidHomingTarget(ent)
    return IsValid(ent) and (ent:IsPlayer() or ent:IsNPC()) and ent:Health() > 0
end

function ENT:Think()
    if SERVER then
        if CurTime() - self.SpawnTime > 10 then
            SafeRemoveEntity(self)
            return
        end
        if CurTime() >= self.NextHoming then
            self.NextHoming = CurTime() + 0.075
            local phys = self:GetPhysicsObject()
            if IsValid(phys) and ValidHomingTarget(self.Target) then
                local vel = phys:GetVelocity()
                local dir = vel:GetNormalized()
                local aim = (self.Target:LocalToWorld(self.Target:OBBCenter()) - self:GetPos()):GetNormalized()
                local newDir = (dir + aim * (HOMING_ACCEL / 1000)):GetNormalized()
                phys:SetVelocity(newDir * PROJECTILE_SPEED)
            end
            self:NextThink(self.NextHoming)
        end
    end
end

function ENT:PhysicsCollide(data, phys)
    if self.HasCollided then return end
    self.HasCollided = true

    timer.Simple(0, function()
        if not IsValid(self) then return end
        self:SetMoveType(MOVETYPE_NONE)
        self:SetSolid(SOLID_NONE)
        self:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
        --phys:EnableMotion(false)
    end)

    local hitEnt = data.HitEntity
    local owner = self:GetOwner()
    if IsValid(owner) and ValidHomingTarget(hitEnt) then
        self:EmitSound(KISS_SOUND, 75, 100 + math.random(0, 20))
        if hitEnt:IsPlayer() then
            hitEnt:ChatPrint("You were homie-kissed by " .. owner:Nick() .. "!")
            owner:ChatPrint("You homie-kissed " .. hitEnt:Nick() .. "!")
            local totalKisses = owner:GetPData("VHomieKissCount", 0) + 1
            owner:SetPData("VHomieKissCount", totalKisses)
            owner:SetNWInt("VHomieKissCount", totalKisses)
        end
        net.Start("v_homie_kiss")
            net.WriteEntity(self)
            net.WriteEntity(hitEnt)
        --net.Broadcast()
        net.SendPVS(self:GetPos())
    end

    timer.Simple(2, function()
        if IsValid(self) then
            SafeRemoveEntity(self)
        end
    end)
end

function ENT:Draw(flags)
    --self:DrawModel(flags)
end

if CLIENT then
    net.Receive("v_homie_kiss", function()
        local kissEnt = net.ReadEntity()
        local ent = net.ReadEntity()
        if not IsValid(ent) or not IsValid(kissEnt) then return end
        local pos = kissEnt:GetPos()
        local emitter = ParticleEmitter(pos)
        if emitter then
            for i = 1, 25 do
                local particle = emitter:Add("trails/love", pos)
                if particle then
                    particle:SetVelocity(VectorRand() * 50)
                    particle:SetLifeTime(0)
                    particle:SetDieTime(1 + math.Rand(0.5, 1))
                    particle:SetStartAlpha(255)
                    particle:SetEndAlpha(0)
                    particle:SetStartSize(5)
                    particle:SetEndSize(10)
                    particle:SetColor(KISS_COLOR.r, KISS_COLOR.g, KISS_COLOR.b)
                    particle:SetGravity(Vector(0,0,0))
                    particle:SetCollide(false)
                end
            end
            emitter:Finish()
        end
    end)
end