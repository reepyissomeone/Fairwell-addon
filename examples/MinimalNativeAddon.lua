-- Minimal native MSDoors addon example.
-- Install this file in msdoors/addons/MinimalNativeAddon.lua.

local state = {
    Enabled = false,
    Mode = "Balanced",
    Intensity = 50,
    Label = "Example",
}

local function log(message)
    print("[MinimalNativeAddon] " .. tostring(message))
end

return {
    Name = "MinimalNativeAddon",
    Title = "Minimal Native Addon",
    Description = "A small example using the native MSDoors return-table format.",
    Author = "Fairwell",
    Version = "1.0.0",
    Elements = {
        {
            Type = "Label",
            Arguments = {
                Text = "This example demonstrates controls supported by the current addon loader.",
            },
        },
        {
            Type = "Toggle",
            Name = "enabled",
            Arguments = {
                Text = "Enable example",
                Default = false,
                Callback = function(value)
                    state.Enabled = value == true
                    log("Enabled = " .. tostring(state.Enabled))
                end,
            },
        },
        {
            Type = "Dropdown",
            Name = "mode",
            Arguments = {
                Text = "Mode",
                Values = { "Balanced", "Fast", "Careful" },
                Default = "Balanced",
                Callback = function(value)
                    state.Mode = value
                    log("Mode = " .. tostring(value))
                end,
            },
        },
        {
            Type = "Slider",
            Name = "intensity",
            Arguments = {
                Text = "Intensity",
                Min = 0,
                Max = 100,
                Default = 50,
                Rounding = 0,
                Callback = function(value)
                    state.Intensity = value
                    log("Intensity = " .. tostring(value))
                end,
            },
        },
        {
            Type = "Input",
            Name = "label",
            Arguments = {
                Text = "Label",
                Default = "Example",
                Placeholder = "Enter a label",
                Callback = function(value)
                    state.Label = tostring(value or "")
                    log("Label = " .. state.Label)
                end,
            },
        },
        {
            Type = "Button",
            Arguments = {
                Text = "Print current settings",
                Callback = function()
                    log("Enabled: " .. tostring(state.Enabled))
                    log("Mode: " .. tostring(state.Mode))
                    log("Intensity: " .. tostring(state.Intensity))
                    log("Label: " .. tostring(state.Label))
                end,
            },
        },
    },
}
