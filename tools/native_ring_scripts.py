"""Localized, text-only native startup tutorial overrides for OpenMW.

OpenMW compiles SCPT.SCTX (ScriptManager::compile); legacy compiled SCDT is
retained byte-for-byte alongside SCHD/SCVR and is not the runtime source here.
This deliberately does not change ringAzuraScript or its one-time story spell.
"""
import re
from pathlib import Path

from build_ingredient_harvest_patch import Record, records, sub


SCRIPT_ID = 'chargen_ring_keley'
STUFF_SCRIPT_ID = 'chargenstuffroom'
DAGGER_SCRIPT_ID = 'chargendagger'
STATS_SCRIPT_ID = 'chargenstatssheet'
OFFICIAL_MASTERS = ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')
MESSAGES = {
    'ru': (
        'Теперь вам доступно меню Магии.',
        'Нажмите ^ActionMenuMode, чтобы открыть игровые меню, затем выберите заклинание в меню магии. '
        'Заклинания, допускающие быстрый каст, можно творить даже с оружием в руках. Клавиша назначается '
        'в настройках мода: Morrowind Requiem > Сотворение заклинаний > Quick Cast.',
        'Нажмите ^ActionMenuMode, чтобы открыть игровые меню, затем выберите заклинание в меню магии. '
        'Заклинания, допускающие быстрый каст, можно творить даже с оружием в руках. Кнопка назначается '
        'в настройках мода: Morrowind Requiem > Сотворение заклинаний > Quick Cast.',
        'Для обычного каста подготовьте магию клавишей ^ActionReadyMagic. Удерживайте кнопку атаки '
        'или назначенную клавишу быстрого каста до завершения подготовки заклинания. Разовое заклинание '
        'произносится при отпускании, а потоковое действует, пока вы удерживаете кнопку.',
        'Для обычного каста подготовьте магию кнопкой ^ActionReadyMagic. Удерживайте кнопку атаки '
        'или назначенную кнопку быстрого каста до завершения подготовки заклинания. Разовое заклинание '
        'произносится при отпускании, а потоковое действует, пока вы удерживаете кнопку.',
    ),
    'en': (
        'Your Magic menu is now available.',
        'Press ^ActionMenuMode to open the game menus, then select a spell in the Magic menu. '
        'Spells that support Quick Cast can also be cast with a weapon in hand. Assign its key '
        'in the mod settings: Morrowind Requiem > Spell Casting > Quick Cast.',
        'Press ^ActionMenuMode to open the game menus, then select a spell in the Magic menu. '
        'Spells that support Quick Cast can also be cast with a weapon in hand. Assign its button '
        'in the mod settings: Morrowind Requiem > Spell Casting > Quick Cast.',
        'For ordinary casting, ready magic with ^ActionReadyMagic. Hold the attack button or your '
        'assigned Quick Cast key until spell preparation finishes. Release to cast a one-shot spell; '
        'concentration spells work while you keep holding the button.',
        'For ordinary casting, ready magic with ^ActionReadyMagic. Hold the attack button or your '
        'assigned Quick Cast button until spell preparation finishes. Release to cast a one-shot spell; '
        'concentration spells work while you keep holding the button.',
    ),
}
BUTTON = {'ru': 'Готово', 'en': 'Done'}
MESSAGE = re.compile(r'(?im)^([ \t]*MessageBox[ \t]+)"([^"\r\n]*)"([ \t]+)"([^"\r\n]*)"')
STUFF_MESSAGE = re.compile(r'(?im)^([ \t]*MessageBox[ \t]+)"([^"\r\n]*)"([ \t]*,[ \t]*)"([^"\r\n]*)"')
LOCKPICK_MESSAGES = {
    'ru': 'Чтобы открывать обычные замки, нужен перк Мелкие хитрости из дерева Взлом. '
          'Исключение дает знак Башни. Откройте меню Перки и возьмите этот перк, '
          'если хотите взломать маленький сундук на полке. Наведитесь на запертый сундук или дверь и нажмите '
          '^ActionActivate. По умолчанию Requiem подберет отмычку из вашего инвентаря; в окне взлома ее можно сменить.',
    'en': 'Opening ordinary locks requires Cheap Tricks in the Lockpicking tree. The Tower birthsign is an exception. '
          'Open the Perks menu and take that perk if you want to pick the small chest on the shelf. '
          'Look at a locked chest or door and press ^ActionActivate. By default, Requiem selects '
          'a lockpick from your inventory; you can change it in the lockpicking window.',
}
STUFF_RU_MESSAGES = (
    'Еду можно съесть через меню снаряжения. Она дает указанные в описании эффекты. '
    'Эффект еды той же категории заменяет предыдущий. Сырое мясо может вызвать пищевое отравление.',
    'Еду можно съесть через меню снаряжения. Она дает указанные в описании эффекты. '
    'Эффект еды той же категории заменяет предыдущий. Сырое мясо может вызвать пищевое отравление.',
    'Светильники и факелы экипируются через меню снаряжения. Светильники и факелы используются '
    'ограниченное количество времени, после чего потухают.',
    LOCKPICK_MESSAGES['ru'],
    'Этот напиток - алкоголь. Выпить его можно через меню снаряжения. Алкоголь вызывает опьянение; '
    'чрезмерное употребление может привести к потере сознания.',
    'Письма и книги можно читать через меню снаряжения. Магические свитки нужно выбрать '
    'в меню магии и использовать как заклинания.',
    'Возьмите кинжал со стола: наведитесь на него и нажмите ^ActionActivate.',
    'Возьмите кинжал со стола: наведитесь на него и нажмите ^ActionActivate.',
)
STUFF_EN_MESSAGES = (
    'Eat food through the Inventory menu. Its effects are listed in its description. '
    'Food of the same category replaces the previous effect. Raw meat may cause food poisoning.',
    'Eat food through the Inventory menu. Its effects are listed in its description. '
    'Food of the same category replaces the previous effect. Raw meat may cause food poisoning.',
    'Equip lanterns and torches through the Inventory menu. They burn for a limited time before going out.',
    LOCKPICK_MESSAGES['en'],
    'This drink is alcohol. Drink it through the Inventory menu. Alcohol causes intoxication; '
    'drinking too much may make you lose consciousness.',
    'Read letters and books through the Inventory menu. Select magical scrolls in the Magic menu '
    'and use them like spells.',
    'Pick up the dagger on the table: look at it and press ^ActionActivate.',
    'Pick up the dagger on the table: look at it and press ^ActionActivate.',
)
DAGGER_MESSAGES = {
    'ru': (
        'Экипируйте кинжал через меню снаряжения.',
        'Экипируйте кинжал через меню снаряжения.',
        'Нажмите ^ActionReadyItem, чтобы достать оружие. В ближнем бою нажмите и отпустите кнопку атаки '
        'до конца замаха для обычного удара. Для силового удара удерживайте кнопку до полного замаха: '
        'удар последует автоматически. Силовой удар наносит больше урона и требует больше запаса сил.',
        'Нажмите ^ActionReadyItem, чтобы достать оружие. В ближнем бою нажмите и отпустите кнопку атаки '
        'до конца замаха для обычного удара. Для силового удара удерживайте кнопку до полного замаха: '
        'удар последует автоматически. Силовой удар наносит больше урона и требует больше запаса сил.',
    ),
    'en': (
        'Equip the dagger through the Inventory menu.',
        'Equip the dagger through the Inventory menu.',
        'Press ^ActionReadyItem to draw your weapon. In melee, release the attack button before the full '
        'wind-up for a normal attack. Hold it through the full wind-up for a power attack: the strike '
        'happens automatically. Power attacks deal more damage and require more Fatigue.',
        'Press ^ActionReadyItem to draw your weapon. In melee, release the attack button before the full '
        'wind-up for a normal attack. Hold it through the full wind-up for a power attack: the strike '
        'happens automatically. Power attacks deal more damage and require more Fatigue.',
    ),
}
STATS_MESSAGES = {
    'ru': (
        'Теперь у вас есть меню снаряжения: здесь вы можете видеть все, что несете с собой.',
        'Нажмите ^ActionMenuMode, чтобы открыть игровые меню. В меню снаряжения можно просмотреть '
        'свои предметы и экипировать оружие или броню.',
        'Нажмите ^ActionMenuMode, чтобы открыть игровые меню. В меню снаряжения можно просмотреть '
        'свои предметы и экипировать оружие или броню.',
    ),
    'en': (
        'Your Inventory menu is now available. It shows everything you are carrying.',
        'Press ^ActionMenuMode to open the game menus. Use the Inventory menu to view your items '
        'and equip weapons or armor.',
        'Press ^ActionMenuMode to open the game menus. Use the Inventory menu to view your items '
        'and equip weapons or armor.',
    ),
}


def script_id(record):
    if record.kind != b'SCPT':
        return None
    headers = [value for tag, value in record.fields if tag == 'SCHD']
    if len(headers) != 1 or len(headers[0]) != 52:
        raise ValueError('Expected one 52-byte native script header')
    return headers[0][:32].split(b'\0', 1)[0].decode('ascii').lower()


def localized_tutorial(record, english=False):
    """Replace the five message literals, preserving every other source byte."""
    if script_id(record) != SCRIPT_ID or record.flags & 0x20:
        raise ValueError('Unexpected or deleted native ring tutorial')
    sources = [value for tag, value in record.fields if tag == 'SCTX']
    if len(sources) != 1:
        raise ValueError('Expected one ring tutorial source')
    source = sources[0].decode('cp1251')
    messages = list(MESSAGE.finditer(source))
    if len(messages) != 5:
        raise ValueError('Expected the three original tutorial stages and two Xbox branches')
    # These variables and gates belong to chargen/Fargoth; this tool must not
    # accidentally replace a different script that happens to show five boxes.
    compact = re.sub(r'\s+', ' ', source.lower())
    for anchor in ('begin chargen_ring_keley', 'short state', 'short onpcadd',
                   'if ( chargenstate == -1 )', 'if ( menumode == 1 )',
                   'if ( state == 30 )', 'if ( onpcadd == 1 )',
                   'enablemagicmenu', 'set state to 10', 'set state to 20', 'set state to 30'):
        if anchor not in compact:
            raise ValueError('Unexpected ring tutorial control flow: ' + anchor)
    language = 'en' if english else 'ru'
    replacements = iter(MESSAGES[language])
    def replace(match):
        return match[1] + '"' + next(replacements) + '"' + match[3] + '"' + BUTTON[language] + '"'
    rewritten = MESSAGE.sub(replace, source).encode('cp1251')
    return Record(record.kind, b''.join(sub(tag, rewritten if tag == 'SCTX' else value)
                                      for tag, value in record.fields), record.unknown, record.flags)


def official_script(source, requested_id):
    """Resolve official master precedence without writing any source master."""
    source = Path(source)
    directory = source if source.is_dir() else source.parent
    if not (directory / OFFICIAL_MASTERS[0]).is_file():
        raise ValueError('Missing original Morrowind.esm script source')
    winning = None
    for name in OFFICIAL_MASTERS:
        path = directory / name
        if not path.is_file():
            continue
        found = [record for record in records(path)
                 if record.kind == b'SCPT' and script_id(record) == requested_id]
        if len(found) > 1:
            raise ValueError('Duplicate ' + requested_id + ' script in ' + name)
        if found:
            winning = found[0]
    if winning is None:
        raise ValueError('Expected one resolved official ' + requested_id + ' script')
    return winning


def read_ring_script_overrides(source, english=False):
    """Keep Tribunal's state5/GetButtonPressed gate rather than the older base."""
    return {SCRIPT_ID: localized_tutorial(official_script(source, SCRIPT_ID), english)}


def localized_stuff_tutorial(record, english=False):
    """Keep pickup gates and native acknowledgements; replace message text only."""
    if script_id(record) != STUFF_SCRIPT_ID or record.flags & 0x20:
        raise ValueError('Unexpected or deleted native training-room tutorial')
    sources = [value for tag, value in record.fields if tag == 'SCTX']
    if len(sources) != 1:
        raise ValueError('Expected one training-room tutorial source')
    source = sources[0].decode('cp1251')
    messages = list(STUFF_MESSAGE.finditer(source))
    compact = re.sub(r'\s+', ' ', source.lower())
    for anchor in ('begin chargenstuffroom', 'short donepick', 'if ( menumode == 1 )',
                   'if ( chargenstate == -1 )', 'if ( donepick == 0 )',
                   'if ( player->getitemcount, "pick_apprentice_01" >= 1 )', 'set donepick to 1'):
        if anchor not in compact:
            raise ValueError('Unexpected training-room tutorial control flow: ' + anchor)
    if len(messages) != len(STUFF_EN_MESSAGES):
        raise ValueError('Expected the original training-room messages')
    language = 'en' if english else 'ru'
    replacements = list(STUFF_EN_MESSAGES if english else STUFF_RU_MESSAGES)
    replacements = iter(replacements)
    def replace(match):
        return match[1] + '"' + next(replacements) + '"' + match[3] + '"' + BUTTON[language] + '"'
    rewritten = STUFF_MESSAGE.sub(replace, source).encode('cp1251')
    return Record(record.kind, b''.join(sub(tag, rewritten if tag == 'SCTX' else value)
                                      for tag, value in record.fields), record.unknown, record.flags)


def read_startup_script_overrides(source, english=False):
    """Extend the same owned tutorial writer, retaining all native timing."""
    overrides = read_ring_script_overrides(source, english)
    for rid, localize in ((STUFF_SCRIPT_ID, localized_stuff_tutorial),
                          (DAGGER_SCRIPT_ID, localized_dagger_tutorial),
                          (STATS_SCRIPT_ID, localized_stats_tutorial)):
        overrides[rid] = localize(official_script(source, rid), english)
    return overrides


def localized_dagger_tutorial(record, english=False):
    """Keep native pickup/equip/activation gates; teach discrete melee attacks."""
    if script_id(record) != DAGGER_SCRIPT_ID or record.flags & 0x20:
        raise ValueError('Unexpected or deleted native dagger tutorial')
    sources = [value for tag, value in record.fields if tag == 'SCTX']
    if len(sources) != 1:
        raise ValueError('Expected one dagger tutorial source')
    source = sources[0].decode('cp1251')
    compact = re.sub(r'\s+', ' ', source.lower())
    for anchor in ('begin chargendagger', 'short done', 'short onpcequip',
                   'if ( onactivate == 1 )', 'if ( onpcequip == 1 )',
                   'if ( done == 1 )', 'set done to 2', 'activate'):
        if anchor not in compact:
            raise ValueError('Unexpected dagger tutorial control flow: ' + anchor)
    if len(list(STUFF_MESSAGE.finditer(source))) != 4:
        raise ValueError('Expected the four original dagger messages')
    language = 'en' if english else 'ru'
    replacements = iter(DAGGER_MESSAGES[language])
    def replace(match):
        return match[1] + '"' + next(replacements) + '"' + match[3] + '"' + BUTTON[language] + '"'
    rewritten = STUFF_MESSAGE.sub(replace, source).encode('cp1251')
    return Record(record.kind, b''.join(sub(tag, rewritten if tag == 'SCTX' else value)
                                      for tag, value in record.fields), record.unknown, record.flags)


def localized_stats_tutorial(record, english=False):
    """Replace only inventory-availability/key instructions, keeping permission gates."""
    if script_id(record) != STATS_SCRIPT_ID or record.flags & 0x20:
        raise ValueError('Unexpected or deleted native inventory tutorial')
    sources = [value for tag, value in record.fields if tag == 'SCTX']
    if len(sources) != 1:
        raise ValueError('Expected one inventory tutorial source')
    source = sources[0].decode('cp1251')
    compact = re.sub(r'\s+', ' ', source.lower())
    for anchor in ('begin chargenstatssheet', 'short state', 'short onpcadd',
                   'if ( onactivate == 1)', 'enableinventorymenu',
                   'if ( onpcadd == 1 )', 'enableplayerfighting', 'enableplayermagic', 'set state to 20'):
        if anchor not in compact:
            raise ValueError('Unexpected inventory tutorial control flow: ' + anchor)
    if len(list(MESSAGE.finditer(source))) != 3:
        raise ValueError('Expected the three original inventory messages')
    language = 'en' if english else 'ru'
    replacements = iter(STATS_MESSAGES[language])
    def replace(match):
        return match[1] + '"' + next(replacements) + '"' + match[3] + '"' + BUTTON[language] + '"'
    rewritten = MESSAGE.sub(replace, source).encode('cp1251')
    return Record(record.kind, b''.join(sub(tag, rewritten if tag == 'SCTX' else value)
                                      for tag, value in record.fields), record.unknown, record.flags)
