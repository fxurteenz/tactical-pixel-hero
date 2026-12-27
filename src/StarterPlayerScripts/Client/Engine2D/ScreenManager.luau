--!strict
-- Screen & Modal Navigation Controller with isolated Fusion innerScopes (Zero Memory Leaks).
-- Mounts 1 active Screen inside ScreenUILayer (or TransitionLayer for Boot) and a Modal Stack inside ModalLayer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local Types = require(ReplicatedStorage.Shared.Types)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

type ScreenName = Types.ScreenName
type ModalName = Types.ModalName
type Scope = Fusion.Scope<typeof(Fusion)>

export type ScreenFactory = (scope: Scope, params: any) -> Instance
export type ModalFactory = (scope: Scope, params: any, closeSelf: () -> ()) -> Instance

export type ScreenManagerInstance = {
	RegisterScreen: (self: ScreenManagerInstance, name: ScreenName, factory: ScreenFactory) -> (),
	RegisterModal: (self: ScreenManagerInstance, name: ModalName, factory: ModalFactory) -> (),
	GoTo: (self: ScreenManagerInstance, name: ScreenName, params: any?, useFade: boolean?) -> (),
	OpenModal: (self: ScreenManagerInstance, name: ModalName, params: any?) -> (),
	CloseTopModal: (self: ScreenManagerInstance) -> (),
	CloseAllModals: (self: ScreenManagerInstance) -> (),
	GetCurrentScreen: (self: ScreenManagerInstance) -> ScreenName?,
	Destroy: (self: ScreenManagerInstance) -> (),
}

type ModalEntry = {
	name: ModalName,
	scope: Scope,
	root: Instance,
}

local ScreenManager = {}
ScreenManager.__index = ScreenManager

function ScreenManager.new(
	rootScope: Scope,
	screenUILayer: ScreenGui,
	modalLayer: ScreenGui,
	transitionLayer: ScreenGui
): ScreenManagerInstance
	local self = setmetatable({}, ScreenManager) :: any

	self._rootScope = rootScope
	self._screenLayer = screenUILayer
	self._modalLayer = modalLayer
	self._transitionLayer = transitionLayer

	self._screenFactories = {} :: { [ScreenName]: ScreenFactory }
	self._modalFactories = {} :: { [ModalName]: ModalFactory }

	self._currentScreenName = nil :: ScreenName?
	self._currentScreenScope = nil :: Scope?
	self._modalStack = {} :: { ModalEntry }
	self._isTransitioning = false

	-- Reusable fade curtain inside TransitionLayer
	local curtain = Instance.new("Frame")
	curtain.Name = "FadeCurtain"
	curtain.Size = UDim2.fromScale(1, 1)
	curtain.BackgroundColor3 = Theme.Colors.BackdropDark
	curtain.BackgroundTransparency = 1
	curtain.BorderSizePixel = 0
	curtain.ZIndex = 100
	curtain.Visible = false
	curtain.Parent = transitionLayer
	self._curtain = curtain

	return self :: ScreenManagerInstance
end

function ScreenManager:RegisterScreen(name: ScreenName, factory: ScreenFactory)
	self._screenFactories[name] = factory
end

function ScreenManager:RegisterModal(name: ModalName, factory: ModalFactory)
	self._modalFactories[name] = factory
end

function ScreenManager:_mountScreen(name: ScreenName, params: any?)
	local factory = self._screenFactories[name]
	assert(factory, "Screen not registered: " .. tostring(name))

	self:CloseAllModals()

	if self._currentScreenScope then
		self._currentScreenScope:doCleanup()
		self._currentScreenScope = nil
	end

	local screenScope = self._rootScope:innerScope()
	self._currentScreenScope = screenScope
	self._currentScreenName = name

	local parentLayer = if name == "Boot" then self._transitionLayer else self._screenLayer
	local instance = factory(screenScope, params)
	instance.Parent = parentLayer
end

function ScreenManager:GoTo(name: ScreenName, params: any?, useFade: boolean?)
	if self._isTransitioning then
		return
	end

	if not useFade then
		self:_mountScreen(name, params)
		return
	end

	self._isTransitioning = true
	local curtain = self._curtain :: Frame
	curtain.Visible = true
	curtain.BackgroundTransparency = 1

	local fadeIn = TweenService:Create(
		curtain,
		TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 0 }
	)
	fadeIn:Play()
	fadeIn.Completed:Wait()

	self:_mountScreen(name, params)

	local fadeOut = TweenService:Create(
		curtain,
		TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ BackgroundTransparency = 1 }
	)
	fadeOut:Play()
	fadeOut.Completed:Wait()

	curtain.Visible = false
	self._isTransitioning = false
end

function ScreenManager:OpenModal(name: ModalName, params: any?)
	local factory = self._modalFactories[name]
	assert(factory, "Modal not registered: " .. tostring(name))

	local modalScope = self._rootScope:innerScope()
	local entry: ModalEntry

	local function closeSelf()
		local idx = table.find(self._modalStack, entry)
		if idx then
			table.remove(self._modalStack, idx)
			entry.scope:doCleanup()
		end
	end

	local instance = factory(modalScope, params, closeSelf)
	if instance:IsA("GuiObject") then
		instance.ZIndex = 10 + (#self._modalStack * 10)
	end
	instance.Parent = self._modalLayer

	entry = {
		name = name,
		scope = modalScope,
		root = instance,
	}
	table.insert(self._modalStack, entry)
end

function ScreenManager:CloseTopModal()
	local count = #self._modalStack
	if count == 0 then
		return
	end
	local top = table.remove(self._modalStack, count)
	if top then
		top.scope:doCleanup()
	end
end

function ScreenManager:CloseAllModals()
	for i = #self._modalStack, 1, -1 do
		local entry = self._modalStack[i]
		entry.scope:doCleanup()
		self._modalStack[i] = nil
	end
end

function ScreenManager:GetCurrentScreen(): ScreenName?
	return self._currentScreenName
end

function ScreenManager:Destroy()
	self:CloseAllModals()
	if self._currentScreenScope then
		self._currentScreenScope:doCleanup()
		self._currentScreenScope = nil
	end
	if self._curtain then
		self._curtain:Destroy()
	end
end

return ScreenManager
