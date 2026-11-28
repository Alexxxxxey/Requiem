#!/usr/bin/env python3
"""Check native text/race/MessageBox contracts without touching a game session."""
from pathlib import Path
import re
import xml.etree.ElementTree as ET

import package_test
from test_native_class_name_layout import STOCK_RESOURCES, resource_file


ROOT = Path(__file__).resolve().parents[1]
CONTRACTS = {
    "openmw_text_input.layout": {
        "_Main": "Window", "LabelT": "TextBox", "TextEdit": "EditBox",
        "OKButton": "AutoSizedButton",
    },
    "openmw_chargen_race.layout": {
        "_Main": "Window", "AppearanceT": "TextBox", "PreviewImage": "ImageBox",
        "HeadRotate": "ScrollBar", "GenderChoiceT": "TextBox", "FaceChoiceT": "TextBox",
        "HairChoiceT": "TextBox", "RaceT": "TextBox", "RaceList": "ListBox",
        "SpellPowerT": "TextBox", "SpellPowerList": "Widget", "SkillsT": "TextBox",
        "SkillList": "Widget", "BackButton": "AutoSizedButton", "OKButton": "AutoSizedButton",
        **{f"{direction}{part}Button": "Button"
           for direction in ("Prev", "Next") for part in ("Gender", "Face", "Hair")},
    },
    "openmw_messagebox.layout": {"_Main": "VBox", "message": "AutoSizedEditBox"},
    "openmw_interactive_messagebox.layout": {
        "_Main": "Window", "message": "EditBox", "buttons": "Widget",
    },
    "openmw_interactive_messagebox_notransp.layout": {
        "_Main": "Window", "message": "EditBox", "buttons": "Widget",
    },
}


def active_resource_tree(filename):
    # MyGUI accepts existing external resource comments containing "--", which
    # ElementTree rejects. Remove comments only while inspecting the registry;
    # never rewrite installed resources or alter their actual widget data.
    source = resource_file(filename).read_text()
    return ET.fromstring(re.sub(r"<!--.*?-->", "", source, flags=re.DOTALL))


def props(widget):
    return {p.get("key"): p.get("value") for p in widget.findall("Property")}


def named_widgets(path):
    tree = ET.parse(path).getroot()
    assert tree.tag == "MyGUI", path
    if tree.get("type") == "Resource":
        resources = list(tree.findall("Resource"))
        names = [r.get("name") for r in resources]
        assert len(names) == len(set(names)), path
        assert names == ["RequiemRaceChoice", "RequiemRaceList", path.name], names
        assert tree.get("version") == "1.1", "Skin colour tags require ResourceSkin1.1"
        main = resources[-1]
        assert main.get("type") == "ResourceLayout"
        normalized = ET.Element("MyGUI", {"type": "Layout"})
        normalized.extend(main.findall("Widget"))
        tree = normalized
    assert tree.get("type") == "Layout", path
    named = [w for w in tree.iter("Widget") if w.get("name")]
    widgets = {w.get("name"): w for w in named}
    assert len(named) == len(widgets), f"Duplicate native widget names in {path}"
    return tree, widgets


def check_layouts():
    packaged = set(package_test.collect_files())
    for name, contract in CONTRACTS.items():
        path = ROOT / "mygui" / name
        assert path.relative_to(ROOT).as_posix() in packaged
        tree, widgets = named_widgets(path)
        for key, native_type in contract.items():
            assert widgets[key].get("type") == native_type, (name, key, native_type)
            assert props(widgets[key]).get("Visible", "true") == "true", (name, key)
            assert props(widgets[key]).get("Enabled", "true") == "true", (name, key)
        stock = STOCK_RESOURCES / name
        if stock.is_file():
            _, stock_named = named_widgets(stock)
            actual = {k: w.get("type") for k, w in stock_named.items()}
            assert contract == actual, name
        for widget in tree.iter("Widget"):
            assert not props(widget).get("TextColour", "").startswith("#{"), \
                "Layout fontcolour macros parse as transparent; inherit the native skin"
        main = widgets["_Main"]
        if name == "openmw_messagebox.layout":
            assert main.get("skin") == "FullBlackBG"
            assert props(main)["AutoResize"] == "true" and props(main)["Alpha"] == "0.60"
            assert props(widgets["message"])["InheritsAlpha"] == "false", "Timed notices must keep opaque text"
            assert len(main.findall("Widget")) == 1, "A backdrop child would consume VBox flow space"
        elif name.startswith("openmw_interactive_messagebox"):
            # Actual0.51 InteractiveMessageBox.cpp dereferences getClientWidget()
            # during both horizontal and vertical button layout. Empty skins
            # would lose the Client required by this native sizing contract.
            assert main.get("skin") == "MW_Dialog" and props(main)["Alpha"] == "0"
            for key in ("RequiemMessageBackdrop", "message", "buttons"):
                assert props(widgets[key])["InheritsAlpha"] == "false", (name, key)
            for key in ("message", "buttons"):
                assert props(widgets[key])["Alpha"] == "1", (name, key)
            backdrop = widgets["RequiemMessageBackdrop"]
            assert props(backdrop)["Alpha"] == "0.60" and backdrop.get("align") == "Stretch"
            assert backdrop.get("position") == "0 0 492 392", "Backdrop must fit the native Client, not the outer Window"
        else:
            assert main.get("skin") == "" and main.get("layer") == "Modal"
            backdrop = list(main.findall("Widget"))[0]
            assert backdrop.get("type") == "ImageBox" and backdrop.get("align") == "Stretch"
            assert props(backdrop)["Alpha"] == "0.60"
            assert props(backdrop)["NeedMouse"] == "false" and props(backdrop)["NeedKey"] == "false"
        if "message" in widgets:
            values = props(widgets["message"])
            assert all(values[key] == "true" for key in ("Static", "WordWrap", "MultiLine"))
            assert widgets["message"].get("skin") == "MW_TextEditClient"
        print(f"PASS: {name}: native contract, opaque text, flat shell and packaging")

    _, text = named_widgets(ROOT / "mygui/openmw_text_input.layout")
    assert text["TextEdit"].get("skin") == "MW_TextEdit"
    assert text["OKButton"].get("skin") == "SandTextButtonC"
    assert "Caption" not in props(text["LabelT"]), "Native code supplies localized labels"

    _, race = named_widgets(ROOT / "mygui/openmw_chargen_race.layout")
    # Only styling differs: ordinary RaceDialog retains all native information,
    # geometry and native OK/Back. It never advertises another preview action.
    if (STOCK_RESOURCES / "openmw_chargen_race.layout").is_file():
        _, stock_race = named_widgets(STOCK_RESOURCES / "openmw_chargen_race.layout")
        for name in CONTRACTS["openmw_chargen_race.layout"]:
            assert race[name].get("position") == stock_race[name].get("position"), name
    assert race["RaceList"].get("skin") == "RequiemRaceList"
    raw = ET.parse(ROOT / "mygui/openmw_chargen_race.layout").getroot()
    list_skin = next(r for r in raw.findall("Resource") if r.get("name") == "RequiemRaceList")
    children = {w.get("name"): w for w in list_skin.iter("Widget")}
    assert children["Client"].get("type") == "Widget" and children["VScroll"].get("type") == "ScrollBar"
    root = list_skin.find("Widget")
    assert {u.get("key"): u.get("value") for u in root.findall("UserString")} == {
        "SkinLine": "RequiemRaceChoice", "HeightLine": "30"}
    choice = next(r for r in raw.findall("Resource") if r.get("name") == "RequiemRaceChoice")
    assert props(choice)["TextAlign"] == "Center"
    assert not any(b.get("type") == "MainSkin" for b in choice.findall("BasisSkin")), \
        "Race selection now uses text emphasis without the flattened left stripe"
    assert choice.get("texture") is None
    text = next(b for b in choice.findall("BasisSkin") if b.get("type") == "SimpleText")
    states = {state.get("name"): state.get("colour") for state in text.findall("State")}
    assert states["normal_checked"] == "0.93 0.89 0.79"
    assert not {"RequiemHiddenRaceDetails", "RequiemRacePreviewCaption", "RequiemRaceDetailsHint"} & race.keys()
    assert props(race["OKButton"])["Caption"] == "#{Interface:OK}"
    for name in ("SkillList", "SpellPowerList"):
        assert race[name].get("skin") == "" and not list(race[name]), \
            "Native code owns, recreates and fills these child lists"

    # These two are deliberately identical in geometry/behaviour. The engine
    # chooses a file based on whether another menu is already open.
    a = named_widgets(ROOT / "mygui/openmw_interactive_messagebox.layout")[0]
    b = named_widgets(ROOT / "mygui/openmw_interactive_messagebox_notransp.layout")[0]
    assert ET.tostring(a) == ET.tostring(b)

    if STOCK_RESOURCES.is_dir():
        # Resolve the real VFS skin registry and native clients/fonts, including
        # all currently enabled loose overrides, without opening a game window.
        registered = set()
        visited = set()

        def visit(filename):
            if filename in visited:
                return
            visited.add(filename)
            path = resource_file(filename)
            assert path.is_file(), f"Missing active MyGUI resource {filename}"
            tree = active_resource_tree(filename)
            for entry in tree.iter():
                if entry.tag == "List" and entry.get("file"):
                    visit(entry.get("file"))
                if entry.tag == "Resource" and entry.get("name"):
                    registered.add(entry.get("name"))

        visit("core.xml")
        for filename in CONTRACTS:
            path = ROOT / "mygui" / filename
            assert resource_file(filename).resolve() == path.resolve(), \
                f"Active data order does not select owned {filename}"
            local_tree = ET.parse(path).getroot()
            # LayoutManager loads the file through ResourceManager before it
            # resolves the main ResourceLayout: these owned skins are local
            # resources registered in that same load, with no global override.
            local_names = {r.get("name") for r in local_tree.findall("Resource")}
            for widget in local_tree.iter("Widget"):
                skin = widget.get("skin")
                if skin:
                    assert skin in registered | local_names, f"Unregistered active skin {skin} in {filename}"
        dialog = next(r for r in active_resource_tree("openmw_windows.skin.xml")
                      if r.get("name") == "MW_Dialog")
        client = next(c for c in dialog.findall("Child") if c.get("name") == "Client")
        assert client.get("type") == "Widget" and client.get("align") == "Stretch"
        assert tuple(map(int, client.get("offset").split())) == (4, 4, 248, 46)
        assert props(client).get("InheritsAlpha", "true") == "true", "Native chrome must inherit the hidden root alpha"
        settings = active_resource_tree("openmw_settings.xml")
        assert any(p.get("key") == "Default" and p.get("value") == "DefaultFont"
                   for p in settings.iter("Property"))
        print("PASS: active VFS layout selection, registered skins, native Client geometry and font alias")


if __name__ == "__main__":
    check_layouts()
