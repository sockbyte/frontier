--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ID = require(script.Parent.Parent.ItemTypes)

type ItemData = ID.ItemData

local eggDir = ReplicatedStorage.SharedAssets.Egg

local Eggs : {[string] : ItemData} = {
	["Candy"] = {
		Name="Candy", --Must be a string
		Type="Egg", 
		IsForSale = true, 
		Price = 1000,
		RobuxPrice = 49,
		Model = eggDir["Candy Egg"],
		
		ProductId = 3554029191,

		ItemList = {
			["Carrot Cake"] =12,
			["Chocolate"] =22,
			["Cookie"] =22,
			["Ice Cream"] =22,
			["Smores"] =22,
		} --Cases should have an ItemList
	},
	["Colorful"] = {
		Name="Colorful",
		Type="Egg", 
		IsForSale = true,
		Model = eggDir["Colorful Egg"],
		Price = 200,
		RobuxPrice = 9,
		
		ProductId = 3554029053,
		
		ItemList = {
			["Black"] = 1,
			["Blue"] = 1,
			["Green"] = 1,
			["Pink"] = 1,
			["Purple"] = 1,
			["Red"] = 1,
			["White"] = 1,
			["Yellow"] = 1,	
		},
	},
	["Pastel"] = {
		Name="Pastel",
		Type="Egg", 
		IsForSale = true, 
		Model = eggDir["Pastel Egg"], 
		Price = 600,
		RobuxPrice = 29,
		
		ProductId =3554029270 ,
		
		ItemList = {
			["BabyBlue Pastel"] = 1,
			["Blush Pastel"] = 1,
			["Coral Red Pastel"] = 1,
			["Mint Green Pastel"] = 1,
			["Pale Yellow Pastel"] = 1,
			["Periwinkle Pastel"] = 1,
		}, 
	},
	["Metallic"] = {
		Name="Metallic", 
		Type="Egg", 
		IsForSale = false,
		Model = eggDir["Metallic Egg"], 
		Price = 400,
		RobuxPrice = 19,
		
		ProductId = 3554021371,
		
		ItemList = {
			["Robot"] = 8,
			["Black Metallic"] = 11.5,
			["Blue Metallic"] = 11.5,
			["Green Metallic"] = 11.5,
			["Pink Metallic"] = 11.5,
			["Purple Metallic"] = 11.5,
			["Red Metallic"] = 11.5,
			["White Metallic"] = 11.5,
			["Yellow Metallic"] = 11.5,	
		},
	},
	["Neon"] = {
		Name="Neon", 
		Type="Egg", 
		IsForSale = false, 
		Model = eggDir["Neon Egg"], 
		Price = 750,
		RobuxPrice = 35,
		
		ProductId = 3554028968,
		
		ItemList = {
			["Blue Neon"] = 1,
			["Green Neon"] = 1,
			["Pink Neon"] = 1,
			["Purple Neon"] = 1,
			["Red Neon"] = 1,
			["White Neon"] = 1,
			["Yellow Neon"] = 1,		
		},
	}
}

Eggs.ClassDescriptor = "Egg"

return Eggs
