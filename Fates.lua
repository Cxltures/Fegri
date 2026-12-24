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

local LoaderDisabled, LoaderDisableError = pcall(function()
    disableTeleportLoader()
end)
if (not LoaderDisabled) then
    warn("[fates] Could not disable the old teleport loader: " .. tostring(LoaderDisableError))
end

if (type(PreviousRun) == "table") then
    if (type(PreviousRun.Cleanup) == "function") then
        local Cleaned, CleanupError = pcall(PreviousRun.Cleanup)
        if (not Cleaned) then
            warn("[fates] Previous run cleanup failed: " .. tostring(CleanupError))
        end
    else
        PreviousRun.Active = false
        if (PreviousRun.RenderConnection) then
            PreviousRun.RenderConnection:Disconnect()
        end
        if (type(PreviousRun.NPCConnections) == "table") then
            for _, Connection in ipairs(PreviousRun.NPCConnections) do
                Connection:Disconnect()
            end
        end
        if (typeof(PreviousRun.Gui) == "Instance" and PreviousRun.Gui.Parent) then
            pcall(function()
                PreviousRun.Gui:Destroy()
            end)
        end
    end
end

local FatesRun = {
    ServerKey = ServerKey,
    Gui = nil,
    Active = true,
    RenderConnection = nil,
    Connections = {},
}
ExecutorEnv.FatesESPInstance = FatesRun

local function TrackConnection(Signal, Callback, Collection)
    local Connection = Signal:Connect(Callback)
    table.insert(FatesRun.Connections, Connection)
    if (Collection) then
        table.insert(Collection, Connection)
    end
    return Connection
end

local function DisconnectTrackedConnection(Connection)
    Connection:Disconnect()
    for Index = #FatesRun.Connections, 1, -1 do
        if (FatesRun.Connections[Index] == Connection) then
            table.remove(FatesRun.Connections, Index)
            break
        end
    end
end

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

local create = table.create
local format = string.format
local floor = math.floor
local gsub = string.gsub
local sub = string.sub
local upper = string.upper
local random = math.random
local ClosestBodyPartOption = "Closest Body Part to Cursor"
local TargetMethodOptions = {
    "Closest Cursor",
    "Closest Player",
    "Lowest Health",
    "Highest Health",
    "Sticky Target",
    "Lock Target",
}
local SilentAimTargetMethodOptions = {
    "Closest Cursor",
    "Closest Player",
    "Lowest Health",
    "Highest Health",
}
local AimbotMethodOptions = {
    "Camera",
    "Camera Instant",
    "Camera Direct",
    "Camera Smooth",
    "Camera Lerp",
    "Camera Tween",
    "Camera Slerp",
    "Mouse Relative",
    "Mouse Relative Smooth",
    "Mouse Absolute",
    "Mouse Absolute Smooth",
    "Mouse Move",
    "Mouse API",
    "Mouse Screen",
    "Mouse Teleport",
    "Mouse Relative + Camera",
    "Mouse Hybrid",
    "CFrame",
    "CFrame LookAt",
    "CFrame Rotation",
    "CFrame Smooth",
    "Viewport",
}
local SilentAimMethodOptions = {
    "Mouse Properties",
    "Mouse",
    "Mouse Hook",
    "Mouse Target",
    "Mouse Hit",
    "Mouse X/Y",
    "GetMouse",
    "Raycast",
    "Raycast Params",
    "Workspace Raycast",
    "Ray",
    "FindPartOnRay",
    "Workspace FindPartOnRay",
    "FindPartOnRayWithIgnoreList",
    "Workspace FindPartOnRayWithIgnoreList",
    "Namecall",
    "Workspace Hook",
    "Metatable Hook",
    "Both",
    "Combined",
    "All",
}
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
        RenderDistance = 50000,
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
        SilentAimMethod = "Both",
        Wallbang = false,
        Wallcheck = false,
        StickyTarget = false,
        ShowFov = false,
        Snaplines = true,
        SnaplineTeamColorEnabled = false,
        ThirdPerson = false,
        FirstPerson = false,
        AimbotMethod = "Mouse Relative",
        AimbotTargetMethod = "Closest Cursor",
        SilentAimTargetMethod = "Closest Cursor",
        Smoothness = 1,
        AimbotHitChance = 100,
        SilentAimHitChance = 100,
        FovThickness = 1,
        FovTransparency = 1,
        FovSize = 150,
        FovColor = Color3new(1, 1, 1),
        Aimlock = "Head",
        SilentAimRedirect = "Head",
        BlacklistedTeams = {}
    },
    Universal = {
        NPCDetection = false,
        NPCESP = false,
        NPCAimbot = false,
        NPCAimlock = "Head",
        NPCAimbotMethod = "Mouse Relative",
        NPCAimbotTargetMethod = "Closest Cursor",
        NPCAimbotWallcheck = false,
        NPCAimbotSmoothness = 1,
        NPCSilentAim = false,
        NPCSilentAimMethod = "Both",
        NPCSilentAimRedirect = "Head",
        NPCSilentAimTargetMethod = "Closest Cursor",
        NPCSilentAimWallbang = false,
        NPCAimbotHitChance = 100,
        NPCSilentAimHitChance = 100,
    },
    Controls = {
        MenuToggleKey = "LeftBracket",
    },
    Customization = {
        PaletteVersion = 1,
        AccentColor = Color3.fromRGB(255, 79, 87),
        WindowColor = Color3.fromRGB(17, 17, 17),
        SectionColor = Color3.fromRGB(22, 22, 22),
        ControlColor = Color3.fromRGB(25, 25, 25),
        TextColor = Color3.fromRGB(200, 200, 200),
        SecondaryTextColor = Color3.fromRGB(150, 150, 150),
        WindowTransparency = 0,
    },
    UIVisible = true,
    LeftShiftToCEnabled = false,
    WindowPosition = UDim2.new(0.5, -410, 0.5, -280);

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

local function NormalizeHitChance(Value, Default)
    if (type(Value) ~= "number" or Value ~= Value) then
        return Default
    end
    return math.clamp(Value, 0, 100)
end

local function NormalizeOption(Value, Options, Default)
    for _, Option in ipairs(Options) do
        if (Value == Option) then
            return Value
        end
    end
    return Default
end

local function EnsureSettingsSection(Section, Defaults)
    if (type(Section) ~= "table") then
        Section = {}
    end
    for Key, Value in pairs(Defaults) do
        if (Section[Key] == nil) then
            Section[Key] = type(Value) == "table" and table.clone(Value) or Value
        end
    end
    return Section
end

local function PassesHitChance(Chance)
    return random(1, 100) <= math.clamp(Chance or 0, 0, 100)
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
        local SavedWindowPosition = Decoded.WindowPosition
        if (typeof(SavedWindowPosition) == "UDim2"
            and SavedWindowPosition.X.Scale == 0.5
            and SavedWindowPosition.X.Offset == -200
            and SavedWindowPosition.Y.Scale == 0.5
            and SavedWindowPosition.Y.Offset == -139) then
            Decoded.WindowPosition = DefaultSettings.WindowPosition
        elseif (typeof(SavedWindowPosition) == "UDim2"
            and SavedWindowPosition.X.Scale == 0.5
            and SavedWindowPosition.X.Offset == -260
            and SavedWindowPosition.Y.Scale == 0.5
            and SavedWindowPosition.Y.Offset == -190) then
            Decoded.WindowPosition = DefaultSettings.WindowPosition
        elseif (typeof(SavedWindowPosition) == "UDim2"
            and SavedWindowPosition.X.Scale == 0.5
            and SavedWindowPosition.X.Offset == -340
            and SavedWindowPosition.Y.Scale == 0.5
            and SavedWindowPosition.Y.Offset == -250) then
            Decoded.WindowPosition = DefaultSettings.WindowPosition
        end
        Decoded.Aimbot = EnsureSettingsSection(Decoded.Aimbot, DefaultSettings.Aimbot)
        Decoded.Esp = EnsureSettingsSection(Decoded.Esp, DefaultSettings.Esp)
        if (type(Decoded.Aimbot) == "table") then
            if (type(Decoded.Aimbot.BlacklistedTeams) ~= "table") then
                Decoded.Aimbot.BlacklistedTeams = {}
            end
            local LegacyTargetMethod = Decoded.Aimbot.ClosestCharacter and "Closest Player" or "Closest Cursor"
            Decoded.Aimbot.AimbotTargetMethod = NormalizeOption(
                Decoded.Aimbot.AimbotTargetMethod,
                TargetMethodOptions,
                LegacyTargetMethod
            )
            Decoded.Aimbot.SilentAimTargetMethod = NormalizeOption(
                Decoded.Aimbot.SilentAimTargetMethod,
                SilentAimTargetMethodOptions,
                LegacyTargetMethod
            )
            Decoded.Aimbot.AimbotMethod = NormalizeOption(
                Decoded.Aimbot.AimbotMethod,
                AimbotMethodOptions,
                DefaultSettings.Aimbot.AimbotMethod
            )
            Decoded.Aimbot.SilentAimMethod = NormalizeOption(
                Decoded.Aimbot.SilentAimMethod,
                SilentAimMethodOptions,
                DefaultSettings.Aimbot.SilentAimMethod
            )
            if (Decoded.Aimbot.Aimlock == "Closest Body Part") then
                Decoded.Aimbot.Aimlock = ClosestBodyPartOption
            end
            if (Decoded.Aimbot.SilentAimRedirect == "Closest Body Part") then
                Decoded.Aimbot.SilentAimRedirect = ClosestBodyPartOption
            end
            Decoded.Aimbot.SnaplineTeamColorEnabled = Decoded.Aimbot.SnaplineTeamColorEnabled == true
            Decoded.Aimbot.TriggerBotEnabled = Decoded.Aimbot.TriggerBotEnabled == true
            Decoded.Aimbot.Wallcheck = Decoded.Aimbot.Wallcheck == true
            Decoded.Aimbot.StickyTarget = Decoded.Aimbot.StickyTarget == true
            Decoded.Aimbot.ShowFov = Decoded.Aimbot.ShowFov == true
            Decoded.Aimbot.Snaplines = Decoded.Aimbot.Snaplines == true
            Decoded.Aimbot.SnaplineTeamColorEnabled = Decoded.Aimbot.SnaplineTeamColorEnabled == true
            if (typeof(Decoded.Aimbot.FovColor) ~= "Color3") then
                Decoded.Aimbot.FovColor = DefaultSettings.Aimbot.FovColor
            end
            if (type(Decoded.Aimbot.FovSize) ~= "number"
                or Decoded.Aimbot.FovSize ~= Decoded.Aimbot.FovSize) then
                Decoded.Aimbot.FovSize = DefaultSettings.Aimbot.FovSize
            else
                Decoded.Aimbot.FovSize = math.clamp(Decoded.Aimbot.FovSize, 1, 500)
            end
            if (type(Decoded.Aimbot.FovThickness) ~= "number"
                or Decoded.Aimbot.FovThickness ~= Decoded.Aimbot.FovThickness) then
                Decoded.Aimbot.FovThickness = DefaultSettings.Aimbot.FovThickness
            else
                Decoded.Aimbot.FovThickness = math.clamp(Decoded.Aimbot.FovThickness, 0.1, 10)
            end
            if (type(Decoded.Aimbot.FovTransparency) ~= "number"
                or Decoded.Aimbot.FovTransparency ~= Decoded.Aimbot.FovTransparency) then
                Decoded.Aimbot.FovTransparency = DefaultSettings.Aimbot.FovTransparency
            else
                Decoded.Aimbot.FovTransparency = math.clamp(Decoded.Aimbot.FovTransparency, 0, 1)
            end
            if (type(Decoded.Aimbot.Smoothness) ~= "number"
                or Decoded.Aimbot.Smoothness ~= Decoded.Aimbot.Smoothness) then
                Decoded.Aimbot.Smoothness = DefaultSettings.Aimbot.Smoothness
            else
                Decoded.Aimbot.Smoothness = math.clamp(Decoded.Aimbot.Smoothness, 1, 10)
            end
            Decoded.Aimbot.AimbotHitChance = NormalizeHitChance(
                Decoded.Aimbot.AimbotHitChance,
                DefaultSettings.Aimbot.AimbotHitChance
            )
            Decoded.Aimbot.SilentAimHitChance = NormalizeHitChance(
                Decoded.Aimbot.SilentAimHitChance,
                DefaultSettings.Aimbot.SilentAimHitChance
            )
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
        if (type(Decoded.Esp) == "table") then
            if (type(Decoded.Esp.BlacklistedTeams) ~= "table") then
                Decoded.Esp.BlacklistedTeams = {}
            end
            if (type(Decoded.Esp.RenderDistance) ~= "number"
                or Decoded.Esp.RenderDistance ~= Decoded.Esp.RenderDistance
                or Decoded.Esp.RenderDistance < 1000
                or Decoded.Esp.RenderDistance == math.huge) then
                Decoded.Esp.RenderDistance = DefaultSettings.Esp.RenderDistance
            end
            Decoded.Esp.ChamsEnabled = Decoded.Esp.ChamsEnabled == true
            Decoded.Esp.SkeletonEnabled = Decoded.Esp.SkeletonEnabled == true
        end
        if (type(Decoded.Universal) ~= "table") then
            Decoded.Universal = {}
        end
        for Key, Value in pairs(DefaultSettings.Universal) do
            if (Decoded.Universal[Key] == nil) then
                Decoded.Universal[Key] = Value
            end
        end
        Decoded.Universal.NPCScanInterval = nil
        Decoded.Universal.NPCAimbotHitChance = NormalizeHitChance(
            Decoded.Universal.NPCAimbotHitChance,
            DefaultSettings.Universal.NPCAimbotHitChance
        )
        Decoded.Universal.NPCSilentAimHitChance = NormalizeHitChance(
            Decoded.Universal.NPCSilentAimHitChance,
            DefaultSettings.Universal.NPCSilentAimHitChance
        )
        Decoded.Universal.NPCAimlock = NormalizeOption(
            Decoded.Universal.NPCAimlock,
            AimPartOptions,
            DefaultSettings.Universal.NPCAimlock
        )
        Decoded.Universal.NPCAimbotMethod = NormalizeOption(
            Decoded.Universal.NPCAimbotMethod,
            AimbotMethodOptions,
            DefaultSettings.Universal.NPCAimbotMethod
        )
        Decoded.Universal.NPCAimbotTargetMethod = NormalizeOption(
            Decoded.Universal.NPCAimbotTargetMethod,
            TargetMethodOptions,
            DefaultSettings.Universal.NPCAimbotTargetMethod
        )
        Decoded.Universal.NPCAimbotWallcheck = Decoded.Universal.NPCAimbotWallcheck == true
        if (type(Decoded.Universal.NPCAimbotSmoothness) ~= "number"
            or Decoded.Universal.NPCAimbotSmoothness ~= Decoded.Universal.NPCAimbotSmoothness) then
            Decoded.Universal.NPCAimbotSmoothness = DefaultSettings.Universal.NPCAimbotSmoothness
        else
            Decoded.Universal.NPCAimbotSmoothness = math.clamp(Decoded.Universal.NPCAimbotSmoothness, 1, 10)
        end
        Decoded.Universal.NPCSilentAimMethod = NormalizeOption(
            Decoded.Universal.NPCSilentAimMethod,
            SilentAimMethodOptions,
            DefaultSettings.Universal.NPCSilentAimMethod
        )
        Decoded.Universal.NPCSilentAimRedirect = NormalizeOption(
            Decoded.Universal.NPCSilentAimRedirect,
            AimPartOptions,
            DefaultSettings.Universal.NPCSilentAimRedirect
        )
        Decoded.Universal.NPCSilentAimTargetMethod = NormalizeOption(
            Decoded.Universal.NPCSilentAimTargetMethod,
            SilentAimTargetMethodOptions,
            DefaultSettings.Universal.NPCSilentAimTargetMethod
        )
        Decoded.Universal.NPCSilentAimWallbang = Decoded.Universal.NPCSilentAimWallbang == true
        if (type(Decoded.Controls) ~= "table") then
            Decoded.Controls = {}
        end
        for Key, Value in pairs(DefaultSettings.Controls) do
            if (Decoded.Controls[Key] == nil) then
                Decoded.Controls[Key] = Value
            end
        end
        if (type(Decoded.Controls.MenuToggleKey) ~= "string"
            or not Enum.KeyCode[Decoded.Controls.MenuToggleKey]) then
            Decoded.Controls.MenuToggleKey = DefaultSettings.Controls.MenuToggleKey
        end
        local HasCurrentPalette = type(Decoded.Customization) == "table"
            and Decoded.Customization.PaletteVersion == DefaultSettings.Customization.PaletteVersion
        Decoded.Customization = EnsureSettingsSection(
            Decoded.Customization,
            DefaultSettings.Customization
        )
        if (not HasCurrentPalette) then
            for Key, Value in pairs(DefaultSettings.Customization) do
                if (Key ~= "PaletteVersion") then
                    Decoded.Customization[Key] = Value
                end
            end
        end
        Decoded.Customization.PaletteVersion = DefaultSettings.Customization.PaletteVersion
        for Key, Value in pairs(DefaultSettings.Customization) do
            if (Key ~= "PaletteVersion"
                and Key ~= "WindowTransparency"
                and typeof(Decoded.Customization[Key]) ~= "Color3") then
                Decoded.Customization[Key] = Value
            end
        end
        if (type(Decoded.Customization.WindowTransparency) ~= "number"
            or Decoded.Customization.WindowTransparency ~= Decoded.Customization.WindowTransparency) then
            Decoded.Customization.WindowTransparency = DefaultSettings.Customization.WindowTransparency
        else
            Decoded.Customization.WindowTransparency =
                math.clamp(Decoded.Customization.WindowTransparency, 0, 0.6)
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
    local Encoded
    local ConfigEncoded, ConfigEncodeError = pcall(function()
        Encoded = HttpService:JSONEncode(EncodeConfig(Settings))
    end)
    if (not ConfigEncoded) then
        warn("[fates] Could not encode settings: " .. tostring(ConfigEncodeError))
        return
    end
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

TrackConnection(UserInputService.WindowFocusReleased, function()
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
local NPCDrawings = {}

local AimbotSettings = Settings.Aimbot
local EspSettings = Settings.Esp
local UniversalSettings = Settings.Universal

local function IsTeamListed(List, Team)
    if (not Team) then
        return false
    end
    for _, ListedTeam in ipairs(List or {}) do
        if (ListedTeam == Team) then
            return true
        end
        if (type(ListedTeam) == "string" and ListedTeam == Team.Name) then
            return true
        end
        if (typeof(ListedTeam) == "Instance" and ListedTeam.Name == Team.Name) then
            return true
        end
    end
    return false
end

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
    table.clear(PlayerDrawings.Skeleton.Parts)
    PlayerDrawings.Skeleton.Character = nil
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

local UpdatePlayerHighlight = function(PlayerDrawings, Character, Color)
    local Highlight = EnsurePlayerHighlight(PlayerDrawings)
    if (Highlight.Adornee ~= Character) then
        Highlight.Adornee = Character
    end
    if (Highlight.FillColor ~= Color) then
        Highlight.FillColor = Color
    end
    if (Highlight.OutlineColor ~= EspSettings.OutlineColor) then
        Highlight.OutlineColor = EspSettings.OutlineColor
    end
    if (not Highlight.Enabled) then
        Highlight.Enabled = true
    end
end

local FOV = Drawing.new("Circle");
FOV.Color = AimbotSettings.FovColor
FOV.Thickness = AimbotSettings.FovThickness
FOV.Transparency = AimbotSettings.FovTransparency
FOV.Filled = false
FOV.Radius = AimbotSettings.FovSize
FOV.NumSides = 64
FOV.ZIndex = 10
FOV.Visible = false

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
    TrackConnection(Player.CharacterAdded, function(Char)
        Characters[Player] = Char
    end);
    TrackConnection(Player.CharacterRemoving, function()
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
        Skeleton = {Lines = {}, Mode = nil, Positions = {}, Parts = {}, Character = nil},
        Highlight = nil,
    }
end

for _, Player in pairs(Players:GetPlayers()) do
    HandlePlayer(Player);
end
TrackConnection(Players.PlayerAdded, function(Player)
    HandlePlayer(Player);
end);

TrackConnection(Players.PlayerRemoving, function(Player)
    Characters[Player] = nil
    RemovePlayerDrawings(Drawings[Player])
    Drawings[Player] = nil
end);

local SetProperties = function(Properties)
    local function Apply(DrawingSet)
        for Property, Value in pairs(Properties.Tracer or {}) do
            DrawingSet.Tracer[Property] = Value
        end
        for Property, Value in pairs(Properties.Text or {}) do
            DrawingSet.Text[Property] = Value
        end
        for Property, Value in pairs(Properties.Box or {}) do
            DrawingSet.Box[Property] = Value
        end
    end
    for _, PlayerDrawings in pairs(Drawings) do
        Apply(PlayerDrawings)
    end
    for _, NPCDrawing in pairs(NPCDrawings) do
        Apply(NPCDrawing)
    end
end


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
    local Skeleton = PlayerDrawings.Skeleton
    local Viewport = CurrentCamera.ViewportSize
    local Positions = Skeleton.Positions
    local Parts = Skeleton.Parts
    if (Skeleton.Character ~= Character) then
        table.clear(Parts)
        Skeleton.Character = Character
    end
    table.clear(Positions)

    for _, PartName in ipairs(PartNames) do
        local Part = Parts[PartName]
        if (not Part or not Part.Parent) then
            Part = FindFirstChild(Character, PartName)
            if (Part and Part:IsA("BasePart")) then
                Parts[PartName] = Part
            else
                Parts[PartName] = nil
                Part = nil
            end
        end
        if (Part) then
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

-- ============================================================================
-- NPC / Universal Model Detection
-- ============================================================================
local NPCs = {}
local NPCRoots = {}
local NPCHumanoids = {}
local NPCConnections = {}
FatesRun.NPCConnections = NPCConnections

local function IsPlayerCharacter(Model)
    return Players:GetPlayerFromCharacter(Model) ~= nil
end

local function GetNPCRoot(Model)
    local Cached = NPCRoots[Model]
    if (Cached == false) then
        return nil
    end
    if (Cached and Cached.Parent and Cached:IsDescendantOf(Model)) then
        return Cached
    end
    local Root = FindFirstChild(Model, "HumanoidRootPart")
    if (Root and Root:IsA("BasePart")) then
        NPCRoots[Model] = Root
        return Root
    end
    Root = FindFirstChild(Model, "Head")
    if (Root and Root:IsA("BasePart")) then
        NPCRoots[Model] = Root
        return Root
    end
    Root = FindFirstChild(Model, "Torso")
        or FindFirstChild(Model, "UpperTorso")
        or FindFirstChild(Model, "LowerTorso")
    if (Root and Root:IsA("BasePart")) then
        NPCRoots[Model] = Root
        return Root
    end
    for _, Part in ipairs(Model:GetDescendants()) do
        if (Part:IsA("BasePart")) then
            NPCRoots[Model] = Part
            return Part
        end
    end
    NPCRoots[Model] = false
    return nil
end

local function CreateNPCDrawings(Model)
    if (NPCDrawings[Model]) then
        return
    end
    local Text = Drawing.new("Text")
    Text.Color = EspSettings.Color
    Text.OutlineColor = EspSettings.OutlineColor
    Text.Size = EspSettings.Size
    Text.Transparency = EspSettings.Transparency
    Text.Center = true
    Text.Outline = true

    local Tracer = Drawing.new("Line")
    Tracer.Color = EspSettings.Color
    Tracer.From = Vector2new(CurrentCamera.ViewportSize.X / 2, CurrentCamera.ViewportSize.Y)
    Tracer.Thickness = EspSettings.TracerThickness
    Tracer.Transparency = EspSettings.TracerTrancparency

    local HealthBarBackground = Drawing.new("Line")
    HealthBarBackground.Color = Color3new(0.08, 0.08, 0.08)
    HealthBarBackground.Thickness = 5
    HealthBarBackground.Transparency = 0.9

    local HealthBar = Drawing.new("Line")
    HealthBar.Thickness = 3
    HealthBar.Transparency = 1

    local Box = Drawing.new("Quad")
    Box.Thickness = EspSettings.Thickness
    Box.Transparency = EspSettings.Transparency
    Box.Filled = false
    Box.Color = EspSettings.Color

    NPCDrawings[Model] = {
        Text = Text,
        Tracer = Tracer,
        Box = Box,
        HealthBarBackground = HealthBarBackground,
        HealthBar = HealthBar,
        Skeleton = { Lines = {}, Mode = nil, Positions = {}, Parts = {}, Character = nil },
        Highlight = nil,
    }
end

local function RemoveNPCModel(Model)
    local ModelDrawings = NPCDrawings[Model]
    if (ModelDrawings) then
        RemovePlayerDrawings(ModelDrawings)
    end
    NPCDrawings[Model] = nil
    NPCRoots[Model] = nil
    NPCHumanoids[Model] = nil
    NPCs[Model] = nil
end

local function UpdateNPCModel(Model)
    if (not UniversalSettings.NPCDetection
        or not Model:IsDescendantOf(Workspace)
        or IsPlayerCharacter(Model)) then
        RemoveNPCModel(Model)
        return
    end

    local Humanoid = FindFirstChildWhichIsA(Model, "Humanoid")
    local Root = GetNPCRoot(Model)
    if (not Humanoid or not Root) then
        RemoveNPCModel(Model)
        return
    end

    NPCs[Model] = Model
    NPCHumanoids[Model] = Humanoid
    if (not NPCDrawings[Model]) then
        CreateNPCDrawings(Model)
    end
end

local function FindNPCModel(Instance_)
    local Model = Instance_:IsA("Model") and Instance_ or Instance_:FindFirstAncestorOfClass("Model")
    while (Model) do
        if (IsPlayerCharacter(Model)) then
            return nil
        end
        if (FindFirstChildWhichIsA(Model, "Humanoid")) then
            return Model
        end
        local Parent = Model.Parent
        Model = Parent and Parent:FindFirstAncestorOfClass("Model")
    end
    return nil
end

local function RefreshNPCFromInstance(Instance_)
    if (not Instance_:IsA("Model")
        and not Instance_:IsA("Humanoid")
        and not Instance_:IsA("BasePart")) then
        return
    end
    local Model = FindNPCModel(Instance_)
    if (Model) then
        local CachedRoot = NPCRoots[Model]
        if (Instance_:IsA("BasePart") and (
            not CachedRoot
            or CachedRoot == false
            or Instance_.Name == "HumanoidRootPart"
            or Instance_.Name == "Head"
            or Instance_.Name == "Torso"
            or Instance_.Name == "UpperTorso"
            or Instance_.Name == "LowerTorso"
        )) then
            NPCRoots[Model] = nil
        end
        UpdateNPCModel(Model)
    end
end

local function ScanExistingNPCs()
    for _, Descendant in ipairs(Workspace:GetDescendants()) do
        if (Descendant:IsA("Model")) then
            UpdateNPCModel(Descendant)
        end
    end
end

local function SetNPCDetectionEnabled(Enabled)
    if (Enabled) then
        if (#NPCConnections > 0) then
            return
        end
        TrackConnection(Workspace.DescendantAdded, RefreshNPCFromInstance, NPCConnections)
        TrackConnection(Workspace.DescendantRemoving, function(Descendant)
            if (not Descendant:IsA("Model")
                and not Descendant:IsA("Humanoid")
                and not Descendant:IsA("BasePart")) then
                return
            end
            local Model = FindNPCModel(Descendant)
            if (Model) then
                local CachedRoot = NPCRoots[Model]
                if (CachedRoot and CachedRoot ~= false
                    and (CachedRoot == Descendant or CachedRoot:IsDescendantOf(Descendant))) then
                    NPCRoots[Model] = nil
                end
                task.defer(function()
                    if (UniversalSettings.NPCDetection) then
                        UpdateNPCModel(Model)
                    end
                end)
            end
        end, NPCConnections)
        ScanExistingNPCs()
        return
    end

    for _, Connection in ipairs(NPCConnections) do
        DisconnectTrackedConnection(Connection)
    end
    table.clear(NPCConnections)
    for Model in pairs(NPCs) do
        RemoveNPCModel(Model)
    end
    table.clear(NPCs)
    table.clear(NPCDrawings)
    table.clear(NPCRoots)
    table.clear(NPCHumanoids)
end

local EspUpdateInterval = 1 / 15
local NextEspUpdate = 0
local Locked = false
local StickyAimbotTarget: Instance? = nil
local AimbotChanceResults = {}

local function IsSilentAimEnabled()
    return AimbotSettings.SilentAim
        or (UniversalSettings.NPCDetection and UniversalSettings.NPCSilentAim)
end

local function IsAimbotCandidateAllowed(IsNPC, HitChance)
    if ((IsNPC and not UniversalSettings.NPCAimbot)
        or (not IsNPC and not AimbotSettings.Enabled)
        or not Locked) then
        return true
    end
    local ChanceKey = IsNPC and "NPC" or "Player"
    if (AimbotChanceResults[ChanceKey] == nil) then
        AimbotChanceResults[ChanceKey] = PassesHitChance(HitChance)
    end
    return AimbotChanceResults[ChanceKey]
end

local function IsTargetUnobstructed(TargetCharacter, TargetPart)
    local ObscuringParts = GetPartsObscuringTarget(
        CurrentCamera,
        {TargetPart.Position},
        {LocalPlayer.Character, TargetCharacter}
    )
    return #ObscuringParts == 0
end

local SilentAimPlayer
local function IsSilentAimMethodEnabled(Method)
    local IsPlayerTarget = typeof(SilentAimPlayer) == "Instance"
        and SilentAimPlayer:IsA("Player")
    local SelectedMethod = IsPlayerTarget
        and AimbotSettings.SilentAimMethod
        or UniversalSettings.NPCSilentAimMethod
    if (SelectedMethod == "All") then
        return true
    end
    if (SelectedMethod == "Both" or SelectedMethod == "Combined") then
        return Method == "Mouse Properties" or Method == "Raycast"
    end
    if (SelectedMethod == "Mouse Target"
        or SelectedMethod == "Mouse Hit"
        or SelectedMethod == "Mouse X/Y"
        or SelectedMethod == "GetMouse"
        or SelectedMethod == "Mouse"
        or SelectedMethod == "Mouse Hook") then
        return Method == "Mouse Properties"
    end
    if (SelectedMethod == "Ray"
        or SelectedMethod == "Raycast Params"
        or SelectedMethod == "Workspace Raycast") then
        return Method == "Raycast"
    end
    if (SelectedMethod == "Workspace FindPartOnRay") then
        return Method == "FindPartOnRay"
    end
    if (SelectedMethod == "Workspace FindPartOnRayWithIgnoreList") then
        return Method == "FindPartOnRayWithIgnoreList"
    end
    if (SelectedMethod == "Namecall"
        or SelectedMethod == "Workspace Hook"
        or SelectedMethod == "Metatable Hook") then
        return Method == "Mouse Properties"
            or Method == "Raycast"
            or Method == "FindPartOnRay"
            or Method == "FindPartOnRayWithIgnoreList"
    end
    return SelectedMethod == Method
end

local function GetSilentAimWallbang()
    local IsPlayerTarget = typeof(SilentAimPlayer) == "Instance"
        and SilentAimPlayer:IsA("Player")
    if (IsPlayerTarget) then
        return AimbotSettings.Wallbang
    end
    return UniversalSettings.NPCSilentAimWallbang
end

local function GetTargetMethodDistance(Method, ScreenDistance, WorldDistance, Humanoid)
    if (Method == "Closest Player") then
        return WorldDistance
    end
    if (Method == "Lowest Health" or Method == "Highest Health") then
        if (not Humanoid or Humanoid.MaxHealth <= 0) then
            return math.huge
        end
        local HealthRatio = math.clamp(Humanoid.Health / Humanoid.MaxHealth, 0, 1)
        return Method == "Lowest Health" and HealthRatio or 1 - HealthRatio
    end
    return ScreenDistance
end

local function IsStickyTargetMethod(Method)
    return Method == "Sticky Target" or Method == "Lock Target"
end

local function IsStickyAimbotEnabled(IsNPC)
    local TargetMethod = IsNPC
        and UniversalSettings.NPCAimbotTargetMethod
        or AimbotSettings.AimbotTargetMethod
    return AimbotSettings.StickyTarget or IsStickyTargetMethod(TargetMethod)
end

local function IsHardLockTarget(IsNPC)
    local TargetMethod = IsNPC
        and UniversalSettings.NPCAimbotTargetMethod
        or AimbotSettings.AimbotTargetMethod
    return TargetMethod == "Lock Target"
end

local GetClosestPlayerAndRender = function()
    local CurrentTime = os.clock()
    local UpdateEsp = CurrentTime >= NextEspUpdate
    if (UpdateEsp) then
        NextEspUpdate = CurrentTime + EspUpdateInterval
    end
    local NeedsPlayerAimbotTarget = AimbotSettings.Enabled and Locked
    local NeedsNPCAimbotTarget = UniversalSettings.NPCAimbot and Locked
    local NeedsSnaplineTarget = AimbotSettings.Snaplines and AimbotSettings.ShowFov
    local NeedsPlayerSilentAim = AimbotSettings.SilentAim
    local NeedsNPCSilentAim = UniversalSettings.NPCDetection and UniversalSettings.NPCSilentAim
    local MouseX = Mouse and Mouse.X
    local MouseY = Mouse and Mouse.Y
    if (type(MouseX) ~= "number" or MouseX ~= MouseX
        or type(MouseY) ~= "number" or MouseY ~= MouseY) then
        local ViewportSize = CurrentCamera.ViewportSize
        MouseVector = Vector2new(ViewportSize.X / 2, ViewportSize.Y / 2)
    else
        MouseVector = Vector2new(MouseX, MouseY + Inset)
    end
    local ClosestAimbot = create(5);
    local StickyAimbotCandidate
    local ClosestSilentAim = create(3);
    local AimbotDistance = math.huge
    local SilentAimDistance = math.huge
    Snaplines.Visible = false
    Snaplines.Color = AimbotSettings.FovColor

    FOV.Color = AimbotSettings.FovColor
    FOV.Thickness = AimbotSettings.FovThickness
    FOV.Transparency = AimbotSettings.FovTransparency
    FOV.Radius = AimbotSettings.FovSize
    if (AimbotSettings.ShowFov) then
        FOV.Position = MouseVector
        FOV.Visible = true
    else
        FOV.Visible = false
    end

    local LocalRoot = Characters[LocalPlayer] and FindFirstChild(Characters[LocalPlayer], "HumanoidRootPart");
    local LocalRootPosition = CurrentCamera.CFrame.Position
    if (LocalRoot and LocalRoot:IsA("BasePart")) then
        LocalRootPosition = LocalRoot.Position
    end
    for Player, Character in pairs(Characters) do
        if (Player == LocalPlayer) then continue; end
        if (not UpdateEsp and not NeedsPlayerAimbotTarget
            and not NeedsSnaplineTarget and not NeedsPlayerSilentAim) then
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
                and not (NeedsPlayerAimbotTarget or NeedsSnaplineTarget)) then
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
            local Vector3Magnitude = (RedirectPos - LocalRootPosition).Magnitude
            local InRenderDistance = Vector3Magnitude <= EspSettings.RenderDistance

            if (NeedsPlayerAimbotTarget or NeedsSnaplineTarget or NeedsPlayerSilentAim)
                and not IsTeamListed(AimbotSettings.BlacklistedTeams, PlayerTeam) then
                if (NeedsPlayerAimbotTarget or NeedsSnaplineTarget) then
                    local InFovRadius = ScreenDistance <= FOV.Radius
                    local AimbotCandidateDistance = GetTargetMethodDistance(
                        AimbotSettings.AimbotTargetMethod,
                        ScreenDistance,
                        Vector3Magnitude,
                        CharacterHumanoid
                    )
                    local IsRetainedTarget = Character == StickyAimbotTarget
                        and IsStickyAimbotEnabled(false)
                    local IsHardLockedTarget = IsRetainedTarget and IsHardLockTarget(false)
                    local PassesWallcheck = IsRetainedTarget or not AimbotSettings.Wallcheck
                        or IsTargetUnobstructed(Character, Redirect)
                    if ((Visible or IsHardLockedTarget)
                        and PassesWallcheck
                        and (InFovRadius or IsHardLockedTarget)
                        and IsAimbotCandidateAllowed(false, AimbotSettings.AimbotHitChance)
                    ) then
                        local Candidate = {Character, CharacterVec2, Redirect, Player, false}
                        if (IsRetainedTarget and Locked) then
                            StickyAimbotCandidate = Candidate
                        elseif (AimbotCandidateDistance < AimbotDistance) then
                            AimbotDistance = AimbotCandidateDistance
                            ClosestAimbot = Candidate
                        end
                    end
                end

                if (AimbotSettings.SilentAim) then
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
                        local SilentWorldDistance = (SilentRedirect.Position - LocalRootPosition).Magnitude
                        local SilentCandidateDistance = GetTargetMethodDistance(
                            AimbotSettings.SilentAimTargetMethod,
                            SilentScreenDistance,
                            SilentWorldDistance,
                            CharacterHumanoid
                        )
                        if (SilentVisible and SilentScreenDistance <= FOV.Radius and SilentCandidateDistance < SilentAimDistance) then
                            SilentAimDistance = SilentCandidateDistance
                            ClosestSilentAim = {Character, Player, SilentRedirect}
                        end
                    end
                end
            end

            if (UpdateEsp and InRenderDistance and Visible and not IsTeamListed(EspSettings.BlacklistedTeams, PlayerTeam)) then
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
                    UpdatePlayerHighlight(PlayerDrawings, Character, EspColor)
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

    -- ===== NPC / Universal Model Processing =====
    local ProcessNPCs = UniversalSettings.NPCDetection
        and (NeedsNPCAimbotTarget or NeedsNPCSilentAim or (UniversalSettings.NPCESP and UpdateEsp))
    if (ProcessNPCs) then
        for Model in pairs(NPCs) do
            local NPCDrawing = NPCDrawings[Model]
            if (not NPCDrawing) then
                continue
            end

            local NeedNPCAimbot = NeedsNPCAimbotTarget
            local NeedNPCSilentAim = NeedsNPCSilentAim
            local NeedNPCEsp = UniversalSettings.NPCESP and UpdateEsp

            if (not NeedNPCAimbot and not NeedNPCSilentAim and not NeedNPCEsp) then
                continue
            end

            local Root = GetNPCRoot(Model)
            if (not Root) then
                HidePlayerDrawings(NPCDrawing)
                continue
            end

            local Humanoid = NPCHumanoids[Model]
            if (not Humanoid or not Humanoid.Parent) then
                UpdateNPCModel(Model)
                Humanoid = NPCHumanoids[Model]
                NPCDrawing = NPCDrawings[Model]
                if (not NPCDrawing) then
                    continue
                end
            end
            if (not Humanoid or Humanoid.Health <= 0) then
                HidePlayerDrawings(NPCDrawing)
                continue
            end

            local Head = FindFirstChild(Model, "Head")
            if (Head and Head:IsA("BasePart")
                and (Head.Position - Root.Position).Magnitude > GetMaxCoreDistance(Root)) then
                HidePlayerDrawings(NPCDrawing)
                continue
            end

            local AimlockPartName = UniversalSettings.NPCAimlock
            if ((AimlockPartName == ClosestBodyPartOption or AimlockPartName == "Closest Body Part")
                and not NeedNPCAimbot) then
                AimlockPartName = "Head"
            end
            local Redirect, Tuple, ScreenDistance = GetAimPart(Model, AimlockPartName)
            if (not Redirect or not Redirect:IsA("BasePart")) then
                Redirect = Root
                Tuple = nil
                ScreenDistance = nil
            end

            local RedirectPos = Redirect.Position
            local Visible
            if (Tuple) then
                Visible = true
            else
                Tuple, Visible = WorldToViewportPoint(CurrentCamera, RedirectPos)
            end
            local CharacterVec2 = Vector2new(Tuple.X, Tuple.Y)
            ScreenDistance = ScreenDistance or (MouseVector - CharacterVec2).Magnitude
            local Vector3Magnitude = (RedirectPos - LocalRootPosition).Magnitude
            local InRenderDistance = Vector3Magnitude <= EspSettings.RenderDistance

            if (NeedNPCAimbot) then
                local InFovRadius = ScreenDistance <= FOV.Radius
                local AimbotCandidateDistance = GetTargetMethodDistance(
                    UniversalSettings.NPCAimbotTargetMethod,
                    ScreenDistance,
                    Vector3Magnitude,
                    Humanoid
                )
                local IsRetainedTarget = Model == StickyAimbotTarget
                    and IsStickyAimbotEnabled(true)
                local IsHardLockedTarget = IsRetainedTarget and IsHardLockTarget(true)
                local PassesWallcheck = IsRetainedTarget or not UniversalSettings.NPCAimbotWallcheck
                    or IsTargetUnobstructed(Model, Redirect)
                if ((Visible or IsHardLockedTarget)
                    and PassesWallcheck
                    and (InFovRadius or IsHardLockedTarget)
                    and IsAimbotCandidateAllowed(true, UniversalSettings.NPCAimbotHitChance)
                ) then
                    local Candidate = { Model, CharacterVec2, Redirect, Model, true }
                    if (IsRetainedTarget and Locked) then
                        StickyAimbotCandidate = Candidate
                    elseif (AimbotCandidateDistance < AimbotDistance) then
                        AimbotDistance = AimbotCandidateDistance
                        ClosestAimbot = Candidate
                    end
                end
            end

            if (NeedNPCSilentAim) then
                local SilentRedirect, SilentTuple, SilentScreenDistance
                if (UniversalSettings.NPCSilentAimRedirect == AimlockPartName) then
                    SilentRedirect, SilentTuple, SilentScreenDistance = Redirect, Tuple, ScreenDistance
                else
                    SilentRedirect, SilentTuple, SilentScreenDistance =
                        GetAimPart(Model, UniversalSettings.NPCSilentAimRedirect)
                end
                if (not SilentRedirect or not SilentRedirect:IsA("BasePart")) then
                    SilentRedirect = Root
                    SilentTuple = nil
                    SilentScreenDistance = nil
                end
                local SilentVisible
                if (SilentTuple) then
                    SilentVisible = true
                else
                    SilentTuple, SilentVisible = WorldToViewportPoint(CurrentCamera, SilentRedirect.Position)
                end
                local SilentVector = Vector2new(SilentTuple.X, SilentTuple.Y)
                SilentScreenDistance = SilentScreenDistance or (MouseVector - SilentVector).Magnitude
                local SilentWorldDistance = (SilentRedirect.Position - LocalRootPosition).Magnitude
                local SilentCandidateDistance = GetTargetMethodDistance(
                    UniversalSettings.NPCSilentAimTargetMethod,
                    SilentScreenDistance,
                    SilentWorldDistance,
                    Humanoid
                )
                if (SilentVisible and SilentScreenDistance <= FOV.Radius and SilentCandidateDistance < SilentAimDistance) then
                    SilentAimDistance = SilentCandidateDistance
                    ClosestSilentAim = { Model, Model, SilentRedirect }
                end
            end

            if (NeedNPCEsp and InRenderDistance and Visible) then
                NPCDrawing.Text.Text = format("%s\n%s%s",
                    EspSettings.NamesEnabled and Model.Name or "",
                    EspSettings.DistanceEnabled and format("[%d]", floor(Vector3Magnitude)) or "",
                    EspSettings.HealthEnabled and format(" [%d/%d]",
                        floor(Humanoid.Health), floor(Humanoid.MaxHealth)) or "")
                NPCDrawing.Text.Position = Vector2new(Tuple.X, Tuple.Y - 40)

                if (EspSettings.TracersEnabled) then
                    local TracerPart = GetAimPart(Model, EspSettings.TracerTo) or Root
                    if (TracerPart) then
                        local TracerTuple = WorldToViewportPoint(CurrentCamera, TracerPart.Position)
                        NPCDrawing.Tracer.To = Vector2new(TracerTuple.X, TracerTuple.Y)
                    end
                end

                local BoundsLeft, BoundsTop, BoundsRight, BoundsBottom
                if (EspSettings.BoxEsp or EspSettings.HealthBarEnabled) then
                    BoundsLeft, BoundsTop, BoundsRight, BoundsBottom = GetScreenBounds(Model, Root)
                end

                if (EspSettings.BoxEsp and BoundsLeft) then
                    NPCDrawing.Box.PointA = Vector2new(BoundsRight, BoundsTop)
                    NPCDrawing.Box.PointB = Vector2new(BoundsLeft, BoundsTop)
                    NPCDrawing.Box.PointC = Vector2new(BoundsLeft, BoundsBottom)
                    NPCDrawing.Box.PointD = Vector2new(BoundsRight, BoundsBottom)
                end

                if (EspSettings.HealthBarEnabled and BoundsLeft) then
                    local HealthRatio = Humanoid.MaxHealth > 0
                        and math.clamp(Humanoid.Health / Humanoid.MaxHealth, 0, 1) or 0
                    local BarX = BoundsLeft - 5
                    NPCDrawing.HealthBarBackground.From = Vector2new(BarX, BoundsBottom)
                    NPCDrawing.HealthBarBackground.To = Vector2new(BarX, BoundsTop)
                    NPCDrawing.HealthBar.From = Vector2new(BarX, BoundsBottom)
                    NPCDrawing.HealthBar.To = Vector2new(BarX,
                        BoundsBottom - (BoundsBottom - BoundsTop) * HealthRatio)
                    NPCDrawing.HealthBar.Color = Color3.fromHSV(HealthRatio * 0.33, 1, 1)
                end

                local EspColor = EspSettings.Color
                NPCDrawing.Text.Color = EspColor
                NPCDrawing.Box.Color = EspColor
                NPCDrawing.Tracer.Color = EspColor

                if (EspSettings.ChamsEnabled) then
                    UpdatePlayerHighlight(NPCDrawing, Model, EspColor)
                elseif (NPCDrawing.Highlight) then
                    NPCDrawing.Highlight.Enabled = false
                end

                if (EspSettings.SkeletonEnabled) then
                    UpdateSkeleton(NPCDrawing, Model, EspColor)
                else
                    for _, Line in ipairs(NPCDrawing.Skeleton.Lines) do
                        Line.Visible = false
                    end
                end

                NPCDrawing.Text.Visible = true
                NPCDrawing.Box.Visible = EspSettings.BoxEsp and BoundsLeft ~= nil
                NPCDrawing.Tracer.Visible = EspSettings.TracersEnabled
                NPCDrawing.HealthBarBackground.Visible = EspSettings.HealthBarEnabled and BoundsLeft ~= nil
                NPCDrawing.HealthBar.Visible = EspSettings.HealthBarEnabled and BoundsLeft ~= nil
            elseif (NeedNPCEsp) then
                HidePlayerDrawings(NPCDrawing)
            end
        end
    end

    local ClosestUsesStickyTarget = ClosestAimbot[1] ~= nil
        and IsStickyAimbotEnabled(ClosestAimbot[5] == true)
    local RetainedCandidateUsesStickyTarget = StickyAimbotCandidate ~= nil
        and IsStickyAimbotEnabled(StickyAimbotCandidate[5] == true)
    if (Locked and (
        AimbotSettings.StickyTarget
        or ClosestUsesStickyTarget
        or RetainedCandidateUsesStickyTarget
    )) then
        if (StickyAimbotCandidate) then
            ClosestAimbot = StickyAimbotCandidate
        end
        StickyAimbotTarget = ClosestAimbot[1]
    else
        StickyAimbotTarget = nil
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
            if (#ObscuringParts == 0 and typeof(TargetPlayer) == "Instance" and TargetPlayer:IsA("Player")) then
                local TargetTeam = TargetPlayer.Team
                if (TargetTeam) then
                    Snaplines.Color = TargetTeam.TeamColor.Color
                end
            end
        end
        Snaplines.Visible = true
    end

    return ClosestAimbot[1], ClosestAimbot[2], ClosestAimbot[3],
        ClosestSilentAim[1], ClosestSilentAim[2], ClosestSilentAim[3],
        ClosestAimbot[5]
end

TrackConnection(UserInputService.InputBegan, function(Inp)
    if (FatesRun.Active
        and (AimbotSettings.Enabled or UniversalSettings.NPCAimbot)
        and Inp.UserInputType == Enum.UserInputType.MouseButton2) then
        Locked = true
        table.clear(AimbotChanceResults)
    end
end);
TrackConnection(UserInputService.InputEnded, function(Inp)
    if (Inp.UserInputType == Enum.UserInputType.MouseButton2) then
        Locked = false
        StickyAimbotTarget = nil
        table.clear(AimbotChanceResults)
    end
end);

local ClosestCharacter, Vector, Aimlock, SilentAimCharacter, SilentAimTargetPart;
local GetSilentAimPart = function(): BasePart?
    return SilentAimTargetPart
end
local function GetSilentAimHitChance()
    if (typeof(SilentAimPlayer) == "Instance" and SilentAimPlayer:IsA("Player")) then
        return AimbotSettings.SilentAimHitChance
    end
    return UniversalSettings.NPCSilentAimHitChance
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

local AimbotMethodWarnings = {}
local RenderConnection = TrackConnection(RunService.RenderStepped, function()
    if (not FatesRun.Active) then
        return
    end
    local ActiveCamera = Workspace.CurrentCamera
    if (ActiveCamera and ActiveCamera ~= CurrentCamera) then
        CurrentCamera = ActiveCamera
        WorldToViewportPoint = ActiveCamera.WorldToViewportPoint
        GetPartsObscuringTarget = ActiveCamera.GetPartsObscuringTarget
    end
    local ClosestIsNPC
    ClosestCharacter, Vector, Aimlock, SilentAimCharacter, SilentAimPlayer, SilentAimTargetPart, ClosestIsNPC =
        GetClosestPlayerAndRender()
    if (Locked and ClosestCharacter and Vector and Aimlock
        and ((ClosestIsNPC and UniversalSettings.NPCAimbot)
            or (not ClosestIsNPC and AimbotSettings.Enabled))) then
        local Method = ClosestIsNPC
            and UniversalSettings.NPCAimbotMethod
            or AimbotSettings.AimbotMethod
        if (Method == "Camera"
            or Method == "Camera Instant"
            or Method == "Camera Direct"
            or Method == "Viewport") then
            CurrentCamera.CFrame = CFramenew(CurrentCamera.CFrame.Position, Aimlock.Position)
        elseif (Method == "Camera Smooth"
            or Method == "Camera Lerp"
            or Method == "Camera Tween") then
            local Smoothness = ClosestIsNPC
                and UniversalSettings.NPCAimbotSmoothness
                or AimbotSettings.Smoothness
            local TargetCFrame = CFramenew(CurrentCamera.CFrame.Position, Aimlock.Position)
            CurrentCamera.CFrame = CurrentCamera.CFrame:Lerp(TargetCFrame, math.clamp(1 / Smoothness, 0.05, 1))
        elseif (Method == "Camera Slerp") then
            local Smoothness = ClosestIsNPC
                and UniversalSettings.NPCAimbotSmoothness
                or AimbotSettings.Smoothness
            local TargetCFrame = CFramenew(CurrentCamera.CFrame.Position, Aimlock.Position)
            CurrentCamera.CFrame = CurrentCamera.CFrame:Lerp(TargetCFrame, math.clamp(1 / Smoothness, 0.05, 1))
        elseif (Method == "CFrame"
            or Method == "CFrame Rotation"
            or Method == "CFrame LookAt") then
            local Rotation = CFramenew(CurrentCamera.CFrame.Position, Aimlock.Position).Rotation
            CurrentCamera.CFrame = CFramenew(CurrentCamera.CFrame.Position) * Rotation
        elseif (Method == "CFrame Smooth") then
            local Smoothness = ClosestIsNPC
                and UniversalSettings.NPCAimbotSmoothness
                or AimbotSettings.Smoothness
            local TargetCFrame = CFramenew(CurrentCamera.CFrame.Position, Aimlock.Position)
            local TargetRotation = TargetCFrame.Rotation
            local SmoothRotation = CurrentCamera.CFrame.Rotation:Lerp(TargetRotation, math.clamp(1 / Smoothness, 0.05, 1))
            CurrentCamera.CFrame = CFramenew(CurrentCamera.CFrame.Position) * SmoothRotation
        elseif (Method == "Mouse Relative" or Method == "Mouse Relative Smooth") then
            local MouseMoveRelative = ExecutorEnv.mousemoverel or mousemoverel
            if (type(MouseMoveRelative) == "function") then
                local Smoothness = ClosestIsNPC
                    and UniversalSettings.NPCAimbotSmoothness
                    or AimbotSettings.Smoothness
                MouseMoveRelative(
                    (Vector.X - MouseVector.X) / Smoothness,
                    (Vector.Y - MouseVector.Y) / Smoothness
                )
            elseif (not AimbotMethodWarnings[Method]) then
                AimbotMethodWarnings[Method] = true
                warn("[fates] Mouse Relative aim requires executor mousemoverel support.")
            end
        elseif (Method == "Mouse Absolute"
            or Method == "Mouse Absolute Smooth"
            or Method == "Mouse Screen"
            or Method == "Mouse Teleport") then
            local MouseMoveAbsolute = ExecutorEnv.mousemoveabs
                or mousemoveabs
                or (ExecutorEnv.mousemove and function(X, Y)
                    ExecutorEnv.mousemove(X, Y)
                end)
            if (type(MouseMoveAbsolute) == "function") then
                MouseMoveAbsolute(Vector.X, Vector.Y)
            elseif (not AimbotMethodWarnings[Method]) then
                AimbotMethodWarnings[Method] = true
                warn("[fates] Mouse Absolute aim requires executor mousemoveabs or mousemove support.")
            end
        elseif (Method == "Mouse Move" or Method == "Mouse API") then
            local MouseMove = ExecutorEnv.mousemove
                or ExecutorEnv.mousemoveabs
            if (type(MouseMove) == "function") then
                MouseMove(Vector.X, Vector.Y)
            elseif (not AimbotMethodWarnings[Method]) then
                AimbotMethodWarnings[Method] = true
                warn("[fates] Mouse Move aim requires executor mousemove or mousemoveabs support.")
            end
        elseif (Method == "Mouse Relative + Camera" or Method == "Mouse Hybrid") then
            local MouseMoveRelative = ExecutorEnv.mousemoverel or mousemoverel
            if (type(MouseMoveRelative) == "function") then
                local Smoothness = ClosestIsNPC
                    and UniversalSettings.NPCAimbotSmoothness
                    or AimbotSettings.Smoothness
                MouseMoveRelative(
                    (Vector.X - MouseVector.X) / Smoothness,
                    (Vector.Y - MouseVector.Y) / Smoothness
                )
            else
                local TargetCFrame = CFramenew(CurrentCamera.CFrame.Position, Aimlock.Position)
                CurrentCamera.CFrame = TargetCFrame
            end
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
TrackConnection(Mouse.Move, function()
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

    if (SilentAimCharacter and SilentAimPart and IsSilentAimMethodEnabled("Mouse Properties")
        and ... == Mouse and not checkcaller()) then
        local CallingScript = getfenv(2).script;
        if (CallingScript.Name == "CallingScript") then
            return __Index(...);
        end

        local _, Index = ...
        if (type(Index) == 'string') then
            Index = gsub(sub(Index, 0, 100), "%z.*", "");
        end
        local PassedChance = PassesHitChance(GetSilentAimHitChance())
        if (PassedChance and IsSilentAimEnabled()) then
            local Parts = GetPartsObscuringTarget(CurrentCamera, {CurrentCamera.CFrame.Position, SilentAimPart.Position}, {LocalPlayer.Character, SilentAimCharacter});

            Index = string.gsub(Index, "^%l", upper);
            local Hit = #Parts == 0 or GetSilentAimWallbang()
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
        and IsSilentAimEnabled() and IsSilentAimMethodEnabled("Raycast")
        and SilentAimPart and SilentAimCharacter
        and not checkcaller()) then
        local PassedChance = PassesHitChance(GetSilentAimHitChance())
        if (PassedChance) then
            local Parts = GetPartsObscuringTarget(CurrentCamera, {CurrentCamera.CFrame.Position, SilentAimPart.Position}, {LocalPlayer.Character, SilentAimCharacter});
            if (#Parts == 0 or GetSilentAimWallbang()) then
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

local function GetLegacyWorkspaceMethod(Name)
    return (Workspace :: any)[Name]
end

local FindPartOnRayMethod = GetLegacyWorkspaceMethod("FindPartOnRay")
if (type(FindPartOnRayMethod) == "function") then
    HookedFunctions.FindPartOnRay = {Workspace, FindPartOnRayMethod, function(...)
        local OldFindPartOnRay = HookedFunctions.FindPartOnRay[4]
        if (not FatesRun.Active) then
            return OldFindPartOnRay(...)
        end
        local World = ...
        local SilentAimPart = GetSilentAimPart()
        if (World == Workspace
            and SilentAimPart
            and SilentAimCharacter
            and IsSilentAimEnabled()
            and IsSilentAimMethodEnabled("FindPartOnRay")
            and not checkcaller()
            and PassesHitChance(GetSilentAimHitChance())) then
            local Parts = GetPartsObscuringTarget(
                CurrentCamera,
                {CurrentCamera.CFrame.Position, SilentAimPart.Position},
                {LocalPlayer.Character, SilentAimCharacter}
            )
            if (#Parts == 0 or GetSilentAimWallbang()) then
                local TargetPosition = SilentAimPart.Position
                    + Vector3new(random(1, 10), random(1, 10), random(1, 10)) / 10
                return SilentAimPart, TargetPosition
            end
        end
        return OldFindPartOnRay(...)
    end}
end

local FindPartOnRayWithIgnoreListMethod =
    GetLegacyWorkspaceMethod("FindPartOnRayWithIgnoreList")
if (type(FindPartOnRayWithIgnoreListMethod) == "function") then
    HookedFunctions.FindPartOnRayWithIgnoreList = {
        Workspace,
        FindPartOnRayWithIgnoreListMethod,
        function(...)
            local OldFindPartOnRayWithIgnoreList =
                HookedFunctions.FindPartOnRayWithIgnoreList[4]
            if (not FatesRun.Active) then
                return OldFindPartOnRayWithIgnoreList(...)
            end
            local World = ...
            local SilentAimPart = GetSilentAimPart()
            if (World == Workspace
                and SilentAimPart
                and SilentAimCharacter
                and IsSilentAimEnabled()
                and IsSilentAimMethodEnabled("FindPartOnRayWithIgnoreList")
                and not checkcaller()
                and PassesHitChance(GetSilentAimHitChance())) then
                local Parts = GetPartsObscuringTarget(
                    CurrentCamera,
                    {CurrentCamera.CFrame.Position, SilentAimPart.Position},
                    {LocalPlayer.Character, SilentAimCharacter}
                )
                if (#Parts == 0 or GetSilentAimWallbang()) then
                    local TargetPosition = SilentAimPart.Position
                        + Vector3new(random(1, 10), random(1, 10), random(1, 10)) / 10
                    return SilentAimPart, TargetPosition
                end
            end
            return OldFindPartOnRayWithIgnoreList(...)
        end
    }
end

for _, Function in pairs(HookedFunctions) do
    Function[4] = hookfunction(Function[2], Function[3]);
end

local MainUI = UILibrary.new(Settings.Customization.AccentColor);
FatesRun.Gui = MainUI.UI
local WindowWidth, WindowHeight = 820, 560
local Window = MainUI:LoadWindow(
    '<font color="#ff4f57">Fregri</font> Universal',
    UDim2.fromOffset(WindowWidth, WindowHeight)
);
local ESP = Window.NewPage("esp");
local AimbotPage = Window.NewPage("aimbot");
local SilentAimPage = Window.NewPage("silent aim");
local UniversalPage = Window.NewPage("universal");
local ControlsPage = Window.NewPage("controls");
local CustomizationPage = Window.NewPage("customization");
local EspSettingsUI = ESP.NewSection("Player ESP");
local NPCSection = ESP.NewSection("NPC ESP");
local AimbotUI = AimbotPage.NewSection("Player Aimbot");
local TriggerBotUI = AimbotUI
local NPCAimbotSection = AimbotPage.NewSection("NPC Aimbot");
local PlayerSilentAimSection = SilentAimPage.NewSection("Player Silent Aim");
local NPCSilentAimSection = SilentAimPage.NewSection("NPC Silent Aim");
local UniversalSection = UniversalPage.NewSection("NPC Detection");
local ControlsSection = ControlsPage.NewSection("Controls");
local CustomizationSection = CustomizationPage.NewSection("UI Appearance");

if (UniversalSettings.NPCESP or UniversalSettings.NPCAimbot or UniversalSettings.NPCSilentAim) then
    UniversalSettings.NPCDetection = true
end

EspSettingsUI.Toggle("Show Names", EspSettings.NamesEnabled, function(Callback)
    EspSettings.NamesEnabled = Callback
    saveSettings()
end);
EspSettingsUI.Toggle("Display Names", EspSettings.DisplayNamesEnabled, function(Callback)
    EspSettings.DisplayNamesEnabled = Callback
    saveSettings()
end);
EspSettingsUI.Toggle("Show Health", EspSettings.HealthEnabled, function(Callback)
    EspSettings.HealthEnabled = Callback
    saveSettings()
end);
EspSettingsUI.Toggle("Health Bar", EspSettings.HealthBarEnabled, function(Callback)
    EspSettings.HealthBarEnabled = Callback
    saveSettings()
end);
EspSettingsUI.Toggle("Show Distance", EspSettings.DistanceEnabled, function(Callback)
    EspSettings.DistanceEnabled = Callback
    saveSettings()
end);
EspSettingsUI.Toggle("Box Esp", EspSettings.BoxEsp, function(Callback)
    EspSettings.BoxEsp = Callback
    SetProperties({ Box = { Visible = Callback } });
    saveSettings()
end);
EspSettingsUI.Toggle("Chams", EspSettings.ChamsEnabled, function(Callback)
    EspSettings.ChamsEnabled = Callback
    if (not Callback) then
        for _, DrawingMap in ipairs({Drawings, NPCDrawings}) do
            for _, PlayerDrawings in pairs(DrawingMap) do
                if (PlayerDrawings.Highlight) then
                    PlayerDrawings.Highlight:Destroy()
                    PlayerDrawings.Highlight = nil
                end
            end
        end
    end
    saveSettings()
end);
EspSettingsUI.Toggle("Skeleton ESP", EspSettings.SkeletonEnabled, function(Callback)
    EspSettings.SkeletonEnabled = Callback
    if (not Callback) then
        for _, DrawingMap in ipairs({Drawings, NPCDrawings}) do
            for _, PlayerDrawings in pairs(DrawingMap) do
                RemoveSkeletonDrawings(PlayerDrawings)
            end
        end
    end
    saveSettings()
end);
EspSettingsUI.Slider("Render Distance", {
    Min = 1000,
    Max = 50000,
    Default = math.clamp(EspSettings.RenderDistance, 1000, 50000),
    Step = 10,
}, function(Callback)
    EspSettings.RenderDistance = math.max(1000, Callback)
    saveSettings()
end);
EspSettingsUI.Slider("Esp Size", { Min = 0, Max = 30, Default = EspSettings.Size, Step = 1}, function(Callback)
    EspSettings.Size = Callback
    SetProperties({ Text = { Size = Callback } });
    saveSettings()
end);
EspSettingsUI.ColorPicker("Esp Color", EspSettings.Color, function(Callback)
    EspSettings.TeamColors = false
    EspSettings.Color = Callback
    SetProperties({ Box = { Color = Callback }, Text = { Color = Callback }, Tracer = { Color = Callback } });
    saveSettings()
end);
EspSettingsUI.Toggle("Team Colors", EspSettings.TeamColors, function(Callback)
    EspSettings.TeamColors = Callback
    if (not Callback) then
        SetProperties({ Tracer = { Color = EspSettings.Color }; Box = { Color = EspSettings.Color }; Text = { Color = EspSettings.Color }  })
    end
    saveSettings()
end);
EspSettingsUI.Dropdown("Teams", {"Allies", "Enemies", "All"}, function(Callback)
    table.clear(EspSettings.BlacklistedTeams);
    if (Callback == "Enemies") then
        if (LocalPlayer.Team) then
            table.insert(EspSettings.BlacklistedTeams, LocalPlayer.Team.Name);
        end
    end
    if (Callback == "Allies") then
        local AllTeams = Teams:GetTeams();
        EspSettings.BlacklistedTeams = {}
        for _, Team in ipairs(AllTeams) do
            if (Team ~= LocalPlayer.Team) then
                table.insert(EspSettings.BlacklistedTeams, Team.Name)
            end
        end
    end
    saveSettings()
    saveSettings()
end);
EspSettingsUI.Toggle("Enable Tracers", EspSettings.TracersEnabled, function(Callback)
    EspSettings.TracersEnabled = Callback
    SetProperties({ Tracer = { Visible = Callback } });
    saveSettings()
end);
EspSettingsUI.Dropdown("Tracer To", {"Head", "Torso"}, function(Callback)
    EspSettings.TracerTo = Callback
    saveSettings()
end);
EspSettingsUI.Dropdown("Tracer From", {"Top", "Bottom", "Left", "Right"}, function(Callback)
    local ViewportSize = CurrentCamera.ViewportSize
    local From = Callback == "Top" and Vector2new(ViewportSize.X / 2, ViewportSize.Y - ViewportSize.Y) or Callback == "Bottom" and Vector2new(ViewportSize.X / 2, ViewportSize.Y) or Callback == "Left" and Vector2new(ViewportSize.X - ViewportSize.X, ViewportSize.Y / 2) or Callback == "Right" and Vector2new(ViewportSize.X, ViewportSize.Y / 2);
    EspSettings.TracerFrom = From
    SetProperties({ Tracer = { From = From } });
    saveSettings()
end);
EspSettingsUI.Slider("Tracer Transparency", {Min = 0, Max = 1, Default = EspSettings.TracerTrancparency, Step = .1}, function(Callback)
    EspSettings.TracerTrancparency = Callback
    SetProperties({ Tracer = { Transparency = Callback } });
    saveSettings()
end);
EspSettingsUI.Slider("Tracer Thickness", {Min = 0, Max = 5, Default = EspSettings.TracerThickness, Step = .1}, function(Callback)
    EspSettings.TracerThickness = Callback
    SetProperties({ Tracer = { Thickness = Callback } });
    saveSettings()
end);

PlayerSilentAimSection.Toggle("Silent Aim", AimbotSettings.SilentAim, function(Callback)
    AimbotSettings.SilentAim = Callback
    saveSettings()
end);
PlayerSilentAimSection.Dropdown("Method", SilentAimMethodOptions, function(Callback)
    AimbotSettings.SilentAimMethod = Callback
    saveSettings()
end);
PlayerSilentAimSection.Toggle("Wallbang", AimbotSettings.Wallbang, function(Callback)
    AimbotSettings.Wallbang = Callback
    saveSettings()
end);
PlayerSilentAimSection.Dropdown("Redirect", AimPartOptions, function(Callback)
    AimbotSettings.SilentAimRedirect = Callback
    saveSettings()
end);
PlayerSilentAimSection.Slider("Hit Chance", {Min = 0, Max = 100, Default = AimbotSettings.SilentAimHitChance, Step = 1}, function(Callback)
    AimbotSettings.SilentAimHitChance = Callback
    saveSettings()
end);

PlayerSilentAimSection.Dropdown("Target Method", SilentAimTargetMethodOptions, function(Callback)
    AimbotSettings.SilentAimTargetMethod = Callback
    saveSettings()
end);

AimbotUI.Toggle("Aimbot (M2)", AimbotSettings.Enabled, function(Callback)
    AimbotSettings.Enabled = Callback
    if (not Callback) then
        Locked = false
        StickyAimbotTarget = nil
        table.clear(AimbotChanceResults)
    end
    saveSettings()
end);
AimbotUI.Dropdown("Method", AimbotMethodOptions, function(Callback)
    AimbotSettings.AimbotMethod = Callback
    saveSettings()
end);
AimbotUI.Toggle("Show FOV Circle", AimbotSettings.ShowFov, function(Callback)
    AimbotSettings.ShowFov = Callback
    FOV.Visible = Callback
    saveSettings()
end);
AimbotUI.ColorPicker("Fov Color", AimbotSettings.FovColor, function(Callback)
    AimbotSettings.FovColor = Callback
    FOV.Color = Callback
    Snaplines.Color = Callback
    saveSettings()
end);
AimbotUI.Slider("Fov Size", {Min = 1, Max = 500, Default = AimbotSettings.FovSize, Step = 1}, function(Callback)
    AimbotSettings.FovSize = Callback
    FOV.Radius = Callback
    saveSettings()
end);
AimbotUI.Slider("Fov Thickness", {Min = 0.1, Max = 10, Default = AimbotSettings.FovThickness, Step = 0.1}, function(Callback)
    AimbotSettings.FovThickness = Callback
    FOV.Thickness = Callback
    saveSettings()
end);
AimbotUI.Slider("Fov Transparency", {Min = 0, Max = 1, Default = AimbotSettings.FovTransparency, Step = 0.1}, function(Callback)
    AimbotSettings.FovTransparency = Callback
    FOV.Transparency = Callback
    saveSettings()
end);
AimbotUI.Slider("Aimbot Hit Chance", {
    Min = 0, Max = 100, Default = AimbotSettings.AimbotHitChance, Step = 1
}, function(Callback)
    AimbotSettings.AimbotHitChance = Callback
    table.clear(AimbotChanceResults)
    saveSettings()
end);
AimbotUI.Dropdown("Target Part", AimPartOptions, function(Callback)
    AimbotSettings.Aimlock = Callback
    saveSettings()
end);
AimbotUI.Dropdown("Target Method", TargetMethodOptions, function(Callback)
    AimbotSettings.AimbotTargetMethod = Callback
    saveSettings()
end);
AimbotUI.Toggle("Wallcheck", AimbotSettings.Wallcheck, function(Callback)
    AimbotSettings.Wallcheck = Callback
    saveSettings()
end);
AimbotUI.Toggle("Sticky Target", AimbotSettings.StickyTarget, function(Callback)
    AimbotSettings.StickyTarget = Callback
    if (not Callback) then
        StickyAimbotTarget = nil
    end
    saveSettings()
end);
AimbotUI.Slider("Aimbot Smoothness", {Min = 1, Max = 10, Default = AimbotSettings.Smoothness, Step = .5}, function(Callback)
    AimbotSettings.Smoothness = Callback
    saveSettings()
end);
local sortTeams = function(Callback)
    table.clear(AimbotSettings.BlacklistedTeams);
    if (Callback == "Enemies") then
        if (LocalPlayer.Team) then
            table.insert(AimbotSettings.BlacklistedTeams, LocalPlayer.Team.Name);
        end
    end
    if (Callback == "Allies") then
        local AllTeams = Teams:GetTeams();
        AimbotSettings.BlacklistedTeams = {}
        for _, Team in ipairs(AllTeams) do
            if (Team ~= LocalPlayer.Team) then
                table.insert(AimbotSettings.BlacklistedTeams, Team.Name)
            end
        end
    end
    saveSettings()
end
AimbotUI.Dropdown("Team Target", {"Allies", "Enemies", "All"}, sortTeams);
sortTeams("Enemies");
AimbotUI.Toggle("Enable Snaplines", AimbotSettings.Snaplines, function(Callback)
    AimbotSettings.Snaplines = Callback
    saveSettings()
end);
AimbotUI.Toggle("Team Color When Shootable", AimbotSettings.SnaplineTeamColorEnabled, function(Callback)
    AimbotSettings.SnaplineTeamColorEnabled = Callback
    saveSettings()
end);
TriggerBotUI.Toggle("Enable Trigger Bot", AimbotSettings.TriggerBotEnabled, function(Callback)
    AimbotSettings.TriggerBotEnabled = Callback
    TriggerBotNextShot = 0
    saveSettings()
end);
TriggerBotUI.Dropdown("Method", {"Within FOV", "On Target"}, function(Callback)
    AimbotSettings.TriggerBotMethod = Callback
    saveSettings()
end);
TriggerBotUI.Dropdown("Target", {"Allies", "Enemies", "All"}, function(Callback)
    AimbotSettings.TriggerBotTarget = Callback
    saveSettings()
end);

local function EnsureNPCDetection()
    if (not UniversalSettings.NPCDetection) then
        UniversalSettings.NPCDetection = true
        SetNPCDetectionEnabled(true)
    end
end

NPCSection.Toggle("Show NPC ESP", UniversalSettings.NPCESP, function(Callback)
    if (Callback) then
        EnsureNPCDetection()
    end
    UniversalSettings.NPCESP = Callback
    if (not Callback) then
        for _, NPCDrawing in pairs(NPCDrawings) do
            HidePlayerDrawings(NPCDrawing)
        end
    end
    saveSettings()
end);

UniversalSection.Toggle("NPC Detection", UniversalSettings.NPCDetection, function(Callback)
    UniversalSettings.NPCDetection = Callback
    SetNPCDetectionEnabled(Callback)
    saveSettings()
end);

NPCAimbotSection.Toggle("NPC Aimbot", UniversalSettings.NPCAimbot, function(Callback)
    if (Callback) then
        EnsureNPCDetection()
    end
    UniversalSettings.NPCAimbot = Callback
    saveSettings()
end);

NPCAimbotSection.Dropdown("Method", AimbotMethodOptions, function(Callback)
    UniversalSettings.NPCAimbotMethod = Callback
    saveSettings()
end);

NPCAimbotSection.Dropdown("Target Part", AimPartOptions, function(Callback)
    UniversalSettings.NPCAimlock = Callback
    saveSettings()
end);

NPCAimbotSection.Dropdown("Target Method", TargetMethodOptions, function(Callback)
    UniversalSettings.NPCAimbotTargetMethod = Callback
    saveSettings()
end);

NPCAimbotSection.Toggle("Wallcheck", UniversalSettings.NPCAimbotWallcheck, function(Callback)
    UniversalSettings.NPCAimbotWallcheck = Callback
    saveSettings()
end);

NPCAimbotSection.Slider("NPC Aimbot Smoothness", {
    Min = 1, Max = 10, Default = UniversalSettings.NPCAimbotSmoothness, Step = 0.5
}, function(Callback)
    UniversalSettings.NPCAimbotSmoothness = Callback
    saveSettings()
end);

NPCAimbotSection.Slider("NPC Aimbot Hit Chance", {
    Min = 0, Max = 100, Default = UniversalSettings.NPCAimbotHitChance, Step = 1
}, function(Callback)
    UniversalSettings.NPCAimbotHitChance = Callback
    table.clear(AimbotChanceResults)
    saveSettings()
end);

NPCSilentAimSection.Toggle("NPC Silent Aim", UniversalSettings.NPCSilentAim, function(Callback)
    if (Callback) then
        EnsureNPCDetection()
    end
    UniversalSettings.NPCSilentAim = Callback
    saveSettings()
end);

NPCSilentAimSection.Dropdown("Method", SilentAimMethodOptions, function(Callback)
    UniversalSettings.NPCSilentAimMethod = Callback
    saveSettings()
end);

NPCSilentAimSection.Dropdown("Redirect", AimPartOptions, function(Callback)
    UniversalSettings.NPCSilentAimRedirect = Callback
    saveSettings()
end);

NPCSilentAimSection.Dropdown("Target Method", SilentAimTargetMethodOptions, function(Callback)
    UniversalSettings.NPCSilentAimTargetMethod = Callback
    saveSettings()
end);

NPCSilentAimSection.Toggle("Wallbang", UniversalSettings.NPCSilentAimWallbang, function(Callback)
    UniversalSettings.NPCSilentAimWallbang = Callback
    saveSettings()
end);

NPCSilentAimSection.Slider("NPC Silent Aim Hit Chance", {
    Min = 0, Max = 100, Default = UniversalSettings.NPCSilentAimHitChance, Step = 1
}, function(Callback)
    UniversalSettings.NPCSilentAimHitChance = Callback
    saveSettings()
end);

ControlsSection.Toggle("Left Shift Acts As C (Slide)", Settings.LeftShiftToCEnabled, function(Callback)
    local Enabled = setLeftShiftToCEnabled(Callback)
    Settings.LeftShiftToCEnabled = Enabled and Callback or false
    saveSettings()
end);

local MenuToggleKeys = {
    "LeftBracket", "RightBracket", "Insert", "Delete", "Home", "End",
    "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10",
}
local MenuToggleKey = Enum.KeyCode[Settings.Controls.MenuToggleKey] or Enum.KeyCode.LeftBracket
ControlsSection.Dropdown("Menu Toggle Key", MenuToggleKeys, function(Callback)
    if (Enum.KeyCode[Callback]) then
        Settings.Controls.MenuToggleKey = Callback
        MenuToggleKey = Enum.KeyCode[Callback]
        saveSettings()
    else
        warn("[fates] Ignored unsupported menu key: " .. tostring(Callback))
    end
end);

local CustomizationSettings = Settings.Customization
local WindowRoot
for _, Child in ipairs(MainUI.UI:GetChildren()) do
    if (Child:FindFirstChild("Main")) then
        WindowRoot = Child
        break
    end
end
local WindowMain = WindowRoot and WindowRoot:FindFirstChild("Main")
local PageContainer = WindowMain and WindowMain:FindFirstChild("Container")
local LastAppliedAccent = CustomizationSettings.AccentColor
local CustomizationSaveScheduled = false
local WindowTitle = WindowMain and WindowMain:FindFirstChild("Title")
local TabSelection = WindowMain and WindowMain:FindFirstChild("Selection")
if (WindowTitle and WindowTitle:IsA("TextLabel")) then
    WindowTitle.Text = '<font color="#ff4f57">Fregri</font> Universal'
    WindowTitle.RichText = true
    WindowTitle.TextXAlignment = Enum.TextXAlignment.Left
    WindowTitle.Size = UDim2.new(0, 155, WindowTitle.Size.Y.Scale, WindowTitle.Size.Y.Offset)
end
if (TabSelection and TabSelection:IsA("GuiObject")) then
    TabSelection.Position = UDim2.new(0, 165, TabSelection.Position.Y.Scale, TabSelection.Position.Y.Offset)
    TabSelection.Size = UDim2.new(1, -175, TabSelection.Size.Y.Scale, TabSelection.Size.Y.Offset)
end

local function SaveCustomizationSoon()
    if (CustomizationSaveScheduled) then
        return
    end
    CustomizationSaveScheduled = true
    task.delay(0.5, function()
        CustomizationSaveScheduled = false
        saveSettings()
    end)
end

local function IsRoundedSurface(Object)
    return Object:IsA("GuiObject")
        and Object:FindFirstChildOfClass("UICorner") ~= nil
end

local function ApplyUICustomization()
    MainUI.ColorTheme = CustomizationSettings.AccentColor
    if (not WindowRoot or not WindowMain) then
        warn("[fates] Could not find the window elements to apply UI customization.")
        return
    end

    local Transparency = CustomizationSettings.WindowTransparency
    if (IsRoundedSurface(WindowRoot)) then
        WindowRoot.BackgroundColor3 = CustomizationSettings.WindowColor
        WindowRoot.BackgroundTransparency = Transparency
    end
    if (IsRoundedSurface(WindowMain)) then
        WindowMain.BackgroundColor3 = CustomizationSettings.WindowColor
        WindowMain.BackgroundTransparency = Transparency
    end

    for _, Descendant in ipairs(WindowMain:GetDescendants()) do
        if (Descendant:IsA("TextLabel")
            or Descendant:IsA("TextButton")
            or Descendant:IsA("TextBox")) then
            Descendant.TextColor3 = CustomizationSettings.TextColor
        end
        if (IsRoundedSurface(Descendant)) then
            Descendant.BackgroundTransparency = Transparency
            if (Descendant.BackgroundColor3 == LastAppliedAccent) then
                Descendant.BackgroundColor3 = CustomizationSettings.AccentColor
            end
        end
        if ((Descendant:IsA("ImageLabel") or Descendant:IsA("ImageButton"))
            and Descendant.ImageColor3 == LastAppliedAccent) then
            Descendant.ImageColor3 = CustomizationSettings.AccentColor
        end
    end

    if (PageContainer) then
        for _, Page in ipairs(PageContainer:GetChildren()) do
            local Selection = Page:FindFirstChild("Selection")
            if (Selection) then
                for _, Section in ipairs(Selection:GetChildren()) do
                    local Options = Section:FindFirstChild("Options")
                    local SectionTitle = Section:FindFirstChild("Title")
                    if (Options and SectionTitle and Section:IsA("GuiObject")) then
                        if (IsRoundedSurface(Section)) then
                            Section.BackgroundColor3 = CustomizationSettings.SectionColor
                            Section.BackgroundTransparency = Transparency
                        end
                        if (IsRoundedSurface(Options)) then
                            Options.BackgroundColor3 = CustomizationSettings.ControlColor
                            Options.BackgroundTransparency = Transparency
                        end

                        for _, Option in ipairs(Options:GetChildren()) do
                            if (IsRoundedSurface(Option) and Option.Name ~= "DropdownSelection") then
                                Option.BackgroundColor3 = CustomizationSettings.ControlColor
                                Option.BackgroundTransparency = Transparency
                            end
                            local ToggleContainer = Option:FindFirstChild("Container")
                            local Switch = ToggleContainer and ToggleContainer:FindFirstChild("Switch")
                            if (ToggleContainer and Switch and IsRoundedSurface(ToggleContainer)) then
                                local IsEnabled = Switch.Position.X.Scale >= 0.5
                                ToggleContainer.BackgroundColor3 = IsEnabled
                                    and CustomizationSettings.AccentColor
                                    or CustomizationSettings.ControlColor
                            end
                            local SliderContainer = Option:FindFirstChild("Container")
                            local Slider = SliderContainer and SliderContainer:FindFirstChild("SliderBar")
                            local BarFrame = Slider and Slider:FindFirstChild("BarFrame")
                            local Bar = BarFrame and BarFrame:FindFirstChild("Bar")
                            if (Bar and Bar:IsA("GuiObject")) then
                                Bar.BackgroundColor3 = CustomizationSettings.AccentColor
                            end
                        end
                    end
                end
            end
        end
    end

    local Selection = WindowMain:FindFirstChild("Selection")
    local PageLayout = PageContainer and PageContainer:FindFirstChildOfClass("UIPageLayout")
    local SelectedPage = PageLayout and PageLayout.CurrentPage
    if (Selection) then
        for _, Tab in ipairs(Selection:GetChildren()) do
            if (Tab:IsA("TextButton")) then
                local IsSelected = SelectedPage ~= nil and Tab.Name == SelectedPage.Name
                if (IsRoundedSurface(Tab)) then
                    Tab.BackgroundColor3 = IsSelected
                        and CustomizationSettings.AccentColor
                        or CustomizationSettings.SectionColor
                    Tab.BackgroundTransparency = Transparency
                end
                Tab.TextColor3 = IsSelected
                    and CustomizationSettings.TextColor
                    or CustomizationSettings.SecondaryTextColor
            end
        end
    end
    LastAppliedAccent = CustomizationSettings.AccentColor
end

local function ApplyCustomizationColor(SettingName, Color)
    CustomizationSettings[SettingName] = Color
    ApplyUICustomization()
    SaveCustomizationSoon()
end

CustomizationSection.ColorPicker("Accent Color", CustomizationSettings.AccentColor, function(Color)
    ApplyCustomizationColor("AccentColor", Color)
end);
CustomizationSection.ColorPicker("Window Color", CustomizationSettings.WindowColor, function(Color)
    ApplyCustomizationColor("WindowColor", Color)
end);
CustomizationSection.ColorPicker("Section Color", CustomizationSettings.SectionColor, function(Color)
    ApplyCustomizationColor("SectionColor", Color)
end);
CustomizationSection.ColorPicker("Control Color", CustomizationSettings.ControlColor, function(Color)
    ApplyCustomizationColor("ControlColor", Color)
end);
CustomizationSection.ColorPicker("Text Color", CustomizationSettings.TextColor, function(Color)
    ApplyCustomizationColor("TextColor", Color)
end);
CustomizationSection.ColorPicker("Secondary Text Color", CustomizationSettings.SecondaryTextColor, function(Color)
    ApplyCustomizationColor("SecondaryTextColor", Color)
end);
CustomizationSection.Slider("Window Transparency", {
    Min = 0, Max = 0.6, Default = CustomizationSettings.WindowTransparency, Step = 0.05
}, function(Value)
    CustomizationSettings.WindowTransparency = Value
    ApplyUICustomization()
    SaveCustomizationSoon()
end);

local function NormalizeSectionOptionLayouts()
    if (not WindowMain) then
        warn("[fates] Could not find the window elements to normalize section layouts.")
        return
    end
    for _, Descendant in ipairs(WindowMain:GetDescendants()) do
        if (Descendant:IsA("ScrollingFrame") and Descendant.Name == "Options") then
            local Layout = Descendant:FindFirstChildOfClass("UIListLayout")
            if (Layout) then
                Layout.FillDirection = Enum.FillDirection.Vertical
                Layout.SortOrder = Enum.SortOrder.LayoutOrder
                Layout.Padding = UDim.new(0, 6)
                local Order = 0
                for _, Element in ipairs(Descendant:GetChildren()) do
                    if (Element:IsA("GuiObject") and Element ~= Layout) then
                        Order += 1
                        Element.LayoutOrder = Order
                    end
                end
            end
        end
    end
end

NormalizeSectionOptionLayouts()
ApplyUICustomization()
local CustomizationPageLayout = PageContainer and PageContainer:FindFirstChildOfClass("UIPageLayout")
if (CustomizationPageLayout) then
    TrackConnection(
        CustomizationPageLayout:GetPropertyChangedSignal("CurrentPage"),
        function()
            task.delay(0.3, function()
                if (FatesRun.Active) then
                    ApplyUICustomization()
                end
            end)
        end
    )
end

SetNPCDetectionEnabled(UniversalSettings.NPCDetection)
Window.SetPosition(Settings.WindowPosition);

local function CleanupCurrentRun()
    if (not FatesRun.Active) then
        return
    end

    FatesRun.Active = false
    Locked = false
    StickyAimbotTarget = nil
    table.clear(AimbotChanceResults)
    setLeftShiftToCEnabled(false)
    SetNPCDetectionEnabled(false)

    if (FatesRun.RenderConnection) then
        DisconnectTrackedConnection(FatesRun.RenderConnection)
        FatesRun.RenderConnection = nil
    end
    for Index = #FatesRun.Connections, 1, -1 do
        FatesRun.Connections[Index]:Disconnect()
        FatesRun.Connections[Index] = nil
    end
    for _, PlayerDrawings in pairs(Drawings) do
        RemovePlayerDrawings(PlayerDrawings)
    end
    for _, NPCDrawing in pairs(NPCDrawings) do
        RemovePlayerDrawings(NPCDrawing)
    end
    RemoveDrawingObject(FOV)
    RemoveDrawingObject(Snaplines)
    if (typeof(MainUI.UI) == "Instance" and MainUI.UI.Parent) then
        MainUI.UI:Destroy()
    end
    FatesRun.Gui = nil
end
FatesRun.Cleanup = CleanupCurrentRun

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

local function KeepWindowOnscreen()
    if (not WindowRoot or not WindowRoot:IsA("GuiObject")) then
        return
    end
    local Camera = Workspace.CurrentCamera
    if (not Camera) then
        return
    end

    local ViewportSize = Camera.ViewportSize
    local AbsolutePosition = WindowRoot.AbsolutePosition
    local AbsoluteSize = WindowRoot.AbsoluteSize
    local X = math.clamp(AbsolutePosition.X, 8, math.max(8, ViewportSize.X - AbsoluteSize.X - 8))
    local Y = math.clamp(AbsolutePosition.Y, 8, math.max(8, ViewportSize.Y - AbsoluteSize.Y - 8))
    if (X ~= AbsolutePosition.X or Y ~= AbsolutePosition.Y) then
        local Position = WindowRoot.Position
        WindowRoot.Position = UDim2.new(
            Position.X.Scale,
            Position.X.Offset + X - AbsolutePosition.X,
            Position.Y.Scale,
            Position.Y.Offset + Y - AbsolutePosition.Y
        )
        Settings.WindowPosition = WindowRoot.Position
        saveSettings()
    end
end
task.defer(KeepWindowOnscreen)

TrackConnection(UserInputService.InputBegan, function(Input, GameProcessed)
    if (FatesRun.Active and not GameProcessed and Input.KeyCode == MenuToggleKey) then
        MainUI.UI.Enabled = not MainUI.UI.Enabled
        Settings.UIVisible = MainUI.UI.Enabled
        saveSettings()
    end
end);

TrackConnection(LocalPlayer.OnTeleport, function(TeleportState, DestinationPlaceId)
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

    CleanupCurrentRun()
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
