-- Only ordinary, observed attacks on this Steam demo build are supported.
-- Missing or mismatched build data automatically selects discovery mode.
return {
    app = "4379410",
    build = "26911277",
    adapter = "record",
    nativeHud = true,   -- false keeps the log and optional browser HUD only
    extraClasses = {},  -- optional exact short UClass names from a .jmap
    extraFields = {},   -- optional: { ["ClassName"]={"NextAction.Damage"} }
    confirmed = true
}
