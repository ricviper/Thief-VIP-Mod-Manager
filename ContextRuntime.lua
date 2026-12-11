-- VMM context integration: native operations only, one apply per transition.
do
    local busy = false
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
    local function promote(name)
        local plan, n = plan_for(name)
        local rows = model(true)
        local vip = {}
        for _, id in ipairs(plan.vip) do
            local row = rows[id]
            if not row or not row.enabled then error("VIP not mounted " .. id) end
            if not row.raw:match("^kpf:/mods/[A-Za-z0-9_.%-]+$") then error("unsafe VIP path " .. row.raw) end
            vip[#vip+1] = row.raw
        end
        vip[#vip+1] = "./res"
        vip[#vip+1] = "kpf:/ubermod"
        local chain = table.concat(vip, "+")
        if #chain > 255 then error("uber_mod_path exceeds 255 bytes") end
        kex.execute("set uber_mod_path " .. chain)
        log("VIP " .. n .. " " .. chain)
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
        local steps = 0
        for i, id in ipairs(plan.active) do
            local current, seq = model(false)
            local row = current[id]
            if not row or not row.enabled then error("staged state invalid " .. id) end
            local desired = 1
            if i > 1 then desired = current[plan.active[i-1]].pos + 1 end
            while row.pos > desired do
                if steps >= 1953 then error("sort limit") end
                local prior = seq[row.pos-1]
                if not vmm_set[prior] then error("refuse to move across unmanaged mod " .. prior) end
                local old = row.pos
                shock2.mods_sort_up(row.raw)
                current, seq = model(false)
                row = current[id]
                if not row or row.pos >= old then error("sort did not advance " .. id) end
                changed = true
                steps = steps + 1
            end
        end
        local staged = model(false)
        local last = 0
        for _, id in ipairs(plan.active) do
            if not staged[id] or not staged[id].enabled or staged[id].pos <= last then error("order verification failed " .. id) end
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
        promote(name)
    end
    if thief and not thief._vmm_context06 then
        local original = thief.select_campaign
        thief.select_campaign = function(name)
            local result = original(name)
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
end