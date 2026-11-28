#!/usr/bin/env python3
"""Read-only official armor access evidence; never infer frequency from names.

This is an authoring audit, not a runtime encounter simulator. Source master
records are read only; only the requested JSON report is written.
"""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import struct
import tempfile

from build_ingredient_harvest_patch import library_runner, records
from build_staff_records import ROOT, SOURCE, read_unenchanted_armor_config


def string(value):
    return value.split(b'\0', 1)[0].decode('cp1251', errors='replace')


def get(fields, tag, default=b''):
    return next((value for name, value in fields if name == tag), default)


def identifier(value):
    return string(value).lower()


def mentions(text, record_id):
    return re.search(r'(?<![a-z0-9_])' + re.escape(record_id) +
                     r'(?![a-z0-9_])', text.lower()) is not None


def awards(text, record_id):
    return any(re.search(r'player\s*->\s*additem\b', line.lower())
               and mentions(line, record_id) for line in text.splitlines())


def cells_summary(observations):
    # Duplicate CELL overrides are deliberately not treated as extra copies.
    return sorted({row['cell'] for row in observations})


def logic_snippet(text):
    """Keep script control flow and outcomes, omit long localized speeches."""
    useful = []
    pattern = re.compile(r'^(?:begin|end|if|elseif|else|endif|return|journal|set)\b|'
                         r'(?:additem|removeitem|modhealth|modcurrenthealth|enable|disable)\b',
                         re.IGNORECASE)
    for line in text.splitlines():
        line = line.strip()
        if line and not line.startswith(';') and pattern.search(line):
            useful.append(line)
    return useful


def config_prices():
    with tempfile.TemporaryDirectory(prefix='requiem-armor-rarity-') as directory:
        directory = Path(directory)
        target, source = directory / 'values.tsv', directory / 'export.lua'
        source.write_text('local c=dofile(%s)\nlocal f=assert(io.open(%s,"w"))\n'
                          'for id,v in pairs(assert(c.economy.armorValues))do '
                          'f:write(id,"\\t",v,"\\n")end\nf:close()\n' %
                          (json.dumps(str(ROOT / 'scripts/Requiem/balance_config.lua')),
                           json.dumps(str(target))))
        library_runner()(source, True)
        return {line.split('\t')[0]: int(line.split('\t')[1])
                for line in target.read_text().splitlines()}


def authoring_review():
    # Curated interpretation of the evidence below, not an automatic rarity score.
    return [
        {'ids': ['holy_tower_shield', 'spirit of indoril', 'helm of holy fire'],
         'interpretation': 'Generic armor lists plus temple item stock, not unique artifacts. Compare physical base plus actual effects; no rarity-driven strength buff.'},
        {'ids': ["azura's servant", "saint's shield"],
         'interpretation': 'Both have leveled merchant/container paths as well as fixed observations. Higher material quality and stronger combinations justify a premium; their names do not establish uniqueness.'},
        {'ids': ['demon helm', 'devil helm', 'fiend helm', 'demon cephalopod', 'devil cephalopod helm', 'demon mole crab', 'devil mole crab helm'],
         'interpretation': 'Ordinary leveled equipment with repeated stock paths. Price by the complete five-release bound-armor package and its actual extra trait; do not make any helmet an artifact solely from its demon/devil name.'},
        {'ids': ['lords_cuirass_unique'],
         'interpretation': 'Observed on Furius Acilius in Ebonheart Underground Caves. Legion dialogue temporarily transfers it; it is not solely a newly spawned late-quest gift. The major artifact package supports its higher price.'},
        {'ids': ['ebon_plate_cuirass_unique'],
         'interpretation': 'shrineAssarnibibi explicitly requires TT_AldSotha, TT_AldDaedroth, TT_BalUr and TT_DagonFel at100 and guards the one-time award with TT_Assarnibibi. Three defenses plus aura and verified quest gating justify the top cuirass tier.'},
        {'ids': ['dragonbone_cuirass_unique', 'cuirass_savior_unique'],
         'interpretation': 'Fixed container acquisitions in Mudan Central Vault and Tel Fyr Hall of Fyr; no generic item-list paths found. Retain strong artifact prices, without claiming a faction or player-level gate from placement alone.'},
        {'ids': ['helm_bearclaw_unique'],
         'interpretation': 'DaedraMalacath awards the helm at DA_Malacath60 and advances70. Health75/Stamina75 is already distinct; price improvement is sufficient.'},
        {'ids': ['daedric_helm_clavicusvile'],
         'interpretation': 'Observed on Sorkvild the Raven in Dagon Fel tower, no sale services or item-list path found. Speech30/Barter20 gives the approved artifact a clear specialist role without assuming this fixed encounter is late-game.'},
        {'ids': ['bloodworm_helm_unique'],
         'interpretation': 'Observed on crazy_batou in Maren Ancestral Tomb, no ordinary lists. Conjuration15/UndeadDuration50 is already specialized; price-only revaluation is sufficient.'},
        {'ids': ['gauntlet_fists_l_unique', 'gauntlet_fists_r_unique'],
         'interpretation': 'Both have fixed Ilunibi Soul Rattle placements, no ordinary lists. Current attack-speed10 and melee-damage15 remain distinct from ordinary gauntlets; equal artifact prices are defensible.'},
        {'ids': ['towershield_eleidon_unique', 'spell_breaker_unique'],
         'interpretation': 'Fixed Ibar-Dad and Bthuand placements, no ordinary lists. Price the actual guard healing/Health package and Requiem blocking Mirror respectively; no new native Reflect or automatic difficulty claim.'},
        {'ids': ['wraithguard', 'wraithguard_jury_rig'],
         'interpretation': 'Vivec B8_MeetVivec50 award and Yagrum CX_BackPath alternatives are confirmed in INFO. Their special tool-protection and back-path penalty scripts remain material value/context; no script or quest edits are part of this pass.'},
        {'ids': ['indoril_almalexia_cuirass', 'indoril_almalexia_helmet', 'indoril_almalexia_boots', 'indoril_almalexia_greaves', 'indoril_almalexia_gauntlet_l', 'indoril_almalexia_gauntlet_r', 'indoril_almalexia_shield'],
         'interpretation': 'The ordinary Her Hand armor is carried by six observed NPC identities (shield by five), not one unique artifact. Preserve the strong base material and authored bonuses; add explicit effect prices rather than strengthening every faction piece.'},
        {'ids': ['gauntlet_of_glory_left', 'gauntlet_of_glory_right'],
         'interpretation': 'Lalatia Varian awards both after Carecalmo/Meryaran in IC28_Urjorad55. Shield15 and H2H5 already exceed their ordinary comparator effects; a substantial price correction does not require another damage buff.'},
        {'ids': ['erur_dan_cuirass_unique', 'conoon_chodala_boots_unique'],
         'interpretation': 'Incarnate ghosts explicitly award these with A2_6_Erur-Dan100 and A2_6_Conoon100. Their regeneration or speed/Stamina packages deserve named-reward premiums over the inherited plain model value.'},
        {'ids': ['shadow_shield', 'shield of the undaunted', 'mountain spirit'],
         'interpretation': 'Fixed Kogoruhn placement, MS_WhiteGuar80 exchange reward and Ashu-Ahhe inventory respectively. Preserve their different effect packages and price above the plain shields/cuirass; this does not prove all three are endgame artifacts.'},
        {'ids': ['cephalopod_helm_htnk', 'imperial_helm_frald_uniq'],
         'interpretation': 'Confirmed HT_NchuleftKey100 Telvanni and IL_ProtectEntius100 Legion rewards. Current specialist bonuses justify revaluation above inherited plain helmet prices; their quest identity alone does not require stronger mechanics.'},
        {'ids': ['icecap_unique', 'silver_helm_uvenim'],
         'interpretation': 'Icecap is awarded for curing Hisin, including a Cure Common Disease potion path; the Uvenim helm is taken from Bels and turned in during MS_Warlords. Do not assume every named helmet is a late-game reward or buff these ordinary effect magnitudes unnecessarily.'},
        {'ids': ['bm bear helmet eddard', 'bm bear helmet_ber', 'bm wolf helmet_heartfang', 'wolfwalkers'],
         'interpretation': 'Eddard Barrow chest, Gronn berserker, BM_Trial verdict award and Skjoldr inventory are separate fixed access contexts. Strong authored bonuses deserve prices beyond the plain bear/wolf base; their original nominal values are not evidence of commonness.'},
        {'ids': ['bm_wolf_cuirass_snow', 'bm_bear_cuirass_snow', 'indoril_almalexia_pauldron_l', 'indoril_almalexia_pauldron_r'],
         'interpretation': 'Snow pieces have explicit Brynjolfr order-completion awards and Requiem recipes; Hand pauldrons retain faction distribution. Removed enchantments must not retain a magical rarity surcharge.'},
        {'ids': ['ebony_shield_auriel', 'ebony_shield_auriel_x', 'dwemer_shield_battle_unique'],
         'interpretation': 'Auriel is plain, held by Drelyne Llenim, with a museum conversion proxy; same AR and greater mass than ordinary ebony make its old fourfold price premium questionable. Dwemer Battle Shield is a TR_Blade45 quest gift dismantled into the ordinary shield plus BLADEPIECE_03 at50; its story-object premium is distinct from magical power.'},
        {'ids': ['veloths_shield', 'gauntlet_horny_fist_r'],
         'interpretation': 'No acquisition found in this source scan. Treat as possibly unused/unknown and use comparable effect pricing; missing observations are not high-rarity evidence.'},
    ]


def audit():
    paths = [SOURCE.with_name(name) for name in
             ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    winning, scripts, dialogue, placement = {}, {}, {}, defaultdict(list)
    topic = ''
    for path in paths:
        for record in records(path):
            fields, kind = record.fields, record.kind
            if kind in (b'ARMO', b'NPC_', b'CREA', b'CONT', b'LEVI'):
                winning[kind, identifier(get(fields, 'NAME'))] = record, path.name
            elif kind == b'CELL':
                cell = string(get(fields, 'NAME'))
                data = get(fields, 'DATA')
                if not cell:
                    xyz = struct.unpack('<Iii', data) if len(data) == 12 else None
                    cell = 'Exterior ' + str(xyz[1:] if xyz else '?')
                ref = None
                for name, value in fields:
                    if name == 'FRMR':
                        ref = {'cell': cell, 'source': path.name}
                    elif ref is not None and name == 'NAME':
                        ref['recordId'] = identifier(value)
                    elif ref is not None and name == 'DELE':
                        ref['deleted'] = True
                    elif ref is not None and name == 'DATA':
                        if 'recordId' in ref and not ref.get('deleted'):
                            placement[ref['recordId']].append(ref)
                        ref = None
            elif kind == b'SCPT':
                script_id = identifier(get(fields, 'SCHD')[:32])
                scripts[script_id] = {'source': path.name,
                                      'text': string(get(fields, 'SCTX'))}
            elif kind == b'DIAL':
                topic = string(get(fields, 'NAME'))
            elif kind == b'INFO':
                info_id = identifier(get(fields, 'INAM'))
                dialogue[topic, info_id] = {
                    'source': path.name, 'topic': topic, 'id': info_id,
                    'speaker': identifier(get(fields, 'ONAM')),
                    'result': string(get(fields, 'BNAM')),
                    'conditionIdentifiers': [string(value) for name, value in fields
                                             if name == 'SCVR']}

    inventory, lists, list_definitions = defaultdict(list), defaultdict(list), {}
    armor = {}
    for (kind, rid), (record, source) in winning.items():
        fields = record.fields
        if kind == b'ARMO':
            armor_type, weight, value, health, capacity, ar = struct.unpack(
                '<ifiiii', get(fields, 'AODT'))
            armor[rid] = {'source': source, 'name': string(get(fields, 'FNAM')),
                          'type': armor_type,
                          'sourceEnchantment': identifier(get(fields, 'ENAM')),
                          'attachedScript': identifier(get(fields, 'SCRI'))}
        elif kind in (b'NPC_', b'CREA', b'CONT'):
            holder = {'id': rid, 'kind': kind.decode(), 'source': source,
                      'observedCells': cells_summary(placement[rid])}
            if kind == b'NPC_':
                npdt, aidt = get(fields, 'NPDT'), get(fields, 'AIDT')
                holder['nativeSourceLevel'] = struct.unpack_from('<h', npdt)[0]
                holder['servicesRaw'] = struct.unpack_from('<I', aidt, 8)[0] if len(aidt) == 12 else None
                holder['faction'] = identifier(get(fields, 'ANAM'))
            for name, value in fields:
                if name == 'NPCO':
                    count = struct.unpack_from('<i', value)[0]
                    inventory[identifier(value[4:])].append(dict(holder, count=count))
        elif kind == b'LEVI':
            flags = struct.unpack('<I', get(fields, 'DATA'))[0]
            chance_none = get(fields, 'NNAM', b'\0')[0]
            definition = {'source': source, 'flagsRaw': flags,
                          'chanceNone': chance_none, 'items': []}
            item = None
            for name, value in fields:
                if name == 'INAM':
                    item = identifier(value)
                elif name == 'INTV' and item is not None:
                    level = struct.unpack('<H', value)[0]
                    definition['items'].append({'id': item, 'minimumPlayerLevel': level})
                    lists[item].append({'listId': rid, 'minimumPlayerLevel': level})
                    item = None
            list_definitions[rid] = definition

    def ancestors(rid, seen=()):
        if rid in seen:
            return []
        found = []
        for entry in lists[rid]:
            found.append(entry)
            found.extend(ancestors(entry['listId'], seen + (rid,)))
        # Keep exact edges; graph nesting is reconstructed from shared definitions.
        return list({(x['listId'], x['minimumPlayerLevel']): x for x in found}.values())

    prices = config_prices()
    cleared = read_unenchanted_armor_config()
    bound = {rid for rid in armor if rid.startswith('bound_')}
    source_enchanted = {rid for rid in armor if armor[rid]['sourceEnchantment']}
    reviewed = source_enchanted - set(cleared) - bound
    assert reviewed <= set(prices), 'Reviewed armor is missing explicit prices'
    assert set(prices) <= set(armor), 'Price scope contains a nonofficial source'
    aliases = {rid: ('boots of blinding speed[unique]' if rid == 'boots of blinding speed_x'
                     else rid[:-2]) for rid in armor
               if rid.endswith('_x') and armor[rid]['attachedScript'].startswith('museum')}
    plain = {'ebony_shield_auriel', 'ebony_shield_auriel_x', 'dwemer_shield_battle_unique',
             'silver_dukesguard_cuirass', 'redoran_master_helm', 'dust_adept_helm',
             'gondolier_helm', 'silver_helm', 'silver_cuirass', 'nordic_iron_helm',
             'nordic_iron_cuirass', 'trollbone_helm', 'trollbone_cuirass', 'trollbone_shield'}
    evidence, used_lists = {}, set()

    def describe(rid):
        row = dict(armor[rid])
        row['observedCells'] = cells_summary(placement[rid])
        row['inventoryHolders'] = inventory[rid]
        row['listEdges'] = sorted(ancestors(rid), key=lambda x: (x['listId'], x['minimumPlayerLevel']))
        used_lists.update(x['listId'] for x in row['listEdges'])
        references, award_refs, museum_refs = [], [], []
        for sid, script in scripts.items():
            if not mentions(script['text'], rid) and sid != row['attachedScript']:
                continue
            ref = 'SCPT:' + sid
            evidence[ref] = {'kind': 'SCPT', 'source': script['source'], 'id': sid,
                             'logicSnippet': logic_snippet(script['text'])}
            references.append(ref)
            if sid.startswith('museum'):
                museum_refs.append(ref)
            elif awards(script['text'], rid):
                award_refs.append(ref)
        for (topic_name, info_id), info in dialogue.items():
            if not mentions(info['result'], rid):
                continue
            ref = 'INFO:' + info_id
            evidence[ref] = dict(info, kind='INFO')
            references.append(ref)
            if awards(info['result'], rid):
                award_refs.append(ref)
        row['evidenceRefs'] = references
        row['playerAwardRefs'] = award_refs
        row['museumConversionRefs'] = museum_refs
        if rid in prices:
            row['authoredValueAtAudit'] = prices[rid]
        if rid in aliases:
            row['museumAliasOf'] = aliases[rid]
            row['accessInterpretation'] = 'Museum conversion proxy; do not count as independent artifact acquisition.'
        elif row['listEdges']:
            row['accessInterpretation'] = 'Leveled-list distribution exists; inspect graph and holders, not item name, for access.'
        elif award_refs:
            row['accessInterpretation'] = 'Verified scripted/dialogue player award; inspect referenced logic for gates and repeatability.'
        elif row['observedCells'] or row['inventoryHolders']:
            row['accessInterpretation'] = 'Fixed-placement/holder observation; not proof of uniqueness, difficulty or availability for purchase.'
        else:
            row['accessInterpretation'] = 'No source acquisition found by this scan; possibly unused. Do not interpret missing evidence as high rarity.'
        return row

    cohorts = {'reviewedEnchanted': {rid: describe(rid) for rid in sorted(reviewed)},
               'removedEnchantments': {rid: describe(rid) for rid in sorted(cleared)},
               'specialUnenchanted': {rid: describe(rid) for rid in sorted(plain)}}
    referenced_lists = {rid: dict(list_definitions[rid], inventoryHolders=inventory[rid],
                                  observedCells=cells_summary(placement[rid]))
                        for rid in sorted(used_lists)}
    return {'status': 'READ-ONLY SOURCE AUDIT; native gameplay and encounter frequency UNTESTED',
            'method': {
                'scope': 'Winning Morrowind/Tribunal/Bloodmoon armor and source actor/container/item-list records. No TD/OAAB access inference.',
                'rarityPolicy': 'No rarity inferred from price, name, flags or one observed holder. No blanket artifact multiplier.',
                'cellLimit': 'Distinct CELL names are observed source locations, not winning placed-copy counts; CELL overrides are not a playthrough-frequency simulation.',
                'inventoryLimit': 'NPC inventory is not automatically merchant stock. Negative NPCO counts indicate restock candidates. Test holders remain explicitly named, not acquisition claims.',
                'listLimit': 'minimumPlayerLevel comes from LEVI INTV. rankN in a list name is not evidence of a faction rank requirement; graph edges are not probabilities.',
                'levelLimit': 'nativeSourceLevel is official-source metadata; Requiem actor rebalance can override it. It is not a claim about current enemy difficulty.',
                'scriptLimit': 'Shared evidence stores INFO result snippets and SCPT control flow. INFO condition identifiers omit numeric comparison values; do not reconstruct exact conditions from identifiers alone.',
                'economyLimit': 'Museum scripted donation gold, NPC stock, quests, source masters and combat access are unchanged by this report.'},
            'sourceHashes': {path.name: hashlib.sha256(path.read_bytes()).hexdigest() for path in paths},
            'counts': {'officialArmor': len(armor), 'sourceEnchanted': len(source_enchanted),
                       'reviewedEnchanted': len(reviewed), 'removedEnchantments': len(cleared),
                       'systemBoundTemplates': len(bound), 'museumAliasesIncludingUnenchantedAuriel': len(aliases),
                       'specialUnenchanted': len(plain)},
            'museumAliases': aliases, 'authoringReview': authoring_review(),
            **cohorts, 'itemLists': referenced_lists,
            'evidence': dict(sorted(evidence.items()))}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path,
                        default=ROOT / 'docs/data/morrowind_armor/armor_rarity_20261026.json')
    args = parser.parse_args()
    result = audit()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n')
    print(json.dumps(result['counts'], ensure_ascii=False))
    print(args.output)


if __name__ == '__main__':
    main()
