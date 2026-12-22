if (not game:IsLoaded()) then
    game.Loaded:Wait();
end

local ExecutorEnv = getgenv()
local TeleportLoaderPath = "FatesTeleportLoader.lua"
local function disableTeleportLoader()
    if (type(writefile) == "function") then
        writefile(TeleportLoaderPath, "return")
    elseif (type(delfile) == "function") then
        delfile(TeleportLoaderPath)
    else
        error("Executor has neither writefile nor delfile.")
    end
end

local ServerKey = tostring(game.PlaceId) .. ":" .. tostring(game.JobId)
local PreviousRun = ExecutorEnv.FatesESPInstance
if (type(PreviousRun) == "table") then
    if (PreviousRun.ServerKey == ServerKey and PreviousRun.Active ~= false) then
        return
    end
end

local LoaderDisabled, LoaderDisableError = pcall(function()
    disableTeleportLoader()
end)
if (not LoaderDisabled) then
    warn("[fates] Could not disable the old teleport loader: " .. tostring(LoaderDisableError))
end

if (type(PreviousRun) == "table") then
    PreviousRun.Active = false
    if (PreviousRun.RenderConnection) then
        PreviousRun.RenderConnection:Disconnect()
    end
    if (typeof(PreviousRun.Gui) == "Instance" and PreviousRun.Gui.Parent) then
        pcall(function()
            PreviousRun.Gui:Destroy()
        end)
    end
end

local FatesRun = {
    ServerKey = ServerKey,
    Gui = nil,
    Active = true,
    RenderConnection = nil,
}
ExecutorEnv.FatesESPInstance = FatesRun

local UILibrary = loadstring(game:HttpGet("https://raw.githubusercontent.com/fatesc/fates-esp/main/ui.lua"))();

local Players = game:GetService("Players");
local HttpService = game:GetService("HttpService");
local Workspace = game:GetService("Workspace");
local Teams = game:GetService("Teams")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService");

local CurrentCamera = Workspace.CurrentCamera
local WorldToViewportPoint = CurrentCamera.WorldToViewportPoint
local GetPartsObscuringTarget = CurrentCamera.GetPartsObscuringTarget

local Inset = game:GetService("GuiService"):GetGuiInset().Y

local FindFirstChild = game.FindFirstChild
local FindFirstChildWhichIsA = game.FindFirstChildWhichIsA
local Vector2new = Vector2.new
local Vector3new = Vector3.new
local CFramenew = CFrame.new
local Color3new = Color3.new

local Tfind = table.find
local create = table.create
local format = string.format
local floor = math.floor
local gsub = string.gsub
local sub = string.sub
local upper = string.upper
local random = math.random
local ClosestBodyPartOption = "Closest Body Part to Cursor"

local DefaultSettings = {
    Esp = {
        NamesEnabled = true,
        DisplayNamesEnabled = false,
        DistanceEnabled = true,
        HealthEnabled = true,
        HealthBarEnabled = false,
        TracersEnabled = false,
        BoxEsp = false,
        ChamsEnabled = false,
        SkeletonEnabled = false,
        TeamColors = true,
        Thickness = 1.5,
        TracerThickness = 1.6,
        Transparency = .9,
        TracerTrancparency = .7,
        Size = 16,
        RenderDistance = 9e9,
        Color = Color3.fromRGB(19, 130, 226),
        OutlineColor = Color3new(),
        TracerTo = "Head",
        BlacklistedTeams = {}
    },
    Aimbot = {
        Enabled = false,
        TriggerBotEnabled = false,
        TriggerBotMethod = "On Target",
        TriggerBotTarget = "Enemies",
        SilentAim = false,
        Wallbang = false,
        ShowFov = false,
        Snaplines = true,
        SnaplineTeamColorEnabled = false,
        ThirdPerson = false,
        FirstPerson = false,
        AimbotTargetMethod = "Closest Cursor",
        SilentAimTargetMethod = "Closest Cursor",
        Smoothness = 1,
        SilentAimHitChance = 100,
        FovThickness = 1,
        FovTransparency = 1,
        FovSize = 150,
        FovColor = Color3new(1, 1, 1),
        Aimlock = "Head",
        SilentAimRedirect = "Head",
        BlacklistedTeams = {}
    },
    UIVisible = true,
    LeftShiftToCEnabled = false,
    WindowPosition = UDim2.new(0.5, -200, 0.5, -139);

    Version = 1.2
}

local EncodeConfig, DecodeConfig;
do
    local deepsearchset;
    deepsearchset = function(tbl, ret, value)
        if (type(tbl) == 'table') then
            local new = {}
            for i, v in next, tbl do
                new[i] = v
                if (type(v) == 'table') then
                    new[i] = deepsearchset(v, ret, value);
                end
                if (ret(i, v)) then
                    new[i] = value(i, v);
                end
            end
            return new
        end
    end

    DecodeConfig = function(Config)
        local DecodedConfig = deepsearchset(Config, function(Index, Value)
            return type(Value) == "table" and (Value.HSVColor or Value.Position);
        end, function(Index, Value)
            local Color = Value.HSVColor
            local Position = Value.Position
            if (Color) then
                return Color3.fromHSV(Color.H, Color.S, Color.V);
            end
            if (Position and Position.Y and Position.X) then
                return UDim2.new(UDim.new(Position.X.Scale, Position.X.Offset), UDim.new(Position.Y.Scale, Position.Y.Offset));
            else
                return DefaultSettings.WindowPosition;
            end
        end);
        return DecodedConfig
    end

    EncodeConfig = function(Config)
        local ToHSV = Color3new().ToHSV
        local EncodedConfig = deepsearchset(Config, function(Index, Value)
            return typeof(Value) == "Color3" or typeof(Value) == "UDim2"
        end, function(Index, Value)
            local Color = typeof(Value) == "Color3"
            local Position = typeof(Value) == "UDim2"
            if (Color) then
                local H, S, V = ToHSV(Value);
                return { HSVColor = { H = H, S = S, V = V } };
            end
            if (Position) then
                return { Position = {
                    X = { Scale = Value.X.Scale, Offset = Value.X.Offset };
                    Y = { Scale = Value.Y.Scale, Offset = Value.Y.Offset }
                } };
            end
        end)
        return EncodedConfig
    end
end

local GetConfig = function()
    local read, data = pcall(readfile, "fates-esp.json");
    local canDecode, config = pcall(HttpService.JSONDecode, HttpService, data);
    if (read and canDecode) then
        local Decoded = DecodeConfig(config);
        if (Decoded.Version ~= DefaultSettings.Version) then
            local Encoded = HttpService:JSONEncode(EncodeConfig(DefaultSettings));
            writefile("fates-esp.json", Encoded);
            return DefaultSettings;
        end
        if (type(Decoded.Aimbot) == "table") then
            local LegacyTargetMethod = Decoded.Aimbot.ClosestCharacter and "Closest Player" or "Closest Cursor"
            Decoded.Aimbot.AimbotTargetMethod = Decoded.Aimbot.AimbotTargetMethod or LegacyTargetMethod
            Decoded.Aimbot.SilentAimTargetMethod = Decoded.Aimbot.SilentAimTargetMethod or LegacyTargetMethod
            if (Decoded.Aimbot.Aimlock == "Closest Body Part") then
                Decoded.Aimbot.Aimlock = ClosestBodyPartOption
            end
            if (Decoded.Aimbot.SilentAimRedirect == "Closest Body Part") then
                Decoded.Aimbot.SilentAimRedirect = ClosestBodyPartOption
            end
            Decoded.Aimbot.SnaplineTeamColorEnabled = Decoded.Aimbot.SnaplineTeamColorEnabled == true
            Decoded.Aimbot.TriggerBotEnabled = Decoded.Aimbot.TriggerBotEnabled == true
            if (Decoded.Aimbot.TriggerBotMethod ~= "Within FOV"
                and Decoded.Aimbot.TriggerBotMethod ~= "On Target") then
                Decoded.Aimbot.TriggerBotMethod = DefaultSettings.Aimbot.TriggerBotMethod
            end
            if (Decoded.Aimbot.TriggerBotTarget ~= "Allies"
                and Decoded.Aimbot.TriggerBotTarget ~= "Enemies"
                and Decoded.Aimbot.TriggerBotTarget ~= "All") then
                Decoded.Aimbot.TriggerBotTarget = DefaultSettings.Aimbot.TriggerBotTarget
            end
            Decoded.Aimbot.RainbowFov = nil
        end
        if (type(Decoded.Esp) == "table" and Decoded.Esp.HealthBarEnabled == nil) then
            Decoded.Esp.HealthBarEnabled = DefaultSettings.Esp.HealthBarEnabled
        end
        if (type(Decoded.Esp) == "table") then
            Decoded.Esp.ChamsEnabled = Decoded.Esp.ChamsEnabled == true
            Decoded.Esp.SkeletonEnabled = Decoded.Esp.SkeletonEnabled == true
        end
        if (Decoded.UIVisible == nil) then
            Decoded.UIVisible = DefaultSettings.UIVisible
        end
        if (Decoded.LeftShiftToCEnabled == nil) then
            Decoded.LeftShiftToCEnabled = Decoded.CToLeftShiftEnabled == true
        else
            Decoded.LeftShiftToCEnabled = Decoded.LeftShiftToCEnabled == true
        end
        Decoded.CToLeftShiftEnabled = nil
        return Decoded;
    else
        local Encoded = HttpService:JSONEncode(EncodeConfig(DefaultSettings));
        writefile("fates-esp.json", Encoded);
        return DefaultSettings
    end
end

local Settings = GetConfig();
Settings.UIVisible = Settings.UIVisible ~= false

local function saveSettings()
    local Encoded = HttpService:JSONEncode(EncodeConfig(Settings))
    local Success, ErrorMessage = pcall(writefile, "fates-esp.json", Encoded)
    if (not Success) then
        warn("[fates] Could not save settings: " .. tostring(ErrorMessage))
    end
end

local LeftShiftToCActionName = "FatesLeftShiftToC"
local LeftShiftToCActive = false
local CDown = false
local RemappedLeftShiftDown = false
local Keypress = ExecutorEnv.keypress
local Keyrelease = ExecutorEnv.keyrelease
local VirtualInputManager
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

local function sendC(IsPressed)
    if (CDown == IsPressed) then
        return true
    end

    local Success, ErrorMessage
    if (type(Keypress) == "function" and type(Keyrelease) == "function") then
        Success, ErrorMessage = pcall(IsPressed and Keypress or Keyrelease, 0x43)
    else
        Success, ErrorMessage = pcall(function()
            if (not VirtualInputManager) then
                error("This executor does not expose a supported key input API.")
            end
            VirtualInputManager:SendKeyEvent(IsPressed, Enum.KeyCode.C, false, game)
        end)
    end

    if (not Success) then
        warn("[fates] Could not send C input: " .. tostring(ErrorMessage))
        return false
    end
    CDown = IsPressed
    return true
end

local function setLeftShiftToCEnabled(Enabled)
    if (Enabled == LeftShiftToCActive) then
        return true
    end

    if (Enabled) then
        local Bound, ErrorMessage = pcall(function()
            ContextActionService:BindActionAtPriority(
                LeftShiftToCActionName,
                function(_, InputState)
                    if (InputState == Enum.UserInputState.Begin) then
                        if (not sendC(true)) then
                            return Enum.ContextActionResult.Pass
                        end
                        RemappedLeftShiftDown = true
                        return Enum.ContextActionResult.Sink
                    elseif (RemappedLeftShiftDown) then
                        local Released = sendC(false)
                        RemappedLeftShiftDown = false
                        return Released and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
                    end
                    return Enum.ContextActionResult.Pass
                end,
                false,
                Enum.ContextActionPriority.High.Value + 1,
                Enum.KeyCode.LeftShift
            )
        end)
        if (not Bound) then
            warn("[fates] Could not bind Left Shift to C: " .. tostring(ErrorMessage))
            return false
        end
        LeftShiftToCActive = true
    else
        LeftShiftToCActive = false
        RemappedLeftShiftDown = false
        ContextActionService:UnbindAction(LeftShiftToCActionName)
        if (CDown) then
            if (not sendC(false)) then
                warn("[fates] C may remain held until the executor releases simulated keys.")
            end
        end
    end
    return true
end

if (Settings.LeftShiftToCEnabled and not setLeftShiftToCEnabled(true)) then
    Settings.LeftShiftToCEnabled = false
    saveSettings()
end

UserInputService.WindowFocusReleased:Connect(function()
    RemappedLeftShiftDown = false
    if (CDown) then
        sendC(false)
    end
end)

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse();
local MouseVector = Vector2new(Mouse.X, Mouse.Y);
local Characters = {}

local Drawings = {}

local AimbotSettings = Settings.Aimbot
local EspSettings = Settings.Esp

local SkeletonR15Links = {
    {"Head", "UpperTorso"},
    {"UpperTorso", "LowerTorso"},
    {"LowerTorso", "HumanoidRootPart"},
    {"UpperTorso", "LeftUpperArm"},
    {"LeftUpperArm", "LeftLowerArm"},
    {"LeftLowerArm", "LeftHand"},
    {"UpperTorso", "RightUpperArm"},
    {"RightUpperArm", "RightLowerArm"},
    {"RightLowerArm", "RightHand"},
    {"LowerTorso", "LeftUpperLeg"},
    {"LeftUpperLeg", "LeftLowerLeg"},
    {"LeftLowerLeg", "LeftFoot"},
    {"LowerTorso", "RightUpperLeg"},
    {"RightUpperLeg", "RightLowerLeg"},
    {"RightLowerLeg", "RightFoot"},
}
local SkeletonR15Parts = {
    "Head", "UpperTorso", "LowerTorso", "HumanoidRootPart",
    "LeftUpperArm", "LeftLowerArm", "LeftHand",
    "RightUpperArm", "RightLowerArm", "RightHand",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
    "RightUpperLeg", "RightLowerLeg", "RightFoot",
}
local SkeletonR6Links = {
    {"Head", "Torso"},
    {"Torso", "HumanoidRootPart"},
    {"Torso", "Left Arm"},
    {"Torso", "Right Arm"},
    {"Torso", "Left Leg"},
    {"Torso", "Right Leg"},
}
local SkeletonR6Parts = {"Head", "Torso", "HumanoidRootPart", "Left Arm", "Right Arm", "Left Leg", "Right Leg"}

local HidePlayerDrawings = function(PlayerDrawings)
    PlayerDrawings.Text.Visible = false
    PlayerDrawings.Box.Visible = false
    PlayerDrawings.Tracer.Visible = false
    PlayerDrawings.HealthBarBackground.Visible = false
    PlayerDrawings.HealthBar.Visible = false
    for _, Line in ipairs(PlayerDrawings.Skeleton.Lines) do
        Line.Visible = false
    end
    if (PlayerDrawings.Highlight) then
        PlayerDrawings.Highlight.Enabled = false
    end
end

local RemoveDrawingObject = function(Object)
    if (Object) then
        Object.Visible = false
        local Success, ErrorMessage = pcall(function()
            Object:Remove()
        end)
        if (not Success) then
            warn("[fates] Could not remove ESP drawing: " .. tostring(ErrorMessage))
        end
    end
end

local RemoveSkeletonDrawings = function(PlayerDrawings)
    for _, Line in ipairs(PlayerDrawings.Skeleton.Lines) do
        RemoveDrawingObject(Line)
    end
    table.clear(PlayerDrawings.Skeleton.Lines)
    table.clear(PlayerDrawings.Skeleton.Positions)
    PlayerDrawings.Skeleton.Mode = nil
end

local RemovePlayerDrawings = function(PlayerDrawings)
    if (not PlayerDrawings) then
        return
    end
    HidePlayerDrawings(PlayerDrawings)
    RemoveDrawingObject(PlayerDrawings.Text)
    RemoveDrawingObject(PlayerDrawings.Box)
    RemoveDrawingObject(PlayerDrawings.Tracer)
    RemoveDrawingObject(PlayerDrawings.HealthBarBackground)
    RemoveDrawingObject(PlayerDrawings.HealthBar)
    RemoveSkeletonDrawings(PlayerDrawings)
    if (PlayerDrawings.Highlight) then
        PlayerDrawings.Highlight:Destroy()
        PlayerDrawings.Highlight = nil
    end
end

local EnsureSkeletonDrawings = function(PlayerDrawings, Character)
    local IsR15 = FindFirstChild(Character, "UpperTorso") ~= nil
    local Mode = IsR15 and "R15" or "R6"
    local Links = IsR15 and SkeletonR15Links or SkeletonR6Links
    local PartNames = IsR15 and SkeletonR15Parts or SkeletonR6Parts
    local Lines = PlayerDrawings.Skeleton.Lines
    if (PlayerDrawings.Skeleton.Mode ~= Mode or #Lines ~= #Links) then
        RemoveSkeletonDrawings(PlayerDrawings)
        for Index = 1, #Links do
            local Line = Drawing.new("Line")
            Line.Thickness = 1
            Line.Transparency = 1
            Line.Visible = false
            table.insert(Lines, Line)
        end
        PlayerDrawings.Skeleton.Mode = Mode
    end
    return Links, PartNames, Lines
end

local EnsurePlayerHighlight = function(PlayerDrawings)
    local Highlight = PlayerDrawings.Highlight
    if (not Highlight or not Highlight.Parent) then
        Highlight = Instance.new("Highlight")
        Highlight.Name = "FatesESPHighlight"
        Highlight.FillTransparency = 0.65
        Highlight.OutlineTransparency = 0
        Highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        Highlight.Parent = Workspace
        PlayerDrawings.Highlight = Highlight
    end
    return Highlight
end

local FOV = Drawing.new("Circle");
FOV.Color = AimbotSettings.FovColor
FOV.Thickness = AimbotSettings.FovThickness
FOV.Transparency = AimbotSettings.FovTransparency
FOV.Filled = false
FOV.Radius = AimbotSettings.FovSize

local Snaplines = Drawing.new("Line");
Snaplines.Color = AimbotSettings.FovColor
Snaplines.Thickness = .1
Snaplines.Transparency = 1
Snaplines.Visible = AimbotSettings.Snaplines

local HandlePlayer = function(Player)
    local Character = Player.Character;
    if (Character) then
        Characters[Player] = Character
    end
    Player.CharacterAdded:Connect(function(Char)
        Characters[Player] = Char
    end);
    Player.CharacterRemoving:Connect(function()
        Characters[Player] = nil
        local PlayerDrawings = Drawings[Player]
        if (PlayerDrawings) then
            HidePlayerDrawings(PlayerDrawings)
        end
    end);

    if (Player == LocalPlayer) then return; end

    local Text = Drawing.new("Text");
    Text.Color = EspSettings.Color
    Text.OutlineColor = EspSettings.OutlineColor
    Text.Size = EspSettings.Size
    Text.Transparency = EspSettings.Transparency
    Text.Center = true
    Text.Outline = true

    local Tracer = Drawing.new("Line");
    Tracer.Color = EspSettings.Color
    Tracer.From = Vector2new(CurrentCamera.ViewportSize.X / 2, CurrentCamera.ViewportSize.Y);
    Tracer.Thickness = EspSettings.TracerThickness
    Tracer.Transparency = EspSettings.TracerTrancparency

    local HealthBarBackground = Drawing.new("Line")
    HealthBarBackground.Color = Color3new(0.08, 0.08, 0.08)
    HealthBarBackground.Thickness = 5
    HealthBarBackground.Transparency = 0.9

    local HealthBar = Drawing.new("Line")
    HealthBar.Thickness = 3
    HealthBar.Transparency = 1

    local Box = Drawing.new("Quad");
    Box.Thickness = EspSettings.Thickness
    Box.Transparency = EspSettings.Transparency
    Box.Filled = false
    Box.Color = EspSettings.Color

    Drawings[Player] = {
        Text = Text,
        Tracer = Tracer,
        Box = Box,
        HealthBarBackground = HealthBarBackground,
        HealthBar = HealthBar,
        Skeleton = {Lines = {}, Mode = nil, Positions = {}},
        Highlight = nil,
    }
end

for _, Player in pairs(Players:GetPlayers()) do
    HandlePlayer(Player);
end
Players.PlayerAdded:Connect(function(Player)
    HandlePlayer(Player);
end);

Players.PlayerRemoving:Connect(function(Player)
    Characters[Player] = nil
    RemovePlayerDrawings(Drawings[Player])
    Drawings[Player] = nil
end);

local SetProperties = function(Properties)
    for _, PlayerDrawings in pairs(Drawings) do
        for Property, Value in pairs(Properties.Tracer or {}) do
            PlayerDrawings.Tracer[Property] = Value
        end
        for Property, Value in pairs(Properties.Text or {}) do
            PlayerDrawings.Text[Property] = Value
        end
        for Property, Value in pairs(Properties.Box or {}) do
            PlayerDrawings.Box[Property] = Value
        end
    end
end


local AimPartOptions: {string} = {
    ClosestBodyPartOption,
    "Head",
    "Torso",
    "HumanoidRootPart",
    "UpperTorso",
    "LowerTorso",
    "LeftHand",
    "RightHand",
    "LeftFoot",
    "RightFoot",
}

local BodyPartNames = {
    "Head", "UpperTorso", "Torso", "LowerTorso",
    "LeftUpperArm", "LeftLowerArm", "LeftHand", "Left Arm",
    "RightUpperArm", "RightLowerArm", "RightHand", "Right Arm",
    "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "Left Leg",
    "RightUpperLeg", "RightLowerLeg", "RightFoot", "Right Leg",
}

local AimPartFallbacks: {[string]: {string}} = {
    Head = {"UpperTorso", "Torso", "HumanoidRootPart"},
    Torso = {"HumanoidRootPart", "UpperTorso", "LowerTorso", "Torso"},
    HumanoidRootPart = {"Torso", "UpperTorso", "LowerTorso"},
    UpperTorso = {"Torso", "HumanoidRootPart", "LowerTorso"},
    LowerTorso = {"Torso", "HumanoidRootPart", "UpperTorso"},
    LeftHand = {"LeftLowerArm", "LeftUpperArm", "Left Arm", "Torso", "HumanoidRootPart"},
    RightHand = {"RightLowerArm", "RightUpperArm", "Right Arm", "Torso", "HumanoidRootPart"},
    LeftFoot = {"LeftLowerLeg", "LeftUpperLeg", "Left Leg", "Torso", "HumanoidRootPart"},
    RightFoot = {"RightLowerLeg", "RightUpperLeg", "Right Leg", "Torso", "HumanoidRootPart"},
}

local GetAimPart = function(Character: Model, PartName: string)
    if (PartName == ClosestBodyPartOption or PartName == "Closest Body Part") then
        local ClosestPart: BasePart? = nil
        local ClosestProjection = nil
        local ClosestDistance = math.huge
        for _, BodyPartName in ipairs(BodyPartNames) do
            local BodyPart = FindFirstChild(Character, BodyPartName)
            if (BodyPart and BodyPart:IsA("BasePart")) then
                local Projection, Visible = WorldToViewportPoint(CurrentCamera, BodyPart.Position)
                if (Visible and Projection.Z > 1) then
                    local Distance = (MouseVector - Vector2new(Projection.X, Projection.Y)).Magnitude
                    if (Distance < ClosestDistance) then
                        ClosestDistance = Distance
                        ClosestPart = BodyPart
                        ClosestProjection = Projection
                    end
                end
            end
        end
        return ClosestPart, ClosestProjection, ClosestDistance
    end

    local Part = FindFirstChild(Character, PartName)
    if (Part and Part:IsA("BasePart")) then
        return Part
    end
    for _, FallbackName in ipairs(AimPartFallbacks[PartName] or {}) do
        Part = FindFirstChild(Character, FallbackName)
        if (Part and Part:IsA("BasePart")) then
            return Part
        end
    end
    return nil
end

local IsFiniteProjection = function(Projection)
    return Projection.Z > 1
        and Projection.X == Projection.X
        and Projection.Y == Projection.Y
        and math.abs(Projection.X) < math.huge
        and math.abs(Projection.Y) < math.huge
end
local IsUsableProjection = function(Projection, Viewport)
    return IsFiniteProjection(Projection)
        and math.abs(Projection.X) <= Viewport.X * 4
        and math.abs(Projection.Y) <= Viewport.Y * 4
end
local GetMaxCoreDistance = function(Root: BasePart)
    return math.max(6, Root.Size.Y * 4)
end

local GetScreenBounds = function(Character: Model, Root: BasePart)
    local Head = FindFirstChild(Character, "Head")
    local Torso = FindFirstChild(Character, "UpperTorso") or FindFirstChild(Character, "Torso")
    local MaxCoreDistance = GetMaxCoreDistance(Root)
    local TopPart = Root
    local WidthWorld = math.max(Root.Size.X, Root.Size.Z)

    if (Head and Head:IsA("BasePart")) then
        if ((Head.Position - Root.Position).Magnitude > MaxCoreDistance) then
            return nil
        end
        TopPart = Head
        WidthWorld = math.max(WidthWorld, Head.Size.X, Head.Size.Z)
    end
    if (Torso and Torso:IsA("BasePart") and Torso ~= Root) then
        if ((Torso.Position - Root.Position).Magnitude > MaxCoreDistance) then
            return nil
        end
        WidthWorld = math.max(WidthWorld, Torso.Size.X, Torso.Size.Z)
    end

    local TopPoint = TopPart.CFrame:PointToWorldSpace(Vector3new(0, TopPart.Size.Y / 2, 0))
    local BottomPoint = Root.CFrame:PointToWorldSpace(Vector3new(0, -Root.Size.Y / 2, 0))
    local CenterPoint = (TopPoint + BottomPoint) / 2
    local HalfWidth = WidthWorld * 0.75
    local CameraRight = CurrentCamera.CFrame.RightVector
    local LeftPoint = CenterPoint - CameraRight * HalfWidth
    local RightPoint = CenterPoint + CameraRight * HalfWidth
    local TopProjection = WorldToViewportPoint(CurrentCamera, TopPoint)
    local BottomProjection = WorldToViewportPoint(CurrentCamera, BottomPoint)
    local LeftProjection = WorldToViewportPoint(CurrentCamera, LeftPoint)
    local RightProjection = WorldToViewportPoint(CurrentCamera, RightPoint)
    local Viewport = CurrentCamera.ViewportSize

    if (not IsUsableProjection(TopProjection, Viewport)
        or not IsUsableProjection(BottomProjection, Viewport)
        or not IsUsableProjection(LeftProjection, Viewport)
        or not IsUsableProjection(RightProjection, Viewport)) then
        return nil
    end

    local MinX = math.clamp(math.min(LeftProjection.X, RightProjection.X), 0, Viewport.X)
    local MaxX = math.clamp(math.max(LeftProjection.X, RightProjection.X), 0, Viewport.X)
    local MinY = math.clamp(math.min(TopProjection.Y, BottomProjection.Y), 0, Viewport.Y)
    local MaxY = math.clamp(math.max(TopProjection.Y, BottomProjection.Y), 0, Viewport.Y)

    local Width = MaxX - MinX
    local Height = MaxY - MinY
    if (Width < 2 or Height < 2) then
        return nil
    end

    if (Width > Viewport.X * 0.4 or Height > Viewport.Y * 0.75) then
        return nil
    end

    return MinX, MinY, MaxX, MaxY
end

local UpdateSkeleton = function(PlayerDrawings, Character, Color)
    local Links, PartNames, Lines = EnsureSkeletonDrawings(PlayerDrawings, Character)
    local Viewport = CurrentCamera.ViewportSize
    local Positions = PlayerDrawings.Skeleton.Positions
    table.clear(Positions)

    for _, PartName in ipairs(PartNames) do
        local Part = FindFirstChild(Character, PartName)
        if (Part and Part:IsA("BasePart")) then
            local Projection = WorldToViewportPoint(CurrentCamera, Part.Position)
            if (IsFiniteProjection(Projection)
                and Projection.X >= 0 and Projection.X <= Viewport.X
                and Projection.Y >= 0 and Projection.Y <= Viewport.Y) then
                Positions[PartName] = Vector2new(Projection.X, Projection.Y)
            end
        end
    end

    for Index, Link in ipairs(Links) do
        local From = Positions[Link[1]]
        local To = Positions[Link[2]]
        local Line = Lines[Index]
        if (From and To) then
            Line.From = From
            Line.To = To
            Line.Color = Color
            Line.Visible = true
        else
            Line.Visible = false
        end
    end
end

local EspUpdateInterval = 1 / 15
local NextEspUpdate = 0
local Locked, SwitchedCamera = false, false
local GetClosestPlayerAndRender = function()
    local CurrentTime = os.clock()
    local UpdateEsp = CurrentTime >= NextEspUpdate
    if (UpdateEsp) then
        NextEspUpdate = CurrentTime + EspUpdateInterval
    end
    local NeedsAimbotTarget = (AimbotSettings.Enabled and Locked)
        or (AimbotSettings.Snaplines and AimbotSettings.ShowFov)
    local NeedsSilentAimTarget = AimbotSettings.SilentAim
    MouseVector = Vector2new(Mouse.X, Mouse.Y + Inset);
    local ClosestAimbot = create(4);
    local ClosestSilentAim = create(3);
    local AimbotDistance = math.huge
    local SilentAimDistance = math.huge
    Snaplines.Visible = false
    Snaplines.Color = AimbotSettings.FovColor

    if (AimbotSettings.ShowFov) then
        FOV.Position = MouseVector
        FOV.Visible = true
    else
        FOV.Visible = false
    end

    local LocalRoot = Characters[LocalPlayer] and FindFirstChild(Characters[LocalPlayer], "HumanoidRootPart");
    for Player, Character in pairs(Characters) do
        if (Player == LocalPlayer) then continue; end
        if (not UpdateEsp and not NeedsAimbotTarget and not NeedsSilentAimTarget) then
            continue
        end
        local PlayerDrawings = Drawings[Player]
        local PlayerRoot = FindFirstChild(Character, "HumanoidRootPart");
        local PlayerTeam = Player.Team;
        if (PlayerRoot) then
            local CharacterHumanoid = FindFirstChildWhichIsA(Character, "Humanoid")
            if (CharacterHumanoid and (
                CharacterHumanoid.Health <= 0
                or CharacterHumanoid:GetState() == Enum.HumanoidStateType.Dead
            )) then
                HidePlayerDrawings(PlayerDrawings)
                continue
            end
            local Head = FindFirstChild(Character, "Head")
            if (Head and Head:IsA("BasePart")
                and (Head.Position - PlayerRoot.Position).Magnitude > GetMaxCoreDistance(PlayerRoot)) then
                HidePlayerDrawings(PlayerDrawings)
                continue
            end

            local AimlockPartName = AimbotSettings.Aimlock
            if ((AimlockPartName == ClosestBodyPartOption or AimlockPartName == "Closest Body Part")
                and not NeedsAimbotTarget) then
                AimlockPartName = "Head"
            end
            local Redirect, Tuple, ScreenDistance = GetAimPart(Character, AimlockPartName);
            if (not Redirect or not Redirect:IsA("BasePart")) then
                HidePlayerDrawings(PlayerDrawings)
                continue;
            end
            local RedirectPos = Redirect.Position
            local Visible
            if (Tuple) then
                Visible = true
            else
                Tuple, Visible = WorldToViewportPoint(CurrentCamera, RedirectPos)
            end
            local CharacterVec2 = Vector2new(Tuple.X, Tuple.Y);
            ScreenDistance = ScreenDistance or (MouseVector - CharacterVec2).Magnitude
            local Vector3Magnitude = LocalRoot and LocalRoot:IsA("BasePart")
                and (RedirectPos - LocalRoot.Position).Magnitude or math.huge
            local InRenderDistance = Vector3Magnitude <= EspSettings.RenderDistance

            if (NeedsAimbotTarget or NeedsSilentAimTarget)
                and not Tfind(AimbotSettings.BlacklistedTeams, PlayerTeam) then
                if (NeedsAimbotTarget) then
                    local InFovRadius = ScreenDistance <= FOV.Radius
                    local AimbotCandidateDistance = (AimbotSettings.Aimlock == ClosestBodyPartOption
                        or AimbotSettings.Aimlock == "Closest Body Part")
                        and ScreenDistance
                        or AimbotSettings.AimbotTargetMethod == "Closest Player"
                        and Vector3Magnitude or ScreenDistance
                    if (Visible and InFovRadius and AimbotCandidateDistance < AimbotDistance) then
                        AimbotDistance = AimbotCandidateDistance
                        ClosestAimbot = {Character, CharacterVec2, Redirect, Player}
                    end
                end

                if (NeedsSilentAimTarget) then
                    local SilentRedirect, SilentTuple, SilentScreenDistance
                    if (AimbotSettings.SilentAimRedirect == AimlockPartName) then
                        SilentRedirect, SilentTuple, SilentScreenDistance = Redirect, Tuple, ScreenDistance
                    else
                        SilentRedirect, SilentTuple, SilentScreenDistance =
                            GetAimPart(Character, AimbotSettings.SilentAimRedirect)
                    end
                    if (SilentRedirect) then
                        local SilentVisible
                        if (SilentTuple) then
                            SilentVisible = true
                        else
                            SilentTuple, SilentVisible = WorldToViewportPoint(CurrentCamera, SilentRedirect.Position)
                        end
                        local SilentVector = Vector2new(SilentTuple.X, SilentTuple.Y)
                        SilentScreenDistance = SilentScreenDistance or (MouseVector - SilentVector).Magnitude
                        local SilentWorldDistance = LocalRoot and LocalRoot:IsA("BasePart")
                            and (SilentRedirect.Position - LocalRoot.Position).Magnitude or math.huge
                        local SilentCandidateDistance = (AimbotSettings.SilentAimRedirect == ClosestBodyPartOption
                            or AimbotSettings.SilentAimRedirect == "Closest Body Part")
                            and SilentScreenDistance
                            or AimbotSettings.SilentAimTargetMethod == "Closest Player"
                            and SilentWorldDistance or SilentScreenDistance
                        if (SilentVisible and SilentScreenDistance <= FOV.Radius and SilentCandidateDistance < SilentAimDistance) then
                            SilentAimDistance = SilentCandidateDistance
                            ClosestSilentAim = {Character, Player, SilentRedirect}
                        end
                    end
                end
            end

            if (UpdateEsp and InRenderDistance and Visible and not Tfind(EspSettings.BlacklistedTeams, PlayerTeam)) then
                CharacterHumanoid = CharacterHumanoid or { Health = 0, MaxHealth = 0 };
                PlayerDrawings.Text.Text = format("%s\n%s%s",
                        EspSettings.NamesEnabled and (EspSettings.DisplayNamesEnabled and Player.DisplayName or Player.Name) or "",
                        EspSettings.DistanceEnabled and format("[%d]",
                            floor(Vector3Magnitude)
                        ) or "",
                        EspSettings.HealthEnabled and format(" [%d/%d]",
                            floor(CharacterHumanoid.Health),
                            floor(CharacterHumanoid.MaxHealth)
                        )  or ""
                    );

                PlayerDrawings.Text.Position = Vector2new(Tuple.X, Tuple.Y - 40);

                if (EspSettings.TracersEnabled) then
                    local TracerPart = GetAimPart(Character, EspSettings.TracerTo)
                    if (TracerPart) then
                        local TracerTuple = WorldToViewportPoint(CurrentCamera, TracerPart.Position)
                        PlayerDrawings.Tracer.To = Vector2new(TracerTuple.X, TracerTuple.Y)
                    end
                end

                local BoundsLeft, BoundsTop, BoundsRight, BoundsBottom
                if (EspSettings.BoxEsp or EspSettings.HealthBarEnabled) then
                    BoundsLeft, BoundsTop, BoundsRight, BoundsBottom = GetScreenBounds(Character, PlayerRoot)
                end

                if (EspSettings.BoxEsp and BoundsLeft) then
                    PlayerDrawings.Box.PointA = Vector2new(BoundsRight, BoundsTop)
                    PlayerDrawings.Box.PointB = Vector2new(BoundsLeft, BoundsTop)
                    PlayerDrawings.Box.PointC = Vector2new(BoundsLeft, BoundsBottom)
                    PlayerDrawings.Box.PointD = Vector2new(BoundsRight, BoundsBottom)
                end

                if (EspSettings.HealthBarEnabled and BoundsLeft) then
                    local HealthRatio = CharacterHumanoid.MaxHealth > 0
                        and math.clamp(CharacterHumanoid.Health / CharacterHumanoid.MaxHealth, 0, 1) or 0
                    local BarX = BoundsLeft - 5
                    PlayerDrawings.HealthBarBackground.From = Vector2new(BarX, BoundsBottom)
                    PlayerDrawings.HealthBarBackground.To = Vector2new(BarX, BoundsTop)
                    PlayerDrawings.HealthBar.From = Vector2new(BarX, BoundsBottom)
                    PlayerDrawings.HealthBar.To = Vector2new(
                        BarX,
                        BoundsBottom - (BoundsBottom - BoundsTop) * HealthRatio
                    )
                    PlayerDrawings.HealthBar.Color = Color3.fromHSV(HealthRatio * 0.33, 1, 1)
                end

                local TeamColor = EspSettings.Color
                if (EspSettings.TeamColors) then
                    if (PlayerTeam) then
                        local BrickTeamColor = PlayerTeam.TeamColor
                        TeamColor = BrickTeamColor.Color
                    else
                        TeamColor = Color3new(0.639216, 0.635294, 0.647059);
                    end
                end
                local EspColor = TeamColor
                PlayerDrawings.Text.Color = EspColor
                PlayerDrawings.Box.Color = EspColor
                PlayerDrawings.Tracer.Color = EspColor
                if (EspSettings.ChamsEnabled) then
                    local Highlight = EnsurePlayerHighlight(PlayerDrawings)
                    Highlight.Adornee = Character
                    Highlight.FillColor = EspColor
                    Highlight.OutlineColor = EspSettings.OutlineColor
                    Highlight.Enabled = true
                elseif (PlayerDrawings.Highlight) then
                    PlayerDrawings.Highlight.Enabled = false
                end
                if (EspSettings.SkeletonEnabled) then
                    UpdateSkeleton(PlayerDrawings, Character, EspColor)
                else
                    for _, Line in ipairs(PlayerDrawings.Skeleton.Lines) do
                        Line.Visible = false
                    end
                end

                PlayerDrawings.Text.Visible = true
                PlayerDrawings.Box.Visible = EspSettings.BoxEsp and BoundsLeft ~= nil
                PlayerDrawings.Tracer.Visible = EspSettings.TracersEnabled
                PlayerDrawings.HealthBarBackground.Visible = EspSettings.HealthBarEnabled and BoundsLeft ~= nil
                PlayerDrawings.HealthBar.Visible = EspSettings.HealthBarEnabled and BoundsLeft ~= nil
            elseif (UpdateEsp) then
                HidePlayerDrawings(PlayerDrawings)
            end
        elseif (UpdateEsp) then
            HidePlayerDrawings(PlayerDrawings)
        end
    end

    if (AimbotSettings.Snaplines and AimbotSettings.ShowFov and ClosestAimbot[1]) then
        local TargetCharacter = ClosestAimbot[1]
        local TargetPart = ClosestAimbot[3]
        local TargetPlayer = ClosestAimbot[4]
        Snaplines.From = MouseVector
        Snaplines.To = ClosestAimbot[2]
        if (AimbotSettings.SnaplineTeamColorEnabled) then
            local ObscuringParts = GetPartsObscuringTarget(
                CurrentCamera,
                {TargetPart.Position},
                {LocalPlayer.Character, TargetCharacter}
            )
            if (#ObscuringParts == 0) then
                local TargetTeam = TargetPlayer.Team
                if (TargetTeam) then
                    Snaplines.Color = TargetTeam.TeamColor.Color
                end
            end
        end
        Snaplines.Visible = true
    end

    return ClosestAimbot[1], ClosestAimbot[2], ClosestAimbot[3],
        ClosestSilentAim[1], ClosestSilentAim[2], ClosestSilentAim[3]
end

UserInputService.InputBegan:Connect(function(Inp)
    if (FatesRun.Active and AimbotSettings.Enabled and Inp.UserInputType == Enum.UserInputType.MouseButton2) then
        Locked = true
        if (AimbotSettings.FirstPerson and LocalPlayer.CameraMode ~= Enum.CameraMode.LockFirstPerson) then
            LocalPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
            SwitchedCamera = true
        end
    end
end);
UserInputService.InputEnded:Connect(function(Inp)
    if (AimbotSettings.Enabled and Inp.UserInputType == Enum.UserInputType.MouseButton2) then
        Locked = false
        if (SwitchedCamera) then
            LocalPlayer.CameraMode = Enum.CameraMode.Classic
        end
    end
end);

local ClosestCharacter, Vector, Aimlock, SilentAimCharacter, SilentAimPlayer, SilentAimTargetPart;
local GetSilentAimPart = function(): BasePart?
    return SilentAimTargetPart
end

local TriggerBotNextShot = 0
local TriggerBotClick = ExecutorEnv.mouse1click or mouse1click
local TriggerBotPress = ExecutorEnv.mouse1press or mouse1press
local TriggerBotRelease = ExecutorEnv.mouse1release or mouse1release
local TriggerBotInputWarningShown = false
local function SendTriggerBotClick()
    local Errors = {}
    if (type(TriggerBotClick) == "function") then
        local Success, ErrorMessage = pcall(TriggerBotClick)
        if (Success) then
            return true
        end
        table.insert(Errors, tostring(ErrorMessage))
    end

    if (type(TriggerBotPress) == "function" and type(TriggerBotRelease) == "function") then
        local Pressed, PressError = pcall(TriggerBotPress)
        local Released, ReleaseError = pcall(TriggerBotRelease)
        if (Pressed and Released) then
            return true
        end
        if (not Pressed) then
            table.insert(Errors, tostring(PressError))
        end
        if (not Released) then
            table.insert(Errors, tostring(ReleaseError))
        end
    end

    if (VirtualInputManager) then
        local Success, ErrorMessage = pcall(function()
            VirtualInputManager:SendMouseButtonEvent(Mouse.X, Mouse.Y, 0, true, game, 0)
            VirtualInputManager:SendMouseButtonEvent(Mouse.X, Mouse.Y, 0, false, game, 0)
        end)
        if (Success) then
            return true
        end
        table.insert(Errors, tostring(ErrorMessage))
    end

    if (#Errors == 0) then
        return false, "This executor does not expose a supported mouse input API."
    end
    return false, table.concat(Errors, "; ")
end

local function IsValidTriggerBotTarget(Player, Character)
    if (Player == LocalPlayer or Player.Character ~= Character) then
        return false
    end

    local IsAlly = LocalPlayer.Team ~= nil and Player.Team == LocalPlayer.Team
    if ((AimbotSettings.TriggerBotTarget == "Allies" and not IsAlly)
        or (AimbotSettings.TriggerBotTarget == "Enemies" and IsAlly)) then
        return false
    end

    local CharacterHumanoid = FindFirstChildWhichIsA(Character, "Humanoid")
    return CharacterHumanoid ~= nil
        and CharacterHumanoid.Health > 0
        and CharacterHumanoid:GetState() ~= Enum.HumanoidStateType.Dead
end

local function GetTriggerBotTarget()
    if (AimbotSettings.TriggerBotMethod == "On Target") then
        local TargetPart = Mouse.Target
        if (TargetPart) then
            for Player, Character in pairs(Characters) do
                if (TargetPart:IsDescendantOf(Character)
                    and IsValidTriggerBotTarget(Player, Character)) then
                    return Player, Character, TargetPart
                end
            end
        end
        return nil
    end

    local ClosestPlayer, ClosestTargetCharacter, ClosestPart
    local ClosestDistance = FOV.Radius
    for Player, Character in pairs(Characters) do
        if (not IsValidTriggerBotTarget(Player, Character)) then
            continue
        end

        local TargetPart = GetAimPart(Character, "Head")
        if (not TargetPart) then
            continue
        end
        local Projection, InView = WorldToViewportPoint(CurrentCamera, TargetPart.Position)
        if (not InView or not IsFiniteProjection(Projection)) then
            continue
        end

        local ScreenPosition = Vector2new(Projection.X, Projection.Y)
        local DistanceFromCursor = (MouseVector - ScreenPosition).Magnitude
        if (DistanceFromCursor < ClosestDistance) then
            local ObscuringParts = GetPartsObscuringTarget(
                CurrentCamera,
                {TargetPart.Position},
                {LocalPlayer.Character, Character}
            )
            if (#ObscuringParts == 0) then
                ClosestDistance = DistanceFromCursor
                ClosestPlayer = Player
                ClosestTargetCharacter = Character
                ClosestPart = TargetPart
            end
        end
    end
    return ClosestPlayer, ClosestTargetCharacter, ClosestPart
end

local function UpdateTriggerBot()
    if (not AimbotSettings.TriggerBotEnabled) then
        return
    end

    local TargetPlayer, TargetCharacter, TargetPart = GetTriggerBotTarget()
    if (not TargetPlayer or not TargetCharacter or not TargetPart) then
        return
    end

    local CurrentTime = os.clock()
    if (CurrentTime < TriggerBotNextShot) then
        return
    end
    TriggerBotNextShot = CurrentTime + 0.1

    local Success, ErrorMessage = SendTriggerBotClick()

    if (not Success and not TriggerBotInputWarningShown) then
        TriggerBotInputWarningShown = true
        warn("[fates] Trigger bot could not send mouse input: " .. tostring(ErrorMessage))
    end
end

local RenderConnection = RunService.RenderStepped:Connect(function()
    if (not FatesRun.Active) then
        return
    end
    ClosestCharacter, Vector, Aimlock, SilentAimCharacter, SilentAimPlayer, SilentAimTargetPart = GetClosestPlayerAndRender();
    if (Locked and AimbotSettings.Enabled and ClosestCharacter and Vector and Aimlock) then
        if (AimbotSettings.FirstPerson) then
            if (getgenv().syn) then
                CurrentCamera.CFrame = CFramenew(CurrentCamera.CFrame.Position, Aimlock.Position);
            else
                mousemoverel((Vector.X - MouseVector.X) / AimbotSettings.Smoothness, (Vector.Y - MouseVector.Y) / AimbotSettings.Smoothness);
            end
        elseif (AimbotSettings.ThirdPerson) then
            mousemoveabs(Vector.X, Vector.Y);
        end
    end
    UpdateTriggerBot()
end);
FatesRun.RenderConnection = RenderConnection

local Hooks = {
    HookedFunctions = {},
    OldMetaMethods = {},
    MetaMethodHooks = {},
    HookedSignals = {}
}

local HookedFunctions = Hooks.HookedFunctions
local MetaMethodHooks = Hooks.MetaMethodHooks
local OldMetaMethods = Hooks.OldMetaMethods

local randomised = random(1, 10);
local randomisedVector = Vector3new(random(1, 10), random(1, 10), random(1, 10));
Mouse.Move:Connect(function()
    if (not FatesRun.Active) then
        return
    end
    randomised = random(1, 10);
    randomisedVector = Vector3new(random(1, 10), random(1, 10), random(1, 10));
end);

MetaMethodHooks.Index = function(...)
    local __Index = OldMetaMethods.__index
    if (not FatesRun.Active) then
        return __Index(...)
    end
    local SilentAimPart = GetSilentAimPart()

    if (SilentAimPlayer and SilentAimCharacter and SilentAimPart and ... == Mouse and not checkcaller()) then
        local CallingScript = getfenv(2).script;
        if (CallingScript.Name == "CallingScript") then
            return __Index(...);
        end

        local _, Index = ...
        if (type(Index) == 'string') then
            Index = gsub(sub(Index, 0, 100), "%z.*", "");
        end
        local PassedChance = random(1, 100) < AimbotSettings.SilentAimHitChance
        if (PassedChance and AimbotSettings.SilentAim) then
            local Parts = GetPartsObscuringTarget(CurrentCamera, {CurrentCamera.CFrame.Position, SilentAimPart.Position}, {LocalPlayer.Character, SilentAimCharacter});

            Index = string.gsub(Index, "^%l", upper);
            local Hit = #Parts == 0 or AimbotSettings.Wallbang
            if (not Hit) then
                return __Index(...);
            end
            if (Index == "Target") then
                return SilentAimPart
            end
            if (Index == "Hit") then
                local hit = __Index(...);
                local pos = SilentAimPart.Position + randomisedVector / 10
                if (typeof(hit) == "CFrame") then
                    return CFramenew(pos) * hit.Rotation
                end
                return CFramenew(pos)
            end
            if (Index == "X") then
                local ScreenPosition = WorldToViewportPoint(CurrentCamera, SilentAimPart.Position)
                return ScreenPosition.X + randomised / 10
            end
            if (Index == "Y") then
                local ScreenPosition = WorldToViewportPoint(CurrentCamera, SilentAimPart.Position)
                return ScreenPosition.Y + randomised / 10
            end
        end
    end

    return __Index(...);
end

MetaMethodHooks.Namecall = function(...)
    local __Namecall = OldMetaMethods.__namecall
    if (not FatesRun.Active) then
        return __Namecall(...)
    end
    local self = ...
    local Method = gsub(getnamecallmethod() or "", "^%l", upper);
    local Hooked = HookedFunctions[Method]
    if (Hooked and self == Hooked[1]) then
        return Hooked[3](...);
    end

    return __Namecall(...);
end

for MMName, MMFunc in pairs(MetaMethodHooks) do
    local MetaMethod = string.format("__%s", string.lower(MMName));
    Hooks.OldMetaMethods[MetaMethod] = hookmetamethod(game, MetaMethod, MMFunc);
end

HookedFunctions.Raycast = {Workspace, Workspace.Raycast, function(...)
    local OldRaycast = HookedFunctions.Raycast[4]
    if (not FatesRun.Active) then
        return OldRaycast(...)
    end
    local World, Origin = ...
    local SilentAimPart = GetSilentAimPart()
    if (World == Workspace and typeof(Origin) == "Vector3"
        and AimbotSettings.SilentAim and SilentAimPlayer and SilentAimPart and SilentAimCharacter
        and not checkcaller()) then
        local PassedChance = random(1, 100) < AimbotSettings.SilentAimHitChance
        if (PassedChance) then
            local Parts = GetPartsObscuringTarget(CurrentCamera, {CurrentCamera.CFrame.Position, SilentAimPart.Position}, {LocalPlayer.Character, SilentAimCharacter});
            if (#Parts == 0 or AimbotSettings.Wallbang) then
                local TargetPosition = SilentAimPart.Position + Vector3new(random(1, 10), random(1, 10), random(1, 10)) / 10
                local TargetRayParams = RaycastParams.new()
                TargetRayParams.FilterType = Enum.RaycastFilterType.Include
                TargetRayParams.FilterDescendantsInstances = {SilentAimCharacter}
                return OldRaycast(World, Origin, TargetPosition - Origin, TargetRayParams)
            end
        end
    end
    return OldRaycast(...)
end};

for _, Function in pairs(HookedFunctions) do
    Function[4] = hookfunction(Function[2], Function[3]);
end

local MainUI = UILibrary.new(Color3.fromRGB(255, 79, 87));
FatesRun.Gui = MainUI.UI
local Window = MainUI:LoadWindow('<font color="#ff4f57">fates</font> esp', UDim2.fromOffset(400, 279));
local ESP = Window.NewPage("esp");
local AimbotPage = Window.NewPage("aimbot");
local EspSettingsUI = ESP.NewSection("Esp");
local TracerSettingsUI = ESP.NewSection("Tracers");
local SilentAim = AimbotPage.NewSection("Silent Aim");
local AimbotUI = AimbotPage.NewSection("Aimbot");
local TriggerBotUI = AimbotPage.NewSection("Trigger Bot");

EspSettingsUI.Toggle("Show Names", EspSettings.NamesEnabled, function(Callback)
    EspSettings.NamesEnabled = Callback
end);
EspSettingsUI.Toggle("Display Names", EspSettings.DisplayNamesEnabled, function(Callback)
    EspSettings.DisplayNamesEnabled = Callback
end);
EspSettingsUI.Toggle("Show Health", EspSettings.HealthEnabled, function(Callback)
    EspSettings.HealthEnabled = Callback
end);
EspSettingsUI.Toggle("Health Bar", EspSettings.HealthBarEnabled, function(Callback)
    EspSettings.HealthBarEnabled = Callback
end);
EspSettingsUI.Toggle("Show Distance", EspSettings.DistanceEnabled, function(Callback)
    EspSettings.DistanceEnabled = Callback
end);
EspSettingsUI.Toggle("Box Esp", EspSettings.BoxEsp, function(Callback)
    EspSettings.BoxEsp = Callback
    SetProperties({ Box = { Visible = Callback } });
end);
EspSettingsUI.Toggle("Chams", EspSettings.ChamsEnabled, function(Callback)
    EspSettings.ChamsEnabled = Callback
    if (not Callback) then
        for _, PlayerDrawings in pairs(Drawings) do
            if (PlayerDrawings.Highlight) then
                PlayerDrawings.Highlight:Destroy()
                PlayerDrawings.Highlight = nil
            end
        end
    end
    saveSettings()
end);
EspSettingsUI.Toggle("Skeleton ESP", EspSettings.SkeletonEnabled, function(Callback)
    EspSettings.SkeletonEnabled = Callback
    if (not Callback) then
        for _, PlayerDrawings in pairs(Drawings) do
            RemoveSkeletonDrawings(PlayerDrawings)
        end
    end
    saveSettings()
end);
EspSettingsUI.Slider("Render Distance", { Min = 0, Max = 50000, Default = math.clamp(EspSettings.RenderDistance, 0, 50000), Step = 10 }, function(Callback)
    EspSettings.RenderDistance = Callback
end);
EspSettingsUI.Slider("Esp Size", { Min = 0, Max = 30, Default = EspSettings.Size, Step = 1}, function(Callback)
    EspSettings.Size = Callback
    SetProperties({ Text = { Size = Callback } });
end);
EspSettingsUI.ColorPicker("Esp Color", EspSettings.Color, function(Callback)
    EspSettings.TeamColors = false
    EspSettings.Color = Callback
    SetProperties({ Box = { Color = Callback }, Text = { Color = Callback }, Tracer = { Color = Callback } });
end);
EspSettingsUI.Toggle("Team Colors", EspSettings.TeamColors, function(Callback)
    EspSettings.TeamColors = Callback
    if (not Callback) then
        SetProperties({ Tracer = { Color = EspSettings.Color }; Box = { Color = EspSettings.Color }; Text = { Color = EspSettings.Color }  })
    end
end);
EspSettingsUI.Dropdown("Teams", {"Allies", "Enemies", "All"}, function(Callback)
    table.clear(EspSettings.BlacklistedTeams);
    if (Callback == "Enemies") then
        table.insert(EspSettings.BlacklistedTeams, LocalPlayer.Team);
    end
    if (Callback == "Allies") then
        local AllTeams = Teams:GetTeams();
        table.remove(AllTeams, table.find(AllTeams, LocalPlayer.Team));
        EspSettings.BlacklistedTeams = AllTeams
    end
end);
TracerSettingsUI.Toggle("Enable Tracers", EspSettings.TracersEnabled, function(Callback)
    EspSettings.TracersEnabled = Callback
    SetProperties({ Tracer = { Visible = Callback } });
end);
TracerSettingsUI.Dropdown("To", {"Head", "Torso"}, function(Callback)
    EspSettings.TracerTo = Callback
end);
TracerSettingsUI.Dropdown("From", {"Top", "Bottom", "Left", "Right"}, function(Callback)
    local ViewportSize = CurrentCamera.ViewportSize
    local From = Callback == "Top" and Vector2new(ViewportSize.X / 2, ViewportSize.Y - ViewportSize.Y) or Callback == "Bottom" and Vector2new(ViewportSize.X / 2, ViewportSize.Y) or Callback == "Left" and Vector2new(ViewportSize.X - ViewportSize.X, ViewportSize.Y / 2) or Callback == "Right" and Vector2new(ViewportSize.X, ViewportSize.Y / 2);
    EspSettings.TracerFrom = From
    SetProperties({ Tracer = { From = From } });
end);
TracerSettingsUI.Slider("Tracer Transparency", {Min = 0, Max = 1, Default = EspSettings.TracerTrancparency, Step = .1}, function(Callback)
    EspSettings.TracerTrancparency = Callback
    SetProperties({ Tracer = { Transparency = Callback } });
end);
TracerSettingsUI.Slider("Tracer Thickness", {Min = 0, Max = 5, Default = EspSettings.TracerThickness, Step = .1}, function(Callback)
    EspSettings.TracerThickness = Callback
    SetProperties({ Tracer = { Thickness = Callback } });
end);

SilentAim.Toggle("Silent Aim", AimbotSettings.SilentAim, function(Callback)
    AimbotSettings.SilentAim = Callback
end);
SilentAim.Toggle("Wallbang", AimbotSettings.Wallbang, function(Callback)
    AimbotSettings.Wallbang = Callback
end);
SilentAim.Dropdown("Redirect", AimPartOptions, function(Callback)
    AimbotSettings.SilentAimRedirect = Callback
end);
SilentAim.Slider("Hit Chance", {Min = 0, Max = 100, Default = AimbotSettings.SilentAimHitChance, Step = 1}, function(Callback)
    AimbotSettings.SilentAimHitChance = Callback
end);

SilentAim.Dropdown("Target Method", {"Closest Cursor", "Closest Player"}, function(Callback)
    AimbotSettings.SilentAimTargetMethod = Callback
end);

AimbotUI.Toggle("Aimbot (M2)", AimbotSettings.Enabled, function(Callback)
    AimbotSettings.Enabled = Callback
    if (not AimbotSettings.FirstPerson and not AimbotSettings.ThirdPerson) then
        AimbotSettings.FirstPerson = true
    end
end);
AimbotUI.Toggle("Left Shift Acts As C (Slide)", Settings.LeftShiftToCEnabled, function(Callback)
    local Enabled = setLeftShiftToCEnabled(Callback)
    Settings.LeftShiftToCEnabled = Enabled and Callback or false
    saveSettings()
end);
AimbotUI.Dropdown("Target Part", AimPartOptions, function(Callback)
    AimbotSettings.Aimlock = Callback
end);
AimbotUI.Dropdown("Target Method", {"Closest Cursor", "Closest Player"}, function(Callback)
    AimbotSettings.AimbotTargetMethod = Callback
end);
AimbotUI.Slider("Aimbot Smoothness", {Min = 1, Max = 10, Default = AimbotSettings.Smoothness, Step = .5}, function(Callback)
    AimbotSettings.Smoothness = Callback
end);
local sortTeams = function(Callback)
    table.clear(AimbotSettings.BlacklistedTeams);
    if (Callback == "Enemies") then
        table.insert(AimbotSettings.BlacklistedTeams, LocalPlayer.Team);
    end
    if (Callback == "Allies") then
        local AllTeams = Teams:GetTeams();
        table.remove(AllTeams, table.find(AllTeams, LocalPlayer.Team));
        AimbotSettings.BlacklistedTeams = AllTeams
    end
end
AimbotUI.Dropdown("Team Target", {"Allies", "Enemies", "All"}, sortTeams);
sortTeams("Enemies");
AimbotUI.Dropdown("Aimlock Type", {"Third Person", "First Person"}, function(callback)
    if (callback == "Third Person") then
        AimbotSettings.ThirdPerson = true
        AimbotSettings.FirstPerson = false
    else
        AimbotSettings.ThirdPerson = false
        AimbotSettings.FirstPerson = true
    end
end);

AimbotUI.Toggle("Show Fov", AimbotSettings.ShowFov, function(Callback)
    AimbotSettings.ShowFov = Callback
    FOV.Visible = Callback
end);
AimbotUI.ColorPicker("Fov Color", AimbotSettings.FovColor, function(Callback)
    AimbotSettings.FovColor = Callback
    FOV.Color = Callback
    Snaplines.Color = Callback
end);
AimbotUI.Slider("Fov Size", {Min = 1, Max = 500, Default = AimbotSettings.FovSize, Step = 1}, function(Callback)
    AimbotSettings.FovSize = Callback
    FOV.Radius = Callback
end);
AimbotUI.Toggle("Enable Snaplines", AimbotSettings.Snaplines, function(Callback)
    AimbotSettings.Snaplines = Callback
end);
AimbotUI.Toggle("Team Color When Shootable", AimbotSettings.SnaplineTeamColorEnabled, function(Callback)
    AimbotSettings.SnaplineTeamColorEnabled = Callback
end);
TriggerBotUI.Toggle("Enable Trigger Bot", AimbotSettings.TriggerBotEnabled, function(Callback)
    AimbotSettings.TriggerBotEnabled = Callback
    TriggerBotNextShot = 0
end);
TriggerBotUI.Dropdown("Method", {"Within FOV", "On Target"}, function(Callback)
    AimbotSettings.TriggerBotMethod = Callback
end);
TriggerBotUI.Dropdown("Target", {"Allies", "Enemies", "All"}, function(Callback)
    AimbotSettings.TriggerBotTarget = Callback
end);
Window.SetPosition(Settings.WindowPosition);

MainUI.UI.Enabled = Settings.UIVisible
if (gethui) then
    MainUI.UI.Parent = gethui();
else
    local protect_gui = (getgenv().syn or getgenv()).protect_gui
    if (protect_gui) then
        protect_gui(MainUI.UI);
    end
    MainUI.UI.Parent = game:GetService("CoreGui");
end

UserInputService.InputBegan:Connect(function(Input, GameProcessed)
    if (FatesRun.Active and not GameProcessed and Input.KeyCode == Enum.KeyCode.LeftBracket) then
        MainUI.UI.Enabled = not MainUI.UI.Enabled
        Settings.UIVisible = MainUI.UI.Enabled
        saveSettings()
    end
end);

LocalPlayer.OnTeleport:Connect(function(TeleportState, DestinationPlaceId)
    if (TeleportState ~= Enum.TeleportState.Started or not FatesRun.Active) then
        return
    end

    if (DestinationPlaceId == 0) then
        local Disabled, DisableError = pcall(disableTeleportLoader)
        if (not Disabled) then
            warn("[fates] Could not disable teleport reload when leaving to the Roblox home page: "
                .. tostring(DisableError))
        end
    end

    FatesRun.Active = false
    Locked = false
    if (SwitchedCamera) then
        LocalPlayer.CameraMode = Enum.CameraMode.Classic
        SwitchedCamera = false
    end
    setLeftShiftToCEnabled(false)
    if (FatesRun.RenderConnection) then
        FatesRun.RenderConnection:Disconnect()
        FatesRun.RenderConnection = nil
    end
    for _, PlayerDrawings in pairs(Drawings) do
        RemovePlayerDrawings(PlayerDrawings)
    end
    RemoveDrawingObject(FOV)
    RemoveDrawingObject(Snaplines)
    MainUI.UI:Destroy()
    FatesRun.Gui = nil
end)

local QueueOnTeleport = ExecutorEnv.queue_on_teleport
if (type(QueueOnTeleport) ~= "function" and type(ExecutorEnv.syn) == "table") then
    QueueOnTeleport = ExecutorEnv.syn.queue_on_teleport
end
if (type(QueueOnTeleport) ~= "function" and type(ExecutorEnv.fluxus) == "table") then
    QueueOnTeleport = ExecutorEnv.fluxus.queue_on_teleport
end

if (type(QueueOnTeleport) == "function"
    and type(readfile) == "function"
    and type(writefile) == "function") then
    local TeleportSourceUrl = "https://raw.githubusercontent.com/Cxltures/Fegri/refs/heads/main/Fates.lua"
    local RequeueSnippet = "loadstring(readfile(" .. HttpService:JSONEncode(TeleportLoaderPath) .. "))()"
    local GuardedLoaderSource = "if not game:IsLoaded() then game.Loaded:Wait() end;"
        .. "if game.GameId~=" .. tostring(game.GameId) .. " then return end;"
        .. "local e=getgenv();local p=" .. HttpService:JSONEncode(TeleportLoaderPath) .. ";"
        .. "local ok,s=pcall(readfile,p);if not ok then warn('[fates] Could not read teleport loader: '..tostring(s));return end;"
        .. "local q=e.queue_on_teleport or (type(e.syn)=='table' and e.syn.queue_on_teleport) or (type(e.fluxus)=='table' and e.fluxus.queue_on_teleport);"
        .. "if type(q)~='function' then return end;"
        .. "e.queue_on_teleport=function() local saved,err=pcall(writefile,p,s);e.queue_on_teleport=q;"
        .. "if not saved then warn('[fates] Could not restore guarded teleport loader: '..tostring(err));return end;"
        .. "local queued,queueError=pcall(q," .. HttpService:JSONEncode(RequeueSnippet) .. ");"
        .. "if not queued then warn('[fates] Could not queue teleport reload: '..tostring(queueError)) end end;"
        .. "loadstring(game:HttpGet(" .. HttpService:JSONEncode(TeleportSourceUrl) .. "))()"

    local WriteOk, WriteError = pcall(writefile, TeleportLoaderPath, GuardedLoaderSource)
    if (WriteOk) then
        local QueueOk, QueueError = pcall(QueueOnTeleport, RequeueSnippet)
        if (not QueueOk) then
            warn("[fates] Could not queue teleport reload: " .. tostring(QueueError))
        end
    else
        warn("[fates] Could not save guarded teleport loader: " .. tostring(WriteError))
    end
elseif (type(QueueOnTeleport) == "function") then
    warn("[fates] Auto-reload needs executor readfile and writefile support.")
end

while task.wait(5) do
    if (not FatesRun.Active) then
        break
    end
    Settings.WindowPosition = Window.GetPosition();
    saveSettings()
end
