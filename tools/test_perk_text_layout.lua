-- The regression is native defaults, not word-count arithmetic: Text ignores
-- bounds by default, and single-line widgets erase authored paragraph breaks.
package.loaded['openmw.ui'] = {
    TYPE = {Text = 'Text', TextEdit = 'TextEdit'},
    ALIGNMENT = {Start = 'Start', Center = 'Center'},
}
package.loaded['openmw.util'] = {vector2 = function(x, y) return {x=x, y=y} end}
local text = require('scripts.Requiem.perk_text_layout')
local function bounds(layout, width, height)
    local p = layout.props
    assert(p.autoSize == false and p.multiline == true and p.wordWrap == true)
    assert(p.size.x == width and p.size.y == height and p.textAlignV == 'Start')
end

local native = text.paragraph {text='Мастерство холода\r\nFrost mastery', width=375, height=80, textSize=26}
bounds(native,375,80)
assert(native.type=='Text' and native.props.text=='Мастерство холода\nFrost mastery')
assert(native.props.textSize==26 and native.props.textShadow)

local longWord = string.rep('Сверхдлинноеслово', 40)
local sections = {
    {text='Требуется: Разрушение: 100\r\n+5% к силе холода, −10% к стоимости.\n\n'..longWord,
        color={r=.88,g=.91,b=.97}},
    {text='ТРЕБОВАНИЯ',color='DEBD7D',after='\n'},
    {text='+ Разрушение: 100',color='#7A8AA8',after='\n'},
    {text='− Требуется перк: Глубокая заморозка #12ABCD',color='DE7A6E'},
}
local body = text.document(sections,{width=375,height=355,textSize=16,color='E0E8F7'})
bounds(body,375,355)
assert(body.type=='TextEdit' and body.props.readOnly)
local caption = body.props.text
assert(caption:find(longWord,1,true), 'No manual wrapping/truncation may damage a long UTF-8 word')
assert(caption:find('стоимости.\n\n'..longWord,1,true), 'Authored paragraph breaks survive')
assert(caption:find('#DEBD7DТРЕБОВАНИЯ\n#7A8AA8+ Разрушение: 100\n#DE7A6E',1,true))
assert(caption:find('##12ABCD',1,true), 'Authored hashes must not inject color tags')
assert(text.caption({{text='Red',color='FF0000'},{text='Default'}},'FFFFFF')=='#FF0000Red\n\n#FFFFFFDefault',
    'Each section restores its own color; an unmet requirement cannot tint later paragraphs')
assert(text.caption({{text='English\rRussian\r\nРусский'}},'FFFFFF')=='#FFFFFFEnglish\nRussian\nРусский')
assert(not pcall(text.paragraph,{text='Oops',width=0,height=50}), 'A zero-width native viewport cannot wrap')
print('PASS: perk native text bounds, paragraphs, colors, hashes and long UTF-8 content')
