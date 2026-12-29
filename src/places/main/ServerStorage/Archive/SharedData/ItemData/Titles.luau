--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ID = require(script.Parent.Parent.ItemTypes)

type ItemData = ID.ItemData

local Titles : {[string] : ItemData} = {
	["Angel"] = {
		Name="Angel", 
		Type="Title", 
		IsForSale = false, 
		
		DisplayColor = Color3.new(1, 1, 1)
	},
	
	["VIP"] = {
		Name="VIP", 
		Type="Title", 
		IsForSale = false, 

		DisplayColor = Color3.new(0.737255, 0.690196, 0.172549)
	}
}

Titles.ClassDescriptor = "Title"

return Titles
