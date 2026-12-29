--!strict

local ID = require(script.Parent.Parent.ItemTypes)

type ItemData = ID.ItemData

local Generic : {[string] : ItemData} = {
	["GenericItem"] = {
		Name="ErrorItemName", --Must be a string
		Type="Generic", 
		IsForSale = false, --if the player is able to buy it 
		Model = nil, -- Instance, model.
		
		Price = 99999, --Optional ONLY if is a devProduct or isForSale = false

		ItemList = {}, --Cases should have an ItemList
	}
}

Generic.ClassDescriptor = "Generic"

return Generic
