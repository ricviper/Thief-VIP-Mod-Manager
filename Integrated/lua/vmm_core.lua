-- Shared VMM engine. The two menus are adapters, not separate managers.
if vmm_core and vmm_core.version=="007C" then
    vmm_core.attach_main()
    return
end
vmm_core={version="007C",campaigns={},index=1,drafts={},covers={},profiles={}}
local n=vmm_core
local function log(s) print("[VMM CORE LAB 007C] "..tostring(s)) end
local function key(s) return tostring(s):gsub("^%*",""):lower() end
local function sound() pcall(function() thief.meta_snd_play("select") end) end
n.key=key
n.sound=sound
local function valid_cover(s) return type(s)=="string" and s~="" and s~="nil" end
local function current(doc)
    local host,parent
    local ok,err=pcall(function()
        parent=doc:QuerySelector("body") or doc
        host=parent:AppendChild(doc:CreateElement("div"))
        host:SetAttribute("style","position:absolute;left:-10000px;width:1px;height:1px;")
        thief.build_campaign_list()
        host.inner_rml='<div data-model="campaigns"><span data-for="available_campaigns" data-attr-id="it.name" data-attr-title="it.displayName" data-class-current="it.name == selected_campaign.name"></span><i data-attr-cover="selected_campaign.image_url"></i></div>'
        rmlui.contexts.main:Update()
        n.campaigns={}
        n.active=nil
        for _,e in ipairs(host:GetElementsByTagName("span") or {}) do
            local id=e.attributes.id
            if id and id~="" then
                local cover=nil
                if valid_cover(cover) then n.covers[id]=cover end
                n.campaigns[#n.campaigns+1]={id=id,title=e.attributes.title or id}
                if e:IsClassSet("current") then n.active=id end
                log("CAMPAIGN "..id.." cover="..tostring(cover))
            end
        end
        local i=(host:GetElementsByTagName("i") or {})[1]
        if i and n.active and valid_cover(i.attributes.cover) then n.covers[n.active]=i.attributes.cover end
        n.index=1
        for j,c in ipairs(n.campaigns) do if c.id==n.active then n.index=j end end
        n.selected=n.active
    end)
    if host then pcall(function() parent:RemoveChild(host) end) end
    if not ok then error(err) end
end

n.current=current
local base_chain = "./res+kpf:/ubermod"
n.applied_chain = n.applied_chain or base_chain
n.applied_campaign = n.applied_campaign or nil
-- Inventory reader migrated from Classic 003C: installed and available
-- rows, native raw ID, display name, enabled flag and Workshop identity.
local function inventory(doc)
    local host,parent
    local items,order={},{}
    local ok,err=pcall(function()
        parent=doc:QuerySelector("body") or doc
        host=parent:AppendChild(doc:CreateElement("div"))
        host:SetAttribute("style","position:absolute;left:-10000px;width:1px;height:1px;")
        host.inner_rml='<div data-model="shock2_mods"><b data-for="installed_mods" data-attr-idname="it.name" data-attr-display="it.displayName" data-class-enabled="it.enabled"></b><i data-for="available_mods" data-attr-idname="it.name" data-attr-display="it.displayName"></i></div>'
        rmlui.contexts.main:Update()
        for _,tag in ipairs({"b","i"}) do
            for _,e in ipairs(host:GetElementsByTagName(tag) or {}) do
                local raw=e.attributes.idname
                local id=type(raw)=="string" and key(raw) or nil
                if id and id~="" and not items[id] then
                    local title=e.attributes.display
                    items[id]={id=id,raw=raw,title=(title and title~="" and title or id),registered=(tag=="b"),enabled=(tag=="b" and e:IsClassSet("enabled")),workshop=(id:sub(1,9)=="workshop:" or id:find("vmm_ws_",1,true)~=nil)}
                    order[#order+1]=id
                end
            end
        end
    end)
    if host then pcall(function() parent:RemoveChild(host) end) end
    if not ok then error(err) end
    return items,order
end
n.inventory=inventory
local function registered(doc)
    local all,order=inventory(doc)
    local rows,seq,avail={},{},{}
    for _,id in ipairs(order) do
        local r=all[id]
        if r.registered then rows[id]=r;seq[#seq+1]=id
        else avail[id]=r.raw end
    end
    return rows,seq,avail
end
local function vip_plan(doc,d)
    local rows,seq=registered(doc)
    local paths={}
    for id,wanted in pairs(d) do
        if wanted then
            local r=rows[id]
            if not r or not r.enabled then error("VIP must be registered and enabled: "..id) end
            -- First live Turbo test: local KPFs only. Native Workshop mounting
            -- and alias deduplication still need separate validation.
            if not r.raw:match("^kpf:/mods/[A-Za-z0-9_.%-]+$") and not r.raw:match("^workshop:%d+$") then error("Unsupported VIP path: "..id) end
        end
    end
    for _,id in ipairs(seq) do
        if d[id] then paths[#paths+1]=rows[id].raw end
    end
    local count=#paths
    paths[#paths+1]="./res"
    paths[#paths+1]="kpf:/ubermod"
    local chain=table.concat(paths,"+")
    if #chain>255 then error("VIP chain exceeds 255 bytes") end
    return chain,count,rows
end
-- Persistent metadata through the existing archived MCM store.
-- No new DLL, no Lua file I/O, and no replacement of MCM settings.
n.profiles=n.profiles or {}
local store_key="vmm_profiles_v1"
local function valid(s)
    return type(s)=="string" and #s>0 and #s<=512 and not s:find("[%c]")
end
local function escape(s)
    return (s:gsub("[^A-Za-z0-9_.%-]",function(c) return string.format("%%%02X",string.byte(c)) end))
end
local function pack_id(s)
    if not valid(s) then error("Invalid profile identifier") end
    local localmod=s:match("^kpf:/mods/(.+)$")
    local workshop=s:match("^workshop:(%d+)$")
    if localmod then return "m"..escape(localmod) end
    if workshop then return "w"..workshop end
    return "x"..escape(s)
end
local function unpack_id(s)
    if type(s)~="string" or #s<2 then return nil end
    local tag=s:sub(1,1)
    local value=s:sub(2):gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end)
    if tag=="m" then value="kpf:/mods/"..value
    elseif tag=="w" then if not value:match("^%d+$") then return nil end;value="workshop:"..value
    elseif tag~="x" then return nil end
    if not valid(value) or pack_id(value)~=s then return nil end
    return value
end
local function encode_v1(profiles)
    local ids,parts={},{"V1"}
    for id in pairs(profiles) do ids[#ids+1]=id end
    table.sort(ids)
    for _,id in ipairs(ids) do
        local p=profiles[id]
        local mods={}
        for _,mod in ipairs(p.order) do mods[#mods+1]=(p.vip[mod] and "v" or "n")..pack_id(mod) end
        parts[#parts+1]=pack_id(id).."!"..table.concat(mods,",")
    end
    parts[#parts+1]="END"
    return table.concat(parts,"@")
end
local function decode_v1(raw)
    if type(raw)~="string" or #raw>65536 or not raw:match("^V1@") or not raw:match("@END$") then return nil end
    local out={}
    for part in raw:gmatch("[^@]+") do
        if part~="V1" and part~="END" then
            local packed,mods=part:match("^([^!]+)!(.*)$")
            local id=unpack_id(packed)
            if not id or out[id] then return nil end
            local p={order={},vip={}}
            local seen={}
            for token in mods:gmatch("[^,]+") do
                local flag=token:sub(1,1)
                local mod=unpack_id(token:sub(2))
                if not mod or seen[mod] or (flag~="v" and flag~="n") then return nil end
                seen[mod]=true;p.order[#p.order+1]=mod
                if flag=="v" then p.vip[mod]=true end
            end
            out[id]=p
        end
    end
    if encode_v1(out)~=raw then return nil end
    return out
end
-- Compact dictionary format, identical to the desktop codec.
local alphabet="0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
local function pack_ref(index)
    local ref=""
    repeat
        local digit=index%62+1
        ref=alphabet:sub(digit,digit)..ref
        index=math.floor(index/62)
    until index==0
    return ref
end
local function unpack_ref(ref)
    if #ref<1 or #ref>3 or (#ref>1 and ref:sub(1,1)=="0") then return nil end
    local n=0
    for i=1,#ref do
        local digit=alphabet:find(ref:sub(i,i),1,true)
        if not digit then return nil end
        n=n*62+digit-1
    end
    return n
end
local function encode_v2(profiles)
    local ids,dict,seen,map={},{},{},{}
    for id,p in pairs(profiles) do
        ids[#ids+1]=id
        for _,mod in ipairs(p.order) do
            local packed=pack_id(mod)
            if not seen[packed] then dict[#dict+1]=packed;seen[packed]=true end
        end
    end
    if #dict==0 then return nil end
    table.sort(ids)
    table.sort(dict)
    for i,id in ipairs(dict) do map[id]=pack_ref(i-1) end
    local parts={"V2",table.concat(dict,",")}
    for _,id in ipairs(ids) do
        local p=profiles[id]
        local tokens={}
        for _,mod in ipairs(p.order) do
            tokens[#tokens+1]=(p.vip[mod] and "v" or "n")..map[pack_id(mod)]
        end
        parts[#parts+1]=pack_id(id).."!"..table.concat(tokens,",")
    end
    parts[#parts+1]="END"
    return table.concat(parts,"@")
end
local function encode(profiles)
    local v1,v2=encode_v1(profiles),encode_v2(profiles)
    if v2 and #v2<#v1 then return v2 end
    return v1
end
local function decode(raw)
    if type(raw)~="string" or #raw>960 then return nil end
    if raw:sub(1,3)=="V1@" then return decode_v1(raw) end
    if raw:sub(1,3)~="V2@" or raw:sub(-4)~="@END" then return nil end
    local dictionary,body=raw:match("^V2@([^@]+)@(.+)@END$")
    if not dictionary then return nil end
    local dict={}
    for packed in dictionary:gmatch("[^,]+") do
        if not unpack_id(packed) or (#dict>0 and dict[#dict]>=packed) then return nil end
        dict[#dict+1]=packed
    end
    if table.concat(dict,",")~=dictionary then return nil end
    local parts={"V1"}
    for part in body:gmatch("[^@]+") do
        local campaign,mods=part:match("^([^!]+)!(.*)$")
        if not campaign then return nil end
        local tokens={}
        for token in mods:gmatch("[^,]+") do
            local flag=token:sub(1,1)
            local ref=unpack_ref(token:sub(2))
            if (flag~="n" and flag~="v") or ref==nil or not dict[ref+1] then return nil end
            tokens[#tokens+1]=flag..dict[ref+1]
        end
        parts[#parts+1]=campaign.."!"..table.concat(tokens,",")
    end
    parts[#parts+1]="END"
    local out=decode_v1(table.concat(parts,"@"))
    if not out or encode_v2(out)~=raw then return nil end
    return out
end
local function storage()
    if n.storage_checked then return end
    n.storage_checked=true
    local ok,why=pcall(function()
        if not mcm_store or not mcm_store.set or not mcm_store.parse or not kex.cvar_get or not thief.save_config then error("MCM archived storage unavailable") end
        mcm_store.NON_CFG_VARS[store_key]=true
        local raw=kex.cvar_get(mcm_store.CVAR_NAME)
        if type(raw)~="string" or (raw~="" and raw:sub(1,#mcm_store.PREFIX)~=mcm_store.PREFIX) then error("Existing cvar belongs to another owner") end
        if not mcm_store.loaded then mcm_store.load() end
        local saved=mcm_store.overrides[store_key]
        if saved then
            local parsed=decode(saved)
            if not parsed then error("Saved VMM data invalid; preserved") end
            n.profiles=parsed
            local count=0
            for id,p in pairs(parsed) do count=count+1;log("STORAGE PROFILE "..id.." mods="..#p.order) end
            log("STORAGE LOADED profiles="..count.." bytes="..#saved)
        else log("STORAGE EMPTY") end
        n.storage_available=true
        log("STORAGE READY archived MCM metadata")
    end)
    if not ok then log("STORAGE ERROR "..tostring(why)) end
end
-- Predict the exact shared envelope without changing cvars or native paths.
local function check_capacity(profiles)
    local raw=encode(profiles)
    local limit=math.min(960,tonumber(mcm_store.MAX_LEN) or 960)
    if #raw>limit then error("Shared profile storage full: "..#raw.."/"..limit.." bytes") end
    if not decode(raw) then error("Invalid profile encoding") end
    local current=kex.cvar_get(mcm_store.CVAR_NAME)
    local prefix=mcm_store.PREFIX
    if type(current)~="string" or (current~="" and current:sub(1,#prefix)~=prefix) then
        error("Archived cvar ownership changed")
    end
    local serialized
    if type(mcm_store.serialize)=="function" then
        local candidate={}
        for key,value in pairs(mcm_store.overrides or {}) do candidate[key]=value end
        candidate[store_key]=raw
        serialized=mcm_store.serialize(candidate)
    else
        local fields={}
        for item in current:sub(#prefix+1):gmatch("[^;]+") do
            if item:sub(1,#store_key+1)~=store_key.."=" then fields[#fields+1]=item end
        end
        fields[#fields+1]=store_key.."="..raw
        serialized=prefix..table.concat(fields,";")
    end
    if #serialized>limit then error("Shared profile storage full: "..#serialized.."/"..limit.." bytes") end
    return #serialized,limit
end
function n.storage_usage()
    local ok,raw=pcall(function() return kex.cvar_get(mcm_store.CVAR_NAME) end)
    if ok and type(raw)=="string" and raw:sub(1,5)=="MCM1|" then
        return #raw,math.min(960,tonumber(mcm_store.MAX_LEN) or 960)
    end
    return nil
end
local function save_profiles()
    storage()
    if not n.storage_available then n.last_disk=false;return false end
    local ok,why=pcall(function()
        local raw=encode(n.profiles)
        if not decode(raw) then error("Profile encoding failed or store capacity exceeded") end
        local current=kex.cvar_get(mcm_store.CVAR_NAME)
        if type(current)~="string" or (current~="" and current:sub(1,#mcm_store.PREFIX)~=mcm_store.PREFIX) then error("Archived cvar ownership changed") end
        local prev=mcm_store.overrides[store_key]
        local saved,err=mcm_store.set(store_key,raw)
        if not saved then error(err or "Store capacity exceeded") end
        local function undo()
            mcm_store.overrides[store_key]=prev
            mcm_store.flush()
        end
        local readback=mcm_store.parse(kex.cvar_get(mcm_store.CVAR_NAME))
        if readback[store_key]~=raw then undo();error("Archived cvar readback mismatch") end
        local flushed,reason=pcall(thief.save_config)
        if not flushed or reason==false then undo();error("Save config failed: "..tostring(reason)) end
        log("STORAGE SAVED bytes="..#raw.." total="..#kex.cvar_get(mcm_store.CVAR_NAME))
    end)
    n.last_disk=ok
    if not ok then log("STORAGE WRITE ERROR "..tostring(why)) end
    return ok
end
local function copy_vip(p)
    local d={}
    for id,v in pairs(p.vip) do if v then d[id]=true end end
    return d
end
-- Native official resources are implicit in mod_path and may not be
-- represented by shock2_mods. Never require them in a custom profile.
local function official(id)
    local name=key(id):match("([^/]+)$") or key(id)
    name=name:gsub("%.kpf$","")
    return name=="thiefee" or name=="t1rsfx" or name=="t1fixed" or name=="ttm_hd"
end
local function snapshot(doc,d)
    local rows,seq=registered(doc)
    local p={order={},vip={}}
    for _,id in ipairs(seq) do
        if rows[id].enabled and not official(id) then
            p.order[#p.order+1]=id
            if d and d[id] then p.vip[id]=true end
        end
    end
    return p
end
local function query(doc)
    shock2.mods_refresh_buttons()
    return registered(doc)
end
local function profile_key(id)
    if id=="__default__" then return id end
    return tostring(id):lower():gsub("^fms/","")
end
local function saved_profile(target)
    if n.profiles[target] then return n.profiles[target],target end
    local wanted=profile_key(target)
    for id,p in pairs(n.profiles) do
        if id~="__default__" and profile_key(id)==wanted then return p,id end
    end
    return nil,nil
end
local function defaults(doc)
    -- Desktop's default is inherited, not copied into every campaign.
    local p=n.profiles.__default__
    if not p then return {order={},vip={}} end
    local copy={order={},vip=copy_vip(p)}
    for _,id in ipairs(p.order) do copy.order[#copy.order+1]=id end
    return copy
end
function n.seed_initial(doc)
    if n.pending_campaign or not n.active or saved_profile(n.active) or n.profiles.__default__ then return end
    local ok,why=pcall(function()
        local rows,seq,avail=query(doc)
        if #seq==0 and not next(avail) then return end
        n.profiles[n.active]=snapshot(doc,n.drafts[n.active] or {})
        log("INITIAL PROFILE "..n.active.." order="..table.concat(n.profiles[n.active].order,"+"))
    end)
    if not ok then log("INITIAL PROFILE ERROR "..tostring(why)) end
end
n.snapshot=snapshot
n.official=official
local function same(a,b) return table.concat(a,"\n")==table.concat(b,"\n") end
-- The union includes the default profile and every saved campaign. The
-- candidate replaces the current campaign only, never the other profiles.
local function global_keep(target,p,alias)
    local keep={}
    for id,profile in pairs(n.profiles) do
        if id~=target and id~=alias then
            for _,mod in ipairs(profile.order) do keep[mod]=true end
        end
    end
    for _,mod in ipairs(p.order) do keep[mod]=true end
    return keep
end
local function prune_registered(doc,keep)
    if not keep then return end
    local rows,seq=query(doc)
    for _,id in ipairs(seq) do
        -- Native remove unregisters the row; it does not uninstall the KPF.
        -- Only recognized mod paths are eligible; official resources stay.
        if not keep[id] and not official(id) and
           (id:match("^kpf:/mods/[a-z0-9_.%-]+$") or id:match("^workshop:%d+$")) then
            local latest=query(doc)
            local row=latest[id]
            if row then
                if row.enabled then shock2.mods_disable(row.raw);latest=query(doc);row=latest[id] end
                if row then shock2.mods_remove(row.raw) end
                latest=query(doc)
                if latest[id] then error("Global unregister failed: "..id) end
                log("GLOBAL UNREGISTER "..id)
            end
        end
    end
end
-- The saved profile is intent; only the available subset is mounted.
local function effective_profile(doc,p)
    local rows,seq,avail=query(doc)
    local effective={order={},vip={}}
    local missing={}
    for _,id in ipairs(p.order) do
        if rows[id] or avail[id] then
            effective.order[#effective.order+1]=id
            if p.vip[id] then effective.vip[id]=true end
        else
            missing[#missing+1]=id
            log("MISSING PROFILE MOD "..id)
        end
    end
    return effective,missing
end
function n.missing_mods(doc)
    local saved=saved_profile(n.active) or defaults(doc)
    local _,missing=effective_profile(doc,saved)
    local removed=n.missing_removed and n.missing_removed[n.active] or {}
    local list={}
    for _,id in ipairs(missing) do
        if not removed[id] then list[#list+1]=id end
    end
    return list
end
function n.remove_missing(doc,id)
    if not n.active then return false end
    local found=false
    for _,candidate in ipairs(n.missing_mods(doc)) do if candidate==id then found=true;break end end
    if not found then return false end
    n.missing_removed=n.missing_removed or {}
    n.missing_removed[n.active]=n.missing_removed[n.active] or {}
    n.missing_removed[n.active][id]=true
    return true
end
local function retain_missing(doc,target,p)
    local saved=saved_profile(target) or defaults(doc)
    local _,missing=effective_profile(doc,saved)
    local removed=n.missing_removed and n.missing_removed[target] or {}
    local seen={}
    for _,id in ipairs(p.order) do seen[id]=true end
    -- Keep unavailable entries in their previous relative slots until explicitly removed.
    for _,id in ipairs(missing) do
        if not seen[id] and not removed[id] then
            local index=#p.order+1
            for j,old in ipairs(saved.order) do if old==id then index=math.min(j,index);break end end
            table.insert(p.order,index,id)
            if saved.vip[id] then p.vip[id]=true end
        end
    end
    return p
end
local function set_profile(doc,p,keep)
    local rows,seq,avail=query(doc)
    local want={}
    for _,id in ipairs(p.order) do
        if not rows[id] and not avail[id] then error("Unavailable profile mod "..id) end
        want[id]=true
    end
    prune_registered(doc,keep)
    for _,id in ipairs(p.order) do
        rows,seq,avail=query(doc)
        if not rows[id] then
            shock2.mods_add(avail[id])
            rows,seq,avail=query(doc)
        end
        if not rows[id] then error("Registration failed "..id) end
        if not rows[id].enabled then shock2.mods_enable(rows[id].raw) end
    end
    -- Requery each native ID, including the disabled '*' prefix.
    rows,seq=query(doc)
    for _,id in ipairs(seq) do
        if rows[id].enabled and not want[id] and not official(id) then
            local latest=query(doc)
            if latest[id] and latest[id].enabled then shock2.mods_disable(latest[id].raw) end
        end
    end
    for index,id in ipairs(p.order) do
        local attempts=0
        while true do
            rows,seq=query(doc)
            if not rows[id] or not rows[id].enabled then error("Enable failed "..id) end
            local pos=0
            for _,candidate in ipairs(seq) do
                if rows[candidate].enabled and not official(candidate) then pos=pos+1;if candidate==id then break end end
            end
            if pos==index then break end
            if pos<index or attempts>=#seq then error("Order restore failed "..id) end
            shock2.mods_sort_up(rows[id].raw)
            attempts=attempts+1
        end
    end
    if not same(snapshot(doc,p.vip).order,p.order) then error("Pre-apply order mismatch") end
    local chain,count=vip_plan(doc,p.vip)
    shock2.mods_apply()
    query(doc)
    if not same(snapshot(doc,p.vip).order,p.order) then error("Post-apply order mismatch") end
    if vip_plan(doc,p.vip)~=chain then error("VIP mismatch") end
    kex.execute("set uber_mod_path "..chain)
    return chain,count
end
local function activate(doc,target,source,requested)
    storage()
    if not valid(target) then return false,"Invalid target" end
    local old,oldchain=n.applied_campaign,n.applied_chain
    local prior,p,changed
    local oldProfiles={}
    for id,profile in pairs(n.profiles) do oldProfiles[id]=profile end
    local oldDraft=n.drafts[target]
    local ok,why=pcall(function()
        if not n.storage_available then error("Profile storage unavailable; no changes applied") end
        shock2.mods_enable("");query(doc)
        local inventory,sequence,available=query(doc)
        local ac=0
        for _ in pairs(available) do ac=ac+1 end
        log("SWITCH INVENTORY registered="..#sequence.." available="..ac)
        if #sequence==0 and ac==0 then error("Native inventory unavailable in this context") end
        for _,id in ipairs(sequence) do log("SWITCH ROW "..id.." enabled="..tostring(inventory[id].enabled)) end
        prior=snapshot(doc,old and n.profiles[old] and n.profiles[old].vip or {})
        -- Source profiles are committed only by Apply.
        local existing,alias=saved_profile(target)
        p=requested or existing or defaults(doc)
        if not requested and not existing and n.profiles.__default__ then log("DESKTOP DEFAULT INHERITED "..target) end
        log("TARGET PROFILE "..target.." saved="..tostring(n.profiles[target]~=nil).." order="..table.concat(p.order,"+"))
        log("SWITCH BEGIN "..source.." from="..tostring(old).." to="..target)
        local candidate={}
        for id,profile in pairs(n.profiles) do candidate[id]=profile end
        if requested or existing or not n.profiles.__default__ then
            if alias and alias~=target then candidate[alias]=nil end
            candidate[target]=p
        end
        local used,limit=check_capacity(candidate)
        log("STORAGE PREFLIGHT "..used.."/"..limit)
        changed=true
        kex.execute("set uber_mod_path "..base_chain)
        -- Never prune when the archived store could not be read.
        local keep=n.storage_available and next(n.profiles) and global_keep(target,p,alias) or nil
        local effective,missing=effective_profile(doc,p)
        local chain,count=set_profile(doc,effective,keep)
        log("PROFILE EFFECTIVE "..target.." available="..#effective.order.." missing="..#missing)
        n.applied_chain=chain;n.applied_campaign=target;n.runtime_campaign=target
        if requested or existing or not n.profiles.__default__ then
            if alias and alias~=target then n.profiles[alias]=nil end
            n.profiles[target]=p
        end
        n.drafts[target]=copy_vip(p)
        local disk=save_profiles()
        if not disk then error("Profile storage failed; no successful commit") end
        log("SWITCH VERIFIED "..target.." enabled="..#p.order.." vip="..count.." disk="..tostring(disk).." chain="..chain)
    end)
    if not ok then
        log("SWITCH ERROR "..tostring(why))
        n.profiles=oldProfiles
        n.drafts[target]=oldDraft
        if changed and prior then
            local rb,re=pcall(function() set_profile(doc,prior);kex.execute("set uber_mod_path "..oldchain) end)
            log("SWITCH ROLLBACK "..tostring(rb).." "..tostring(re))
        end
        n.applied_campaign=old;n.applied_chain=oldchain
        return false,why
    end
    return true
end
function n.before_campaign_load(doc,target)
    if not valid(target) then return false,"Invalid target" end
    if n.applied_campaign==target and n.runtime_campaign==target then return true end
    n.pending_campaign=target
    n.pending_ready=false
    n.pending_main_attempted=false
    kex.execute("set uber_mod_path "..base_chain)
    n.applied_chain=base_chain
    n.applied_campaign=nil
    log("SWITCH QUEUED "..target.." | previous VIP cleared")
    return true
end
function n.after_campaign_load(target)
    if n.pending_campaign==target then
        n.pending_ready=true
        log("SWITCH NATIVE LOADED "..target)
    end
end
function n.switch_fallback(target)
    kex.execute("set uber_mod_path "..base_chain)
    n.applied_chain=base_chain
    n.applied_campaign=nil
    n.runtime_campaign=target
    n.pending_campaign=target
    n.pending_ready=false
    log("SWITCH FALLBACK "..tostring(target).." | VIP cleared")
end
function n.restore_pending(doc,source)
    if n.busy or n.restoring or not n.pending_ready or not n.pending_campaign then return false end
    local target=n.pending_campaign
    n.restoring=true
    local ok,why=activate(doc,target,source)
    if not ok then
        log("DEFERRED RESTORE FAILED "..source.." "..tostring(why))
        n.restoring=false
        return false
    end
    n.pending_campaign=nil
    n.pending_ready=false
    log("DEFERRED RESTORE VERIFIED "..target.." source="..source)
    local loaded,err=pcall(function()
        thief.load_campaign()
        if source=="mods-fallback" then kex.pop_menu() end
        kex.reload_all_documents()
    end)
    n.restoring=false
    log("DEFERRED RELOAD RESULT "..tostring(loaded).." "..tostring(err))
    return true
end
function n.boot(doc)
    if n.boot_checked or n.busy then return end
    if not doc:QuerySelector("main_campaign") then return end
    n.boot_checked=true
    local ok,why=pcall(function()
        storage();current(doc)
        if not n.active then error("Startup campaign not detected") end
        n.runtime_campaign=n.active
        if not next(n.profiles) then
            shock2.mods_enable("")
            n.seed_initial(doc)
            log("BOOT no saved profiles; initial native configuration retained")
            return
        end
        local target=n.active
        n.restoring=true
        local ready,err=activate(doc,target,"boot")
        if not ready then error(err) end
        thief.load_campaign()
        kex.reload_all_documents()
        log("BOOT PROFILE "..target)
    end)
    if not ok then log("BOOT ERROR "..tostring(why)) end
    n.restoring=false
end
function n.attach_main()
    if not main or main._vmm006_wrapped then return end
    local orig=main.on_show
    main._vmm006_wrapped=true
    main.on_show=function(doc)
        orig(doc)
        local ok,err=pcall(function()
            if n.restoring or n.busy then return end
            if n.pending_ready and n.pending_campaign then
                if doc and doc:QuerySelector("main_campaign") and not n.pending_main_attempted then
                    n.pending_main_attempted=true
                    log("MAIN SHOW pending="..n.pending_campaign)
                    n.restore_pending(doc,"main-show")
                end
            elseif not n.boot_checked then
                local top=kex.get_document_from_top(0)
                if top and top.document then n.boot(top.document) end
            end
        end)
        if not ok then log("MAIN HOOK ERROR "..tostring(err)) end
    end
end
function n.initialize(doc)
    shock2.mods_enable("")
    shock2.mods_refresh_buttons()
    current(doc)
    if not n.pending_campaign then n.seed_initial(doc) end
end
function n.edit(doc,id,action)
    if not n.active or n.busy or n.restoring then return false,"Engine busy or campaign unknown" end
    -- Manual editing remains possible if automatic restoration failed.
    id=key(id)
    if official(id) then return false,"Official resource protected" end
    local ok,err=pcall(function()
        shock2.mods_refresh_buttons()
        local all=inventory(doc)
        local row=all[id]
        if not row then error("Native mod missing "..id) end
        local d=n.drafts[n.active] or {}
        n.drafts[n.active]=d
        if action=="context" then
            if not row.registered then error("Register the mod first") end
            if d[id] then d[id]=nil
            elseif row.enabled then d[id]=true
            else shock2.mods_enable(row.raw) end
        elseif action=="toggle" then
            if not row.registered then error("Register the mod first") end
            if row.enabled then d[id]=nil;shock2.mods_disable(row.raw)
            else shock2.mods_enable(row.raw) end
        elseif action=="add" then shock2.mods_add(row.raw)
        elseif action=="remove" then d[id]=nil;shock2.mods_remove(row.raw)
        elseif action=="up" then shock2.mods_sort_up(row.raw)
        elseif action=="down" then shock2.mods_sort_down(row.raw)
        else error("Unknown action") end
        shock2.mods_refresh_buttons()
        rmlui.contexts.main:Update()
        log("EDIT "..n.active.." "..id.." "..action.." vip="..tostring(d[id]))
        sound()
    end)
    if not ok then log("EDIT ERROR "..tostring(err)) end
    return ok,err
end
function n.view_profile(doc,target)
    local p=saved_profile(target)
    if target==n.active then p=snapshot(doc,n.drafts[target] or {}) end
    if not p then p=defaults(doc) end
    local result={order={},vip={}}
    for _,id in ipairs(p.order) do result.order[#result.order+1]=id end
    result.vip=copy_vip(p)
    return result
end
function n.commit(doc,requested)
    if n.busy or n.restoring or not n.active then return false,false,"Engine busy or campaign unknown" end
    n.busy=true
    local target=n.active
    local oldchain=n.applied_chain
    local ok,why=pcall(function()
        local p=requested or retain_missing(doc,target,snapshot(doc,n.drafts[target] or {}))
        log("COMMIT BEGIN "..target.." order="..table.concat(p.order,"+"))
        local ready,err=activate(doc,target,"apply",p)
        if not ready then error(err) end
        n.pending_campaign=nil;n.pending_ready=false
        if n.missing_removed then n.missing_removed[target]=nil end
        log("PROFILE COMMITTED "..target.." saved="..#p.order)
        sound()
    end)
    if not ok then
        n.busy=false;log("COMMIT ERROR "..tostring(why));return false,false,why
    end
    local reload=true
    if reload then
        log("RELOAD BEGIN "..target)
        local good,err=pcall(function()
            thief.load_campaign()
            log("RELOAD CAMPAIGN RETURNED")
            kex.pop_menu()
            kex.reload_all_documents()
        end)
        log("RELOAD RESULT "..tostring(good).." "..tostring(err))
        n.busy=false
        return good,true,err
    end
    n.busy=false
    return true,false
end
n.attach_main()
