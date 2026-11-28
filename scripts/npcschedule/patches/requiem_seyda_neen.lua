-- Public Lua NPC Schedule 1.7 patch format, shipped inside Requiem.
-- Never exclude the 'imperial guard' base record across the rest of Vvardenfell.
return {name='Requiem: Seyda Neen',contentFiles={'Requiem.omwscripts'},
    data={EXEMPT_IDS={
        ['erene llenim']=true,['indrele rathryon']=true,['vodunius nuccius']=true,eldafire=true,
        fargoth=true,['teleri helvi']=true,['darvame hleran']=true,['draren thiralas']=true,
        fine_mouth=true,['foryn gilnith']=true,['teruise girvayne']=true,['hrisskar flat-foot']=true,
        ['tandram andalen']=true,
    }}}
