// Original vector HUD artwork. Run with Node and sharp; all output is optional.
const fs = require('node:fs');
const path = require('node:path');
const sharp = require('sharp');
const output = path.resolve(__dirname, '../../optional/requiem_hud/textures');
function save(name, bytes) {
    const file = path.join(output, name);
    fs.mkdirSync(path.dirname(file), {recursive: true});
    if (!fs.existsSync(file) || !fs.readFileSync(file).equals(bytes)) fs.writeFileSync(file, bytes);
}
function svg(width, height, body) {
    return Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${width * 4}" height="${height * 4}"
        viewBox="0 0 ${width} ${height}" fill="none" stroke-linejoin="round" stroke-linecap="round">${body}</svg>`);
}
async function png(name, width, height, body) {
    // OpenMW otherwise rescales these textures at load time. The Image widget
    // restores the logical aspect ratio when drawing the full texture.
    const pixelWidth = 2 ** Math.ceil(Math.log2(width * 2));
    const pixelHeight = 2 ** Math.ceil(Math.log2(height * 2));
    const bytes = await sharp(svg(width, height, body))
        .resize(pixelWidth, pixelHeight, {fit: 'fill'}).png().toBuffer();
    save('Requiem/hud/' + name + '.png', bytes);
}
function arcPoint(angle, radius) {
    const radians = angle * Math.PI / 180;
    return [72 + radius * Math.cos(radians), 84 - radius * Math.sin(radians)];
}
function arc(from, to) {
    const a = arcPoint(from, 46), b = arcPoint(to, 46);
    return `M${a[0]} ${a[1]}A46 46 0 0 1 ${b[0]} ${b[1]}`;
}
async function build() {
    const crosshair = svg(32, 32, '<circle cx="16" cy="16" r="1.8" fill="#171514"/>'
        + '<circle cx="16" cy="16" r="1.05" fill="#d8ccb2"/>');
    const rgba = await sharp(crosshair).resize(32, 32).ensureAlpha().raw().toBuffer();
    const header = Buffer.alloc(128);
    header.write('DDS ');
    const fields = {4:124,8:0x100f,12:32,16:32,20:128,76:32,80:0x41,88:32,
        92:0xff,96:0xff00,100:0xff0000,104:0xff000000,108:0x1000};
    for (const [offset, value] of Object.entries(fields)) header.writeUInt32LE(value, Number(offset));
    save('target.dds', Buffer.concat([header, rgba]));

    const outline = 'M6 13.5Q27 -3 48 13.5Q27 30 6 13.5Z';
    const eyes = {
        // The common native reticle dot is a separate, fixed-size widget.
        closed:'<path d="M8 13.5H23M31 13.5H46"/>',
        searching:`<path d="${outline}"/>`,
        open:`<path d="${outline}"/>`,
    };
    for (const [name, body] of Object.entries(eyes)) {
        await png('eye_' + name, 54, 27, `<g color="#171514" stroke="currentColor" stroke-width="2.8">${body}</g>
            <g color="white" stroke="currentColor" stroke-width="1.1">${body}</g>`);
    }
    await png('ward_track', 144, 94, `<path d="${arc(180,0)}" stroke="#171514" stroke-width="5"/>
        <path d="${arc(180,0)}" stroke="white" stroke-width="2.2"/>`);
    for (let i = 0; i < 32; i++) {
        const start = 180 - i * 180 / 32;
        const end = 180 - (i + 1) * 180 / 32;
        await png('ward_segment_' + String(i + 1).padStart(2,'0'), 144, 94,
            `<path d="${arc(start,end)}" stroke="white" stroke-width="2.2" stroke-linecap="butt"/>`);
    }
    process.stdout.write('Built optional dot reticle, three simple eye states and 32 curved Ward segments.\n');
}
build().catch(error => {console.error(error);process.exitCode=1;});
