-- Compact native-parent/owned-palm references; portable Lua, no FFI/bone API.
local M={}
local alphabet='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local digits={};for i=1,#alphabet do digits[alphabet:byte(i)]=i-1 end
function M.decode(encoded)
    local out={}
    for i=1,#encoded,4 do
        local a,b,c,d=encoded:byte(i,i+3)
        local n=digits[a]*262144+digits[b]*4096+(digits[c]or 0)*64+(digits[d]or 0)
        out[#out+1]=string.char(math.floor(n/65536))
        if c~=61 then out[#out+1]=string.char(math.floor(n/256)%256)end
        if d~=61 then out[#out+1]=string.char(n%256)end
    end
    return table.concat(out)
end
local function uint32(data,offset)
    local a,b,c,d=data:byte(offset+1,offset+4)
    return a+b*256+c*65536+d*16777216
end
function M.time(data,index,stride)
    -- Native KF times are nonnegative float32; retain their exact boundaries.
    local n=uint32(data,(index-1)*stride)
    local exponent=math.floor(n/8388608);local mantissa=n%8388608
    if exponent==0 then return math.ldexp(mantissa,-149)end
    return math.ldexp(1+mantissa/8388608,exponent-127)
end
function M.value(data,index,component,rotation)
    local width=rotation and 2 or 4
    local offset=(index-1)*(rotation and 12 or 16)+4+(component-1)*width
    if rotation then
        local a,b=data:byte(offset+1,offset+2);local n=a+b*256
        return (n>=32768 and n-65536 or n)/32767
    end
    local n=uint32(data,offset)
    return (n>=2147483648 and n-4294967296 or n)/4096
end
-- Held palm series decode only for a hand actually emitting a spell.
-- A frame is24 bytes: signed32 position and signed16 forward/normal bases.
function M.palmFrames(series)
    if series.frames then return series.frames end
    local data=M.decode(series.packed)
    local stride=24
    assert(#data==series.count*stride,'invalid palm frame data')
    local frames={}
    for index=1,series.count do
        local offset=(index-1)*stride
        local p,forward,normal={},{},{}
        for component=1,3 do
            local value=uint32(data,offset+(component-1)*4)
            p[component]=(value>=2147483648 and value-4294967296 or value)/4096
        end
        for component=1,6 do
            local a,b=data:byte(offset+13+(component-1)*2,offset+14+(component-1)*2)
            local value=a+b*256
            local target=component<=3 and forward or normal
            target[(component-1)%3+1]=(value>=32768 and value-65536 or value)/32767
        end
        frames[index]={p,forward,normal}
    end
    series.frames=frames
    return frames
end
return M
