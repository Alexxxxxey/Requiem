"""Walkable study of the angled lower shopfront, separate from Clagius's shop."""
import struct

from build_ore_placement import cstring, record
from requiem_cities_mages_guild import placement_writer

CELL = 'Balmora, Bent Shop Study'
RU = 'Балмора, образец лавки с изломом'


def cell(bases):
    parts=[('NAME',cstring(CELL)),('DATA',struct.pack('<Iii',1,0,0)),
           ('AMBI',struct.pack('<4B4B4Bf',109,101,87,0,92,78,61,0,45,41,38,0,1.0))]
    put=placement_writer(parts,bases)
    geometry=(
        ('ab_in_hlaroombuild26',0,0,0,0),
        ('in_hlaalu_room_corner',256,-256,0,270),('in_hlaalu_room_corner',256,0,0,180),
        ('in_hlaalu_doorjamb_load',-479.9,-174.7,0,116.36),
    )
    for i,piece in enumerate(geometry,0xa00):
        put(i,piece)
    put(0xa06,('in_hlaalu_loaddoor_01',-479.9,-174.7,0,116.36),
        landing=(-24266,-15118,643,0,0,2.9758))
    props=(
        # The counter and display run along the oblique wing. The open end
        # leads into the deeper, square stockroom along the street axis.
        ('furn_de_r_table_07',-293,31,-91,25),
        ('t_imp_clothbolt_01',-325,40,-54,25),
        ('t_com_clothgreenfolded_01',-264,19,-56,25),
        ('ab_misc_deblueinkwell_01',-237,20,-54,0),
        ('furn_de_r_bookshelf_02',-385,147,-43,25),
        ('t_imp_clothbolt_02',-412,154,-85,25),
        ('t_imp_clothbolt_03',-366,132,-36,25),
        ('furn_de_rug_big_05',-247,-101,-123,25),
        ('furn_de_rug_big_05',174,-129,-123,0),
        ('furn_de_p_table_04',228,39,-89,0),
        ('t_com_clothpurplefolded_01',196,40,-53,0),
        ('t_bre_clothbolt_01',263,37,-48,7),
        ('com_chest_01_misc05',233,-270,-105,180),
        ('com_sack_01_ingred',309,-268,-104,0),
        ('furn_de_p_bench_03',112,-299,-99,180),
        ('light_de_lantern_03_200',-295,-90,73,0),
        ('light_de_lantern_03_200',21,-140,76,0),
        ('light_de_lantern_03_200',246,-143,76,0),
    )
    for i,piece in enumerate(props,0xa20):
        put(i,piece)
    return record('CELL',parts)
