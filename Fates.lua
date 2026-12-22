if (not game:IsLoaded()) then
    game.Loaded:Wait();
end

local ExecutorEnv = getgenv()
local ServerKey = tostring(game.PlaceId) .. ":" .. tostring(game.JobId)
local PreviousRun = ExecutorEnv.FatesESPInstance
if (type(PreviousRun) == "table") then
    if (PreviousRun.ServerKey == ServerKey) then
        return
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
}
ExecutorEnv.FatesESPInstance = FatesRun

local UILibrary = loadstring(game:HttpGet("https://raw.githubusercontent.com/fatesc/fates-esp/main/ui.lua"))();

local PlaceId = game.PlaceId

local Players = game:GetService("Players");
local HttpService = game:GetService("HttpService");
local Workspace = game:GetService("Workspace");
local Teams = game:GetService("Teams")
local UserInputService = game:GetService("UserInputService")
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

local DefaultSettings = {
    Esp = {
        NamesEnabled = true,
        DisplayNamesEnabled = false,
        DistanceEnabled = true,
        HealthEnabled = true,
        HealthBarEnabled = false,
        TracersEnabled = false,
        BoxEsp = false,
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
        SilentAim = false,
        Wallbang = false,
        ShowFov = false,
        Snaplines = true,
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
        RainbowFov = false,
        Aimlock = "Head",
        SilentAimRedirect = "Head",
        BlacklistedTeams = {}
    },
    UIVisible = true,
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
            if (Decoded.Aimbot.RainbowFov == nil) then
                Decoded.Aimbot.RainbowFov = DefaultSettings.Aimbot.RainbowFov
            end
        end
        if (type(Decoded.Esp) == "table" and Decoded.Esp.HealthBarEnabled == nil) then
            Decoded.Esp.HealthBarEnabled = DefaultSettings.Esp.HealthBarEnabled
        end
        if (Decoded.UIVisible == nil) then
            Decoded.UIVisible = DefaultSettings.UIVisible
        end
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

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse();
local MouseVector = Vector2new(Mouse.X, Mouse.Y);
local Characters = {}

type GameOverrides = {
    GetCharacter: ((Player) -> Model?)?,
    GetTeam: ((Player) -> Team?)?,
}

local CustomGet: {[number]: () -> GameOverrides} = {
    [0] = function()
        return {}
    end
}

local Get: GameOverrides? = nil
if (CustomGet[PlaceId]) then
    Get = CustomGet[PlaceId]();
end

local GetCharacter = function(Player: Player): Model?
    local GetCharacterOverride = Get and Get.GetCharacter
    if (type(GetCharacterOverride) == "function") then
        return GetCharacterOverride(Player);
    end
    return Player.Character
end
local CharacterAdded = function(Player, Callback)
    if (Get) then
        return
    end
    Player.CharacterAdded:Connect(Callback);
end
local CharacterRemoving = function(Player, Callback)
    if (Get) then
        return
    end
    Player.CharacterRemoving:Connect(Callback);
end

local GetTeam = function(Player: Player): Team?
    local GetTeamOverride = Get and Get.GetTeam
    if (type(GetTeamOverride) == "function") then
        return GetTeamOverride(Player);
    end
    return Player.Team
end

local Drawings = {}

local AimbotSettings = Settings.Aimbot
local EspSettings = Settings.Esp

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

table.insert(Drawings, FOV);
table.insert(Drawings, Snaplines);

local HandlePlayer = function(Player)
    local Character = GetCharacter(Player);
    if (Character) then
        Characters[Player] = Character
    end
    CharacterAdded(Player, function(Char)
        Characters[Player] = Char
    end);
    CharacterRemoving(Player, function(Char)
        Characters[Player] = nil
        local PlayerDrawings = Drawings[Player]
        if (PlayerDrawings) then
            PlayerDrawings.Text.Visible = false
            PlayerDrawings.Box.Visible = false
            PlayerDrawings.Tracer.Visible = false
            PlayerDrawings.HealthBarBackground.Visible = false
            PlayerDrawings.HealthBar.Visible = false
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
    }
end

for Index, Player in pairs(Players:GetPlayers()) do
    HandlePlayer(Player);
end
Players.PlayerAdded:Connect(function(Player)
    HandlePlayer(Player);
end);

Players.PlayerRemoving:Connect(function(Player)
    Characters[Player] = nil
    local PlayerDrawings = Drawings[Player]
    for Index, Drawing in pairs(PlayerDrawings or {}) do
        Drawing.Visible = false
    end
    Drawings[Player] = nil
end);

local SetProperties = function(Properties)
    for Player, PlayerDrawings in pairs(Drawings) do
        if (type(Player) ~= "number") then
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
end


local AimPartOptions: {string} = {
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

local GetAimPart = function(Character: Model, PartName: string): BasePart?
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

local GetScreenBounds = function(Character: Model)
    local MinX, MinY = math.huge, math.huge
    local MaxX, MaxY = -math.huge, -math.huge
    local HasFrontCorner = false

    for _, Part in ipairs(Character:GetChildren()) do
        if (Part:IsA("BasePart")) then
            for X = -1, 1, 2 do
                for Y = -1, 1, 2 do
                    for Z = -1, 1, 2 do
                        local Corner = Part.CFrame:PointToWorldSpace(Vector3new(
                            Part.Size.X * X / 2,
                            Part.Size.Y * Y / 2,
                            Part.Size.Z * Z / 2
                        ))
                        local Projected = WorldToViewportPoint(CurrentCamera, Corner)
                        if (Projected.Z > 0) then
                            HasFrontCorner = true
                            MinX = math.min(MinX, Projected.X)
                            MinY = math.min(MinY, Projected.Y)
                            MaxX = math.max(MaxX, Projected.X)
                            MaxY = math.max(MaxY, Projected.Y)
                        end
                    end
                end
            end
        end
    end

    if (not HasFrontCorner) then
        return nil
    end

    local Viewport = CurrentCamera.ViewportSize
    MinX = math.clamp(MinX, 0, Viewport.X)
    MinY = math.clamp(MinY, 0, Viewport.Y)
    MaxX = math.clamp(MaxX, 0, Viewport.X)
    MaxY = math.clamp(MaxY, 0, Viewport.Y)

    local Width = MaxX - MinX
    local Height = MaxY - MinY
    if (Width < 2 or Height < 2) then
        return nil
    end

    local MaxWidth = Viewport.X * 0.85
    local MaxHeight = Viewport.Y * 0.85
    if (Width > MaxWidth) then
        local CenterX = (MinX + MaxX) / 2
        MinX = math.max(0, CenterX - MaxWidth / 2)
        MaxX = math.min(Viewport.X, CenterX + MaxWidth / 2)
    end
    if (Height > MaxHeight) then
        local CenterY = (MinY + MaxY) / 2
        MinY = math.max(0, CenterY - MaxHeight / 2)
        MaxY = math.min(Viewport.Y, CenterY + MaxHeight / 2)
    end

    return MinX, MinY, MaxX, MaxY
end

local GetClosestPlayerAndRender = function()
    MouseVector = Vector2new(Mouse.X, Mouse.Y + Inset);
    local ClosestAimbot = create(3);
    local ClosestSilentAim = create(2);
    local AimbotDistance = math.huge
    local SilentAimDistance = math.huge

    if (AimbotSettings.ShowFov) then
        FOV.Position = MouseVector
        FOV.Visible = true
        Snaplines.Visible = false
    else
        FOV.Visible = false
    end

    local LocalRoot = Characters[LocalPlayer] and FindFirstChild(Characters[LocalPlayer], "HumanoidRootPart");
    for Player, Character in pairs(Characters) do
        if (Player == LocalPlayer) then continue; end
        local PlayerDrawings = Drawings[Player]
        local PlayerRoot = FindFirstChild(Character, "HumanoidRootPart");
        local PlayerTeam = GetTeam(Player);
        if (PlayerRoot) then
            local Redirect = GetAimPart(Character, AimbotSettings.Aimlock);
            if (not Redirect or not Redirect:IsA("BasePart")) then
                PlayerDrawings.Text.Visible = false
                PlayerDrawings.Box.Visible = false
                PlayerDrawings.Tracer.Visible = false
                PlayerDrawings.HealthBarBackground.Visible = false
                PlayerDrawings.HealthBar.Visible = false
                continue;
            end
            local RedirectPos = Redirect.Position
            local Tuple, Visible = WorldToViewportPoint(CurrentCamera, RedirectPos);
            local CharacterVec2 = Vector2new(Tuple.X, Tuple.Y);
            local Vector2Magnitude = (MouseVector - CharacterVec2).Magnitude
            local Vector3Magnitude = LocalRoot and LocalRoot:IsA("BasePart")
                and (RedirectPos - LocalRoot.Position).Magnitude or math.huge
            local InRenderDistance = Vector3Magnitude <= EspSettings.RenderDistance

            if (not Tfind(AimbotSettings.BlacklistedTeams, PlayerTeam)) then
                local InFovRadius = Vector2Magnitude <= FOV.Radius
                local AimbotCandidateDistance = AimbotSettings.AimbotTargetMethod == "Closest Player"
                    and Vector3Magnitude or Vector2Magnitude
                if (Visible and InFovRadius and AimbotCandidateDistance < AimbotDistance) then
                    AimbotDistance = AimbotCandidateDistance
                    ClosestAimbot = {Character, CharacterVec2, Redirect}
                    if (AimbotSettings.Snaplines and AimbotSettings.ShowFov) then
                        Snaplines.Visible = true
                        Snaplines.From = MouseVector
                        Snaplines.To = CharacterVec2
                    else
                        Snaplines.Visible = false
                    end
                end

                local SilentRedirect = GetAimPart(Character, AimbotSettings.SilentAimRedirect)
                if (SilentRedirect) then
                    local SilentTuple, SilentVisible = WorldToViewportPoint(CurrentCamera, SilentRedirect.Position)
                    local SilentVector = Vector2new(SilentTuple.X, SilentTuple.Y)
                    local SilentScreenDistance = (MouseVector - SilentVector).Magnitude
                    local SilentWorldDistance = LocalRoot and LocalRoot:IsA("BasePart")
                        and (SilentRedirect.Position - LocalRoot.Position).Magnitude or math.huge
                    local SilentCandidateDistance = AimbotSettings.SilentAimTargetMethod == "Closest Player"
                        and SilentWorldDistance or SilentScreenDistance
                    if (SilentVisible and SilentScreenDistance <= FOV.Radius and SilentCandidateDistance < SilentAimDistance) then
                        SilentAimDistance = SilentCandidateDistance
                        ClosestSilentAim = {Character, Player}
                    end
                end
            end

            if (InRenderDistance and Visible and not Tfind(EspSettings.BlacklistedTeams, PlayerTeam)) then
                local CharacterHumanoid = FindFirstChildWhichIsA(Character, "Humanoid") or { Health = 0, MaxHealth = 0 };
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
                    BoundsLeft, BoundsTop, BoundsRight, BoundsBottom = GetScreenBounds(Character)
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

                if (EspSettings.TeamColors) then
                    local TeamColor;
                    if (PlayerTeam) then
                        local BrickTeamColor = PlayerTeam.TeamColor
                        TeamColor = BrickTeamColor.Color
                    else
                        TeamColor = Color3new(0.639216, 0.635294, 0.647059);
                    end
                    PlayerDrawings.Text.Color = TeamColor
                    PlayerDrawings.Box.Color = TeamColor
                    PlayerDrawings.Tracer.Color = TeamColor
                end

                PlayerDrawings.Text.Visible = true
                PlayerDrawings.Box.Visible = EspSettings.BoxEsp and BoundsLeft ~= nil
                PlayerDrawings.Tracer.Visible = EspSettings.TracersEnabled
                PlayerDrawings.HealthBarBackground.Visible = EspSettings.HealthBarEnabled and BoundsLeft ~= nil
                PlayerDrawings.HealthBar.Visible = EspSettings.HealthBarEnabled and BoundsLeft ~= nil
            else
                PlayerDrawings.Text.Visible = false
                PlayerDrawings.Box.Visible = false
                PlayerDrawings.Tracer.Visible = false
                PlayerDrawings.HealthBarBackground.Visible = false
                PlayerDrawings.HealthBar.Visible = false
            end
        else
            PlayerDrawings.Text.Visible = false
            PlayerDrawings.Box.Visible = false
            PlayerDrawings.Tracer.Visible = false
            PlayerDrawings.HealthBarBackground.Visible = false
            PlayerDrawings.HealthBar.Visible = false
        end
    end

    return ClosestAimbot[1], ClosestAimbot[2], ClosestAimbot[3],
        ClosestSilentAim[1], ClosestSilentAim[2]
end

local Locked, SwitchedCamera = false, false
UserInputService.InputBegan:Connect(function(Inp)
    if (AimbotSettings.Enabled and Inp.UserInputType == Enum.UserInputType.MouseButton2) then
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

local ClosestCharacter, Vector, Aimlock, SilentAimCharacter, SilentAimPlayer;
local GetSilentAimPart = function(): BasePart?
    if (not SilentAimCharacter) then
        return nil
    end
    return GetAimPart(SilentAimCharacter, AimbotSettings.SilentAimRedirect)
end

RunService.RenderStepped:Connect(function()
    ClosestCharacter, Vector, Aimlock, SilentAimCharacter, SilentAimPlayer = GetClosestPlayerAndRender();
    if (AimbotSettings.RainbowFov) then
        local Hue = (os.clock() * 0.15) % 1
        local RainbowColor = Color3.fromHSV(Hue, 1, 1)
        FOV.Color = RainbowColor
        Snaplines.Color = RainbowColor
    end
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
end);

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
    randomised = random(1, 10);
    randomisedVector = Vector3new(random(1, 10), random(1, 10), random(1, 10));
end);

MetaMethodHooks.Index = function(...)
    local __Index = OldMetaMethods.__index
    local SilentAimPart = GetSilentAimPart()

    if (SilentAimPlayer and SilentAimCharacter and SilentAimPart and ... == Mouse and not checkcaller()) then
        local CallingScript = getfenv(2).script;
        if (CallingScript.Name == "CallingScript") then
            return __Index(...);
        end

        local _Mouse, Index = ...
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

for Index, Function in pairs(HookedFunctions) do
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
    AimbotSettings.RainbowFov = false
    FOV.Color = Callback
    Snaplines.Color = Callback
end);
AimbotUI.Toggle("Rainbow FOV", AimbotSettings.RainbowFov, function(Callback)
    AimbotSettings.RainbowFov = Callback
    if (not Callback) then
        FOV.Color = AimbotSettings.FovColor
        Snaplines.Color = AimbotSettings.FovColor
    end
end);
AimbotUI.Slider("Fov Size", {Min = 1, Max = 500, Default = AimbotSettings.FovSize, Step = 1}, function(Callback)
    AimbotSettings.FovSize = Callback
    FOV.Radius = Callback
end);
AimbotUI.Toggle("Enable Snaplines", AimbotSettings.Snaplines, function(Callback)
    AimbotSettings.Snaplines = Callback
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
    if (not GameProcessed and Input.KeyCode == Enum.KeyCode.LeftBracket) then
        MainUI.UI.Enabled = not MainUI.UI.Enabled
        Settings.UIVisible = MainUI.UI.Enabled
        saveSettings()
    end
end);

local QueueOnTeleport = ExecutorEnv.queue_on_teleport
if (type(QueueOnTeleport) ~= "function" and type(ExecutorEnv.syn) == "table") then
    QueueOnTeleport = ExecutorEnv.syn.queue_on_teleport
end
if (type(QueueOnTeleport) ~= "function" and type(ExecutorEnv.fluxus) == "table") then
    QueueOnTeleport = ExecutorEnv.fluxus.queue_on_teleport
end

if (type(QueueOnTeleport) == "function") then
    local TeleportLoaderPath = "FatesTeleportLoader.lua"
    local TeleportSourceUrl = "https://raw.githubusercontent.com/Cxltures/Fegri/refs/heads/main/Fates.lua"
    local RequeueSnippet = "loadstring(readfile(" .. HttpService:JSONEncode(TeleportLoaderPath) .. "))()"
    local LoaderSource = "local e=getgenv();local q=e.queue_on_teleport or (type(e.syn)=='table' and e.syn.queue_on_teleport) or (type(e.fluxus)=='table' and e.fluxus.queue_on_teleport);if type(q)=='function' then q("
        .. HttpService:JSONEncode(RequeueSnippet)
        .. ") end;loadstring(game:HttpGet("
        .. HttpService:JSONEncode(TeleportSourceUrl)
        .. "))()"

    if (type(writefile) ~= "function" or type(readfile) ~= "function") then
        warn("[fates] This executor needs readfile and writefile for repeated teleport reloads.")
    else
        local WriteOk, WriteError = pcall(writefile, TeleportLoaderPath, LoaderSource)
        if (WriteOk) then
            local QueueOk, QueueError = pcall(QueueOnTeleport, RequeueSnippet)
            if (not QueueOk) then
                warn("[fates] Could not queue script reload: " .. tostring(QueueError))
            end
        else
            warn("[fates] Could not save the teleport loader: " .. tostring(WriteError))
        end
    end
else
    warn("[fates] This executor does not expose a queue-on-teleport API.")
end

while task.wait(5) do
    Settings.WindowPosition = Window.GetPosition();
    saveSettings()
end
