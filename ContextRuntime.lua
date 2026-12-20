-- VMM context integration: native operations only, one apply per transition.
do
    local busy = false
    local sortable = {}
    for _, id in ipairs(vmm_managed) do sortable[id] = true end
    for _, id in ipairs(vmm_fixed or {}) do sortable[id] = true end
    local function log(s) print("[VMM CONTEXT 07] " .. tostring(s)) end
    local function key(p) return p:gsub("^%*", ""):lower() end
    local function model(init)
        local top = kex.get_document_from_top(0)
        if not top or not top.document then error("no document") end
        local doc = top.document
        local parent = doc:QuerySelector("body") or doc
        local host
        local rows, seq = {}, {}
        local ok, err = pcall(function()
            if init then shock2.mods_enable("") end
            host = parent:AppendChild(doc:CreateElement("div"))
            host:SetAttribute("style", "position:absolute;left:-10000px;width:1px;height:1px;")
            host.inner_rml = '<div data-model="shock2_mods"><span data-for="installed_mods" data-attr-modname="it.name" data-class-vmm_enabled="it.enabled"></span></div>'
            rmlui.contexts.main:Update()
            for _, row in ipairs(host:GetElementsByTagName("span") or {}) do
                local p = row.attributes.modname
                if type(p) == "string" and p ~= "" then
                    local id = key(p)
                    if rows[id] then error("duplicate " .. id) end
                    seq[#seq+1] = id
                    rows[id] = {raw=p, enabled=row:IsClassSet("vmm_enabled"), pos=#seq}
                end
            end
        end)
        if host then pcall(function() parent:RemoveChild(host) end) end
        if not ok then error(err) end
        return rows, seq
    end
    local function plan_for(name)
        local n = tostring(name):lower()
        return vmm_plans[n] or vmm_default, n
    end
    -- The native menu excludes hidden official KPFs. Never mistake their
    -- absence from installed_mods for an unloaded or disabled archive.
    local function visible_order(plan, rows)
        local order, hidden = {}, {}
        for _, id in ipairs(plan.active) do
            if rows[id] then
                order[#order+1] = id
            elseif vmm_set[id] then
                error("registered mod missing " .. id)
            else
                hidden[#hidden+1] = id
            end
        end
        return order, hidden
    end
    -- Read-only probe: the native list hides official entries. Determine
    -- whether KEX exposes the actual full chain before attempting any
    -- experimental reordering. Do not modify the game or the native model.
    local function probe_full_order(name, plan)
        local ok, value = pcall(function()
            if type(kex.cvar_get) ~= "function" then return nil end
            return kex.cvar_get("mod_path")
        end)
        if not ok or type(value) ~= "string" or value == "" then
            log("FULL ORDER PROBE unavailable (mod_path getter: " .. (ok and type(value) or "error") .. ")")
            return
        end
        local active, seen = {}, {}
        for raw in value:gmatch("[^+]+") do
            local id = key(raw)
            if seen[id] then log("FULL ORDER PROBE duplicate entry"); return end
            seen[id] = true
            if raw:sub(1,1) ~= "*" then active[#active+1] = id end
        end
        local wanted, actual = {}, {}
        for _, id in ipairs(plan.active) do wanted[id] = true end
        for _, id in ipairs(active) do if wanted[id] then actual[#actual+1] = id end end
        if #actual ~= #plan.active then
            log("FULL ORDER PROBE incomplete " .. name)
            return
        end
        local expected = table.concat(plan.active, "+")
        local observed = table.concat(actual, "+")
        log("FULL ORDER PROBE " .. name .. " " .. observed)
        if expected == observed then
            log("FULL ORDER PROBE match " .. name)
        else
            log("FULL ORDER PROBE mismatch expected " .. expected)
        end
    end
    local function promote(name, verify_order)
        local plan, n = plan_for(name)
        local rows = model(true)
        if verify_order then
            local last = 0
            local order, hidden = visible_order(plan, rows)
            local verified = true
            for _, id in ipairs(order) do
                local row = rows[id]
                if not row or not row.enabled then error("native state not preserved " .. id) end
                if row.pos <= last then
                    verified = false
                    log("ORDER UNVERIFIED native order " .. id)
                end
                last = row.pos
            end
            if verified then log("ORDER VISIBLE " .. n .. " " .. table.concat(order, "+")) end
            if #hidden > 0 then
                log("ORDER UNVERIFIED hidden officials " .. table.concat(hidden, "+"))
            end
        end
        local vip = {}
        for _, id in ipairs(plan.vip) do
            local row = rows[id]
            if not row or not row.enabled then error("VIP not mounted " .. id) end
            if not row.raw:match("^kpf:/mods/[A-Za-z0-9_.%-]+$") and not row.raw:match("^workshop:%d+$") then error("unsafe VIP path " .. row.raw) end
            vip[#vip+1] = row.raw
        end
        vip[#vip+1] = "./res"
        vip[#vip+1] = "kpf:/ubermod"
        local chain = table.concat(vip, "+")
        if #chain > 255 then error("uber_mod_path exceeds 255 bytes") end
        kex.execute("set uber_mod_path " .. chain)
        log("VIP " .. n .. " " .. chain)
        if verify_order then pcall(probe_full_order, n, plan) end
    end
    local function sync(name)
        local plan, n = plan_for(name)
        local rows = model(true)
        local wanted, changed = {}, false
        for _, id in ipairs(plan.active) do wanted[id] = true end
        for _, id in ipairs(vmm_managed) do
            if not rows[id] then error("registered mod missing " .. id) end
        end
        log("campaign=" .. n .. " profile=" .. (vmm_plans[n] and "individual" or "default"))
        for _, id in ipairs(vmm_managed) do
            local row = rows[id]
            local want = wanted[id] == true
            if row.enabled ~= want then
                if want then shock2.mods_enable(row.raw) else shock2.mods_disable(row.raw) end
                changed = true
                log("state " .. row.raw .. " -> " .. tostring(want))
            end
        end
        local order, hidden = visible_order(plan, model(false))
        -- Native sort advances one registered slot at a time, including
        -- hidden officials that are absent from the visible list.
        local hidden_budget = #hidden
        for _, id in ipairs(vmm_fixed or {}) do
            if rows[id] and not rows[id].enabled then
                log("WARN official not enabled in native model " .. id)
            end
        end
        local steps = 0
        for i, id in ipairs(order) do
            local current, seq = model(false)
            local row = current[id]
            if not row or not row.enabled then error("staged state invalid " .. id) end
            local desired = row.pos
            local previous = 0
            if i > 1 then previous = current[order[i-1]].pos end
            for pos = previous + 1, row.pos - 1 do
                if wanted[seq[pos]] then desired = pos; break end
            end
            local stalled = 0
            while row.pos > desired do
                if steps >= 1953 then error("sort limit") end
                local prior = seq[row.pos-1]
                if not sortable[prior] then log("ORDER UNVERIFIED protected or unmanaged mod " .. prior);break end
                local old = row.pos
                shock2.mods_sort_up(row.raw)
                current, seq = model(false)
                row = current[id]
                if not row or row.pos > old then error("sort moved backwards " .. id) end
                if row.pos == old then
                    stalled = stalled + 1
                    log("SORT HIDDEN STEP " .. id .. " " .. stalled .. "/" .. hidden_budget)
                    if stalled > hidden_budget then
                        log("ORDER UNVERIFIED native sort blocked " .. id)
                        changed = true
                        break
                    end
                else
                    stalled = 0
                end
                changed = true
                steps = steps + 1
            end
        end
        local staged = model(false)
        local last = 0
        for _, id in ipairs(order) do
            if not staged[id] or not staged[id].enabled then error("staged state invalid " .. id) end
            if staged[id].pos <= last then log("ORDER UNVERIFIED staged order " .. id) end
            last = staged[id].pos
        end
        for _, id in ipairs(vmm_managed) do
            if staged[id].enabled ~= (wanted[id] == true) then error("state verification failed " .. id) end
        end
        if changed then
            log("apply; sort steps=" .. steps)
            shock2.mods_apply()
            log("native apply returned")
        else log("already correct") end
        promote(name, true)
    end
    -- The native campaigns model exposes selected_campaign.name. Read it
    -- before user interaction, without selecting or loading a campaign.
    local function startup_name(doc)
        local parent = doc:QuerySelector("body") or doc
        local host
        local ok, value = pcall(function()
            host = parent:AppendChild(doc:CreateElement("div"))
            host:SetAttribute("style", "position:absolute;left:-10000px;width:1px;height:1px;")
            host.inner_rml = '<div data-model="campaigns"><span data-attr-fmname="selected_campaign.name"></span></div>'
            rmlui.contexts.main:Update()
            local rows = host:GetElementsByTagName("span") or {}
            local row = rows[1]
            local name = row and row.attributes.fmname
            if type(name) == "string" and name ~= "" then return name end
            return nil
        end)
        if host then pcall(function() parent:RemoveChild(host) end) end
        if not ok then error(value) end
        return value
    end
    local function startup(doc)
        if busy or thief._vmm_startup07_done then return end
        if not doc or not doc:QuerySelector("main_campaign") then return end
        -- Mark before any native operations; mods_apply may reload documents.
        thief._vmm_startup07_done = true
        busy = true
        local ok, err = pcall(function()
            local name = startup_name(doc)
            if not name then
                thief.build_campaign_list()
                name = startup_name(doc)
            end
            if not name then error("active campaign unavailable") end
            local n = name:lower()
            if not vmm_known_campaigns[n] then error("unrecognized startup campaign " .. n) end
            log("startup campaign=" .. n)
            sync(name)
            log("startup complete " .. n)
        end)
        busy = false
        if not ok then
            pcall(function() kex.execute("set uber_mod_path ./res+kpf:/ubermod") end)
            log("STARTUP ERROR " .. tostring(err))
        end
    end
    if thief and not thief._vmm_context06 then
        local original = thief.select_campaign
        thief.select_campaign = function(name)
            local result = original(name)
            thief._vmm_startup07_done = true
            if not busy then
                busy = true
                local ok, err = pcall(sync, name)
                busy = false
                if not ok then pcall(function() kex.execute("set uber_mod_path ./res+kpf:/ubermod") end); log("ERROR " .. tostring(err)) end
            end
            return result
        end
        thief._vmm_context_promote = function(name)
            local ok, err = pcall(promote, name)
            if not ok then log("VIP ERROR " .. tostring(err)) end
        end
        thief._vmm_context06 = true
        log("installed")
    end
    -- main.lua is loaded before modscript.lua by the native main menu.
    -- Wrap its on_show only once per main table; leave extras untouched.
    if thief and main and type(main.on_show) == "function" and not main._vmm_startup07_hook then
        local original_show = main.on_show
        main.on_show = function(doc)
            local result = original_show(doc)
            startup(doc)
            return result
        end
        main._vmm_startup07_hook = true
    end
end