// Run with Node and sharp. Sources are original vector drawings, not enlarged game textures.
const fs = require('node:fs');
const path = require('node:path');
const sharp = require('sharp');
const {execFileSync} = require('node:child_process');
const root = path.resolve(__dirname, '../..');
const size = 128;
const check = process.argv.includes('--check');
const palette = {
    alteration: '#bf86d4', conjuration: '#dcc079', destruction: '#cb6554',
    illusion: '#9ac39a', mysticism: '#d3a7c9', restoration: '#9baed4',
    neutral: '#bbb5a4',
    'destruction.fire': '#de6255', 'destruction.shock': '#f2cf61', 'destruction.frost': '#80c9ed',
    'potion.health': '#ed91b2', 'potion.fatigue': '#b8d96b',
    'potion.magicka': '#78c5ec', 'potion.skill': '#f2d36b',
    'potion.resist_magic': '#b69adf', 'potion.resist_poison': '#65c6ae',
};
// Poison bottles use the original weapon-coating tint at draw time. Keep the
// exact same neutral base pigment, rather than multiplying two green pigments.
palette['potion.poison'] = palette.neutral;
palette['potion.fire'] = palette['destruction.fire'];
palette['potion.frost'] = palette['destruction.frost'];
palette['potion.shock'] = palette['destruction.shock'];
// Bottle pigments describe the outcome, independently of magical schools.
const potionFamilies = { // Complete motifs, including an optional secondary mark.
    resource_health_restore: 'health', resource_health_regeneration: 'health', resource_health_maximum: 'health',
    resource_fatigue_restore: 'fatigue', resource_fatigue_regeneration: 'fatigue', resource_fatigue_maximum: 'fatigue',
    resource_magicka_restore: 'magicka', resource_magicka_regeneration: 'magicka', resource_magicka_maximum: 'magicka',
    sketch_poison_bottle_damagehealth: 'poison', sketch_poison_bottle_lingeringdamagehealth: 'poison', scorpion: 'poison',
    sketch_fortify_melee_damage: 'skill', sketch_fortify_short_blade_damage: 'skill',
    sketch_fortify_ranged_damage: 'skill', sketch_fortify_block: 'skill',
    sketch_lockpicking_precision: 'skill', sketch_pickpocket_expertise: 'skill',
    scroll_up: 'skill', // The existing native Fortify Skill glyph.
    flame_protection: 'fire', frost_protection: 'frost', bolt_protection: 'shock',
    resource_magicka_restore_protection: 'resist_magic',
    sketch_poison_bottle_damagehealth_protection: 'resist_poison',
};
const glyphs = new Map([...fs.readFileSync(path.join(__dirname, 'glyphs.svg'), 'utf8')
    .matchAll(/<g id="([a-z]+)">([\s\S]*?)<\/g>/g)].map(m => [m[1], m[2]]));
// The approved atlas uses full-field drawings with its own framing and rank marks.
const reviewedSheet = fs.readFileSync(path.join(__dirname, 'reviewed.svg'), 'utf8');
const reviewedDefs = reviewedSheet.match(/<defs>[\s\S]*?<\/defs>/)[0];
const reviewed = new Map([...reviewedSheet.matchAll(/<symbol id="([^"]+)">([\s\S]*?)<\/symbol>/g)]
    .map(match => [match[1], match[2]]));
// Menu tabs and school-wide effects use these same approved silhouettes.
const schoolSheet = fs.readFileSync(path.join(__dirname, 'schools.svg'), 'utf8');
const schoolGlyphs = new Map([...schoolSheet.matchAll(/<symbol id="([^"]+)"[^>]*>([\s\S]*?)<\/symbol>/g)]
    .map(match => [match[1], match[2]]));
for (const [id, body] of schoolGlyphs) reviewed.set(id, body);
// Approved drawings retain their original framing and rank geometry.
const wardFrame = {
    viewBox: '-3 -3 70 70',
    rank: {x: 32, y: 58, spacing: 4.4, halfWidth: 1.5, halfHeight: 1.9},
};
const reviewedFrames = {
    sketch_telekinesis: {
        viewBox: '-4 -4 64 70',
        rank: {x: 26, y: 59, spacing: 4.4, halfWidth: 1.5, halfHeight: 1.9},
    },
    sketch_arcane_ward: wardFrame,
    sketch_shalidors_mirror: wardFrame,
    sketch_almsivi_intervention: {
        viewBox: '-4 -3 108 145',
        rank: {x: 50, y: 132, spacing: 9, halfWidth: 2.5, halfHeight: 3.3},
    },
    sketch_divine_intervention: {
        viewBox: '-6 -4 112 194',
        rank: {x: 50, y: 180, spacing: 9, halfWidth: 2.5, halfHeight: 3.3},
    },
};
const marks = {
    up:'M24 4L44 27H30V43H18V27H4Z', down:'M18 4H30V20H44L24 44L4 20H18Z',
    cure:'M18 3H30V17H44V30H30V44H18V30H4V17H18Z',
    cut:'M4 32L37 5L44 13L10 41Z', pulse:'M1 25H12L18 7L25 32L32 14L38 21H47V27H35L32 23L24 45L18 21L16 31H1Z',
    target:'M3 35L28 11L21 9L44 3L39 26L35 20L11 42Z',
    aura:'M24 5C46 5 51 34 30 42L27 35C42 30 39 12 24 12C10 12 6 31 20 35L17 42C-4 34 2 5 24 5Z',
    mass:'M3 28L11 14L19 28L11 41ZM17 17L25 3L33 17L25 29ZM30 28L38 14L46 28L38 41Z',
    ray:'M4 35L37 3L41 7L11 40ZM15 41L40 17L44 20L21 45Z',
    orb:'M24 2C52 2 52 45 24 45C-4 45-4 2 24 2ZM24 10C8 10 8 37 24 37C41 37 40 10 24 10Z',
    chain:'M2 30L16 16L21 21L8 35L13 39L28 24L32 29L16 45ZM17 18L32 3L44 15L29 31L25 27L37 15L32 10L22 21Z',
    broken:'M21 1L33 4L23 18L32 19L17 46L21 28L13 27Z',
    slow:'M7 3H41V9L29 24L40 38V45H7V38L19 24L8 10ZM15 10L24 21L33 10ZM14 38H33L24 28Z',
    coin:'M24 2C52 2 52 46 24 46C-5 46-5 2 24 2ZM24 9L14 24L24 38L34 24Z',
};
function glyph(id) {
    if (marks[id]) return '<path d="' + marks[id] + '"/>';
    if (!glyphs.has(id)) throw Error('Unknown glyph ' + id);
    return glyphs.get(id);
}
function reviewedSvg(pigment, subject, body, tier) {
    const frame = reviewedFrames[subject];
    const viewBox = frame?.viewBox || (subject.startsWith('sketch_detect_') ? '-4 -3 56 62' : '-3 -2 54 59');
    const rank = frame?.rank || {x: 24, y: 51, spacing: 4.4, halfWidth: 1.5, halfHeight: 1.9};
    const diamonds = Array.from({length: Number(tier)}, (_, i) => {
        const x = rank.x + (i - (tier - 1) / 2) * rank.spacing;
        const w = rank.halfWidth, h = rank.halfHeight;
        return `<path d="M${x} ${rank.y}l${w} ${h}-${w} ${h}-${w}-${h}Z"/>`;
    }).join('');
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${viewBox}" width="256" height="256"
        fill="${pigment}" color="${pigment}" fill-rule="evenodd">${reviewedDefs}${body}${diamonds}</svg>`;
}
function svg(tone, subject, mark, tier) {
    const pigment=palette[tone];
    if (!pigment) throw Error(tone);
    const protection = subject.endsWith('_protection');
    const cleansing = subject.match(/^(.*)_cleansed(_touch)?$/);
    if (protection || cleansing) {
        if (mark !== '-') throw Error('Composed protection/cure art has no inset mark: ' + subject);
        const base = protection ? subject.slice(0, -'_protection'.length) : cleansing[1];
        const drawing = reviewed.get(base) || glyph(base);
        let body;
        if (protection) {
            const item = '<g transform="translate(22 22) scale(.60)">' + drawing + '</g>';
            const maskItem = item.replace(/stroke-width="([\d.]+)"/g,
                (_, width) => 'stroke-width="' + (Number(width) + 3.8) + '"');
            const shield = reviewed.get('protection_shield');
            if (!shield) throw Error('Missing shared protection shield');
            body = `<mask id="protectionCut"><rect x="-5" y="-5" width="65" height="65" fill="white"/>
                <g fill="black" color="black" stroke="black" stroke-width="3.4">${maskItem}</g></mask>
                <g mask="url(#protectionCut)"><g transform="translate(-2 -1) scale(1.02)">${shield}</g></g>${item}`;
        } else {
            const use = id => '<use href="#' + id + '" xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="#' + id + '"/>';
            const motif = '<g clip-path="url(#purifyVisible)">' + drawing + '</g>' + use('cureFragments');
            body = cleansing[2] ? '<g transform="translate(9 -2) scale(.62)">' + motif + '</g>' + use('cureTouchPalm') : motif;
        }
        return reviewedSvg(pigment, '', body, tier);
    }
    if (subject.endsWith('_summoned')) {
        if (mark !== '-') throw Error('Summoned artwork has no inset mark: ' + subject);
        const base = subject.slice(0, -'_summoned'.length);
        const drawing = reviewed.get(base) || glyph(base);
        const item = '<g transform="translate(11 13) scale(.87)">' + drawing + '</g>';
        const gate = reviewed.get('bound_equipment_gate');
        if (!gate) throw Error('Missing bound equipment gate');
        const pips = Array.from({length: Number(tier)}, (_, i) => {
            const x = 24 + (i - (tier - 1) / 2) * 4.4;
            return `<path d="M${x} 57l1.3 1.6-1.3 1.6-1.3-1.6Z"/>`;
        }).join('');
        return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="-6 -7 61 69" width="256" height="256"
            fill="${pigment}" color="${pigment}" fill-rule="evenodd">
            ${reviewedDefs}<mask id="boundForeground" maskUnits="userSpaceOnUse"
                x="-6" y="-7" width="63" height="69">
                <rect x="-6" y="-7" width="63" height="69" fill="white"/>
                <g fill="black" stroke="black" stroke-width="2.5">${item}</g>
            </mask>
            <g mask="url(#boundForeground)">${gate}</g>${item}${pips}</svg>`;
    }
    if (reviewed.has(subject)) {
        if (mark !== '-') throw Error('Reviewed drawings already include their symbols: ' + subject);
        return reviewedSvg(pigment, subject, reviewed.get(subject), tier);
    }
    const ranked=Number(tier)>0;
    const main=mark==='-' && !ranked?'translate(1 0) scale(2.63)':'translate(0 -1) scale(2.48)';
    const badge='M88 48l36 36-36 36-36-36Z';
    const inset=mark==='-'?'':`<path d="${badge}" fill="none" stroke-width="3"/>
        <g transform="translate(88 84) scale(1.2) translate(-24 -24)" stroke-width="1">${glyph(mark)}</g>`;
    const pips=Array.from({length:Number(tier)},(_,i)=>{
        const x=60+(i-(tier-1)/2)*11;
        return `<path d="M${x} 114l4 5-4 5-4-5Z"/>`;
    }).join('');
    return `<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 128 128" fill-rule="evenodd">
      <defs><mask id="cut"><rect width="128" height="128" fill="white"/>
        ${mark==='-'?'':'<path d="'+badge+'" fill="black" stroke="black" stroke-width="6"/>'}
        ${ranked?'<rect x="29" y="111" width="62" height="17" fill="black"/>':''}
      </mask><g id="ink"><g mask="url(#cut)"><g transform="${main}">${glyph(subject)}</g></g>${inset}${pips}</g></defs>
      <g stroke-linejoin="round" stroke-linecap="round">
        <use href="#ink" xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="#ink" fill="#30272a" color="#30272a" stroke="#30272a" stroke-width="1.8" transform="translate(0 1)"/>
        <use href="#ink" xmlns:xlink="http://www.w3.org/1999/xlink" xlink:href="#ink" fill="${pigment}" color="${pigment}" stroke="${pigment}" stroke-width=".35"/>
      </g></svg>`;
}
function save(rel,data) {
    const file=path.join(root,rel);
    if (fs.existsSync(file) && fs.readFileSync(file).equals(data)) return;
    if (check) throw Error('Missing or outdated: ' + file);
    fs.mkdirSync(path.dirname(file),{recursive:true});
    fs.writeFileSync(file,data);
}
function pixels(tone,subject,mark,tier) {
    return sharp(Buffer.from(svg(tone,subject,mark,tier))).resize(size,size).ensureAlpha().raw().toBuffer();
}
function png(rgba) {
    return sharp(rgba,{raw:{width:size,height:size,channels:4}}).png({palette:true,colours:128}).toBuffer();
}
async function dds(rgba, imageSize=size) {
    const header=Buffer.alloc(128);header.write('DDS ');
    const fields={4:124,8:0x2100f,12:imageSize,16:imageSize,20:imageSize*4,28:Math.log2(imageSize)+1,76:32,80:0x41,88:32,
        92:0xff,96:0xff00,100:0xff0000,104:0xff000000,108:0x401008};
    for(const [offset,v] of Object.entries(fields))header.writeUInt32LE(v,Number(offset));
    const levels=[header];
    for(let side=imageSize;side>=1;side/=2)levels.push(await sharp(rgba,{raw:{width:imageSize,height:imageSize,channels:4}})
        .resize(side,side).ensureAlpha().raw().toBuffer());
    return Buffer.concat(levels);
}
// Horizontal ink extents as fractions of a texture, for arranging bottle badges.
function inkBounds(rgba) {
    let left=size, right=0;
    for(let i=0;i<rgba.length;i+=4) {
        if(rgba[i+3]<32) continue;
        const x=(i/4)%size;
        left=Math.min(left,x);
        right=Math.max(right,x+1);
    }
    return left<right ? [left/size,right/size] : [0,1];
}
async function scrollPng(rgba, background) {
    // Anchor the visible glyph, including rank marks, to the lower-right
    // corner rather than positioning its original transparent square.
    const {data:foreground,info}=await sharp(rgba,{raw:{width:size,height:size,channels:4}})
        .trim().resize(76,76,{fit:'inside'}).ensureAlpha().raw().toBuffer({resolveWithObject:true});
    const x=size-info.width-1, y=size-info.height-3;
    const raw={width:info.width,height:info.height,channels:4};
    const outline=Buffer.from(foreground);
    for(let i=0;i<outline.length;i+=4) {
        outline[i]=28; outline[i+1]=22; outline[i+2]=18;
    }
    const edge=await sharp(outline,{raw}).png().toBuffer();
    const layers=[{input:background,left:4,top:4}];
    for(const [dx,dy] of [[-1,-1],[0,-1],[1,-1],[-1,0],[1,0],[-1,1],[0,1],[1,1]])
        layers.push({input:edge,left:x+dx,top:y+dy});
    layers.push({input:await sharp(foreground,{raw}).png().toBuffer(),left:x,top:y});
    return sharp({create:{width:size,height:size,channels:4,background:'#00000000'}})
        .composite(layers).png({palette:true,colours:256}).toBuffer();
}
async function build() {
    const groups=fs.readFileSync(path.join(__dirname,'catalog.tsv'),'utf8').split(/\r?\n/).slice(1).filter(Boolean);
    const tables={effects:{},spells:{},schools:{},activeByIcon:{},scrolls:{},scrollGlyphs:{},potionByIcon:{},potionTints:{},potionSpellSources:{}};
    const coloredPixels=new Map();
    const designs=new Map();
    const bounds={};
    for(const row of groups) {
        const [tone,subject,mark,tier,effects,spells,paths]=row.split('\t');
        const school=tone.split('.')[0];
        const aliases=paths?paths.split(','):[];
        const motif=mark==='-'?subject:subject+'_'+mark;
        const key=tier==='0'?motif:motif+'_r'+tier;
        const file=aliases[0] || ('icons/Requiem/magic/'+school+'/'+key+'.png');
        const rgba=await pixels(tone,subject,mark,tier);
        for(const name of aliases.length?aliases:[file]) {
            coloredPixels.set(name.toLowerCase(),rgba);
            designs.set(name.toLowerCase(),{tone,school,subject,mark,motif});
        }
        if(aliases.length) {
            const data=await dds(rgba);
            for(const name of aliases)save(name,data);
        } else save(file,await png(rgba));
        // Active effects share one rankless texture per motif across all schools and sources.
        const neutral='icons/Requiem/magic/neutral/'+motif+'.png';
        if(!bounds[neutral.toLowerCase()]) {
            const raw=school==='neutral' && tier==='0'?rgba:await pixels('neutral',subject,mark,'0');
            if(file!==neutral) save(neutral,await png(raw));
            bounds[neutral.toLowerCase()]=inkBounds(raw);
        }
        for(const icon of aliases.length?aliases:[file]) tables.activeByIcon[icon.toLowerCase()]=neutral.toLowerCase();
        const potionFamily=potionFamilies[motif];
        if(potionFamily && !tables.potionByIcon[neutral.toLowerCase()]) {
            const picture='icons/Requiem/magic/potions/'+potionFamily+'/'+motif+'.png';
            const raw=await pixels('potion.'+potionFamily,subject,mark,'0');
            save(picture,await png(raw));
            bounds[picture.toLowerCase()]=inkBounds(raw);
            tables.potionByIcon[neutral.toLowerCase()]=picture.toLowerCase();
            if(potionFamily==='poison') tables.potionTints[picture.toLowerCase()]='coating';
        }
        for(const [kind,ids] of [['effects',effects],['spells',spells]]) {
            for(const id of ids.split(',').filter(Boolean)) {
                const table=id==='@school'?tables.schools:tables[kind];
                const name=id==='@school'?school:id;
                if(table[name])throw Error('Duplicate '+kind+' '+name);
                table[name]=file.toLowerCase();
            }
        }
    }
    // Preserve the bottle's rankless outcome silhouette, taking only the
    // pigment of its explicitly matched real spell. Resource/coating overrides
    // above have priority and must never be inferred from a native school.
    const potionRows=execFileSync('python3',['-c',
        "import sys;sys.path.insert(0,'tools');from check_project import library_runner;library_runner()('tools/magic_icons/potions.lua',True)"],
        {cwd:root,encoding:'utf8'}).trim().split(/\r?\n/);
    for(const row of potionRows) {
        const [key,effectId,spellId,school]=row.split('\t');
        const effect=designs.get(tables.effects[effectId]);
        const spell=designs.get(tables.spells[spellId]);
        const neutral=tables.activeByIcon[tables.effects[effectId]];
        if(!effect || !spell || !neutral || spell.school!==school || spell.tone==='neutral')
            throw Error('Missing/invalid matching potion spell artwork: '+row);
        if(tables.potionByIcon[neutral]) throw Error('Potion palette already assigned: '+key);
        const picture='icons/Requiem/magic/potions/spells/'+effect.motif+'.png';
        const raw=await pixels(spell.tone,effect.subject,effect.mark,'0');
        save(picture,await png(raw));
        bounds[picture.toLowerCase()]=inkBounds(raw);
        tables.potionByIcon[neutral]=picture.toLowerCase();
        tables.potionSpellSources[neutral]=spellId;
    }
    // Keep the ordinary parchment behind the approved colored spell. Read the
    // actual Lua catalogue rather than maintaining a second list in JavaScript.
    const scrollRows=execFileSync('python3',['-c',
        "import sys;sys.path.insert(0,'tools');from check_project import library_runner;library_runner()('tools/magic_icons/scrolls.lua',True)"],
        {cwd:root,encoding:'utf8'}).trim().split(/\r?\n/);
    const background=await sharp(path.join(__dirname,'scroll.png')).trim()
        .resize(120,120,{fit:'contain',background:'#00000000'}).png().toBuffer();
    // Lua inventory rows use the same outside-the-item overlay as potions.
    // Keep the square composites above for native inventory widgets.
    save('icons/Requiem/scroll_base.png',await sharp({create:{width:size,height:size,channels:4,background:'#00000000'}})
        .composite([{input:background,left:4,top:4}]).png({palette:true,colours:256}).toBuffer());
    const composites=new Set();
    for(const row of scrollRows) {
        const [record,kind,id]=row.split('\t');
        const source=tables[kind]?.[id];
        if(!source || source.includes('/neutral/')) throw Error('Missing colored scroll source: '+row);
        const motif=source.replace(/^icons\/(requiem\/magic\/)?/,'').replace(/\.(png|dds)$/,'');
        const file='icons/Requiem/scrolls/'+motif+'.png';
        if(!composites.has(file)) {
            const rgba=coloredPixels.get(source);
            if(!rgba) throw Error('Missing scroll pixels: '+source);
            save(file,await scrollPng(rgba,background));
            composites.add(file);
        }
        if(tables.scrolls[record]) throw Error('Duplicate scroll identity: '+record);
        tables.scrolls[record]=file.toLowerCase();
        tables.scrollGlyphs[record]=source;
    }
    // White tab textures preserve the menu's gray/gold state tint.
    for (const subject of schoolGlyphs.keys()) {
        const school = subject.slice('school_'.length);
        const white = svg('neutral', subject, '-', '0').replaceAll(palette.neutral, '#ffffff');
        const rgba = await sharp(Buffer.from(white)).resize(32, 32).ensureAlpha().raw().toBuffer();
        save('textures/Requiem/ui/categories/' + school + '.dds', await dds(rgba, 32));
    }
    let lua='-- Generated by tools/magic_icons/build.cjs from catalog.tsv. Presentation only.\nreturn {\n';
    for(const [kind,values] of Object.entries(tables)) {
        lua+='    '+kind+'={\n';
        for(const id of Object.keys(values).sort()) lua+='        ['+JSON.stringify(id)+']='+JSON.stringify(values[id])+',\n';
        lua+='    },\n';
    }
    lua+='    inkBounds={\n';
    for(const id of Object.keys(bounds).sort()) {
        lua+='        ['+JSON.stringify(id)+']={'+bounds[id].join(',')+'},\n';
    }
    lua+='    },\n';
    save('scripts/Requiem/magic_icon_catalog.lua',Buffer.from(lua+'}\n'));
    console.log(groups.length+' designs, '+Object.keys(tables.effects).length+' effects, '+Object.keys(tables.spells).length+' spells');
}
build().catch(e=>{console.error(e);process.exitCode=1;});
