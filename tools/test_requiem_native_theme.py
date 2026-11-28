#!/usr/bin/env python3
"""Check the optional native theme's real MyGUI/VFS contracts, without the game.

The pinned OpenMW layout inputs are contract fixtures, not screenshots. Passing
these checks does not establish native rendering, input or font-scale acceptance.
Use --installed-extenders for a separate read-only audit of the active extenders'
texture consumers. Their own opacity and text colours are deliberately inherited.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import struct
import xml.etree.ElementTree as ET

import package_test


ROOT = Path(__file__).resolve().parents[1]
THEME = ROOT / "optional/requiem_ui"
SURFACES = {
    "openmw_container_window.layout",
    "openmw_inventory_window.layout", "openmw_dialogue_window.layout",
    "openmw_itemselection_dialog.layout", "openmw_loading_screen.layout",
    "openmw_map_window.layout", "openmw_merchantrepair.layout",
    "openmw_spell_buying_window.layout", "openmw_spell_window.layout",
    "openmw_stats_window.layout", "openmw_trade_window.layout",
    "openmw_trainingwindow.layout", "openmw_travel_window.layout",
}
SERVICE_LAYOUTS = {
    'openmw_trainingwindow.layout', 'openmw_merchantrepair.layout', 'openmw_travel_window.layout',
    'openmw_spell_buying_window.layout', 'openmw_itemselection_dialog.layout',
}
VISUAL_PROPERTIES = {
    "Colour", "TextColour", "TextShadowColour", "TextShadow", "FontName",
    "FontHeight", "TextAlign", "ImageTexture", "ImageCoord", "ImageRect",
}


def parse(path):
    return ET.fromstring(path.read_bytes())


def properties(element):
    return {p.get("key"): p.get("value") for p in element.findall("Property")}


def signature(element, *, skin=False):
    """Keep native widget identity, geometry, flags, slots and child ordering.

    Skins may change drawing (BasisSkin), colours and texture references. Actual
    widget/Child trees and resource identities still have to match the baseline.
    """
    if skin and element.tag == "BasisSkin":
        return None
    if skin and element.tag == "Property" and element.get("key") in VISUAL_PROPERTIES:
        return None
    attributes = dict(element.attrib)
    attributes.pop("skin", None)
    if skin:
        attributes.pop("texture", None)
    children = [signature(child, skin=skin) for child in element]
    return element.tag, tuple(sorted(attributes.items())), tuple(c for c in children if c is not None)


def required_nodes(root, tag="Widget"):
    return Counter((node.get("name"), node.get("type")) for node in root.iter(tag)
                   if node.get("name"))


def check_dialogue(root):
    by_name = {node.get("name"): node for node in root.iter("Widget")}
    expected = {
        "_Main": "Window", "Disposition": "ProgressBar", "DispositionText": "TextBox",
        "TopicsList": "MWList", "ByeButton": "Button", "VScroll": "ScrollBar",
        "History": "BookPage",
    }
    assert {name: by_name[name].get("type") for name in expected} == expected
    for name in ("Disposition", "DispositionText"):
        props = properties(by_name[name])
        assert props.get("Visible") == "false" and props.get("Alpha") == "0", name
    assert by_name["Disposition"].get("position") == "-1000 -1000 1 1"
    parents = {child: parent for parent in root.iter() for child in parent}
    clip = parents[by_name["TopicsList"]]
    assert clip.get("name") == "RequiemDialogueTopicsClip"
    assert rect(by_name["TopicsList"])[:2] == (0, -24), "Keep the existing Persuasion-only clipping offset"
    assert by_name["TopicsList"].get("align") == "Stretch", "Native MWList.adjustSize does not resize the outer list"
    assert properties(by_name["ByeButton"]).get("Caption") == "#{sGoodbye}"
    assert parents[by_name["ByeButton"]] == by_name["_Main"], "Goodbye belongs to the bottom action row, outside topics"
    assert by_name["ByeButton"].get("align") == "Bottom HCenter"
    baseline = required_nodes(parse(ROOT / "mygui/openmw_dialogue_window.layout"))
    own_panels = Counter(("RequiemDialogue" + name, "Widget") for name in (
        "TopicsPanel", "TopicsClip", "HistoryPanel", "HistoryViewport"))
    decorations = Counter({('RequiemGoodbyeShortcutFrame', 'ImageBox'): 1,
                           ('RequiemGoodbyeShortcutLabel', 'TextBox'): 1})
    assert required_nodes(root) == baseline + own_panels + decorations


def check_persuasion_hit_target(root):
    bar = root.find(".//Widget[@name='Disposition']")
    listing = root.find(".//Widget[@name='TopicsList']")
    assert properties(bar)["Alpha"] == "0" and rect(bar)[1] < -100
    clip = next(parent for parent in root.iter("Widget") if listing in list(parent))
    mask = clip.find("Widget[@name='RequiemPersuasionHitMask']")
    assert clip.findall("Widget")[-1] is mask and mask.get("type") == "AutoSizedEditBox"
    flags = properties(mask)
    assert flags["Caption"] == "#{sPersuasion}" and flags["Alpha"] == "0"
    assert flags["NeedMouse"] == "true" and flags["NeedKey"] == "false"
    # The engine moves the list down by bar.height+5 and MW_SimpleList adds
    # a 3 px client inset. The first real row starts after font height + 2.
    first_y = rect(listing)[1] + rect(bar)[3] + 5 + 3
    assert rect(mask)[2] == rect(clip)[2] and mask.get("align") == "Left Top"
    for font_height in range(12, 19):
        service_y = first_y + font_height + 2
        # MyGUI includes a widget's bottom edge in pointer hit testing.
        assert rect(mask)[1] + font_height == service_y - 1


def rect(element):
    return tuple(map(int, element.get("position", element.get("offset", "")).split()))


def aligned_rect(element, before, after):
    """Apply native MyGUI edge/stretch anchors, independently of the generator."""
    x, y, width, height = rect(element)
    flags = set(element.get("align", "").split())
    dw, dh = after[0] - before[0], after[1] - before[1]
    if "Stretch" in flags or "HStretch" in flags:
        width += dw
    elif "Right" in flags:
        x += dw
    elif "HCenter" in flags or "Center" in flags:
        x += dw // 2
    if "Stretch" in flags or "VStretch" in flags:
        height += dh
    elif "Bottom" in flags:
        y += dh
    elif "VCenter" in flags or "Center" in flags:
        y += dh // 2
    return x, y, width, height


def check_dialogue_panels(root, resources):
    main = root.find("Widget")
    assert main.get("skin") == "RequiemUI_DialogueWindow"
    skin = resources[main.get("skin")]
    stock = resources["MW_Window"]
    assert not skin.findall("BasisSkin") and not skin.get("texture"), "The root must not paint a common panel"
    assert not any(child.get("skin") == "BlackBG" for child in skin.findall("Child"))
    assert "Alpha" not in properties(skin) and "Alpha" not in properties(main), "Do not fade the native contents"
    client = next(child for child in skin.findall("Child") if child.get("name") == "Client")
    stock_client = next(child for child in stock.findall("Child") if child.get("name") == "Client")
    assert signature(client) == signature(stock_client) and client.get("skin") == ""
    caption = next(child for child in skin.findall("Child") if child.get("name") == "Caption")
    assert caption.get("type") == "WindowCaption" and caption.get("skin") == "MW_Caption"
    assert "Caption" not in properties(caption), "The native speaker title must supply the NPC name"
    assert {child.get("name") for child in resources["MW_Caption"].findall("Child")} == {"Left", "Right", "Client"}

    def resize_actions(resource):
        return Counter(signature(child) for child in resource.findall("Child")
                       if child.get("name") == "Action" and properties(child).get("Scale") != "1 1 0 0")
    assert resize_actions(skin) == resize_actions(stock), "Keep every native resize action/edge"
    drag = [child for child in skin.findall("Child")
            if child.get("name") == "Action" and properties(child).get("Scale") == "1 1 0 0"]
    assert len(drag) == 1 and properties(drag[0])["SupportDoubleClick"] == "1"
    assert rect(drag[0]) == rect(caption) and drag[0].get("align") == caption.get("align")

    named = {node.get("name"): node for node in root.iter("Widget") if node.get("name")}
    backgrounds = [node for node in root.iter("Widget") if node.get("skin") == "BlackBG"]
    assert {node.get("name") for node in backgrounds} == {
        "RequiemDialogueTopicsPanel", "RequiemDialogueHistoryPanel"}, "Exactly two separate backgrounds"
    for node in root.iter("Widget"):
        if node.get("name") not in {"Disposition", "DispositionText", "RequiemPersuasionHitMask",
                                    "RequiemGoodbyeShortcutFrame"}:
            assert properties(node).get("Alpha", "1") == "1", "Content must not inherit a translucent panel alpha"
    list_skin = resources[named["TopicsList"].get("skin")]
    assert list_skin.get("name") == "RequiemUI_DialogueTopics"
    assert not list_skin.findall("BasisSkin") and not list_skin.get("texture")
    assert all(not child.get("skin") for child in list_skin.findall("Child")), "Topics must not receive a second fill"
    native_list = resources["MW_SimpleList"]
    assert signature(list_skin, skin=True)[2] == signature(native_list, skin=True)[2], "Retain native list Client/row contract"

    skin_size = tuple(map(int, skin.get("size").split()))
    design_size = rect(main)[2:]
    design_client = aligned_rect(client, skin_size, design_size)
    minimum = tuple(map(int, properties(main)["MinSize"].split()))
    samples = {minimum, design_size, (840, 450), (1000, 500), (1344, 720)}

    def right(box): return box[0] + box[2]
    def bottom(box): return box[1] + box[3]
    def contains(outer, inner):
        return outer[0] <= inner[0] and outer[1] <= inner[1] and right(inner) <= right(outer) and bottom(inner) <= bottom(outer)

    for size in samples:
        actual_client = aligned_rect(client, skin_size, size)
        boxes = {}
        def visit(parent, before, after, origin):
            for child in parent.findall("Widget"):
                box = aligned_rect(child, before, after)
                absolute = (origin[0] + box[0], origin[1] + box[1], box[2], box[3])
                if child.get("name"):
                    boxes[child.get("name")] = absolute
                visit(child, rect(child)[2:], box[2:], absolute[:2])
        visit(main, design_client[2:], actual_client[2:], actual_client[:2])
        topics = boxes["RequiemDialogueTopicsPanel"]
        history = boxes["RequiemDialogueHistoryPanel"]
        clip = boxes["RequiemDialogueTopicsClip"]
        paragraph = boxes["RequiemDialogueHistoryViewport"]
        scrollbar = boxes["VScroll"]
        title = aligned_rect(caption, skin_size, size)
        assert contains(actual_client, topics) and contains(actual_client, history), size
        assert right(history) + 16 <= topics[0] and history[1] > topics[1], size
        goodbye = boxes["ByeButton"]
        assert bottom(topics) == bottom(history) < goodbye[1], size
        assert contains(actual_client, goodbye) and bottom(goodbye) == bottom(actual_client), size
        assert abs(goodbye[0] * 2 + goodbye[2] - actual_client[0] * 2 - actual_client[2]) <= 2, size
        assert title[0] == topics[0] and title[2] == topics[2] and bottom(title) <= topics[1], size
        assert contains(topics, clip) and bottom(clip) < goodbye[1], size
        listing = boxes["TopicsList"]
        assert listing[0] == clip[0] and listing[1] == clip[1] - 24, size
        assert right(listing) == right(clip) and bottom(listing) == bottom(clip), "Clipped list must resize to the viewport"
        assert contains(history, paragraph) and contains(paragraph, scrollbar), size
        assert right(scrollbar) == right(paragraph) and scrollbar[1] == paragraph[1], size
        assert bottom(scrollbar) == bottom(paragraph), size
        assert boxes["History"] == paragraph, "Native history starts at the viewport before dynamic book layout"
        # Native updateHistory shrinks the book width on the right when needed,
        # then scrolls its potentially tall body inside the fixed parent viewport.
        visible_book_width = paragraph[2] - scrollbar[2]
        assert visible_book_width >= 200 and paragraph[0] + visible_book_width == scrollbar[0], size
    print("PASS: split dialogue panels and centered Goodbye footer, native caption/drag/resize and five viewport sizes")


def check_goodbye_action(root, resources):
    from build_requiem_native_theme import read_config
    cfg = read_config()
    button = root.find(".//Widget[@name='ByeButton']")
    assert button.get('type') == 'Button' and properties(button)['Caption'] == '#{sGoodbye}'
    assert button.get('skin') == 'RequiemUI_GoodbyeAction'
    action = resources[button.get('skin')]
    width, height = map(int, action.get('size').split())
    assert (width, height) == rect(button)[2:]
    assert not action.get('texture'), 'The action label must not have a filled/button frame texture'
    assert [basis.get('type') for basis in action.findall('BasisSkin')] == ['SimpleText']
    assert properties(action)['NeedKey'] == 'true', 'Retain native button focus'
    assert properties(action)['FontHeight'] == str(cfg['dialogue']['actionTextSize'])
    assert properties(action)['TextShadow'] == 'true'
    # MyGUI3.4.3 Widget::initialiseWidgetSkinBase stores ResourceSkin Child
    # Property values as user strings; it does not apply Caption/ImageTexture/
    # NeedMouse there. Layout Widget properties go through setProperty instead.
    assert not action.findall('Child'), 'Visual shortcut properties must not be inert skin-child user strings'
    children = {child.get('name'): child for child in button.findall('Widget')}
    assert set(children) == {'RequiemGoodbyeShortcutFrame', 'RequiemGoodbyeShortcutLabel'}
    frame, key = children['RequiemGoodbyeShortcutFrame'], children['RequiemGoodbyeShortcutLabel']
    assert frame.get('type') == 'ImageBox' and key.get('type') == 'TextBox'
    assert "Escape='Esc'" in (ROOT / 'scripts/Requiem/loadout_action_hints.lua').read_text(), 'Use the shared readable Escape label'
    assert all(node.get('align') == 'Left VCenter' for node in children.values())
    shared = 'textures/Requiem/ui/interaction_key_frame.png'
    assert properties(frame)['ImageTexture'].replace('\\', '/') == shared
    assert shared in package_test.collect_files() and (ROOT / shared).is_file()
    colours = (properties(frame)['Colour'], properties(key)['TextColour'])
    for value in colours:
        rgb = tuple(map(float, value.split()))
        assert len(rgb) == 3 and rgb == cfg['selectedTextColor'], 'Layout colours must be resolved shared RGB, not skin macros'
    from test_native_class_name_layout import check_native_colour_parser
    check_native_colour_parser(colours)
    assert properties(frame)['Alpha'] == '0.88'
    assert properties(key)['Caption'] == 'Esc' and properties(key)['TextAlign'] == 'Center'
    assert properties(key)['FontHeight'] == str(cfg['contextPrompt']['keyTextSize'])
    for child in children.values():
        assert properties(child)['NeedMouse'] == properties(child)['NeedKey'] == 'false', 'Key decoration must not intercept native input'
    assert rect(frame) == rect(key)
    x, y, key_width, key_height = rect(frame)
    assert key_height == cfg['contextPrompt']['keySize'] and key_width == max(key_height, len('Esc') * 8 + 12)
    assert x == 0 and abs(y * 2 + key_height - height) <= 1
    text = action.find('BasisSkin')
    tx, ty, tw, th = rect(text)
    assert tx == key_width + cfg['contextPrompt']['keyGap'] and ty == 0 and th == height and tx + tw == width
    states = {state.get('name'): state.get('colour') for state in text.findall('State')}
    assert states['normal'] != states['normal_checked'] and states['normal'] != states['disabled']
    assert states['normal_checked'] == states['highlighted'], 'Native keyboard/gamepad selection must remain visible'
    print('PASS: native Goodbye button reuses the interaction keyframe, typography and borderless action style; native focus and hit target retained')


def check_service_layout(name, old, new):
    main = new.find('Widget')
    assert main.get('skin') == 'RequiemUI_ServiceWindow'
    assert main.get('layer') == old.find('Widget').get('layer')
    _, _, width, height = rect(main)
    min_w, min_h = map(int, properties(main)['MinSize'].split())
    assert 240 <= min_w <= width and 150 <= min_h <= height
    widgets = main.findall('Widget')
    if name == 'openmw_itemselection_dialog.layout':
        title, listing, close = widgets
        gold = None
    else:
        title, subtitle, listing, gold, close = widgets
        assert subtitle.get('align') == 'HStretch Top'
    assert [properties(w).get('Caption') for w in old.iter('Widget')] == [
        properties(w).get('Caption') for w in new.iter('Widget')]
    for new_w, new_h in ((min_w, min_h), (width, height), (width + 160, height + 140)):
        # The unmodified stock Client has four pixels of padding on all edges.
        original, resized = (width - 8, height - 8), (new_w - 8, new_h - 8)
        tx, ty, tw, th = aligned_rect(title, original, resized)
        lx, ly, lw, lh = aligned_rect(listing, original, resized)
        bx, by, bw, bh = aligned_rect(close, original, resized)
        assert ty + th <= ly and lw == rect(listing)[2] + new_w - width
        assert lh == rect(listing)[3] + new_h - height and min(lw, lh) > 48
        assert lx + lw <= resized[0] and ly + lh <= by
        assert bx + bw <= resized[0] and by + bh <= resized[1]
        assert bx + bw + 4 <= new_w - 14 or by + bh + 4 <= new_h - 14
        if gold is not None:
            gx, gy, gw, gh = aligned_rect(gold, original, resized)
            assert ly + lh <= gy and gx + gw <= bx and gy + gh <= resized[1]
        scroll = listing.find("Widget[@type='ScrollView']")
        if scroll is not None:
            x, y, w, h = aligned_rect(scroll, rect(listing)[2:], (lw, lh))
            assert 0 < w <= lw - x and 0 < h <= lh - y


def check_container_layout(old, new):
    main = new.find('Widget')
    listing = main.find("Widget[@name='ItemView']")
    hint = main.find("Widget[@type='TextBox']")
    footer = main.find("Widget[@type='HBox']")
    assert main.get('skin') == 'MW_Window' and listing.get('skin') == 'MW_ItemView'
    assert properties(main) == properties(old.find('Widget'))
    assert properties(hint)['NeedMouse'] == 'false'
    assert properties(hint)['Caption'] == '#{RequiemUI:ContainerTransferHint}'
    for lang in ('en', 'ru'):
        assert 'ContainerTransferHint:' in (THEME / 'l10n/RequiemUI' / (lang + '.yaml')).read_text()
    buttons = [w for w in footer.findall('Widget') if w.get('type') != 'Spacer']
    for button in buttons:
        original = old.find(f".//Widget[@name='{button.get('name')}']")
        assert signature(button) == signature(original)
    assert [w.get('name') for w in footer.findall('Widget')] == [
        'TakeButton', 'DisposeCorpseButton', None, 'CloseButton']
    for w, h in ((245, 145), (400, 225), (750, 400)):
        client = (w - 16, h - 36)  # MW_Window's native Client offset.
        base = (584, 264)
        hx, hy, hw, hh = aligned_rect(hint, base, client)
        lx, ly, lw, lh = aligned_rect(listing, base, client)
        fx, fy, fw, fh = aligned_rect(footer, base, client)
        assert hx == lx == fx and 0 < hw == lw == fw <= client[0] - lx
        assert hy + hh <= ly and lh >= 32 and ly + lh <= fy and fy + fh <= client[1]


def check_layouts(snapshot):
    actual = {path.name for path in (THEME / "mygui").glob("*.layout")}
    assert SURFACES <= actual, f"Missing native surface overrides: {sorted(SURFACES - actual)}"
    assert "openmw_hud.layout" not in actual, "Do not replace Requiem's gameplay HUD layout"
    assert not any(name.startswith("openmw_chargen_") for name in actual), "Keep core chargen ownership"
    for name in sorted(SURFACES):
        source = ROOT / "mygui" / name if name == "openmw_dialogue_window.layout" else snapshot / name
        old, new = parse(source), parse(THEME / "mygui" / name)
        assert old.get("type") == new.get("type") == "Layout", name
        if name != "openmw_dialogue_window.layout":
            assert required_nodes(new) == required_nodes(old), f"Native widget identity changed: {name}"
            if name == 'openmw_inventory_window.layout':
                main = new.find('Widget')
                minimum = main.find("Property[@key='MinSize']")
                assert minimum.get('value') == '245 150'
                pane = new.find(".//Widget[@name='RightPane']")
                heading = pane.find("Widget[@type='TextBox']")
                assert properties(heading)['Caption'] == '#{RequiemUI:PlayerInventoryHeading}'
                assert properties(heading)['NeedMouse'] == 'false'
                tabs = pane.find("Widget[@name='Categories']")
                listing = pane.find("Widget[@name='ItemView']")
                for size in ((216, 118), (350, 223), (640, 430)):
                    hx, hy, hw, hh = aligned_rect(heading, (350, 223), size)
                    tx, ty, tw, th = aligned_rect(tabs, (350, 223), size)
                    lx, ly, lw, lh = aligned_rect(listing, (350, 223), size)
                    assert hx == tx == lx == 0 and hw == tw == lw == size[0]
                    assert hy + hh <= ty and ty + th <= ly and lh >= 32 and ly + lh == size[1]
                pane.remove(heading)
                for widget in (listing, tabs):
                    source = old.find(f".//Widget[@name='{widget.get('name')}']")
                    widget.set('position', source.get('position'))
                minimum.set('value', properties(old.find('Widget'))['MinSize'])
                assert signature(new) == signature(old)
            elif name == 'openmw_container_window.layout':
                check_container_layout(old, new)
            elif name in SERVICE_LAYOUTS:
                check_service_layout(name, old, new)
            else:
                assert signature(new) == signature(old), f"Non-skin layout behavior/geometry changed: {name}"
    dialogue = Path("mygui/openmw_dialogue_window.layout")
    check_dialogue(parse(THEME / dialogue))
    for base in (ROOT, THEME, ROOT / "compat/interface_reimagined_0_6_7"):
        check_persuasion_hit_target(parse(base / dialogue))


def check_resources(snapshot):
    stock = {}
    for path in snapshot.glob("*.xml"):
        for node in parse(path).findall("Resource"):
            stock[node.get("name")] = node
    own = {}
    own_files = list((THEME / "mygui").glob("*.xml"))
    for path in own_files:
        root = parse(path)
        assert root.tag == "MyGUI", path.name
        if path.name == "skins.xml":
            original = parse(snapshot / path.name)
            assert signature(root) == signature(original), "Native resource registration/order changed"
        nodes = root.findall("Resource")
        names = [node.get("name") for node in nodes]
        assert len(names) == len(set(names)), f"Duplicate resource IDs: {path.name}"
        if (snapshot / path.name).is_file():
            original = parse(snapshot / path.name)
            old_resources = {node.get("name"): node for node in original.findall("Resource")}
            assert set(old_resources) <= set(names), f"Dropped engine resources: {path.name}"
            for node in nodes:
                baseline = old_resources.get(node.get("name"))
                if baseline is not None:
                    assert signature(node, skin=True) == signature(baseline, skin=True), (
                        f"Native skin widget/slot contract changed: {path.name}:{node.get('name')}")
                    text_types = {"SimpleText", "EditText"}
                    assert Counter(part.get("type") for part in node.iter("BasisSkin") if part.get("type") in text_types) == Counter(
                        part.get("type") for part in baseline.iter("BasisSkin") if part.get("type") in text_types), (
                            path.name, node.get("name"), "native text renderer removed")
                    # Native semantics carry information beyond the theme:
                    # modified stats, exhausted topics and ownership must stay
                    # distinguishable rather than all turning into accent text.
                    def semantic_colours(root):
                        return Counter((part.tag, part.get("name"), part.get("key"), attribute, value)
                                       for part in root.iter() for attribute in ("colour", "value")
                                       if re.fullmatch(r"#\{fontcolour=(?:positive|negative|topic[^}]*|health|magic|fatigue)\}",
                                                       value := part.get(attribute, "")))
                    assert not semantic_colours(baseline) - semantic_colours(node), (
                        path.name, node.get("name"), "semantic text/resource colours changed")
                    for basis in node.iter("BasisSkin"):
                        if basis.get("type") not in text_types:
                            continue
                        states = {state.get("name"): state.get("colour") for state in basis.findall("State")}
                        if "disabled" in states and "highlighted" in states:
                            assert states["disabled"] != states["highlighted"], (
                                path.name, node.get("name"), "disabled and hovered text must be distinguishable")
        for node in nodes:
            name = node.get("name")
            assert name not in own, f"Duplicate theme resource across files: {name}"
            own[name] = node
    resources = stock | own
    manifest = json.loads((snapshot.parent / "manifest.json").read_text())
    registered = set(manifest["registered_resources"]) | set(resources)
    assert own, "No owned native skin resources"
    for path in (THEME / "mygui").glob("*"):
        if path.suffix not in {".layout", ".xml"}:
            continue
        for node in parse(path).iter():
            skin = node.get("skin")
            if node.tag == "UserString" and node.get("key") in {"TrackSkin", "ButtonSkin", "SkinLine"}:
                skin = node.get("value")
            if skin:
                assert skin in registered, f"Unresolved skin without Interface Reimagined: {path.name}: {skin}"
    # The companion's data-root priority must also cover files in a still-enabled
    # older IR directory, including its shared tab/icon and scroll layouts.
    covered = {path.name for path in own_files}
    assert {"openmw_windows.skin.xml", "openmw_box.skin.xml", "openmw_button.skin.xml",
            "openmw_list.skin.xml", "openmw_text.skin.xml", "openmw_progress.skin.xml",
            "openmw_hud_box.skin.xml", "openmw_scroll.skin.xml", "openmw_resources.xml"} <= covered
    assert not list(resources["MW_Box"].iter("BasisSkin")), "A filled MW_Box obscures progress tracks/item icons"
    assert not list(resources["TransparentBG"].iter("BasisSkin")), "TransparentBG is an unfilled progress client"
    assert resources["FullBlackBG"].get("texture") == "black", "Core messagebox Alpha=.60 requires an opaque base"
    assert "Alpha" not in properties(resources["FullBlackBG"]), "Do not multiply core messagebox opacity"
    service = resources['RequiemUI_ServiceWindow']
    actions = {properties(w).get('Scale'): w for w in service.findall("Child[@name='Action']")}
    assert actions.keys() == {'1 1 0 0', '0 0 1 1'}
    assert actions['1 1 0 0'].get('align') == 'HStretch Top'
    assert actions['0 0 1 1'].get('skin') == 'RequiemUI_ResizeGrip'
    assert actions['0 0 1 1'].get('align') == 'Right Bottom'
    assert signature(service.find("Child[@name='Client']")) == signature(resources['MW_Dialog'].find("Child[@name='Client']"))
    for name in ("MW_Dialog", "MW_DialogNoTransp"):
        assert "Alpha" not in properties(resources[name]), f"Parent Alpha dims all dialog content: {name}"
    return resources


def check_textures_and_package(resources, metadata):
    names = set(package_test.collect_files())
    # Derived XML ships with its corresponding editable source and attribution,
    # not just a notice referring to files absent from the resulting package.
    required_source = {
        "tools/build_requiem_native_theme.py",
        "tools/native_theme_source/openmw_0_51/manifest.json",
        "scripts/Requiem/balance_config.lua",
        "mygui/openmw_dialogue_window.layout",
        "optional/requiem_ui/licenses/OpenMW_NOTICE.txt",
        "optional/requiem_ui/licenses/OpenMW_GPL-3.0.txt",
        *("tools/native_theme_source/openmw_0_51/mygui/" + name
          for name in metadata["files_sha256"]),
    }
    assert required_source <= names, f"Missing theme source/license: {sorted(required_source - names)}"
    textures = {path.relative_to(THEME).as_posix(): path for path in (THEME / "textures").rglob("*") if path.is_file()}
    assert textures, "No theme textures"
    for path in (THEME / "mygui").glob("*"):
        assert path.relative_to(ROOT).as_posix() in names, f"Theme XML missing from package: {path.name}"
    for relative, path in textures.items():
        assert path.relative_to(ROOT).as_posix() in names, f"Theme texture missing from package: {relative}"
        if path.suffix.lower() == ".dds":
            data = path.read_bytes()
            assert len(data) >= 128 and data[:4] == b"DDS ", relative
            header_size, flags, height, width = struct.unpack_from("<4I", data, 4)
            assert header_size == 124 and height > 0 and width > 0 and flags & 0x1007 == 0x1007, relative
            original_dimensions = metadata["texture_dimensions"].get(path.name)
            if original_dimensions:
                assert [width, height] == original_dimensions, f"Native UV dimensions changed: {relative}"
    for node in resources.values():
        for part in node.iter():
            value = part.get("texture")
            if part.tag == "Property" and part.get("key") == "ImageTexture":
                value = part.get("value")
            if value and value.replace("\\", "/").lower().startswith("textures/requiemui/"):
                normalized = value.replace("\\", "/")
                assert normalized in textures, f"Missing owned skin texture: {normalized}"
    return set(textures)


def check_extender_sources(config, textures):
    roots = [Path(match.group(1)) for line in config.read_text().splitlines()
             if (match := re.fullmatch(r'data="([^"]+)"', line.strip()))]
    for module in ("InventoryExtender", "MagicWindowExtender", "StatsWindow"):
        candidates = [root / f"scripts/{module}/ui/templates/base.lua" for root in roots]
        candidates = [path for path in candidates if path.is_file()]
        assert candidates, f"No active data-root source for {module}"
        source = candidates[-1].read_text()
        assert "textures/menu_%s_border_%s.dds" in source, module
        assert "textures/menu_%s_border_%s_corner.dds" in source, module
        for thickness in ("thin", "thick"):
            for side in ("left", "right", "top", "bottom"):
                assert f"textures/menu_{thickness}_border_{side}.dds" in textures, (module, thickness, side)
            for corner in ("top_left", "top_right", "bottom_left", "bottom_right"):
                assert f"textures/menu_{thickness}_border_{corner}_corner.dds" in textures, (module, thickness, corner)
        header_paths = set(re.findall(r"textures/menu_head_block_[a-z_]+\.dds", source))
        assert len(header_paths) == 9 and header_paths <= textures, (module, header_paths - textures)
        # Evidence of the deliberately untouched boundary: special engine
        # transparency and GMST colour, rather than a replaceable background DDS.
        assert re.search(r"(?:path\s*=\s*|createTexture\()'transparent'", source), module
        assert "constants.Colors.BACKGROUND" in source, module
        print(f"PASS: {module} active source uses owned border/header assets; native background/colour inherited")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--installed-extenders", action="store_true")
    parser.add_argument("--openmw-config", type=Path,
                        default=Path.home() / "Library/Preferences/openmw/openmw.cfg")
    args = parser.parse_args()
    snapshot = ROOT / "tools/native_theme_source/openmw_0_51/mygui"
    assert snapshot.is_dir(), "Missing pinned native theme contract fixtures"
    metadata = json.loads((snapshot.parent / "manifest.json").read_text())
    for name, digest in metadata["files_sha256"].items():
        assert hashlib.sha256((snapshot / name).read_bytes()).hexdigest() == digest, f"Changed engine fixture: {name}"
    check_layouts(snapshot)
    resources = check_resources(snapshot)
    check_dialogue_panels(parse(THEME / "mygui/openmw_dialogue_window.layout"), resources)
    check_goodbye_action(parse(THEME / "mygui/openmw_dialogue_window.layout"), resources)
    textures = check_textures_and_package(resources, metadata)
    if args.installed_extenders:
        check_extender_sources(args.openmw_config, textures)
    print(f"PASS: {len(SURFACES)} native surfaces, widget/skin contracts, Requiem dialogue, skin refs and package paths")
    print("Native rendering/input/font-scale acceptance remains UNTESTED")


if __name__ == "__main__":
    main()
