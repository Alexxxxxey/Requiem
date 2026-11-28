-- Generated from Morrowind.esm by tools/build_settlement_schedules.py.
return {grids={{15,1}},places={
    ["corprusarium"]={cell="corprusarium"},
    ["corprusarium bowels"]={cell="corprusarium bowels"},
    ["tower of tel fyr, hall of fyr"]={cell="tower of tel fyr, hall of fyr"},
    ["tower of tel fyr, onyx hall"]={cell="tower of tel fyr, onyx hall"},
},edges={
    {"street","tower of tel fyr, onyx hall",102895,370824},
    {"corprusarium","tower of tel fyr, onyx hall",103071,370825},
    {"corprusarium","corprusarium bowels",160501,234571},
    {"corprusarium","corprusarium bowels",160502,234569},
    {"tower of tel fyr, hall of fyr","tower of tel fyr, onyx hall",370712,370835},
},residents={
    [0x019309]={id="vistha_kai", day="corprusarium", point={4,-130,139}, role="protected"},
    [0x0393c7]={id="uupse fyr", day="corprusarium bowels", point={1403,5373,11994}, role="protected"},
    [0x05a79c]={id="alfe fyr", day="tower of tel fyr, hall of fyr", point={4395,3675,14873}, nativeDay=true, role="townCivilian", seat=370759, evening="tower of tel fyr, hall of fyr", breakPoint={4134,4896,14843}},
    [0x05a79d]={id="divayth fyr", day="tower of tel fyr, hall of fyr", point={4134,4896,14843}, nativeDay=true, role="townCivilian", uncertainHome=true, seat=370773, evening="tower of tel fyr, hall of fyr", breakPoint={4395,3675,14873}},
    [0x05a886]={id="beyte fyr", day="tower of tel fyr, onyx hall", point={232,-626,-8}, role="townCivilian", seat=370892, evening="tower of tel fyr, onyx hall", breakPoint={108,102,54}},
    [0x05a887]={id="delte fyr", day="tower of tel fyr, onyx hall", point={-99,-461,-405}, nativeDay=true, role="townCivilian", seat=370890, evening="tower of tel fyr, onyx hall", breakPoint={258,-1528,-409}},
    [0x071c38]={id="delyna mandas", day="tower of tel fyr, onyx hall", point={258,-1528,-409}, nativeDay=true, nativeScene={quest="hr_ransommandas", untilStage=70}, overrides={"nativeQuest"}, role="townStaff", seat=370893, evening="tower of tel fyr, onyx hall", breakPoint={-99,-461,-405}},
}}
