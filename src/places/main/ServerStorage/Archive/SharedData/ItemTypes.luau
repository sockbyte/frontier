export type ItemType = "Generic" | "Bunny" | "Arrow" | "Title" | "Egg"

export type ItemData = {
	Name : string,
	Type : ItemType,
	IsForSale : boolean,
	Model :  Instance | Model?,
	Price : number?,
	ItemList : {[string]: number}?,
	
	ProductId : number?,
	
	--Titles
	DisplayColor : Color3?
}

return {}