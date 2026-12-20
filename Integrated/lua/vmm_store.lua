-- VMM standalone profile storage. Compatible with the MCM1 envelope.
-- Never applies settings belonging to other mods.
if not mcm_store or mcm_store.vmm_standalone then
    local s=mcm_store or {
        CVAR_NAME="g_region", PREFIX="MCM1|", MAX_LEN=960,
        NON_CFG_VARS={vmm_profiles_v1=true}, overrides={}, loaded=false,
        vmm_standalone=true
    }
    local key="vmm_profiles_v1"
    local function inspect(raw)
        if type(raw)~="string" then return nil,"Archived storage unavailable" end
        if raw~="" and raw:sub(1,#s.PREFIX)~=s.PREFIX then return nil,"Archived storage owned by another mod" end
        local result,other={},{}
        for item in raw:sub(#s.PREFIX+1):gmatch("[^;]+") do
            local name,value=item:match("^([A-Za-z0-9_]+)=(.*)$")
            if name==key then
                if result[key]~=nil or value=="" then return nil,"Invalid or duplicate VMM key" end
                result[key]=value
            else
                if item=="~"..key then return nil,"Invalid VMM key" end
                other[#other+1]=item
            end
        end
        return result,other
    end
    function s.parse(raw)
        local values,err=inspect(raw)
        if not values then error(err) end
        return values
    end
    function s.load()
        s.overrides=s.parse(kex.cvar_get(s.CVAR_NAME))
        s.loaded=true
        return s.overrides
    end
    function s.flush()
        local before=kex.cvar_get(s.CVAR_NAME)
        local values,other=inspect(before)
        if not values then return false,other end
        local value=s.overrides[key]
        if value~=nil then
            if type(value)~="string" or value=="" or value:find("[;\"%c]") then return false,"Invalid VMM profile value" end
            other[#other+1]=key.."="..value
        end
        local next_value=s.PREFIX..table.concat(other,";")
        if #next_value>s.MAX_LEN then return false,"Shared profile storage limit reached" end
        kex.cvar_set(s.CVAR_NAME,next_value)
        if kex.cvar_get(s.CVAR_NAME)~=next_value then
            kex.cvar_set(s.CVAR_NAME,before)
            return false,"Shared profile readback failed"
        end
        return true
    end
    function s.set(name,value)
        if name~=key then return false,"Unsupported standalone setting" end
        if not s.loaded then s.load() end
        local prior=s.overrides[key]
        s.overrides[key]=value
        local ok,err=s.flush()
        if not ok then s.overrides[key]=prior end
        return ok,err
    end
    mcm_store=s
end