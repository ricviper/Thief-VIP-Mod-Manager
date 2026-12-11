-- THIEF VIP PRIORITY MANAGER runtime v0.2 experimental
-- Profile table is prepended by the external manager.
if thief and not thief._vip_pm_v02 then
    thief._vip_pm_v02 = true
    local pending = nil
    local boot_done = false
    local function log(s) print("[VIP PM 0.2] " .. tostring(s)) end
    local function apply(name)
        local key = string.lower(tostring(name or ""))
        if key == "" then return false end
        local plan = vip_pm_plans[key] or vip_pm_fallback
        if not plan then log("NO PLAN " .. key); return false end
        log("CAMPAIGN=" .. key .. " NORMAL=" .. plan.normal .. " VIP=" .. plan.vip)
        if plan.normal == "" then kex.execute("unset mod_path")
        else kex.execute("set mod_path " .. plan.normal) end
        if plan.vip == "" then kex.execute("unset uber_mod_path")
        else kex.execute("set uber_mod_path " .. plan.vip) end
        return true
    end
    local function safe_apply(name)
        local ok, result = pcall(apply, name)
        if not ok then log("ERROR " .. tostring(result)); return false end
        return result
    end
    -- Read-only discovery of the native model; no unverified native mutations.
    local function probe_native(doc)
        if not doc then log("NATIVE PROBE: no document"); return end
        local host, parent
        local ok, err = pcall(function()
            log("NATIVE API enable=" .. type(shock2.mods_enable) ..
                " disable=" .. type(shock2.mods_disable) ..
                " apply=" .. type(shock2.mods_apply) ..
                " sort_up=" .. type(shock2.mods_sort_up))
            parent = doc:QuerySelector("body") or doc
            host = parent:AppendChild(doc:CreateElement("div"))
            host:SetAttribute("style", "position:absolute;left:-10000px;width:1px;height:1px;")
            host.inner_rml = '<div data-model="shock2_mods"><span data-for="installed_mods" data-attr-modname="it.name" data-class-vip_enabled="it.enabled"></span></div>'
            rmlui.contexts.main:Update()
            local rows = host:GetElementsByTagName("span") or {}
            log("NATIVE MODEL rows=" .. tostring(#rows))
            for _, row in ipairs(rows) do
                log("NATIVE MOD " .. tostring(row.attributes.modname) .. " enabled=" .. tostring(row:IsClassSet("vip_enabled")))
            end
        end)
        if host and parent then pcall(function() parent:RemoveChild(host) end) end
        if not ok then log("NATIVE PROBE ERROR " .. tostring(err)) end
    end
    local function selected(doc)
        if not doc then return nil end
        local host, parent
        local result
        local ok, err = pcall(function()
            parent = doc:QuerySelector("body") or doc
            host = parent:AppendChild(doc:CreateElement("div"))
            host:SetAttribute("style", "position:absolute;left:-10000px;width:1px;height:1px;")
            host.inner_rml = '<div data-model="campaigns"><span data-for="available_campaigns" data-attr-fmname="it.name" data-class-vip_selected="it.name == selected_campaign.name"></span></div>'
            rmlui.contexts.main:Update()
            for _, row in ipairs(host:GetElementsByTagName("span") or {}) do
                if row:IsClassSet("vip_selected") then result = row.attributes.fmname; break end
            end
        end)
        if host and parent then pcall(function() parent:RemoveChild(host) end) end
        if not ok then log("PROBE ERROR " .. tostring(err)) end
        return result
    end
    -- Do not trust the highlighted menu entry on startup: it can be the base
    -- campaign even when NewDark's fm variable identifies a mounted Workshop FM.
    -- Use the known configuration-variable/RML bridge without relying on MCM.
    local function boot_name(doc)
        if not doc then return nil end
        local keys = {}
        for key, _ in pairs(vip_pm_plans) do
            if string.match(key, "^[%w_./:%-]+$") then table.insert(keys, key) end
        end
        table.sort(keys)
        local host, parent
        local answer
        local ok, err = pcall(function()
            kex.execute("unset _vip_pm_bob_had")
            kex.execute("unset _vip_pm_bob_value")
            kex.execute("ifdef bob_factor set _vip_pm_bob_had 1")
            kex.execute("ifdef bob_factor eval bob_factor set _vip_pm_bob_value %s")
            kex.execute("set bob_factor 0")
            kex.execute("ifdef fm set bob_factor -1")
            kex.execute("ifdef fm eval fm set _vip_pm_fm_%s 1")
            for i, key in ipairs(keys) do
                local stem = string.gsub(key, "%.[kK][pP][fF]$", "")
                stem = string.gsub(stem, "%.[zZ][iI][pP]$", "")
                kex.execute("ifdef _vip_pm_fm_" .. key .. " set bob_factor " .. tostring(i))
                if stem ~= key then kex.execute("ifdef _vip_pm_fm_" .. stem .. " set bob_factor " .. tostring(i)) end
            end
            parent = doc:QuerySelector("body") or doc
            host = parent:AppendChild(doc:CreateElement("div"))
            host:SetAttribute("style", "position:absolute;left:-10000px;width:1px;height:1px;")
            host.inner_rml = '<div data-model="thief_options"><span data-attr-v="bob_factor"></span></div>'
            rmlui.contexts.main:Update()
            local rows = host:GetElementsByTagName("span") or {}
            local value = rows[1] and tonumber(rows[1].attributes.v)
            if value then
                local n = math.floor(value + 0.5)
                if n == 0 then answer = vip_pm_base_name
                elseif n > 0 then answer = keys[n] end
            end
        end)
        pcall(function() kex.execute("ifdef fm eval fm unset _vip_pm_fm_%s") end)
        pcall(function()
            kex.execute("unset bob_factor")
            kex.execute("ifdef _vip_pm_bob_had eval _vip_pm_bob_value set bob_factor %s")
            kex.execute("unset _vip_pm_bob_had")
            kex.execute("unset _vip_pm_bob_value")
        end)
        if host and parent then pcall(function() parent:RemoveChild(host) end) end
        if not ok then log("BOOT PROBE ERROR " .. tostring(err)) end
        return answer
    end
    local old_select = thief.select_campaign
    local old_load = thief.load_campaign
    local old_cancel = thief.cancel_extract
    log("HOOK TYPES select=" .. type(old_select) .. " load=" .. type(old_load))
    -- Native functions may be callable userdata rather than Lua functions.
    if old_select ~= nil then
        thief.select_campaign = function(name)
            local result = old_select(name)
            pending = name
            log("SELECT " .. tostring(name))
            return result
        end
    end
    if old_load ~= nil then
        thief.load_campaign = function(...)
            local name = pending
            pcall(function() local top = kex.get_document_from_top(0); if top then probe_native(top.document) end end)
            if not name then
                pcall(function()
                    local top = kex.get_document_from_top(0)
                    if top then name = selected(top.document) end
                end)
            end
            if name then safe_apply(name) else log("LOAD: campaign unresolved; paths unchanged") end
            pending = nil
            local result = old_load(...)
            if name then
                log("AFTER LOAD " .. tostring(name))
                safe_apply(name)
            end
            return result
        end
    end
    if old_cancel ~= nil then
        thief.cancel_extract = function(...)
            pending = nil
            return old_cancel(...)
        end
    end
    if main and main.on_show ~= nil then
        local old_show = main.on_show
        main.on_show = function(doc)
            local result = old_show(doc)
            if not boot_done then
                boot_done = true
                probe_native(doc)
                local name = boot_name(doc)
                if name then safe_apply(name) else log("BOOT: active campaign unresolved; paths unchanged") end
            end
            return result
        end
    end
    log("runtime installed")
end
