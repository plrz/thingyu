-- Connected Discord-Github
-- @zikkiea on Discord // @Saphioxa on Roblox

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Assets = ReplicatedStorage:WaitForChild("Assets")
local Scripts = ReplicatedStorage:WaitForChild("Scripts")
local Sounds = Assets:WaitForChild("Sounds")

local LocalPlayer = Players.LocalPlayer
local mouse = LocalPlayer:GetMouse()
local camera = workspace.CurrentCamera

local ButtonsFuncs = require(Scripts.ButtonsFuncs)

local function DrawRay(origin, direction, hitPosition)
	local distance = (hitPosition - origin).Magnitude

	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(0, 0, 255)
	part.Size = Vector3.new(0.1, 0.1, distance)
	part.CFrame = CFrame.new(origin, hitPosition) * CFrame.new(0, 0, -distance / 2)
	part.Parent = workspace

	Debris:AddItem(part, 0.05)
end

local function Reflect(direction: Vector3, normal: Vector3)
	return direction - 2 * direction:Dot(normal) * normal
end

local function PlaySFX(
	SoundTemplate: Sound,
	Parent: Instance?,
	Properties: SoundProperties?
): Sound?
	if not SoundTemplate or not SoundTemplate:IsA("Sound") then
		warn("[PlaySFX] SoundTemplate inválido")
		return nil
	end

	Parent = Parent or workspace

	local soundClone = SoundTemplate:Clone()
	soundClone.Parent = Parent

	if Properties then
		for property, value in pairs(Properties) do
			if soundClone[property] ~= nil then
				soundClone[property] = value
			else
				warn(`[PlaySFX] Property '{property}' does not exist in Sound.`)
			end
		end
	end

	soundClone:Play()

	local lifetime = (soundClone.TimeLength > 0 and soundClone.TimeLength or 5) + 0.1
	Debris:AddItem(soundClone, lifetime)

	return soundClone
end

-- Handles shooting & button presses (activates platforms)
local function HandleShoot(RayResult)
	if RayResult.Instance.Parent:GetAttribute("Button") then
		local Button = RayResult.Instance.Parent
		if Button:FindFirstChild("RedPart") then
			if Button:GetAttribute("Activated") then
				return
			end
			Button:SetAttribute("Activated", true)
			local part = Button.RedPart
			local depth = 0.12
			part.Color = Color3.fromRGB(111, 111, 111)
			TweenService:Create(
				part,
				TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{
					CFrame = part.CFrame + (-part.CFrame.RightVector * depth)
				}
			):Play()
			PlaySFX(Sounds.ButtonActivated, Button.RedPart)
		end
		if ButtonsFuncs[Button:GetAttribute("Number")] then
			pcall(function()
				ButtonsFuncs[Button:GetAttribute("Number")](Button)
			end)
		end
	end
end

type SoundProperties = {
	[string]: any
}

local LaserGun = {}
LaserGun.__index = LaserGun

export type LaserGun = typeof(setmetatable({} :: {
	Tool : Tool
}, LaserGun))

function LaserGun:Ray()
	local Muzzle = self.Tool.Handle:FindFirstChild("Muzzle")
	if not Muzzle then
		warn("No Muzzle Found.")
		return
	end

	local mouseRay = camera:ScreenPointToRay(mouse.X, mouse.Y)
	local rayOrigin = Muzzle.WorldPosition
	local rayDirection = mouseRay.Direction.Unit * 1000

	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { self.Tool.Parent }
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	
	local Bounce = false

	local result = workspace:Raycast(rayOrigin, rayDirection, raycastParams)
	
	PlaySFX(Sounds.Shoot, Muzzle)
	
	if not result then
		DrawRay(rayOrigin, rayDirection)
		return
	end

	DrawRay(rayOrigin, rayDirection, result.Position)
	
	if result.Instance then
		if result.Instance.Material == Enum.Material.Glass then
			Bounce = true
		end
		HandleShoot(result)
	end
	
	if Bounce then

		local reflectDir = Reflect(rayDirection.Unit, result.Normal)
		local bounceOrigin = result.Position
		local bounceDistance = 800

		local bounceResult = workspace:Raycast(
			bounceOrigin,
			reflectDir * bounceDistance,
			raycastParams
		)
		
		print(bounceResult)
		
		if bounceResult then
			if bounceResult.Instance then
				HandleShoot(bounceResult)
			end
			DrawRay(bounceOrigin, reflectDir * bounceDistance, bounceResult.Position)
		else
			DrawRay(bounceOrigin, reflectDir * bounceDistance)
		end
	end
end

function LaserGun:CheckCanShoot()
	if not self.Stats.Equipped then
		return false
	end
	if self.Stats.ActiveCooldown then
		return false
	end
	return true
end

function LaserGun:Shoot()
	if not self:CheckCanShoot() then
		return
	end
	self:Ray()
	self.Stats.ActiveCooldown = true
	task.delay(self.Stats.Cooldown, function()
		self.Stats.ActiveCooldown = false
	end)
end

function LaserGun:Equip()
	self.Stats.Equipped = true
	
end

function LaserGun:Unequip()
	self.Stats.Equipped = false
end

function LaserGun:Init()
	if not self.conns then
		self.conns = {}
	end
	if not self.Tool then
		warn("No Tool Found.")
		return
	end
	self.conns["Equip"] = LocalPlayer:GetAttributeChangedSignal("LaserGunInit"):Connect(function()
		self.Hum:EquipTool(self.Tool)
		self:Equip()
	end)
	--[[
	self.conns["Input"] = UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			self:Shoot()
		elseif input.KeyCode == Enum.KeyCode.One then
			if self.Stats.Equipped then
				self.Hum:UnequipTools()
				self:Unequip()
			else
				self.Hum:EquipTool(self.Tool)
				self:Equip()
			end
		end
	end)
	--]]
	self.conns["Active"] = self.Tool.Activated:Connect(function()
		self:Shoot()
	end)
	self.conns["Unequip"] = self.Tool.Unequipped:Connect(function()
		self:Unequip()
	end)
	self.conns["Destroy"] = self.Tool.Destroying:Connect(function()
		self:Destroy()
	end)
end

function LaserGun:Destroy()
	if self.conns then
		for key, conn in pairs(self.conns) do
			conn:Disconnect()
			self.conns[key] = nil
		end
	end
	if self.Tool then
		self.Tool:Destroy()
		self.Tool = nil
	end
end

function LaserGun.new(Owner : Model, tool : Tool)
	local self = setmetatable({
		Tool = tool,
		Owner = Owner,
		camera = workspace.CurrentCamera,
		conns = {},
		Hum = Owner:WaitForChild("Humanoid"),
		Stats = {
			Equipped = false,
			Cooldown = 0.5,
			ActiveCooldown = false,
		}
	}, LaserGun)
	
	self:Init()

	return self
end

return LaserGun
