--!strict
-- Every remote in one place. The server creates them (Remotes.init) before any client can ask; clients wait.
--
--   HelmInput     Unreliable C->S  (steerAxis: number)                               captain only, ~15 Hz
--   HelmCommand   C->S             ("Telegraph", index) | "AllStop" | "Horn" | "Leave"
--   ShipFX        S->C             (ship: Model, kind: string, ...)                  horn, bell, etc.
--   ItemAction    RemoteFunction   (action: string, item: Model, ...) -> (ok, reason?)  Grab / Drop / Attach / Detach
--   Notify        S->C             (text: string, kind: string?)                     short toast
--   ClimbLadder   C->S             (ship: Model, ladderName: string)                 climb-aboard fallback
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local DEFINITIONS: { [string]: string } = {
	HelmInput = "UnreliableRemoteEvent",
	HelmCommand = "RemoteEvent",
	ShipFX = "RemoteEvent",
	ItemAction = "RemoteFunction",
	Notify = "RemoteEvent",
	ClimbLadder = "RemoteEvent",
	AdminAction = "RemoteFunction", -- development admin menu; every call is permission-checked by server/Admin/AdminService
}

local FOLDER_NAME = "Remotes"

function Remotes.init()
	assert(RunService:IsServer(), "Remotes.init is server-only")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for name, className in DEFINITIONS do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
	end
end

function Remotes.get(name: string): any
	assert(DEFINITIONS[name], `Unknown remote {name}`)
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name)
end

return Remotes
