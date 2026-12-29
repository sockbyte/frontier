local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ItemTypes = require(script.Parent:WaitForChild("ItemTypes"))

local ItemData = {}

type ItemData = ItemTypes.ItemData

function ItemData:Get(name : string, itemType : string): ItemData?
	local directory = self[itemType]
	
	if directory then
		local dataForItem = directory[name]
		
		if dataForItem then
			return dataForItem
		else
			warn("Item not found "..tostring(name).." for class ".. tostring(itemType))
			return nil
		end
	else
		warn("No such directory ".. tostring(itemType))
		return nil
	end
end

function ItemData:GetKey<K>(name : string, key : K & keyof<ItemData>, itemType : string, disableWarn : boolean?): index<ItemData,K>?
	local directory = self[itemType]

	if directory then
		local dataForItem = directory[name]

		if dataForItem and dataForItem[key] then
			return dataForItem[key]
		else
			if not disableWarn then
				warn("Data not found "..tostring(name).." for class ".. tostring(itemType) .. " with key "..tostring(key))
				warn(debug.traceback())	
			end
			return nil
		end
	else
		warn("No such directory ".. tostring(itemType))
	end
end

function ItemData:GetAllFromDirectory(directoryName : string): {[string]:ItemData}?
	if self[directoryName] then
		return self[directoryName]
	else
		warn("No such directory: "..tostring(directoryName))
		return nil
	end
end

function ItemData:GetAllNamesFromDirectory(directoryName : string): {string}
	local newTable = {}

	if self[directoryName] then
		for k,v in self[directoryName] do
			table.insert(newTable,k)
		end
	else
		warn("No such directory: "..tostring(directoryName))
		return nil
	end

	return newTable
end

function ItemData:GetAllNamesFromDirectoryWithKey(directoryName : string, key : string, value : string)
	local newTable = {}
	
	if self[directoryName] then
		for k,v in self[directoryName] do
			if v[key] and v[key] == value then
				table.insert(newTable,k)
			end
		end
	else
		warn("No such directory: "..tostring(directoryName))
		return nil
	end
	
	return newTable
end

local validItemTypes = {"Generic","Bunny","Arrow","Title","Egg"}

function ItemData:IsValidDirectory(name : string): boolean
	if table.find(validItemTypes,name) then
		return true
	else
		return false
	end
end

function ItemData:DoesItemExist(name : string, itemType : string): boolean
	local directory = self[itemType]

	if directory then
		local dataForItem = directory[name]

		if dataForItem then
			return true
		else
			return false
		end
	else
		return false
	end
end

function ItemData:Init()
	for _,v in script:GetChildren() do
		if v:IsA("ModuleScript") then
			local data = require(v)
			self[data.ClassDescriptor] = data
			
			data.ClassDescriptor = nil --So we don't end up sending this back as an item
		end
	end
	
	local autoOPFolder = ReplicatedStorage.SharedAssets.Bunnies.AutoOp
	
	for _,bunnyModel in ipairs(autoOPFolder:GetDescendants()) do
		if bunnyModel:IsA("Model") then
			
			self["Bunny"][bunnyModel.Name] = {
				Name=bunnyModel.Name, 
				Type="Bunny", 
				IsForSale = false, 
				Model = bunnyModel, 
			}
			
		end
	end
end

ItemData:Init()

return ItemData
