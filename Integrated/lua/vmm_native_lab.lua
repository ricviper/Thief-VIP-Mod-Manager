vmm_native_lab={}
local t=vmm_native_lab
local n=vmm_core
local key=n.key
local function log(s) print("[VMM TURBO UI 008D] "..tostring(s)) end
local function label(doc,id,s)
    local e=doc:QuerySelector("#"..id)
    if e then e.inner_rml=(tostring(s):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;")) end
end
local function selected_row(doc)
    local raw=shock2.mods_get_selected()
    if not raw or raw=="" then return nil end
    for _,e in ipairs(doc:GetElementsByTagName("mods_item") or {}) do
        local id=e.attributes.modname
        if id and key(id)==key(raw) and not e:IsClassSet("vmm_group_hidden") and not e:IsClassSet("vmm_ws_hidden") then
            return {raw=raw,id=key(raw),enabled=e:IsClassSet("vmm_enabled"),registered=e:IsClassSet("vmm_registered")}
        end
    end
end
local function render(doc)
    local c=n.campaigns[n.index]
    if not c or not n.active then return end
    label(doc,"vmm_native_campaign",c.title)
    local d=n.drafts[c.id] or {}
    local all=n.inventory(doc)
    local aliases=vmm_workshop_aliases or {}
    local by_local={}
    for source,a in pairs(aliases) do
        if all[a.id] then by_local[a.id]=a end
    end
    for _,e in ipairs(doc:GetElementsByTagName("mods_item") or {}) do
        local id=e.attributes.modname
        if id then
            local rid=key(id); local row=all[rid]; local vip=row and row.enabled and d[rid]==true
            local badge=e:QuerySelector("vmm_vip_badge")
            if badge then badge.inner_rml=vip and "VIP " or "" end
            local group=row and (row.enabled and (vip and "vip" or "enabled") or (row.registered and "gray" or "off")) or "off"
            local alias=aliases[rid]
            local hide=alias and all[alias.id] and all[rid] and not all[rid].enabled
            if e.SetClass then
                e:SetClass("vmm_vip",vip==true)
                e:SetClass("vmm_ws_hidden",hide==true)
                e:SetClass("vmm_group_hidden",e.attributes.vmmgroup~=group)
            end
        end
    end
    -- Bind each label to its own native ID; never search for a nested span
    -- through a row element (the Lua binding can return other rows).
    for _,e in ipairs(doc:GetElementsByTagName("vmm_mod_name") or {}) do
        local rid=key(e.attributes.modname or "")
        local row=all[rid]
        local a=by_local[rid]
        if row then
            local title=a and ("[Workshop] "..a.title) or row.title
            e.inner_rml=(title:gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;"))

        end
    end
    local row=selected_row(doc)
    local button=doc:QuerySelector("#vmm_state_button")
    local vip=row and d[row.id]==true
    if button then
        label(doc,"vmm_state_label",vip and "REMOVE VIP" or (row and row.enabled and "VIP" or "$mods:enable"))
        if button.SetClass then button:SetClass("vmm_vip",vip==true) end
    end
    local used,limit=n.storage_usage()
    if used and used>=limit*0.8 then
        label(doc,"vmm_native_note","Mod list storage: "..used.."/"..limit.." bytes | Low space")
    else
        label(doc,"vmm_native_note","VMM | Current campaign | Dynamic profiles")
    end
end
local function focus_visible(doc,id)
    if not id or id=="" then return end
    for _,e in ipairs(doc:GetElementsByTagName("mods_item") or {}) do
        if key(e.attributes.modname or "")==key(id) and not e:IsClassSet("vmm_group_hidden") and not e:IsClassSet("vmm_ws_hidden") then
            if e.Focus then pcall(function() e:Focus() end) end
            return
        end
    end
end
local function focused_mod()
    local ok,id=pcall(function()
        local e=rmlui.contexts.main.focus_element
        return e and e.attributes and e.attributes.modname
    end)
    return ok and id or nil
end
local function refresh(doc,restore)
    shock2.mods_refresh_buttons()
    rmlui.contexts.main:Update()
    render(doc)
    if restore then focus_visible(doc,restore) end
end

function t.show(doc)
    local ok,err=pcall(function()
        n.initialize(doc)
        log("CAPABILITIES io="..type(io).." os="..type(os).." os.execute="..type(os and os.execute).." package="..type(package))
        local all,order=n.inventory(doc)
        for _,id in ipairs(order) do
            local row=all[id]
            if row.workshop then log("WORKSHOP ROW id="..id.." raw="..row.raw.." registered="..tostring(row.registered).." enabled="..tostring(row.enabled).." title="..row.title) end
        end
        render(doc)
        mods.on_show(doc)
        focus_visible(doc,shock2.mods_get_selected())
        render(doc)
    end)
    log("OPEN "..tostring(ok).." active="..tostring(n.active).." "..tostring(err))
    if not ok then label(doc,"vmm_native_note","Inventory error | See log");return end
    if n.pending_ready and n.pending_campaign==n.active then
        local restored=n.restore_pending(doc,"mods-fallback")
        if not restored then label(doc,"vmm_native_note","Profile not restored | Configure and apply") end
    end
end
function t.focus(doc,ev)
    mods.on_focus(ev)
    render(doc)
end
local function edit(doc,id,action)
    if not id or id=="" then return end
    local restore=focused_mod()
    local ok,err=n.edit(doc,id,action)
    refresh(doc,restore)
    if not ok then label(doc,"vmm_native_note","Operacao nao aplicada | Ver log") end
end
function t.state(doc) edit(doc,shock2.mods_get_selected(),"context") end
function t.check(doc,element)
    local raw=element and element.attributes.modname
    if raw and raw~="" then shock2.mods_select(raw);edit(doc,raw,"toggle") end
end
function t.native(doc,action) edit(doc,shock2.mods_get_selected(),action) end
function t.apply(doc)
    local ok,reloaded,err=n.commit(doc)
    if reloaded then return end
    refresh(doc)
    if not ok and tostring(err):find("Shared profile storage full",1,true) then
        label(doc,"vmm_native_note","Mod lists full | Disable unused mods and apply again")
    else
        label(doc,"vmm_native_note",ok and (n.last_disk and "Applied | Profile saved" or "Applied | This session only") or "Apply failed | See log")
    end
end