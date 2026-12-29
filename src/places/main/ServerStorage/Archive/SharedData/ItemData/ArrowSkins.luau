--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ID = require(script.Parent.Parent.ItemTypes)

local Arrows = ReplicatedStorage.SharedAssets.Arrows

type ItemData = ID.ItemData

local ArrowSkins : {[string] : ItemData} = {
	["Default"] = {
		Name="Default", 
		Type="Arrow", 
		IsForSale = false, 
		Model = Arrows.AimArrow, 
	},
	
	["Angel"] = {
		Name="Angel", 
		Type="Arrow", 
		IsForSale = false, 
		Model = Arrows.AngelAimArrow, 
	}
}

ArrowSkins.ClassDescriptor = "Arrow"

return ArrowSkins
