"""Add optional category layoutRow/layoutOrder to installed EPF constellation UI.
Run with the path to constellationpage.lua; no change to unannotated mod layouts.
"""
from pathlib import Path
import sys
p = Path(sys.argv[1])
s = p.read_text()
if 'local explicitRows = false' in s:
    print('Already patched')
    raise SystemExit(0)
def replace(old, new):
    global s
    assert s.count(old) == 1, old
    s = s.replace(old, new)
replace('        order = tonumber(order) or 0,', '        order = tonumber(order) or 0,\n        layoutRow = tonumber(category.layoutRow),\n        layoutOrder = category.layoutOrder,')
replace('                    name = category.group,', '                    name = category.group,\n                    layoutRow = category.layoutRow,\n                    layoutOrder = category.layoutOrder,')
replace('table.sort(nebula.groups, function(a, b) return a.name < b.name end)', 'table.sort(nebula.groups, function(a, b)\n                if (a.layoutRow or math.huge) ~= (b.layoutRow or math.huge) then\n                    return (a.layoutRow or math.huge) < (b.layoutRow or math.huge)\n                end\n                return (a.layoutOrder or a.name) < (b.layoutOrder or b.name)\n            end)')
replace('    local widestGroup = 0', '    local widestGroup = 0\n    local explicitRows = false\n    for _, group in ipairs(nebula.groups) do\n        if group.layoutRow then explicitRows = true end\n    end\n    local previousRow')
replace('        if x > NEBULA_PADDING and x + group.width > NEBULA_PADDING + targetWidth then', '        local newRow = explicitRows and previousRow ~= nil\n            and previousRow ~= (group.layoutRow or math.huge)\n        if newRow or (not explicitRows and x > NEBULA_PADDING\n                and x + group.width > NEBULA_PADDING + targetWidth) then')
replace('        group.nebulaOrigin = v2(x, y)', '        previousRow = group.layoutRow or math.huge\n        group.nebulaOrigin = v2(x, y)')
p.write_text(s)
print('Patched', p)
