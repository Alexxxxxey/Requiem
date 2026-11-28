"""Household furnishings for the four occupied levels of the Balmora Mages Guild."""
from itertools import count
import json
from pathlib import Path

from build_ore_placement import cstring, record
from requiem_cities_bay import WINDOW_ANGLE, window_pose

STOCK_JARS = {
    'rqcity_mages_reagent_jar': ('com_sack_02_ingred', 'misc_de_pot_green_01',
                                'Ingredient jar', 'Банка с ингредиентами'),
    'rqcity_mages_food_jar': ('com_basket_01_food', 'misc_de_pot_redware_01',
                             'Jar of provisions', 'Банка с припасами'),
}

# Canonical cooking result IDs, also registered by cooking_content.lua. Static
# definitions let authored world placements resolve without the optional food
# gameplay patch. Keep their native template data; food effects have one owner.
COOKED_FOODS = {
    'rq_food_hound_meat_cooked': ('ingred_hound_meat_01', 'CookingFoodHoundMeatCooked'),
    'rq_food_crab_meat_cooked': ('ingred_crab_meat_01', 'CookingFoodCrabMeatCooked'),
}


def cooked_records(bases, russian=False):
    labels = (Path(__file__).resolve().parents[1]/'l10n/Requiem'/
              ('ru.yaml' if russian else 'en.yaml')).read_text()
    out = []
    for rid, (source, key) in COOKED_FOODS.items():
        kind, fields = bases[source]
        assert kind == 'INGR'
        line, = [s for s in labels.splitlines() if s.startswith(key+':')]
        name = json.loads(line.split(':', 1)[1].strip())
        values = dict(NAME=cstring(rid), FNAM=cstring(name, 'cp1251'))
        out.append(record(kind, [(tag, values.get(tag, value)) for tag, value in fields]))
    return out


def stock_records(bases, russian=False):
    """Rehouse original stock in jars without changing contents or restocking."""
    out = []
    for rid, (source, visual, en, ru) in STOCK_JARS.items():
        kind, fields = bases[source]
        assert kind == 'CONT' and any(tag == 'NPCO' for tag, _ in fields)
        replacements = dict(NAME=cstring(rid), FNAM=cstring(ru if russian else en, 'cp1251'),
                            MODL=dict(bases[visual][1])['MODL'])
        out.append(record('CONT', [(tag, replacements.get(tag, value)) for tag, value in fields]))
    return out


def decorate_guild(put):
    ids=count(0xb00)
    guild='Mages Guild'

    def add(base,x,y,z,yaw=0,owner=None,*,pitch=0,scale=1):
        put(next(ids),(base,x,y,z,yaw),owner,pitch=pitch,scale=scale)

    # All three bunks face the west wall. Footlockers leave the long sides
    # open for getting into bed. Each trunk has its own occupant's belongings.
    add('ab_o_comchestworncloth',-366,46,21,90,'masalinie merian')
    add('t_com_clothgreenfolded_01',-366,55,38,83,'masalinie merian')
    add('t_com_clothplainfolded_01',-365,56,40,91,'masalinie merian')
    add('ab_o_deplnchest02clothf',-366,-133,22.5,90,'estirdalin')
    add('bk_galerionthemystic',-365,-125,44,82,'estirdalin',scale=.76)
    add('ab_o_demidchestcloth',-366,-312,30.3,90,'marayn dren')
    add('ab_o_satchelwriting',-365,-329,61,84,'marayn dren')
    add('t_com_clothbrownfolded_01',-365,-287,57,96,'marayn dren')
    add('furn_de_rug_02',-265,-209,6,90)

    # A light screen shields the basin from the bedroom door; the open side
    # faces the main aisle. Fresh and used linen have separate places.
    add('furn_de_p_table_04',-206,14,39.2,90)
    add('ab_furn_lwbowlwater',-205,-10,80.5,83)
    add('misc_de_pitcher_01',-200,51,87.3,35,guild)
    add('ab_misc_soap01',-223,-47,75,15,guild)
    add('ab_misc_comtowelblue01',-203,80,78.2,88,guild)
    add('furn_de_r_wallscreen_02',-214,-99,5,0,scale=.70)
    add('ab_o_combasket01pillows',-285,73,34,18,guild,scale=.82)
    add('ab_furn_deexshelfwall01',-230,94,135,180,scale=.82)
    add('ab_misc_comtowelwhite01',-248,86,147.3,10,guild)
    add('ab_misc_comtowelbrown01',-218,86,147.3,13,guild)
    add('light_de_candle_01_64',-193,90,160,0)
    add('ab_misc_comtowelblue02',-432,59,132.4,0,'masalinie merian',scale=.64)
    add('ab_misc_comtowelburgy02',-432,-327,50.9,180,'marayn dren',scale=.61)
    add('light_com_sconce_01_200',-614,-48,170,90)
    # The original Balmora guild uses this neutral geometric cloth throughout.
    # Centre the cloth, rather than its slightly offset native pivot, on each bay.
    add('furn_de_tapestry_07',-608.246766,-256.614695,223.564932,90,scale=0.47)
    add('t_de_painting_gnisis',-470,116,168,0,guild,pitch=-90)
    add('ab_furn_deexshelfwall01',-263,-352,115,0,scale=.82)
    add('t_com_clothredfolded_01',-293,-349,123,4,guild)
    add('t_com_clothredfolded_01',-293,-348,125,-3,guild)
    add('misc_de_pot_redware_01',-260,-349,123,8,guild)
    add('misc_de_glass_green_01',-238,-348,123,0,guild)
    add('com_basket_01_empty',-218,-347,34,9,guild,scale=.82)

    add('ex_hlaalu_win_01',233,-618,-126,180)
    for z,angle in ((125,0),(381,WINDOW_ANGLE)):
        add('ex_hlaalu_win_01',-485,-618,z,180)
        add(*window_pose(angle,z))
    for z in (126,382):
        add('ex_hlaalu_win_01',362,16,z,90)

    next(ids)  # Retired curtain. Keep the later decoration references stable.

    # The map is on the wall behind the lectern, readable from the benches.
    add('t_imp_furn_tapestrytamrmap_01',253,99,-113,180,scale=.70)
    add('furn_de_tapestry_07',-1.12476,101.544009,-37.90757,180,scale=0.86)
    add('t_bre_furn_coatofarms_magesg',-550,114,-102,180,scale=1.3)
    add('furn_de_p_bench_03',-483,53,-228)
    add('t_de_furn_rug_14',-474,-132,-252,90,scale=.70)
    add('ab_furn_deexshelfwall01',-604,-244,-104,90)
    add('ab_furn_paperstack008',-592,-254,-94,88)
    add('misc_de_pot_redware_01',-596,-202,-94,0,guild)
    add('ab_furn_papersingle01',-598,-279,-94,81)
    add('ab_furn_paperscattered01',192,-551,-192,178,scale=.54)
    add('ab_o_urn01scrolls',308,58,-211,8,guild,scale=.83)

    # Ajira's reagents sit in visible labelled specimen jars on two boards.
    # A fern grows in a pot beside the working area, away from her ingredients.
    for z in (-366,-304):
        add('ab_furn_deexshelfwall01',-606,-280,z,90)
    for name,y,z in (('dreughwax',-307,-356),('shalkresin',-263,-356),
                     ('resin',-303,-294),('ectoplasm',-261,-294)):
        add('ab_o_alchjar'+name,-598,y,z,90,guild)
    add('furn_planter_01',-550,-80,-507,0,scale=.82)
    add('flora_fire_fern_02',-545,-80,-462,28,guild,scale=.48)
    add('furn_de_tapestry_07',-610.691451,-512.850109,-290.960838,90,scale=0.65)
    add('ab_furn_papersingle02',-476,-546,-434,8,scale=.55)
    add('t_de_greenglassbowl_01',-554,-226,-438,12,guild,scale=.70)

    # Serving and washing up occupy the walls, clear of the seven chair aisles.
    add('ab_furn_deexshelfwall01',220,-609,-376)
    add('ab_furn_deexshelfwall01',220,-609,-316)
    for x,y,base,z in ((183,-594,'misc_de_pot_redware_01',-366),
                        (217,-596,'t_de_blueglassbowl_01',-366),
                        (249,-598,'misc_de_pitcher_01',-352),
                        (182,-593,'ab_misc_combottle_01',-295),
                        (215,-594,'misc_de_pot_redware_01',-306),
                        (249,-594,'t_de_purpleglassbowl_01',-301)):
        add(base,x,y,z,0,guild)
    add('furn_de_tapestry_07',356.18574,-255.006026,-292.504365,270,scale=0.76)
    add('ab_furn_demidtable04',303,47,-476)
    add('ab_furn_lwbowlwater',305,53,-437,10)
    add('ab_misc_comtowelbrown01',281,23,-440,12,guild,scale=.75)
    add('ab_o_urn02food',204,67,-460,0,guild,scale=.81)

    # Galbedir's optical instruments have their own shelf. The native
    # quest gems remain together at their original desk across the room.
    add('ab_furn_deexshelfwall01',350,-423,120,270)
    add('t_com_crystalballstand_01',341,-413,149,15,guild)
    add('t_com_crystalball_01',341,-413,150,0,guild)
    add('t_com_opticallens_01',344,-457,131,13,guild)
    add('ab_misc_inkvial',343,-384,132,35,guild)
    add('furn_de_tapestry_07',255.045262,99.778074,219.916597,180,scale=0.73)
    add('t_de_furn_rug_17',98,-276,4,90,scale=.72)
    add('ab_furn_paperscattered02',252,51,68,12,scale=.57)

    # Vary the reading shelves with standing volumes between the flat folios.
    # Offsets are measured from the boards to the book's Y edge when upright.
    shelves=(
        (('bk_firmament',16.1),('bk_istunondescosmology',16.1),('bk_spiritofnirn',19.5)),
        (('bk_annotatedanuad',17),('bk_aedraanddaedra',17),('bk_spiritofthedaedra',16)),
        (('bk_onoblivion',18.5),('bk_watersofoblivion',23.8),('bk_bookofdaedra',18.5)),
        (('bk_mysticism',23.8),('bk_vagariesofmagica',23.8),('bk_wherewereyoudragonbroke',19.5)),
        (('bk_ancestorsandthedunmer',18.5),('bk_overviewofgodsandworship',18.5),('bk_wildelves',23.8)),
        (('bk_galerionthemystic',18.5),('bk_originofthemagesguild',16.1),('bk_doorsofthespirit',23.8)),
    )
    for bay,y in enumerate((-155,-416)):
        for row,board in enumerate((289,337,387)):
            side=1 if (bay+row)%2==0 else -1
            for j,(title,half) in enumerate(shelves[bay*3+row]):
                add(title,-554,y+side*(24+6*j),board+half*.84,
                    180 if side<0 else 0,guild,pitch=90,scale=.84)
    add('furn_de_tapestry_07',-255.05834,-611.642436,476.056918,0,scale=0.72)
    add('ab_furn_deexshelfwall01',-606,-298,411,90,scale=.83)
    add('ab_furn_paperstack016',-594,-316,419,90,scale=.72)
    add('ab_misc_combottle_01',-597,-278,431,16,guild)
    add('ab_furn_papersingle03',-300,-418,320,18,scale=.6)

    # Ranis has a personal cabinet, a place to read in bed and a wash set.
    add('de_r_closet_01_fcloth02',-30,-565,326,180,'ranis athrys',scale=.82)
    add('furn_de_r_table_09',315,-328,290,90)
    add('light_de_candle_09_64',311,-357,337.7)
    add('bk_onoblivion',320,-307,322,20,'ranis athrys',scale=.8)
    add('t_de_purpleglassbowl_01',293,-313,324,8,'ranis athrys',scale=.77)
    add('furn_de_tapestry_07',357.27235,-254.901397,474.373071,270,scale=0.84)
    add('ab_furn_deexshelfwall01',-101,-484,374,90,scale=.85)
    add('misc_de_pitcher_01',-97,-507,396,35,'ranis athrys')
    add('ab_misc_comtowelwhite01',-95,-468,387,94,'ranis athrys')
    add('furn_planter_01',322,-140,261,0,scale=.75)
    add('flora_fire_fern_02',327,-141,301,140,'ranis athrys',scale=.42)
    for angle in (-WINDOW_ANGLE,0):
        add(*window_pose(angle,381))
