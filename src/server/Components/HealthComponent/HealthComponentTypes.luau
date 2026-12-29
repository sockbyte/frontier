export type Connection = {
	Disconnect: (self: Connection) -> (),
	Destroy: (self: Connection) -> (),
	Connected: boolean,
}

export type Signal<T...> = {
	Fire: (self: Signal<T...>, T...) -> (),
	FireDeferred: (self: Signal<T...>, T...) -> (),
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	DisconnectAll: (self: Signal<T...>) -> (),
	GetConnections: (self: Signal<T...>) -> { Connection },
	Destroy: (self: Signal<T...>) -> (),
	Wait: (self: Signal<T...>) -> T...,
}

export type damageTypeKeys = "brute" | "burn" | "tox" | "oxy"

export type damageTypes = {
	brute: number,
	burn: number,
	tox: number,
	oxy: number,
}

export type Limb = {
	totalHP: number,
	vital: boolean?,

	-- what this module adds
	hp: number, -- Removed optional, always initialized
	dmgTypes: damageTypes, -- Removed optional, always initialized
}

export type HealthSchematic = {
	Limbs: { [string]: Limb },
}

export type HealthData = {
	Alive: boolean,
	TotalHP: number,
	HP: number,
	Limbs: { [string]: Limb },
	DysfunctionalOrgans: { string },
}

export type HealthComponent = {
	Instance: Instance,
	Data: HealthData,
	Chems: { [any]: any },
	OrganDestroyed: Signal<string>,
	OrganFixed: Signal<string>,
	LimbDestroyed: Signal<string>,
	LimbHPChanged: Signal<string, number, number>, -- limb name, new HP, change
	Died: Signal<>,
	UpdateCallback: ((HealthData) -> ())?,
	Janitor: any,

	Construct: (self: HealthComponent) -> (),
	Start: (self: HealthComponent) -> (),
	UpdateStatsCallback: (self: HealthComponent, callback: ((HealthData) -> ())?) -> (),
	OnDeath: (self: HealthComponent) -> (),
	Stop: (self: HealthComponent) -> (),
	DestroyOrgan: (self: HealthComponent, limb: string, organName: string) -> (),
	HasLimb: (self: HealthComponent, limbName: string) -> boolean,
	FixOrgan: (self: HealthComponent, organName: string) -> (),
	TakeDamage: (self: HealthComponent, limbName: string?, amount: number, dmgType: damageTypeKeys?) -> number?,
	HealDamage: (self: HealthComponent, limbName: string?, amount: number, dmgType: damageTypeKeys?) -> number?,
}

return {}
