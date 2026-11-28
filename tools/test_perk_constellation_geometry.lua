local geometry = require('scripts.Requiem.perk_constellation_geometry')
local function near(actual, expected)
    assert(math.abs(actual-expected) < 1e-8, tostring(actual)..' ~= '..tostring(expected))
end
local function same(actual, expected)
    for id, point in pairs(expected) do
        assert(actual[id], id)
        near(actual[id].x, point.x)
        near(actual[id].y, point.y)
    end
end

-- All current skill rows: combat7, magic6, stealth6. Geometry follows the
-- supplied order rather than maintaining another skill catalogue.
local overview = {trees={}}
for row, count in ipairs({7, 6, 6}) do
    for column=1,count do
        overview.trees[#overview.trees+1] = {id='tree.'..row..'.'..column, order=row,
            nodes={{id='start', x=0, y=0}, {id='middle', x=.5, y=.5}, {id='end', x=1, y=1}}}
    end
end
for row, count in ipairs({7, 6, 6}) do
    for column=1,count do
        local points, rect = geometry.mini(overview, 'tree.'..row..'.'..column)
        local width=(1472-12*(count-1))/count
        near(rect.x, 64+(column-1)*(width+12))
        near(rect.y, 214+(row-1)*202)
        near(rect.width, width)
        assert(rect.height == 157)
        near(points.start.x, rect.x+16)
        near(points.start.y, rect.y+73)
        near(points.middle.x, rect.x+width/2)
        near(points.middle.y, rect.y+108)
        near(points['end'].x, rect.x+width-16)
        near(points['end'].y, rect.y+143)
    end
end
local missing, rect = geometry.mini(overview, 'missing')
assert(next(missing) == nil and rect == nil)
assert(geometry.overviewNeighbour(overview,nil,1,0)=='tree.1.1')
assert(geometry.overviewNeighbour(overview,'missing',0,1)=='tree.1.1')
assert(geometry.overviewNeighbour(overview,'tree.1.1',-1,0)=='tree.1.1','left edge must not wrap diagonally')
assert(geometry.overviewNeighbour(overview,'tree.1.7',1,0)=='tree.1.7','right edge must not wrap diagonally')
assert(geometry.overviewNeighbour(overview,'tree.1.3',1,0)=='tree.1.4')
assert(geometry.overviewNeighbour(overview,'tree.2.1',1,0)=='tree.2.2','fractional tile widths must not select the current tile')
assert(geometry.overviewNeighbour(overview,'tree.1.4',0,1)=='tree.2.3','unequal row lengths choose the closest column deterministically')
assert(geometry.overviewNeighbour(overview,'tree.3.2',0,-1)=='tree.2.2')
assert(geometry.overviewNeighbour(overview,'tree.3.2',0,1)=='tree.3.2')
local sparse={trees={{id='top',order=1},{id='bottom',order=3}}}
assert(geometry.overviewNeighbour(sparse,'top',0,1)=='bottom','skip empty rows')
assert(geometry.overviewNeighbour(sparse,'bottom',0,-1)=='top')
assert(geometry.overviewNeighbour({trees={}},nil,1,0)==nil)
assert(geometry.overviewNeighbour(nil,nil,0,1)==nil)
assert(geometry.overviewFirst(overview)=='tree.1.1')
local shuffled={trees={{id='bottom',order=3},{id='left',order=2},{id='right',order=2}}}
assert(geometry.overviewFirst(shuffled)=='left','Initial focus uses the topmost populated row and its leftmost tile')
assert(geometry.overviewNeighbour(shuffled,nil,1,0)=='left')
assert(geometry.overviewFirst({trees={}})==nil)
local fallback, fallbackRect = geometry.mini({trees={{id='fallback', nodes={{id='n'}}}}}, 'fallback')
near(fallbackRect.y, 618)
near(fallback.n.x, 800)
near(fallback.n.y, 726)

local snapshot={nodes={{id='a',x=.1,y=.8},{id='b',x=.9,y=.2}}}
local main=geometry.main(snapshot, 'a')
near(main.a.x,45+(.09+.82*.1)*1005)
near(main.a.y,185+(.08+.80*.8)*610)
near(main.b.x,45+(.09+.82*.9)*1005)
near(main.b.y,185+(.08+.80*.2)*610)
local enlarged=geometry.main(snapshot, 'a', 1.5)
same({a=enlarged.a},{a=main.a})
near(enlarged.b.x,45+(.09+(.9-.1)*.82*1.5+.82*.1)*1005)
near(enlarged.b.y,185+(.08+(.2-.8)*.80*1.5+.80*.8)*610)
local center=geometry.main(snapshot, 'missing', 1.5)
near(center.a.x,45+(.09+(.1-.5)*.82*1.5+.82*.5)*1005)

local mini=geometry.mini(overview,'tree.2.3')
local destination=geometry.main(overview.trees[10], 'middle', 1)
same(geometry.mix(mini,destination,0),mini)
same(geometry.mix(mini,destination,1),destination)
same(geometry.mix(mini,destination,-3),mini)
same(geometry.mix(mini,destination,4),destination)
local middle=geometry.mix(mini,destination,.25)
for id, point in pairs(mini) do
    near(middle[id].x,point.x+(destination[id].x-point.x)*.25)
    near(middle[id].y,point.y+(destination[id].y-point.y)*.25)
end
local copy=geometry.mix(mini,destination,0)
copy.start.x=-1
assert(mini.start.x~=-1, 'Geometry results must not mutate either view')
same(geometry.mix({old={x=1,y=2}},{new={x=3,y=4}},.5),
    {old={x=1,y=2},new={x=3,y=4}})
local sane=geometry.main({nodes={{id='bad',x=0/0,y=math.huge}}}, 'bad', math.huge)
near(sane.bad.x, 547.5)
near(sane.bad.y, 477.8)
assert(next(geometry.main(nil))==nil)
assert(next(geometry.mix(nil,nil,0/0))==nil)
print('PASS: perk miniature/full-tree geometry, all19 tile locations and reversible zoom endpoints')
