-- Bacon Kart — ponto de entrada do cliente
local Client = script.Parent

local InputController = require(Client:WaitForChild("InputController"))
local KartController = require(Client:WaitForChild("KartController"))
local CameraController = require(Client:WaitForChild("CameraController"))
local RaceUIController = require(Client:WaitForChild("RaceUIController"))

InputController.Init()
KartController.Init(InputController)
CameraController.Init(KartController)
RaceUIController.Init(KartController)
