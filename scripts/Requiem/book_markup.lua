-- Interpret Morrowind's small book markup vocabulary; never execute markup.
-- Native ActionRead still owns skill-book effects and actual activation.
local M={}
local function utf8(n)
    if not n or n<0 or n>0x10ffff or n>=0xd800 and n<=0xdfff then return '' end
    if n<128 then return string.char(n) end
    if n<2048 then return string.char(192+math.floor(n/64),128+n%64) end
    if n<65536 then return string.char(224+math.floor(n/4096),128+math.floor(n/64)%64,128+n%64) end
    return string.char(240+math.floor(n/262144),128+math.floor(n/4096)%64,128+math.floor(n/64)%64,128+n%64)
end
local named={amp='&',lt='<',gt='>',quot='"',apos="'",nbsp='\194\160'}
function M.decode(text)
    return (text:gsub('&([#%w]+);',function(entity)
        if entity:sub(1,2):lower()=='#x' then return utf8(tonumber(entity:sub(3),16)) end
        if entity:sub(1,1)=='#' then return utf8(tonumber(entity:sub(2))) end
        return named[entity:lower()] or '&'..entity..';'
    end))
end
local function attr(tag,name)
    local _,finish=tag:lower():find('%f[%w]'..name..'%s*=%s*')
    if not finish then return end
    local value=tag:sub(finish+1)
    return value:match('^"([^"]*)"') or value:match("^'([^']*)'") or value:match('^([^%s>]+)')
end
function M.parse(text)
    local blocks,runs,colors,alignments={},{},{},{}
    local function append(value)
        if value~='' then runs[#runs+1]={text=value,color=colors[#colors] or nil,after=''} end
    end
    local function flush()
        if #runs>0 then
            runs[1].text=runs[1].text:gsub('^%s+','')
            runs[#runs].text=runs[#runs].text:gsub('%s+$','')
            local content='';for _,run in ipairs(runs)do content=content..run.text end
            if content~='' then blocks[#blocks+1]={kind='text',runs=runs,align=alignments[#alignments]} end
            runs={}
        end
    end
    text=tostring(text or ''):gsub('<!%-%-.-%-%->','')
    local at=1
    while at<=#text do
        local first,last=text:find('<[^>]*>',at)
        local plain=text:sub(at,first and first-1 or #text):gsub('%s+',' ')
        append(M.decode(plain))
        if not first then break end
        local tag=text:sub(first+1,last-1)
        local closing,name=tag:match('^%s*(/?)%s*([%a]+)')
        name=name and name:lower()
        if name=='br' then append('\n')
        elseif name=='p' then flush()
        elseif name=='pagebreak' then flush();blocks[#blocks+1]={kind='break'}
        elseif name=='div' or name=='center' then
            flush()
            if closing=='/' then table.remove(alignments)
            else alignments[#alignments+1]=name=='center' and 'center' or (attr(tag,'align') or 'left'):lower() end
        elseif name=='font' then
            if closing=='/' then table.remove(colors)
            else
                local color=(attr(tag,'color') or ''):gsub('^#','')
                colors[#colors+1]=color:match('^%x%x%x%x%x%x$') and color or false
            end
        elseif name=='img' and closing~='/' then
            flush()
            local path=M.decode(attr(tag,'src') or ''):gsub('\\','/'):gsub('^/+','')
            if path~='' and not path:find(':',1,true) and not path:find('..',1,true) then
                if path:lower():sub(1,8)~='bookart/' then path='bookart/'..path end
                blocks[#blocks+1]={kind='image',path=path,width=tonumber(attr(tag,'width')) or 128,
                    height=tonumber(attr(tag,'height')) or 128,alt=M.decode(attr(tag,'alt') or '')}
            end
        end
        at=last+1
    end
    flush()
    return blocks
end
-- Conservative page composition; native read-only text widgets still own
-- glyph wrapping/overflow, so an unusual installed font cannot discard text.
function M.paginate(blocks,width,height,textSize)
    local lineH=textSize*1.4
    local columns=math.max(1,math.floor(width/(textSize*.8)))
    local rowLimit=math.max(1,math.floor(height/lineH))
    local pages,rows={{}},0
    local function page()
        if #pages[#pages]>0 then pages[#pages+1]={}end
        rows=0
    end
    for _,block in ipairs(blocks)do
        if block.kind=='break' then page()
        elseif block.kind=='image' then
            local scale=math.min(1,width/math.max(1,block.width),height/math.max(1,block.height))
            local used=math.min(rowLimit,math.max(1,math.ceil(block.height*scale/lineH)))
            if rows+used>rowLimit then page()end
            pages[#pages][#pages[#pages]+1]={kind='image',block=block,y=rows*lineH,
                width=math.max(1,block.width)*scale,height=math.max(1,block.height)*scale}
            rows=rows+used
        else
            local glyphs={}
            for _,run in ipairs(block.runs)do
                for c in run.text:gmatch('[%z\1-\127\194-\244][\128-\191]*')do
                    glyphs[#glyphs+1]={char=c,color=run.color}
                end
            end
            local lines,at={},1
            while at<=#glyphs do
                local last=math.min(#glyphs,at+columns-1)
                local stop,space
                for i=at,last do
                    if glyphs[i].char=='\n' then stop=i-1;last=i;break end
                    if glyphs[i].char==' ' then space=i end
                end
                if not stop then
                    if last<#glyphs and space and space>at then stop=space-1;last=space else stop=last end
                end
                local runs={}
                for i=at,stop do
                    local glyph=glyphs[i]
                    local tail=runs[#runs]
                    if tail and tail.color==glyph.color then tail.text=tail.text..glyph.char
                    else runs[#runs+1]={text=glyph.char,color=glyph.color,after=''}end
                end
                lines[#lines+1]=runs;at=last+1
            end
            local index=1
            while index<=#lines do
                if rows>=rowLimit then page()end
                local n=math.min(rowLimit-rows,#lines-index+1)
                local runs={}
                for i=index,index+n-1 do
                    for _,run in ipairs(lines[i])do runs[#runs+1]={text=run.text,color=run.color,after=''}end
                    if i<index+n-1 then runs[#runs+1]={text='\n',after=''}end
                end
                pages[#pages][#pages[#pages]+1]={kind='text',runs=runs,align=block.align,y=rows*lineH,height=n*lineH}
                rows=rows+n;index=index+n
            end
            if rows<rowLimit then rows=rows+1 end
        end
    end
    if #pages>1 and #pages[#pages]==0 then table.remove(pages)end
    return pages
end
return M
