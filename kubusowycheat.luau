-- Mati Destroyer
-- Touch Soccer: Player ESP, Ball ESP, FOV-aware Ball Aimbot, Speed + Jump
-- Client-side script (executor / LocalScript)
-- test
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local GUI_NAME = "Mati Destroyer"

local WINDOW_WIDTH = 560
local WINDOW_HEIGHT = 520
local SIDEBAR_WIDTH = 130
local TITLE_HEIGHT = 46
local PAGE_PADDING = 12
local COLUMN_WIDTH = 210
local COLUMN_GAP = 12
local COLUMN_OFFSET = COLUMN_WIDTH + COLUMN_GAP

local BALL_NAMES = { "SoccerBall", "ServerSoccerBall", "TrainingSoccerBall" }
local BALL_PRIORITY = { "SoccerBall", "ServerSoccerBall", "TrainingSoccerBall" }

local DRAWING = Drawing

local config = {
    Master = true,

    Aimbot = true,
    BallTarget = "Auto",
    AimbotSpeed = 55,
    FOVCircle = true,
    FOVSize = 140,
    FOVGate = true,
    AimMethod = "Smooth",
    Predict = false,

    PlayerESP = true,
    HealthBar = true,
    Skeleton = true,
    Tracers = true,

    BallESP = true,
    ShowName = true,
    ShowDistance = true,
    LabelStyle = "Name + Distance",

    SpeedChanger = false,
    WalkSpeed = 101,
    SpeedMode = "Both",
    SpeedTarget = "Me",

    JumpChanger = false,
    JumpPower = 50,
    JumpTarget = "Me",
    GravityMode = "Default",
}

local drawings = {}
local currentTab = "AIMBOT"
local guiVisible = true
local openPopup = nil
local tabOrder = 0

local dragging = false
local dragInput = nil
local dragStart = nil
local startPosition = nil

local screenGui = nil
local mainFrame = nil
local toggleButton = nil
local pageFrames = {}
local tabButtons = {}

local ballCache = {}
local ballCacheTime = 0

-- UTILITIES
local function create(className, properties, parent)
    local object = Instance.new(className)
    if properties then
        for property, value in pairs(properties) do
            object[property] = value
        end
    end
    if parent then
        object.Parent = parent
    end
    return object
end

local function addCorner(parent, radius)
    return create("UICorner", {
        CornerRadius = UDim.new(0, radius or 8),
    }, parent)
end

local function addStroke(parent, color, transparency, thickness)
    return create("UIStroke", {
        Color = color,
        Transparency = transparency or 0.85,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function clearDrawings()
    for _, drawing in pairs(drawings) do
        if drawing.Remove then
            drawing:Remove()
        end
    end
    table.clear(drawings)
end

-- UI BUILDERS
local function makeText(parent, text, size, color, position, textSize, align)
    return create("TextLabel", {
        BackgroundTransparency = 1,
        Position = position,
        Size = UDim2.new(1, 0, 0, math.max(size or 16, 16)),
        Font = Enum.Font.GothamMedium,
        Text = text,
        TextColor3 = color or Color3.fromRGB(220, 222, 228),
        TextSize = textSize or 13,
        TextXAlignment = align or Enum.TextXAlignment.Left,
    }, parent)
end

local function makeRow(parent, y, height)
    local row = create("Frame", {
        BackgroundColor3 = Color3.fromRGB(27, 28, 34),
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(0, y),
        Size = UDim2.fromOffset(COLUMN_WIDTH, height or 42),
    }, parent)

    addCorner(row, 10)
    addStroke(row, Color3.fromRGB(255, 255, 255), 0.93)

    return row
end

local function makeColumn(parent, title, xOffset)
    local column = create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(xOffset or 0, 50),
        Size = UDim2.fromOffset(COLUMN_WIDTH, 360),
    }, parent)

    makeText(column, title, 12, Color3.fromRGB(122, 126, 136), UDim2.fromOffset(0, 0), 11)

    return column
end

local function makeToggle(parent, text, defaultValue, y, callback)
    local row = makeRow(parent, y)

    local label = makeText(row, text, 12, Color3.fromRGB(224, 226, 232), UDim2.fromOffset(10, 10), 12)
    label.Size = UDim2.new(1, -64, 0, 14)

    local switch = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundColor3 = Color3.fromRGB(52, 55, 63),
        BorderSizePixel = 0,
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(36, 20),
        Text = "",
    }, row)

    addCorner(switch, 11)

    local knob = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = Color3.fromRGB(180, 183, 190),
        BorderSizePixel = 0,
        Position = UDim2.new(0, 3, 0.5, 0),
        Size = UDim2.fromOffset(14, 14),
    }, switch)

    addCorner(knob, 8)

    local state = defaultValue

    local function apply(animated)
        if state then
            switch.BackgroundColor3 = Color3.fromRGB(62, 130, 247)
            knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        else
            switch.BackgroundColor3 = Color3.fromRGB(52, 55, 63)
            knob.BackgroundColor3 = Color3.fromRGB(180, 183, 190)
        end

        local target = state and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)

        if animated then
            local tween = TweenService:Create(knob, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Position = target,
            })
            tween:Play()
        else
            knob.Position = target
        end
    end

    apply(false)

    switch.MouseButton1Click:Connect(function()
        state = not state
        apply(true)

        if callback then
            callback(state)
        end
    end)

    return row
end

local function makeSlider(parent, text, value, minimum, maximum, y, callback)
    local row = makeRow(parent, y)

    local label = makeText(row, text, 12, Color3.fromRGB(224, 226, 232), UDim2.fromOffset(10, 4), 12)
    label.Size = UDim2.new(1, -80, 0, 14)

    local valueLabel = makeText(row, tostring(value), 11, Color3.fromRGB(165, 169, 178), UDim2.new(1, -10, 0, 5), 11, Enum.TextXAlignment.Right)
    valueLabel.AnchorPoint = Vector2.new(1, 0)
    valueLabel.Size = UDim2.fromOffset(40, 14)

    local track = create("Frame", {
        BackgroundColor3 = Color3.fromRGB(48, 50, 58),
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(10, 22),
        Size = UDim2.new(1, -20, 0, 3),
    }, row)

    addCorner(track, 2)

    local ratio = (value - minimum) / (maximum - minimum)

    local fill = create("Frame", {
        BackgroundColor3 = Color3.fromRGB(62, 130, 247),
        BorderSizePixel = 0,
        Size = UDim2.fromScale(ratio, 1),
    }, track)

    addCorner(fill, 2)

    local knob = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Position = UDim2.new(ratio, 0, 0.5, 0),
        Size = UDim2.fromOffset(12, 12),
    }, track)

    addCorner(knob, 7)

    local function setValue(newValue)
        newValue = math.clamp(math.floor(newValue + 0.5), minimum, maximum)
        valueLabel.Text = tostring(newValue)

        local newRatio = (newValue - minimum) / (maximum - minimum)
        fill.Size = UDim2.fromScale(newRatio, 1)
        knob.Position = UDim2.new(newRatio, 0, 0.5, 0)

        if callback then
            callback(newValue)
        end
    end

    local sliderDragging = false

    local function updateFromInput(input)
        local absolute = track.AbsolutePosition.X
        local width = track.AbsoluteSize.X
        local newRatio = math.clamp((input.Position.X - absolute) / math.max(width, 1), 0, 1)
        setValue(minimum + newRatio * (maximum - minimum))
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            sliderDragging = true
            updateFromInput(input)
        end
    end)

    track.InputChanged:Connect(function(input)
        if sliderDragging then
            updateFromInput(input)
        end
    end)

    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            sliderDragging = false
        end
    end)

    return row
end

local function makeNumberRow(parent, text, value, minimum, maximum, y, callback)
    local row = makeRow(parent, y)

    local label = makeText(row, text, 12, Color3.fromRGB(224, 226, 232), UDim2.fromOffset(10, 10), 12)
    label.Size = UDim2.new(1, -130, 0, 14)

    local minus = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundColor3 = Color3.fromRGB(38, 40, 47),
        BorderSizePixel = 0,
        Position = UDim2.new(1, -90, 0.5, 0),
        Size = UDim2.fromOffset(22, 22),
        Text = "-",
        TextColor3 = Color3.fromRGB(215, 217, 223),
        TextSize = 15,
        Font = Enum.Font.GothamMedium,
    }, row)

    local plus = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundColor3 = Color3.fromRGB(38, 40, 47),
        BorderSizePixel = 0,
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(22, 22),
        Text = "+",
        TextColor3 = Color3.fromRGB(215, 217, 223),
        TextSize = 15,
        Font = Enum.Font.GothamMedium,
    }, row)

    local textBox = create("TextBox", {
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundColor3 = Color3.fromRGB(20, 21, 26),
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        Position = UDim2.new(1, -42, 0.5, 0),
        Size = UDim2.fromOffset(46, 22),
        Text = tostring(value),
        TextColor3 = Color3.fromRGB(228, 230, 235),
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, row)

    addCorner(minus, 6)
    addCorner(plus, 6)
    addCorner(textBox, 6)

    local currentValue = value

    local function setValue(newValue)
        currentValue = math.clamp(math.floor(newValue), minimum, maximum)
        textBox.Text = tostring(currentValue)

        if callback then
            callback(currentValue)
        end
    end

    minus.MouseButton1Click:Connect(function()
        setValue(currentValue - 1)
    end)

    plus.MouseButton1Click:Connect(function()
        setValue(currentValue + 1)
    end)

    textBox.FocusLost:Connect(function()
        local parsed = tonumber(textBox.Text)

        if parsed then
            setValue(parsed)
        else
            textBox.Text = tostring(currentValue)
        end
    end)

    return row
end

local function makeDropdown(parent, text, options, selected, y, callback)
    local row = makeRow(parent, y)

    local label = makeText(row, text, 13, Color3.fromRGB(224, 226, 232), UDim2.fromOffset(12, 12), 13)
    label.Size = UDim2.new(1, -170, 0, 18)

    local button = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundColor3 = Color3.fromRGB(34, 36, 42),
        BorderSizePixel = 0,
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(148, 26),
        Text = selected,
        TextColor3 = Color3.fromRGB(206, 208, 214),
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    addCorner(button, 7)

    create("UIPadding", {
        PaddingLeft = UDim.new(0, 10),
        PaddingRight = UDim.new(0, 8),
    }, button)

    create("TextLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        BackgroundTransparency = 1,
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(12, 14),
        Text = "v",
        TextColor3 = Color3.fromRGB(160, 164, 172),
        TextSize = 14,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, button)

    local popup = create("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        BackgroundColor3 = Color3.fromRGB(30, 32, 38),
        BackgroundTransparency = 0.02,
        BorderSizePixel = 0,
        Position = UDim2.new(1, -12, 1, 4),
        Size = UDim2.fromOffset(148, #options * 28 + 8),
        Visible = false,
        ZIndex = 50,
    }, row)

    addCorner(popup, 8)
    addStroke(popup, Color3.fromRGB(255, 255, 255), 0.82)

    create("UIListLayout", {
        Padding = UDim.new(0, 2),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, popup)

    create("UIPadding", {
        PaddingLeft = UDim.new(0, 4),
        PaddingRight = UDim.new(0, 4),
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 4),
    }, popup)

    for index, option in ipairs(options) do
        local optionButton = create("TextButton", {
            BackgroundColor3 = Color3.fromRGB(30, 32, 38),
            BorderSizePixel = 0,
            LayoutOrder = index,
            Size = UDim2.new(1, 0, 0, 26),
            Text = option,
            TextColor3 = Color3.fromRGB(206, 208, 214),
            TextSize = 12,
            Font = Enum.Font.GothamMedium,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 51,
        }, popup)

        create("UIPadding", {
            PaddingLeft = UDim.new(0, 8),
            PaddingRight = UDim.new(0, 4),
        }, optionButton)

        addCorner(optionButton, 5)

        optionButton.MouseEnter:Connect(function()
            optionButton.BackgroundColor3 = Color3.fromRGB(50, 53, 61)
        end)

        optionButton.MouseLeave:Connect(function()
            optionButton.BackgroundColor3 = Color3.fromRGB(30, 32, 38)
        end)

        optionButton.MouseButton1Click:Connect(function()
            button.Text = option
            popup.Visible = false

            if openPopup == popup then
                openPopup = nil
            end

            if callback then
                callback(option)
            end
        end)
    end

    button.MouseButton1Click:Connect(function()
        if openPopup == popup then
            popup.Visible = false
            openPopup = nil
        else
            if openPopup then
                openPopup.Visible = false
            end

            popup.Visible = true
            openPopup = popup
        end
    end)

    return row, button, popup
end

-- SCREEN GUI
local function getGuiParent()
    local playerGui = LocalPlayer:FindFirstChild("PlayerGui")

    if playerGui then
        return playerGui
    end

    return game:GetService("CoreGui")
end

screenGui = create("ScreenGui", {
    Name = GUI_NAME,
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 50,
}, getGuiParent())

toggleButton = create("TextButton", {
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = Color3.fromRGB(21, 22, 27),
    BorderSizePixel = 0,
    Position = UDim2.new(0.5, 0, 0, 10),
    Size = UDim2.fromOffset(160, 34),
    Text = GUI_NAME,
    TextColor3 = Color3.fromRGB(228, 230, 235),
    TextSize = 13,
    Font = Enum.Font.GothamSemibold,
}, screenGui)

addCorner(toggleButton, 9)
addStroke(toggleButton, Color3.fromRGB(255, 255, 255), 0.88)

mainFrame = create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = Color3.fromRGB(19, 20, 25),
    BorderSizePixel = 0,
    Position = UDim2.new(0.5, 0, 0.5, 18),
    Size = UDim2.fromOffset(WINDOW_WIDTH, WINDOW_HEIGHT),
}, screenGui)

addCorner(mainFrame, 13)
addStroke(mainFrame, Color3.fromRGB(255, 255, 255), 0.86)

-- TITLE BAR
local titleBar = create("Frame", {
    BackgroundColor3 = Color3.fromRGB(19, 20, 25),
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.new(1, 0, 0, TITLE_HEIGHT),
}, mainFrame)

local titleIcon = create("TextLabel", {
    BackgroundColor3 = Color3.fromRGB(29, 31, 37),
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(16, 13),
    Size = UDim2.fromOffset(26, 26),
    Text = "MD",
    TextColor3 = Color3.fromRGB(255, 255, 255),
    TextSize = 10,
    Font = Enum.Font.GothamBold,
}, titleBar)

addCorner(titleIcon, 7)

makeText(titleBar, GUI_NAME, 14, Color3.fromRGB(235, 236, 240), UDim2.fromOffset(50, 11), 14)
makeText(titleBar, "Touch Soccer", 10, Color3.fromRGB(112, 116, 125), UDim2.fromOffset(50, 29), 10)

local hideButton = create("TextButton", {
    AnchorPoint = Vector2.new(1, 0.5),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Position = UDim2.new(1, -14, 0.5, 0),
    Size = UDim2.fromOffset(28, 28),
    Text = "-",
    TextColor3 = Color3.fromRGB(170, 174, 182),
    TextSize = 18,
    Font = Enum.Font.GothamMedium,
}, titleBar)

-- SIDEBAR
local sidebar = create("Frame", {
    BackgroundColor3 = Color3.fromRGB(22, 23, 28),
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(0, TITLE_HEIGHT),
    Size = UDim2.new(0, SIDEBAR_WIDTH, 1, -TITLE_HEIGHT),
}, mainFrame)

local sidebarLogo = create("TextLabel", {
    BackgroundColor3 = Color3.fromRGB(29, 31, 37),
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(14, 16),
    Size = UDim2.fromOffset(34, 34),
    Text = "MD",
    TextColor3 = Color3.fromRGB(255, 255, 255),
    TextSize = 12,
    Font = Enum.Font.GothamBold,
}, sidebar)

addCorner(sidebarLogo, 8)

makeText(sidebar, GUI_NAME, 13, Color3.fromRGB(237, 238, 242), UDim2.fromOffset(56, 16), 13)
makeText(sidebar, "Touch Soccer", 10, Color3.fromRGB(112, 116, 125), UDim2.fromOffset(56, 34), 10)

local footer = create("Frame", {
    BackgroundColor3 = Color3.fromRGB(27, 29, 34),
    BorderSizePixel = 0,
    Position = UDim2.new(0, 10, 1, -52),
    Size = UDim2.new(1, -20, 0, 42),
}, sidebar)

addCorner(footer, 8)

local footerLogo = create("TextLabel", {
    BackgroundColor3 = Color3.fromRGB(46, 49, 57),
    BorderSizePixel = 0,
    Position = UDim2.fromOffset(9, 7),
    Size = UDim2.fromOffset(28, 28),
    Text = "MD",
    TextColor3 = Color3.fromRGB(255, 255, 255),
    TextSize = 10,
    Font = Enum.Font.GothamBold,
}, footer)

addCorner(footerLogo, 7)

makeText(footer, GUI_NAME, 11, Color3.fromRGB(222, 224, 230), UDim2.fromOffset(45, 8), 11)
makeText(footer, "Client script", 9, Color3.fromRGB(105, 109, 118), UDim2.fromOffset(45, 23), 9)

-- CONTENT
local content = create("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.fromOffset(SIDEBAR_WIDTH, TITLE_HEIGHT),
    Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, -TITLE_HEIGHT),
}, mainFrame)

local function selectTab(tabName)
    currentTab = tabName

    for name, entry in pairs(tabButtons) do
        local selected = name == tabName

        if selected then
            entry.button.BackgroundColor3 = Color3.fromRGB(43, 46, 54)
            entry.label.TextColor3 = Color3.fromRGB(240, 241, 244)
            entry.badge.BackgroundColor3 = Color3.fromRGB(62, 130, 247)
            entry.badgeLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        else
            entry.button.BackgroundColor3 = Color3.fromRGB(22, 23, 28)
            entry.label.TextColor3 = Color3.fromRGB(176, 179, 187)
            entry.badge.BackgroundColor3 = Color3.fromRGB(44, 47, 55)
            entry.badgeLabel.TextColor3 = Color3.fromRGB(215, 218, 224)
        end
    end

    for name, frame in pairs(pageFrames) do
        frame.Visible = name == tabName
    end
end

local function createPage(name)
    local page = create("Frame", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(PAGE_PADDING, PAGE_PADDING),
        Size = UDim2.fromOffset(
            WINDOW_WIDTH - SIDEBAR_WIDTH - PAGE_PADDING * 2,
            WINDOW_HEIGHT - TITLE_HEIGHT - PAGE_PADDING * 2
        ),
        Visible = false,
    }, content)

    pageFrames[name] = page
    return page
end

local function makePageTitle(parent, title, subtitle)
    makeText(parent, title, 19, Color3.fromRGB(235, 236, 240), UDim2.fromOffset(0, 0), 19)
    makeText(parent, subtitle, 11, Color3.fromRGB(112, 116, 125), UDim2.fromOffset(0, 24), 11)
end

local function addTab(name, badge)
    tabOrder = tabOrder + 1

    local button = create("TextButton", {
        BackgroundColor3 = Color3.fromRGB(22, 23, 28),
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(8, 58 + (tabOrder - 1) * 34),
        Size = UDim2.fromOffset(SIDEBAR_WIDTH - 16, 30),
        Text = "",
    }, sidebar)

    addCorner(button, 7)

    local badgeFrame = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        BackgroundColor3 = Color3.fromRGB(44, 47, 55),
        BorderSizePixel = 0,
        Position = UDim2.fromOffset(7, 0.5, 0),
        Size = UDim2.fromOffset(16, 16),
    }, button)

    addCorner(badgeFrame, 4)

    local badgeLabel = create("TextLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(1, 1),
        Text = badge,
        TextColor3 = Color3.fromRGB(215, 218, 224),
        TextSize = 9,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, badgeFrame)

    local tabLabel = create("TextLabel", {
        BackgroundTransparency = 1,
        Position = UDim2.fromOffset(30, 0),
        Size = UDim2.new(1, -40, 1, 0),
        Text = name,
        TextColor3 = Color3.fromRGB(176, 179, 187),
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, button)

    tabButtons[name] = {
        button = button,
        label = tabLabel,
        badge = badgeFrame,
        badgeLabel = badgeLabel,
    }

    button.MouseButton1Click:Connect(function()
        selectTab(name)
    end)
end

addTab("AIMBOT", "A")
addTab("VISUALS", "V")
addTab("MOVEMENT", "M")

-- AIMBOT PAGE
local aimbotPage = createPage("AIMBOT")
makePageTitle(aimbotPage, "Aimbot", "FOV aware ball tracking")

local aimMain = makeColumn(aimbotPage, "MAIN", 0)
local aimOther = makeColumn(aimbotPage, "OTHER", COLUMN_OFFSET)

makeToggle(aimMain, "Master Switch", config.Master, 22, function(value)
    config.Master = value
end)

makeToggle(aimMain, "Aimbot", config.Aimbot, 62, function(value)
    config.Aimbot = value
end)

makeDropdown(aimMain, "Target Ball", { "Auto", "SoccerBall", "ServerSoccerBall", "TrainingSoccerBall" }, config.BallTarget, 102, function(option)
    config.BallTarget = option
end)

makeSlider(aimMain, "Tracking Speed", config.AimbotSpeed, 1, 100, 142, function(value)
    config.AimbotSpeed = value
end)

makeToggle(aimMain, "Only Aim In FOV", config.FOVGate, 182, function(value)
    config.FOVGate = value
end)

makeToggle(aimOther, "FOV Circle", config.FOVCircle, 22, function(value)
    config.FOVCircle = value
end)

makeSlider(aimOther, "FOV Size", config.FOVSize, 20, 300, 62, function(value)
    config.FOVSize = value
end)

makeDropdown(aimOther, "Aim Method", { "Smooth", "Instant" }, config.AimMethod, 102, function(option)
    config.AimMethod = option
end)

makeToggle(aimOther, "Ball Prediction", config.Predict, 142, function(value)
    config.Predict = value
end)

makeDropdown(aimOther, "Target Part", { "Ball", "Ball Top" }, "Ball", 182, function(option)
    config.TargetPart = option
end)

-- VISUALS PAGE
local visualsPage = createPage("VISUALS")
makePageTitle(visualsPage, "Visuals", "ESP overlays and labels")

local visualsMain = makeColumn(visualsPage, "PLAYER ESP", 0)
local visualsOther = makeColumn(visualsPage, "BALL ESP", COLUMN_OFFSET)

makeToggle(visualsMain, "Player ESP", config.PlayerESP, 22, function(value)
    config.PlayerESP = value
end)

makeToggle(visualsMain, "Health Bar", config.HealthBar, 62, function(value)
    config.HealthBar = value
end)

makeToggle(visualsMain, "Skeleton", config.Skeleton, 102, function(value)
    config.Skeleton = value
end)

makeToggle(visualsMain, "Tracers", config.Tracers, 142, function(value)
    config.Tracers = value
end)

makeToggle(visualsOther, "Ball ESP", config.BallESP, 22, function(value)
    config.BallESP = value
end)

makeToggle(visualsOther, "Show Name", config.ShowName, 62, function(value)
    config.ShowName = value
end)

makeToggle(visualsOther, "Show Distance", config.ShowDistance, 102, function(value)
    config.ShowDistance = value
end)

makeDropdown(visualsOther, "Label Style", { "Name", "Name + Distance", "Distance Only" }, config.LabelStyle, 142, function(option)
    config.LabelStyle = option
end)

-- MOVEMENT PAGE
local movementPage = createPage("MOVEMENT")
makePageTitle(movementPage, "Movement", "Speed, jump and gravity")

local movementMain = makeColumn(movementPage, "SPEED", 0)
local movementOther = makeColumn(movementPage, "JUMP", COLUMN_OFFSET)

makeToggle(movementMain, "Speed Changer", config.SpeedChanger, 22, function(value)
    config.SpeedChanger = value
end)

makeNumberRow(movementMain, "Walk Speed", config.WalkSpeed, 1, 101, 62, function(value)
    config.WalkSpeed = value
end)

makeDropdown(movementMain, "Speed Mode", { "Ground", "Air", "Both" }, config.SpeedMode, 102, function(option)
    config.SpeedMode = option
end)

makeDropdown(movementMain, "Apply To", { "Me", "All" }, config.SpeedTarget, 142, function(option)
    config.SpeedTarget = option
end)

makeToggle(movementOther, "Jump Changer", config.JumpChanger, 22, function(value)
    config.JumpChanger = value
end)

makeNumberRow(movementOther, "Jump Power", config.JumpPower, 1, 300, 62, function(value)
    config.JumpPower = value
end)

makeDropdown(movementOther, "Apply To", { "Me", "All" }, config.JumpTarget, 102, function(option)
    config.JumpTarget = option
end)

makeDropdown(movementOther, "Gravity", { "Default", "Low", "Moon" }, config.GravityMode, 142, function(option)
    config.GravityMode = option
end)

selectTab("AIMBOT")

-- TOGGLE MENU
local function toggleMenu()
    guiVisible = not guiVisible
    mainFrame.Visible = guiVisible

    if guiVisible then
        toggleButton.Text = GUI_NAME
    else
        toggleButton.Text = "Show " .. GUI_NAME
    end
end

toggleButton.MouseButton1Click:Connect(toggleMenu)
hideButton.MouseButton1Click:Connect(toggleMenu)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then
        return
    end

    if input.KeyCode == Enum.KeyCode.RightShift then
        toggleMenu()
        return
    end

    if openPopup and input.UserInputType == Enum.UserInputType.MouseButton1 then
        task.defer(function()
            if not openPopup then
                return
            end

            local position = openPopup.AbsolutePosition
            local size = openPopup.AbsoluteSize
            local inside = input.Position.X >= position.X
                and input.Position.X <= position.X + size.X
                and input.Position.Y >= position.Y
                and input.Position.Y <= position.Y + size.Y

            if not inside then
                openPopup.Visible = false
                openPopup = nil
            end
        end)
    end
end)

-- DRAG WINDOW
titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPosition = mainFrame.Position

        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

titleBar.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.TouchMovement then
        dragInput = input
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and input == dragInput then
        local delta = input.Position - dragStart
        mainFrame.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

-- CHARACTER HELPERS
local function getCharacter(player)
    return player and player.Character
end

local function getHumanoid(character)
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function getRoot(character)
    if not character then
        return nil
    end

    return character:FindFirstChild("HumanoidRootPart")
        or character:FindFirstChild("Torso")
        or character:FindFirstChild("UpperTorso")
end

local function getPart(character, ...)
    if not character then
        return nil
    end

    for _, name in ipairs({ ... }) do
        local part = character:FindFirstChild(name)
        if part and part:IsA("BasePart") then
            return part
        end
    end

    return nil
end

-- BALL DETECTION
local function extractBallPart(instance)
    if not instance then
        return nil
    end

    if instance:IsA("BasePart") then
        return instance
    end

    local preferred = instance:FindFirstChild("Ball", true)
        or instance:FindFirstChild("SoccerBall", true)

    if preferred and preferred:IsA("BasePart") then
        return preferred
    end

    return instance:FindFirstChildWhichIsA("BasePart", true)
end

local function refreshBalls()
    local found = {}
    local seen = {}

    local function register(name, instance)
        local part = extractBallPart(instance)

        if part and not seen[part] then
            seen[part] = true
            table.insert(found, { name = name, part = part })
        end
    end

    local field = Workspace:FindFirstChild("FootballField")

    if field then
        for _, name in ipairs(BALL_NAMES) do
            local direct = field:FindFirstChild(name)

            if direct then
                register(name, direct)
            end

            for _, child in ipairs(field:GetChildren()) do
                local nested = child:FindFirstChild(name)

                if nested then
                    register(name, nested)
                end
            end
        end
    end

    for _, name in ipairs(BALL_NAMES) do
        local direct = Workspace:FindFirstChild(name)

        if direct then
            register(name, direct)
        end
    end

    ballCache = found
    ballCacheTime = os.clock()
end

local function getBalls()
    if os.clock() - ballCacheTime > 0.2 then
        refreshBalls()
    end

    return ballCache
end

-- DRAWING HELPERS
local function drawLine(from, to, color, thickness, transparency)
    local line = DRAWING.new("Line")
    line.From = from
    line.To = to
    line.Color = color
    line.Thickness = thickness or 1
    line.Transparency = transparency or 1
    line.Visible = true
    return line
end

local function drawSquare(size, color, filled, transparency)
    local square = DRAWING.new("Square")
    square.Size = size
    square.Color = color
    square.Filled = filled
    square.Transparency = transparency or 1
    square.Visible = true
    return square
end

local function drawCircle(position, radius, color, thickness)
    local circle = DRAWING.new("Circle")
    circle.Position = position
    circle.Radius = radius
    circle.Color = color
    circle.Thickness = thickness or 2
    circle.Filled = false
    circle.Transparency = 1
    circle.Visible = true
    return circle
end

local function drawText(text, position, color, size, centered)
    local textDrawing = DRAWING.new("Text")
    textDrawing.Text = text
    textDrawing.Position = position
    textDrawing.Color = color
    textDrawing.Size = size or 14
    textDrawing.Center = centered
    textDrawing.Outline = true
    textDrawing.OutlineColor = Color3.new(0, 0, 0)
    textDrawing.Visible = true
    return textDrawing
end

local function toViewport(worldPosition)
    local screenPosition, onScreen = Camera:WorldToViewportPoint(worldPosition)

    if not onScreen then
        return nil
    end

    return Vector2.new(screenPosition.X, screenPosition.Y)
end

local function getViewportCenter()
    local viewport = Camera.ViewportSize
    return Vector2.new(viewport.X / 2, viewport.Y / 2)
end

local function getScreenDistance(worldPosition)
    local screenPosition, onScreen = Camera:WorldToViewportPoint(worldPosition)

    if not onScreen then
        return nil
    end

    return (Vector2.new(screenPosition.X, screenPosition.Y) - getViewportCenter()).Magnitude
end

local function isInsideFOV(worldPosition)
    local distance = getScreenDistance(worldPosition)

    if not distance then
        return false
    end

    return distance <= config.FOVSize
end

-- BALL TARGET SELECTION
local function pickTargetBall(requireFOV)
    local balls = getBalls()

    if #balls == 0 then
        return nil
    end

    local wanted = config.BallTarget
    local order = { wanted }

    if wanted == "Auto" then
        order = BALL_PRIORITY
    end

    local bestPart = nil
    local bestScore = math.huge

    for _, name in ipairs(order) do
        for _, entry in ipairs(balls) do
            if entry.name == name then
                local part = entry.part
                local screenPosition, onScreen = Camera:WorldToViewportPoint(part.Position)

                if onScreen then
                    local passesFOV = true

                    if requireFOV and not isInsideFOV(part.Position) then
                        passesFOV = false
                    end

                    if passesFOV then
                        local center = getViewportCenter()
                        local offset = Vector2.new(screenPosition.X, screenPosition.Y) - center
                        local score = offset.Magnitude

                        if score < bestScore then
                            bestScore = score
                            bestPart = part
                        end
                    end
                end
            end
        end

        if bestPart then
            return bestPart
        end
    end

    return nil
end

-- PLAYER ESP
local function renderPlayerESP(player)
    if player == LocalPlayer then
        return
    end

    local character = getCharacter(player)
    local humanoid = getHumanoid(character)
    local root = getRoot(character)

    if not character or not humanoid or not root then
        return
    end

    local viewport = Camera.ViewportSize
    local rootScreen = toViewport(root.Position)

    if not rootScreen then
        return
    end

    local head = getPart(character, "Head")
    local torso = getPart(character, "Torso", "UpperTorso")
    local leftArm = getPart(character, "Left Arm", "LeftUpperArm")
    local rightArm = getPart(character, "Right Arm", "RightUpperArm")
    local leftLeg = getPart(character, "Left Leg", "LeftLowerLeg")
    local rightLeg = getPart(character, "Right Leg", "RightLowerLeg")

    local screenMinX = rootScreen.X
    local screenMinY = rootScreen.Y
    local screenMaxX = rootScreen.X
    local screenMaxY = rootScreen.Y

    local function includePart(part)
        if not part then
            return
        end

        local position = toViewport(part.Position)

        if position then
            screenMinX = math.min(screenMinX, position.X)
            screenMinY = math.min(screenMinY, position.Y)
            screenMaxX = math.max(screenMaxX, position.X)
            screenMaxY = math.max(screenMaxY, position.Y)
        end
    end

    includePart(head)
    includePart(torso)
    includePart(leftArm)
    includePart(rightArm)
    includePart(leftLeg)
    includePart(rightLeg)

    local width = math.max(screenMaxX - screenMinX, 2)
    local height = math.max(screenMaxY - screenMinY, 2)
    local boxPosition = Vector2.new(screenMinX - 3, screenMinY - 3)

    if config.PlayerESP then
        local box = drawSquare(
            Vector2.new(width + 6, height + 6),
            Color3.fromRGB(235, 235, 240),
            false,
            1
        )
        box.Position = boxPosition
        table.insert(drawings, box)
    end

    if config.HealthBar then
        local healthPercent = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
        local barHeight = height * healthPercent

        local background = drawSquare(
            Vector2.new(4, height + 6),
            Color3.fromRGB(35, 35, 40),
            true,
            0.25
        )
        background.Position = Vector2.new(boxPosition.X - 8, boxPosition.Y)
        table.insert(drawings, background)

        local healthColor = Color3.fromRGB(60, 205, 105)

        if healthPercent < 0.5 then
            healthColor = Color3.fromRGB(245, 190, 55)
        end

        if healthPercent < 0.25 then
            healthColor = Color3.fromRGB(235, 75, 75)
        end

        local bar = drawSquare(
            Vector2.new(3, math.max(barHeight, 1)),
            healthColor,
            true,
            1
        )
        bar.Position = Vector2.new(
            boxPosition.X - 7,
            boxPosition.Y + height + 6 - math.max(barHeight, 1)
        )
        table.insert(drawings, bar)
    end

    if config.Skeleton then
        local function drawBone(partA, partB)
            if not partA or not partB then
                return
            end

            local positionA = toViewport(partA.Position)
            local positionB = toViewport(partB.Position)

            if not positionA or not positionB then
                return
            end

            local bone = drawLine(
                positionA,
                positionB,
                Color3.fromRGB(245, 245, 250),
                1,
                1
            )
            table.insert(drawings, bone)
        end

        drawBone(head, torso)
        drawBone(torso, leftArm)
        drawBone(torso, rightArm)
        drawBone(torso, leftLeg)
        drawBone(torso, rightLeg)
    end

    if config.Tracers then
        local tracer = drawLine(
            Vector2.new(viewport.X / 2, viewport.Y),
            Vector2.new(rootScreen.X, rootScreen.Y),
            Color3.fromRGB(235, 235, 240),
            1,
            1
        )
        table.insert(drawings, tracer)
    end

    local distance = (root.Position - Camera.CFrame.Position).Magnitude

    if config.ShowName then
        local nameLabel = drawText(
            player.DisplayName,
            Vector2.new(rootScreen.X, boxPosition.Y - 16),
            Color3.fromRGB(235, 235, 240),
            13,
            true
        )
        table.insert(drawings, nameLabel)
    end

    if config.ShowDistance then
        local distanceLabel = drawText(
            math.floor(distance) .. " studs",
            Vector2.new(rootScreen.X, boxPosition.Y + height + 7),
            Color3.fromRGB(170, 172, 180),
            11,
            true
        )
        table.insert(drawings, distanceLabel)
    end
end

-- BALL ESP
local function renderBallESP()
    for _, entry in ipairs(getBalls()) do
        local position = toViewport(entry.part.Position)

        if position then
            local circle = drawCircle(position, 7, Color3.fromRGB(65, 135, 255), 2)
            table.insert(drawings, circle)

            local distance = (entry.part.Position - Camera.CFrame.Position).Magnitude
            local labelText = entry.name

            if config.LabelStyle == "Name + Distance" then
                labelText = entry.name .. "  " .. math.floor(distance)
            elseif config.LabelStyle == "Distance Only" then
                labelText = math.floor(distance) .. " studs"
            end

            local label = drawText(
                labelText,
                position + Vector2.new(0, 12),
                Color3.fromRGB(95, 158, 255),
                12,
                true
            )
            table.insert(drawings, label)
        end
    end
end

-- AIMBOT
local function aimAt(worldPosition, dt)
    local delta = worldPosition - Camera.CFrame.Position

    if delta.Magnitude < 0.01 then
        return
    end

    local targetCFrame = CFrame.lookAt(Camera.CFrame.Position, worldPosition)

    if config.AimMethod == "Instant" then
        Camera.CFrame = targetCFrame
    else
        local alpha = 1 - math.exp(-(config.AimbotSpeed / 100) * 14 * dt)
        alpha = math.clamp(alpha, 0.01, 1)
        Camera.CFrame = Camera.CFrame:Lerp(targetCFrame, alpha)
    end
end

local function runAimbot(dt)
    if not config.Aimbot then
        return
    end

    local target = pickTargetBall(config.FOVGate)

    if not target then
        return
    end

    local lookAt = target.Position

    if config.Predict then
        local velocity = target.AssemblyLinearVelocity or target.AssemblyVelocity
        lookAt = lookAt + velocity * 0.08
    end

    aimAt(lookAt, dt)
end

-- MOVEMENT
local function isOnGround(humanoid)
    return humanoid:GetState() ~= Enum.HumanoidStateType.Jumping
        and humanoid:GetState() ~= Enum.HumanoidStateType.Freefall
end

local function applyMovement()
    local gravityValue = Workspace.Gravity

    if config.GravityMode == "Low" then
        gravityValue = 80
    elseif config.GravityMode == "Moon" then
        gravityValue = 30
    end

    local speedPlayers
    local jumpPlayers

    if config.SpeedTarget == "All" then
        speedPlayers = Players:GetPlayers()
    else
        speedPlayers = { LocalPlayer }
    end

    if config.JumpTarget == "All" then
        jumpPlayers = Players:GetPlayers()
    else
        jumpPlayers = { LocalPlayer }
    end

    for _, player in ipairs(speedPlayers) do
        local humanoid = getHumanoid(getCharacter(player))

        if humanoid and config.SpeedChanger then
            local airborne = not isOnGround(humanoid)
            local apply = false

            if config.SpeedMode == "Both" then
                apply = true
            elseif config.SpeedMode == "Air" then
                apply = airborne
            else
                apply = not airborne
            end

            if apply then
                humanoid.WalkSpeed = config.WalkSpeed
            end
        end
    end

    for _, player in ipairs(jumpPlayers) do
        local humanoid = getHumanoid(getCharacter(player))

        if humanoid then
            humanoid.Gravity = gravityValue

            if config.JumpChanger then
                humanoid.UseJumpPower = true
                humanoid.JumpPower = config.JumpPower
            end
        end
    end
end

-- MAIN LOOP
local lastFrameTime = os.clock()

RunService.RenderStepped:Connect(function()
    local now = os.clock()
    local dt = math.clamp(now - lastFrameTime, 0, 0.1)
    lastFrameTime = now

    clearDrawings()

    if not config.Master then
        return
    end

    if config.PlayerESP then
        for _, player in ipairs(Players:GetPlayers()) do
            renderPlayerESP(player)
        end
    end

    if config.BallESP then
        renderBallESP()
    end

    if config.FOVCircle then
        local viewport = Camera.ViewportSize

        local circle = drawCircle(
            Vector2.new(viewport.X / 2, viewport.Y / 2),
            config.FOVSize,
            Color3.fromRGB(65, 135, 255),
            1
        )
        table.insert(drawings, circle)
    end

    runAimbot(dt)
    applyMovement()
end)

refreshBalls()

print(GUI_NAME .. " loaded")
