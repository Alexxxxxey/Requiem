import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import os from 'node:os';
import { createRequire } from 'node:module';
import { pathToFileURL } from 'node:url';

const taskDir = '/tmp/requiem-enchant-comparison';
const inputPath = process.argv[2] ?? `${taskDir}/comparison.json`;
const outputPath = process.argv[3] ?? '/Users/aleksey/Code/Requiem/Requiem/docs/data/enchanting_comparison/enchanting_comparison_20261026.xlsx';
const input = JSON.parse(await fs.readFile(inputPath, 'utf8'));
const rows = Array.isArray(input) ? input : input.rows;
assert(Array.isArray(rows) && rows.length > 0, 'Expected nonempty comparison rows');
assert(new Set(rows.map(r => `${r.key}:${r.kind}`)).size === rows.length, 'Duplicate effect/kind rows');
// Use only the bundled runtime. Keep dependency resolution outside the repository.
const nodeModules = process.env.REQUIEM_WORKSPACE_NODE_MODULES ?? path.join(os.homedir(), '.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules');
const runtimeDir = path.join(taskDir, 'workbook');
await fs.mkdir(runtimeDir, {recursive:true});
try { await fs.symlink(nodeModules, path.join(runtimeDir,'node_modules'), 'dir'); }
catch(error) { if(error.code!=='EEXIST') throw error; }
assert.equal(await fs.realpath(path.join(runtimeDir,'node_modules')), await fs.realpath(nodeModules));
const requireBundled = createRequire(path.join(runtimeDir,'runtime.cjs'));
const {Workbook,SpreadsheetFile} = await import(pathToFileURL(requireBundled.resolve('@oai/artifact-tool')).href);
const crafted = JSON.parse(await fs.readFile(`${taskDir}/crafted.json`, 'utf8'));
const variants = new Map(crafted.variants.map(r => [`${r.key}:${r.kind}`, r]));
const kindName = k => ({weapon:'Оружие',armor:'Броня',clothing:'Одежда',staff:'Посох'}[k] ?? k ?? '');
const text = x => x == null ? '' : typeof x === 'string' ? x : Array.isArray(x) ? x.map(v=>typeof v==='string'?v:JSON.stringify(v)).join('; ') : JSON.stringify(x);
const num = x => typeof x === 'number' && Number.isFinite(x) ? x : null;
const itemText = x => x == null ? '' : typeof x === 'string' ? x : [x.name ?? x.itemName ?? x.id ?? x.recordId, x.id && x.name ? `(${x.id})` : null].filter(Boolean).join(' ');
const baseEvidenceText = x => !x || typeof x!=='object' ? itemText(x) : [itemText(x),x.capacity!=null?`вместимость ${x.capacity}`:null,x.soulPower!=null?`душа ${x.soulPower} [${x.soulId}]`:null].filter(Boolean).join('; ');
const sourceText = r => r.sourceIds ? text(r.sourceIds) : r.knownSource === true ? 'Есть обычный источник для изучения' : r.knownSource === false ? 'Нет подтверждённого обычного источника для изучения' : '';
const fixedRow = r => r.isFixed === true || ['active','staff','fixed'].includes(r.mode ?? variants.get(`${r.key}:${r.kind}`)?.mode) || r.kind === 'staff';
const numericRows = rows.filter(r => !fixedRow(r));
const fixedRows = rows.filter(fixedRow);
const wb = Workbook.create();
const main = wb.worksheets.add('Сила эффектов');
const fixed = wb.worksheets.add('Активные эффекты');
const evidence = wb.worksheets.add('Предметы и основы');
const ink = '#243241', dark = '#344B61', pale = '#F0F4F7', line = '#D6DFE5';
const headerRow = 11, firstRow = 12;

function styleSheet(sheet, lastCol, lastRow) {
  sheet.showGridLines = false;
  sheet.getRange(`A1:${lastCol}${lastRow}`).format = {
    font: {name:'Arial',size:10,color:ink}, verticalAlignment:'center',rowHeight:23,
  };
  sheet.getRange(`A${headerRow}:${lastCol}${headerRow}`).format = {
    fill:dark,font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},
    horizontalAlignment:'center',verticalAlignment:'center',wrapText:true,rowHeight:50,
    borders:{insideVertical:{style:'thin',color:'#FFFFFF'}},
  };
  sheet.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:ink};
  sheet.getRange(`A3:${lastCol}3`).format.borders={bottom:{style:'thin',color:line}};
  sheet.freezePanes.freezeRows(headerRow);
  sheet.freezePanes.freezeColumns(2);
}

const lastNumeric = firstRow + numericRows.length - 1;
styleSheet(main,'T',Math.max(lastNumeric,headerRow));
main.tabColor=dark;
main.getRange('A2').values=[['Зачарования: предметы мира и собственное создание']];
main.getRange('A4:B4').values=[['Сравнений в отчёте',rows.length]];
main.getRange('D4:E4').values=[['Числовых',numericRows.length]];
main.getRange('G4').values=[['Ниже обычного']];
main.getRange('H4').formulas=[[`=COUNTIFS(P${firstRow}:P${lastNumeric},"Ниже обычного")`]];
main.getRange('J4:K4').values=[['Активных',fixedRows.length]];
main.getRange('A6').values=[['Навык 5: первый перк зачарования. Навык 100: все перки. Использованы реальные доступные основы и души.']];
main.getRange('A7').values=[['Сравнивается сила одного эффекта на одном предмете. Максимум двух эффектов указан для каждого эффекта отдельно.']];
main.getRange('A8').values=[['Артефакты, квестовые и другие защищённые предметы показаны отдельно. Подсветка сравнивает крафт только с обычными.']];
main.getRange('A9').values=[['Снимок 26.10.2026. Расчёт предполагает изученную форму. Пустая ячейка означает отсутствие подходящего источника или результата.']];
main.getRange('A6:T9').format.font={name:'Arial',size:10,italic:true,color:'#526575'};
main.getRange(`A${headerRow}:P${headerRow}`).values=[[
  'Эффект','Снаряжение','Единица','В мире\nминимум','В мире\nмаксимум','Обычные\nминимум','Обычные\nмаксимум','Артефакты и\nособые\nмаксимум','Навык для\nдоступа','Навык 5\nминимум','Навык 5\nмаксимум','Навык 100\nминимум','Навык 100\nмаксимум','Два эффекта\nмакс. каждого','Мир / крафт\nобычные','Сравнение с\nобычным',
]];
main.getRange(`Q${headerRow}:T${headerRow}`).values=[['Лучшая основа','Предмет с максимумом','Источник для изучения','Краткое пояснение']];
const numericValues=numericRows.map(r=>[
  r.name,kindName(r.kind),r.unit ?? '',num(r.worldMin),num(r.worldMax),num(r.ordinaryMin),num(r.ordinaryMax),num(r.protectedMax),num(r.minimumSkill),num(r.lowMin),num(r.lowMax),num(r.highMin),num(r.highMax),num(r.dualMax),null,null,
]);
if(numericValues.length){
  main.getRange(`A${firstRow}:P${lastNumeric}`).values=numericValues;
  main.getRange(`Q${firstRow}:T${lastNumeric}`).values=numericRows.map(r=>{
    const note=text(r.shortNotes ?? r.notes);
    return [itemText(r.bestBase),itemText(r.worldMaxItem),r.knownSource===true?'Есть':r.knownSource===false?'Не найден':'',note.length>165?`${note.slice(0,162)}…`:note];
  });
  main.getRange(`O${firstRow}:P${lastNumeric}`).formulas=numericRows.map((r,i)=>{
    const n=firstRow+i;
    return [`=IF(AND(ISNUMBER(G${n}),ISNUMBER(M${n}),M${n}>0),G${n}/M${n},"")`,`=IF(AND(ISNUMBER(G${n}),ISNUMBER(M${n})),IF(M${n}<G${n},"Ниже обычного",IF(M${n}>G${n},"Выше обычного","На уровне")),"")`];
  });
  const table=main.tables.add(`A${headerRow}:T${lastNumeric}`,true,'EnchantStrength');
  table.style='TableStyleMedium2';table.showFilterButton=true;
  main.getRange(`D${firstRow}:N${lastNumeric}`).setNumberFormat('0');
  numericValues.forEach((r,i)=>r.forEach((value,j)=>{
    if(j>=3 && j<=13 && typeof value==='number' && !Number.isInteger(value))main.getCell(firstRow+i-1,j).setNumberFormat('0.00');
  }));
  main.getRange(`O${firstRow}:O${lastNumeric}`).setNumberFormat('0.0"x"');
  main.getRange(`D${firstRow}:O${lastNumeric}`).format.horizontalAlignment='right';
  main.getRange(`P${firstRow}:P${lastNumeric}`).conditionalFormats.addCustom(`AND(ISNUMBER($G${firstRow}),ISNUMBER($M${firstRow}),$M${firstRow}<$G${firstRow})`,{fill:'#FFF0DA',font:{bold:true,color:'#915F18'}});
  main.getRange(`P${firstRow}:P${lastNumeric}`).conditionalFormats.addCustom(`AND(ISNUMBER($G${firstRow}),ISNUMBER($M${firstRow}),$M${firstRow}>$G${firstRow})`,{fill:'#E8EEF8',font:{color:'#2F527B'}});
}
for(const [c,w] of Object.entries({A:40,B:17,C:30,D:11,E:11,F:11,G:11,H:15,I:11,J:11,K:11,L:11,M:11,N:13,O:12,P:20,Q:35,R:42,S:36,T:120}))main.getRange(`${c}1:${c}${Math.max(lastNumeric,headerRow)}`).format.columnWidth=w;

const lastFixed=firstRow+fixedRows.length-1;
styleSheet(fixed,'L',Math.max(lastFixed,headerRow));
fixed.getRange('A2').values=[['Активные зачарования и посохи']];
fixed.getRange('A5').values=[['Сила этих форм задаётся готовой механикой. Навык зачарования открывает доступ к форме и более сильным душам.']];
fixed.getRange('A6').values=[['Сравнивайте сам эффект, запас заряда и расход. Нулевое служебное значение маркера не является нулевой силой.']];
fixed.getRange('A7').values=[['Навык для доступа — самый ранний перк, при котором есть подходящая основа и душа. На максимуме — навык 100.']];
fixed.getRange('A8').values=[['Конкретные предметы, основы и ограничения перечислены на листе «Предметы и основы».']];
fixed.getRange(`A${headerRow}:L${headerRow}`).values=[['Эффект','Снаряжение','Навык для\nдоступа','Эффект в мире','Созданное зачарование','Заряд\nминимум','Заряд\nмаксимум','Расход\nза раз / с','Применение','Лучшая основа','Предмет с максимумом','Ключ эффекта']];
if(fixedRows.length){
  fixed.getRange(`A${firstRow}:L${lastFixed}`).values=fixedRows.map(r=>{
    const v=variants.get(`${r.key}:${r.kind}`), low=v?.atMinimumSkill, high=v?.atMaximumSkill;
    const profile=r.craftedProfile, channel=profile?.castType==='channel'||profile?.kind==='channel';
    const cost=channel?profile?.chargePerSecond:profile?.chargeCost;
    const use=channel?'Удержание, расход в секунду':profile?'Разовое использование':'Создание недоступно';
    return [r.name,kindName(r.kind),num(r.minimumSkill),text(r.foundSummary ?? r.worldDescription ?? r.notes),text(r.craftedSummary ?? r.craftedDescription ?? r.notes),num(r.minimumCharge ?? low?.minimumCharge),num(r.maximumCharge ?? high?.maximumCharge),num(cost),use,itemText(r.bestBase),itemText(r.worldMaxItem),r.key];
  });
  const table=fixed.tables.add(`A${headerRow}:L${lastFixed}`,true,'ActiveEnchantments');
  table.style='TableStyleMedium2';table.showFilterButton=true;
  fixed.getRange(`C${firstRow}:C${lastFixed}`).setNumberFormat('0');
  fixed.getRange(`F${firstRow}:H${lastFixed}`).setNumberFormat('0');
  fixed.getRange(`D${firstRow}:E${lastFixed}`).format.wrapText=true;
  fixed.getRange(`I${firstRow}:L${lastFixed}`).format.wrapText=true;
  fixedRows.forEach((r,i)=>{
    const lines=Math.ceil(Math.max(text(r.foundSummary).length,text(r.craftedSummary).length)/95);
    fixed.getRange(`A${firstRow+i}:L${firstRow+i}`).format.rowHeight=Math.max(66,Math.min(300,18*lines+8));
  });
}
for(const [c,w] of Object.entries({A:42,B:16,C:11,D:80,E:80,F:12,G:12,H:12,I:26,J:38,K:42,L:48}))fixed.getRange(`${c}1:${c}${Math.max(lastFixed,headerRow)}`).format.columnWidth=w;

const lastEvidence=firstRow+rows.length-1;
styleSheet(evidence,'H',lastEvidence);
evidence.getRange('A2').values=[['Предметы, основы и условия сравнения']];
evidence.getRange('A5').values=[['Данные: текущий каталог и правила зачарования Requiem, исходные записи Morrowind, Tribunal и Bloodmoon, разрешённые рецепты.']];
evidence.getRange('A6').values=[['Вместимость предметов переведена из нативных десятых долей. Уровни существ не подменяют фактическую силу захваченной души.']];
evidence.getRange('A7').values=[['Из примеров основ исключены уже зачарованные и защищённые предметы. Недоступные в мире записи не включены в диапазоны.']];
evidence.getRange(`A${headerRow}:H${headerRow}`).values=[['Эффект','Снаряжение','Предмет с минимумом','Предмет с максимумом','Лучшая основа','Условия и пояснения','Источники и идентификаторы','Ключ эффекта']];
evidence.getRange(`A${firstRow}:H${lastEvidence}`).values=rows.map(r=>[r.name,kindName(r.kind),itemText(r.worldMinItem),itemText(r.worldMaxItem),baseEvidenceText(r.bestBase),text(r.notes),sourceText(r),r.key]);
const et=evidence.tables.add(`A${headerRow}:H${lastEvidence}`,true,'EnchantEvidence');et.style='TableStyleMedium2';et.showFilterButton=true;
evidence.getRange(`C${firstRow}:H${lastEvidence}`).format.wrapText=true;
for(const [c,w] of Object.entries({A:42,B:16,C:64,D:64,E:54,F:110,G:90,H:48}))evidence.getRange(`${c}1:${c}${lastEvidence}`).format.columnWidth=w;
rows.forEach((r,i)=>{
  const chars=Math.max(text(r.notes).length/140,sourceText(r).length/115,itemText(r.worldMaxItem).length/82,baseEvidenceText(r.bestBase).length/70);
  evidence.getRange(`A${firstRow+i}:H${firstRow+i}`).format.rowHeight=Math.max(44,Math.min(300,20*Math.ceil(chars)));
});

// Real comparison formulas must change with their own inputs, then restore the snapshot.
if(numericRows.length){
  const sample=numericRows.findIndex(r=>num(r.ordinaryMax)!==null && num(r.highMax)!==null);
  if(sample>=0){
    const n=firstRow+sample, original=main.getRange(`M${n}`).values;
    main.getRange(`M${n}`).values=[[Number(numericRows[sample].ordinaryMax)+1]];
    assert.equal(main.getRange(`P${n}`).values[0][0],'Выше обычного','Comparison formula does not recalculate');
    main.getRange(`M${n}`).values=original;
  }
}
wb.recalculate();
const overview=await wb.inspect({kind:'table',range:`'Сила эффектов'!A11:P16`,include:'values,formulas',tableMaxRows:6,tableMaxCols:16,maxChars:7000});
console.log(overview.ndjson);
const errors=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:100},summary:'Formula error scan',maxChars:2000});
console.log(errors.ndjson);
await fs.mkdir(path.dirname(outputPath),{recursive:true});
const output=await SpreadsheetFile.exportXlsx(wb);await output.save(outputPath);
try { await fs.rename(`${outputPath}.inspect.ndjson`,path.join(runtimeDir,'export-inspect.ndjson')); }
catch(error) { if(error.code!=='ENOENT') throw error; }
const previews=[['Сила эффектов','A1:P17','strength'],['Активные эффекты','A1:E16','active'],['Предметы и основы','A1:F15','evidence']];
for(const [sheetName,range,name]of previews){
  const preview=await wb.render({sheetName,range,scale:1,format:'png'});
  await fs.writeFile(`${taskDir}/workbook/${name}.png`,new Uint8Array(await preview.arrayBuffer()));
}
await fs.writeFile(`${taskDir}/workbook/verification.json`,JSON.stringify({outputPath,rows:rows.length,numericRows:numericRows.length,fixedRows:fixedRows.length,previews:previews.map(x=>x[2]),errorScan:errors.ndjson},null,2));
console.log(JSON.stringify({outputPath,rows:rows.length,numericRows:numericRows.length,fixedRows:fixedRows.length}));
