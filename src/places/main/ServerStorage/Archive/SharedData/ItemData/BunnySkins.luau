--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ID = require(script.Parent.Parent.ItemTypes)

local Bunnies = ReplicatedStorage.SharedAssets.Bunnies

type ItemData = ID.ItemData

local BunnySkins : {[string] : ItemData} = {
	["Default"] = {
		Name="Default", 
		Type="Bunny", 
		IsForSale = false, 
		Model = Bunnies.Starter, 
	},
	
	["Angel"] = {
		Name="Default", 
		Type="Bunny", 
		IsForSale = false, 
		Model = Bunnies.Special.Angel,
    },

	["Robot"] = {
		Name="Default", 
		Type="Bunny", 
		IsForSale = false, 
		Model = Bunnies.Robot,
    },

	["Mushroom"] = {
		Name="Default", 
		Type="Bunny", 
		IsForSale = false, 
		Model = Bunnies.Mushroom,	
	},
	
	["GentleHop"] = {
		Name="Default", 
		Type="Bunny", 
		IsForSale = false, 
		Model = Bunnies.GentleHop,
	}
}

BunnySkins.ClassDescriptor = "Bunny"

return BunnySkins
