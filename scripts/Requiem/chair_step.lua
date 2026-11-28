-- Encoding of the standing/stepping poses in requiem_chair_step.kf.
-- Each horizontal grid point has a pair of keys spanning the vertical
-- range, so a changing physics support never needs another furniture clip.
local M={}
function M.sample(offset,lift,keepGait)
    if math.abs(offset.x)>160 or math.abs(offset.y)>128 or offset.z< -256 or offset.z>96 then return end
    local x=math.floor((offset.x+160)/2+.5)
    local slab=math.floor(x/41)
    local columns=math.min(41,161-slab*41)
    local row=(x-slab*41)*129+math.floor((offset.y+128)/2+.5)
    local prefix=keepGait and 'requiemchairstepbed' or 'requiemchairstep'
    return prefix..(4+slab),(2*row+(offset.z+256)/352)/(2*columns*129-1)
end
return M
