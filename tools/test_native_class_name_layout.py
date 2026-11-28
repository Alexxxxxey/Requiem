#!/usr/bin/env python3
"""Validate the native CreateClass contract and flat name-only presentation."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
LAYOUT = ROOT / "mygui/openmw_chargen_create_class.layout"
STOCK_RESOURCES = Path(os.environ.get(
    "REQUIEM_OPENMW_RESOURCES", "/Applications/OpenMW.app/Contents/Resources/resources"
)) / "vfs/mygui"
OPENMW_CONFIG = Path(os.environ.get(
    "REQUIEM_OPENMW_CONFIG", str(Path.home() / "Library/Preferences/openmw/openmw.cfg")
))


def resource_file(name):
    """Resolve enabled loose MyGUI overrides in OpenMW's data-directory order."""
    data_dirs = []
    if OPENMW_CONFIG.is_file():
        for line in OPENMW_CONFIG.read_text().splitlines():
            match = re.fullmatch(r'\s*data\s*=\s*"(.*)"\s*', line)
            if match:
                data_dirs.append(Path(match.group(1)))
    for directory in reversed(data_dirs):
        candidate = directory / "mygui" / name
        if candidate.is_file():
            return candidate
    return STOCK_RESOURCES / name


def check_native_colour_parser(layout_colours=()):
    """Reproduce the regression with the installed MyGUI parser, without a game.

    ResourceLayout passes values directly to Widget::setProperty. TextBox's
    TextColour handler parses Colour without tag replacement, whereas Caption
    uses setCaptionWithReplacing and ResourceSkin >= 1.1 replaces property tags
    during deserialization. Calling the actual installed parser guards against
    mistaking a valid skin tag for a valid layout colour again.
    """
    library = STOCK_RESOURCES.parents[3] / "Frameworks/libMyGUIEngine.3.4.3.dylib"
    compiler = shutil.which("clang++")
    if sys.platform != "darwin" or not library.is_file() or not compiler:
        print("SKIP: installed native MyGUI colour-parser probe unavailable")
        return
    # Public Colour ABI from MyGUI_Colour.h (3.4.3); no GUI or game state needed.
    source = r'''
#include <iostream>
#include <sstream>
#include <string_view>
namespace MyGUI {
struct Colour {
    float red{1}, green{1}, blue{1}, alpha{1};
    static Colour parse(std::string_view);
    static std::istream& operatorShiftRight(std::istream&, Colour&);
};
}
int main(int argc, char** argv) {
    const auto printColour = [](std::string_view value) {
        const auto parsed = MyGUI::Colour::parse(value);
        std::istringstream stream{std::string(value)};
        MyGUI::Colour streamed;
        MyGUI::Colour::operatorShiftRight(stream, streamed);
        std::cout << parsed.red << ' ' << parsed.green << ' ' << parsed.blue << ' ' << parsed.alpha << '\n'
                  << streamed.red << ' ' << streamed.green << ' ' << streamed.blue << ' ' << streamed.alpha << '\n';
    };
    printColour("#{fontcolour=normal}");
    printColour("0.792 0.647 0.376");
    for (int i=1; i<argc; ++i) printColour(argv[i]);
}
'''
    with tempfile.TemporaryDirectory(prefix="requiem-native-colour-") as directory:
        probe = Path(directory) / "probe"
        cpp = probe.with_suffix(".cpp")
        cpp.write_text(source)
        subprocess.run([compiler, "-std=c++17", str(cpp), str(library), "-o", str(probe)],
                       check=True, capture_output=True, text=True)
        env = os.environ.copy()
        env["DYLD_LIBRARY_PATH"] = str(library.parent) + os.pathsep + env.get("DYLD_LIBRARY_PATH", "")
        output = subprocess.run([str(probe), *layout_colours], env=env, check=True, capture_output=True, text=True).stdout
    colours = [tuple(map(float, line.split())) for line in output.splitlines()]
    assert colours[:2] == [(0.0, 0.0, 0.0, 0.0)] * 2, "unexpanded layout macro must reproduce invisible RGBA"
    assert len(colours) == 4 + 2 * len(layout_colours) and all(colour[3] == 1.0 and max(colour[:3]) > 0 for colour in colours[2:])
    print("PASS: installed MyGUI parse/stream reproduce transparent raw tag and opaque resolved colour")


def check_layout(path=LAYOUT):
    layout = ET.parse(path).getroot()
    assert layout.tag == "MyGUI" and layout.get("type") == "Layout"
    widgets = list(layout.iter("Widget"))
    named = {widget.get("name"): widget for widget in widgets if widget.get("name")}
    assert len(named) == sum(bool(widget.get("name")) for widget in widgets), "duplicate native widget names"
    parents = {child: parent for parent in layout.iter() for child in parent}

    def properties(widget):
        return {item.get("key"): item.get("value", "") for item in widget.findall("Property")}

    # Unlike skin properties and captions, layout colour properties are parsed
    # literally. The former macro was accepted as RGBA 0,0,0,0 by actual MyGUI.
    for prop in layout.iter("Property"):
        if prop.get("key") in {"Colour", "TextColour", "TextShadowColour"}:
            assert "#{" not in prop.get("value", ""), "layout colour tag is not expanded and makes text transparent"

    def rect(widget):
        return tuple(map(int, widget.get("position").split()))

    def effective(widget, prop):
        while widget is not None:
            props = properties(widget)
            if props.get(prop, "").lower() in {"false", "0"}:
                return False
            widget = parents.get(widget)
        return True

    # These named widgets are looked up and/or populated by native C++ even
    # when hidden. Removing them prevents the native class record from saving.
    mechanics = {"SpecializationT", "SpecializationName", "FavoriteAttributesT",
                 "FavoriteAttribute0", "FavoriteAttribute1", "MajorSkillT", "MinorSkillT"}
    mechanics.update(f"{kind}Skill{index}" for kind in ("Major", "Minor") for index in range(5))
    hidden = mechanics | {"LabelT", "DescriptionButton", "BackButton"}
    visible = {"RequiemNameHeading", "EditName", "OKButton"}
    required = visible | hidden | {"_Main"}
    assert required <= named.keys(), f"missing native widgets: {sorted(required - named.keys())}"
    assert named["_Main"].get("type") == "Window" and named["_Main"].get("layer") == "Modal"
    assert named["_Main"].get("skin") == "" and named["_Main"].get("align") == "Center"
    assert named["EditName"].get("type") == "EditBox"
    for name in ("FavoriteAttribute0", "FavoriteAttribute1"):
        assert named[name].get("type") == "MWAttribute", f"native type mismatch: {name}"
    for kind in ("Major", "Minor"):
        for index in range(5):
            name = f"{kind}Skill{index}"
            assert named[name].get("type") == "MWSkill", f"native type mismatch: {name}"
    for name in hidden:
        assert not effective(named[name], "Visible"), f"unexpected visible class control: {name}"
        assert not effective(named[name], "Enabled"), f"hidden class control remains enabled: {name}"
    for name in visible:
        assert effective(named[name], "Visible") and effective(named[name], "Enabled"), f"name entry disabled: {name}"

    # The flat surface belongs to this layout, never to an overridden shared
    # native skin. Decorative opacity cannot fade or capture the native input.
    main = named["_Main"]
    width, height = rect(main)[2:]
    assert width <= 760 and height <= 560, "compact native dialog must fit the 800x600 baseline"
    surfaces = {"RequiemNameBackdrop": 0.60, "RequiemNameFieldBackdrop": 0.50}
    for name, alpha in surfaces.items():
        widget = named[name]
        props = properties(widget)
        assert widget.get("type") == "ImageBox" and widget.get("skin") == "ImageBox"
        assert parents[widget] is main, "background opacity must not be inherited by text or controls"
        assert props["Colour"] == "0 0 0" and float(props["Alpha"]) == alpha
        assert props["NeedMouse"] == "false" and props["NeedKey"] == "false"
        texture = ROOT / props["ImageTexture"].replace("\\", "/")
        assert texture.is_file(), f"missing Requiem background resource: {texture}"
        x, y, w, h = rect(widget)
        assert min(x, y, w, h) >= 0 and x + w <= width and y + h <= height
    assert rect(named["RequiemNameBackdrop"]) == (0, 0, width, height)
    assert abs((1 - (1 - 0.60) * (1 - 0.50)) - 0.80) < 1e-9

    title, field = named["RequiemNameHeading"], named["EditName"]
    assert title.get("skin") == "HeaderText" and properties(title)["TextAlign"] == "Center"
    assert properties(named["LabelT"])["Caption"] == "#{sName}", "retain the hidden native C++ lookup target"
    assert properties(title)["Caption"] == "#{Requiem:ChargenNativeClassName}", "native sName writes must not replace our class heading"
    for language, caption in (("ru", "Имя класса"), ("en", "Class Name")):
        localization = (ROOT / "l10n/Requiem" / f"{language}.yaml").read_text()
        assert f'ChargenNativeClassName: "{caption}"' in localization
    assert field.get("skin") == "MW_TextEdit" and properties(field)["TextAlign"] == "Left VCenter"
    assert properties(field)["Caption"] == "#{sCustomClassName}"
    assert "TextColour" not in properties(field), "inherit the resolved native skin colour without a raw layout override"
    assert named["OKButton"].get("skin") == "SandTextButtonC", "confirmation must use a borderless native text button"
    assert properties(named["OKButton"])["Caption"] == "#{Interface:OK}"
    for widget in (title, field, named["OKButton"]):
        assert "Alpha" not in properties(widget), "readable controls retain full opacity"
    tx, ty, tw, th = rect(title)
    bx, by, bw, bh = rect(named["RequiemNameFieldBackdrop"])
    fx, fy, fw, fh = rect(field)
    assert tx + tw / 2 == bx + bw / 2 == fx + fw / 2 == width / 2
    assert ty + th < by <= fy and bx < fx and fx + fw < bx + bw and fy + fh <= by + bh
    footer = parents[named["OKButton"]]
    assert footer.get("type") == "HBox"
    footer_children = footer.findall("Widget")
    assert footer_children[0].get("type") == footer_children[-1].get("type") == "Spacer"
    ox, oy, ow, oh = rect(footer)
    assert ox + ow / 2 == width / 2 and by + bh < oy and oy + oh <= height

    visible_named = {name for name, widget in named.items() if effective(widget, "Visible")}
    assert visible_named <= visible | surfaces.keys() | {"_Main"}, f"unexpected visible field: {sorted(visible_named - visible - surfaces.keys() - {'_Main'})}"

    # When the installed engine resources are available, verify the actual
    # startup registry rather than assuming that an authored skin is loaded.
    if STOCK_RESOURCES.is_dir():
        core = ET.parse(resource_file("core.xml")).getroot()
        assert any(node.get("file") == "skins.xml" for node in core.iter("List"))
        skins = ET.parse(resource_file("skins.xml")).getroot()
        assert any(node.get("file") == "openmw_edit.skin.xml" for node in skins.iter("List"))
        edit_skins = ET.parse(resource_file("openmw_edit.skin.xml")).getroot()
        assert tuple(map(int, edit_skins.get("version", "0").split("."))) >= (1, 1), "native skin must expand fontcolour tags"
        native_skin = next(resource for resource in edit_skins if resource.get("name") == "MW_TextEdit")
        client = next(child for child in native_skin.findall("Child") if child.get("name") == "Client")
        assert client.get("type") == "TextBox" and client.get("skin") == "MW_TextEditClient"
        client_skin = next(resource for resource in edit_skins if resource.get("name") == "MW_TextEditClient")
        assert any(basis.get("type") == "EditText" for basis in client_skin.findall("BasisSkin"))
        client_colour = properties(client_skin)["TextColour"]
        assert client_colour == properties(native_skin)["TextColour"]
        if client_colour != "#{fontcolour=normal}":
            # The optional native theme resolves its central palette numerically
            # in the registered skin. Both forms are valid here; raw fontcolour
            # tags remain forbidden in the actual layout TextColour property.
            channels = tuple(map(float, client_colour.split()))
            assert len(channels) in (3, 4) and all(0 <= value <= 1 for value in channels)
            assert max(channels[:3]) > 0 and (len(channels) == 3 or channels[3] == 1), \
                "native editable text must remain visible and opaque"
        assert properties(native_skin)["FontName"] == "Default"
        font_settings = ET.parse(resource_file("openmw_settings.xml")).getroot()
        assert any(node.get("key") == "Default" and node.get("value") == "DefaultFont"
                   for node in font_settings.iter("Property")), "native editable font alias must resolve"
        assert resource_file("openmw_chargen_create_class.layout").resolve() == path.resolve(), "active data order must load the owned layout"
        original = ET.parse(STOCK_RESOURCES / "openmw_chargen_create_class.layout").getroot()
        original_field = next(widget for widget in original.iter("Widget") if widget.get("name") == "EditName")
        assert original_field.get("type") == field.get("type") and original_field.get("skin") == field.get("skin")
        assert any(widget.get("type") == "Window" and widget.get("skin") == ""
                   for widget in ET.parse(STOCK_RESOURCES / "openmw_scroll.layout").getroot().iter("Widget"))
    print("PASS: flat native name dialog, centered bounds, independent surfaces, active native editable skin/client, resolved skin colour, retained native contract")


if __name__ == "__main__":
    check_layout()
    check_native_colour_parser()
