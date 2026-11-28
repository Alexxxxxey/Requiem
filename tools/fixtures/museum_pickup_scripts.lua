-- Original Tribunal SCPT snapshots; data for policy/adapter tests only.
return {
    ["museumaurielbow"]=[=[Begin MuseumAurielBow

if ("Torasa Aram".aurielbow < 2)
	Disable
endif

if ("Torasa Aram".aurielbow == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".aurielbow to 3
	Activate
	player->removeitem "ebony_bow_auriel_x" 1
	player->additem "ebony_bow_auriel" 1
endif

End MuseumAurielBow]=],
    ["museumaurielshield"]=[=[Begin MuseumAurielShield


if ("Torasa Aram".aurielshield < 2)
	Disable
endif

if ("Torasa Aram".aurielshield == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".aurielshield to 3
	Activate
	player->removeitem "ebony_shield_auriel_x" 1
	player->additem "ebony_shield_auriel" 1
endif


End MuseumAurielShield]=],
    ["museumbipolarblade"]=[=[Begin MuseumBiPolarBlade

if ("Torasa Aram".bipolarblade < 2)
	Disable
endif

if ("Torasa Aram".bipolarblade == 2)
	Enable
endif

if (OnActivate == 1)

	set "Torasa Aram".bipolarblade to 3
	Activate
	player->removeitem "BiPolar Blade_x" 1
	player->additem "bipolar blade" 1
endif

End MuseumBiPolarBlade
]=],
    ["museumbittermercy"]=[=[Begin MuseumBitterMercy

if ("Torasa Aram".bittermercy < 2)
	Disable
endif

if ("Torasa Aram".bittermercy == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".bittermercy to 3
	Activate
	player->removeitem "spear_mercy_unique_x" 1
	player->additem "spear_mercy_unique" 1
endif

End MuseumBitterMercy
]=],
    ["museumbootsapostle"]=[=[Begin MuseumBootsApostle

if ("Torasa Aram".bootsapostle < 2)
	Disable
endif

if ("Torasa Aram".bootsapostle == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".bootsapostle to 3
	Activate
	player->removeitem "boots_apostle_unique_x" 1
	player->additem "boots_apostle_unique" 1
endif


End MuseumBootsApostle]=],
    ["museumbootsblinding"]=[=[Begin MuseumBootsBlinding

if ("Torasa Aram".bootsblinding < 2)
	Disable
endif

if ("Torasa Aram".bootsblinding == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".bootsblinding to 3
	Activate
	player->removeitem "boots of blinding speed_x" 1
	player->additem "boots of blinding speed[unique]" 1
endif

End MuseumBootsBlinding]=],
    ["museumbootstenpace"]=[=[Begin MuseumBootsTenPace

if ("Torasa Aram".bootstenpace < 2)
	Disable
endif

if ("Torasa Aram".bootstenpace == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".bootstenpace to 3
	Activate
	player->removeitem "tenpaceboots_x" 1
	player->additem "tenpaceboots" 1
endif


End MuseumBootsTenPace]=],
    ["museumbowshadows"]=[=[Begin MuseumBowShadows

if ("Torasa Aram".bowshadows < 2)
	Disable
endif

if ("Torasa Aram".bowshadows == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".bowshadows to 3
	Activate
	player->removeitem "longbow_shadows_unique_x" 1
	player->additem "longbow_shadows_unique" 1
endif


End MuseumBowShadows
]=],
    ["museumchrysamere"]=[=[Begin MuseumChrysamere

if ("Torasa Aram".chrysamere < 2)
	Disable
endif

if ("Torasa Aram".chrysamere == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".chrysamere to 3
	Activate
	player->removeitem "claymore_chrysamere_unique_x" 1
	player->additem "claymore_chrysamere_unique" 1
endif


End MuseumChrysamere]=],
    ["museumdaggerfang"]=[=[Begin MuseumDaggerFang

if ("Torasa Aram".daggerfang < 2)
	Disable
endif

if ("Torasa Aram".daggerfang == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".daggerfang to 3
	Activate
	player->removeitem "dagger_fang_unique_x" 1
	player->additem "dagger_fang_unique" 1
endif

End MuseumDaggerFang]=],
    ["museumdagsym"]=[=[Begin MuseumDagSym

if ("Torasa Aram".dagsym < 2)
	Disable
endif

if ("Torasa Aram".dagsym == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".dagsym to 3
	Activate
	player->removeitem "glass dagger_symmachus_unique_x" 1
	player->additem "glass dagger_symmachus_unique" 1
endif

End MuseumDagSym

]=],
    ["museumdragonbone"]=[=[Begin MuseumDragonBone

if ("Torasa Aram".dragonbone < 2)
	Disable
endif

if ("Torasa Aram".dragonbone == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".dragonbone to 3
	Activate
	player->removeitem "dragonbone_cuirass_unique_x" 1
	player->additem "dragonbone_cuirass_unique" 1
endif

End MuseumDragonBone]=],
    ["museumebonymail"]=[=[Begin MuseumEbonyMail


if ("Torasa Aram".ebonymail < 2)
	Disable
endif

if ("Torasa Aram".ebonymail == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".ebonymail to 3
	Activate
	player->removeitem "ebon_plate_cuirass_unique_x" 1
	player->additem "ebon_plate_cuirass_unique" 1
endif



End MuseumEbonyMail]=],
    ["museumeleidonsward"]=[=[Begin MuseumEleidonsward

if ("Torasa Aram".eleidonsward < 2)
	Disable
endif

if ("Torasa Aram".eleidonsward == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".eleidonsward to 3
	Activate
	player->removeitem "towershield_eleidon_unique_x" 1
	player->additem "towershield_eleidon_unique" 1
endif


End MuseumEleidonsward
]=],
    ["museumgoldbrand"]=[=[Begin MuseumGoldbrand

if ("Torasa Aram".goldbrand < 2)
	Disable
endif

if ("Torasa Aram".goldbrand == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".goldbrand to 3
	Activate
	player->removeitem "katana_goldbrand_unique_x" 1
	player->additem "katana_goldbrand_unique" 1
endif


End MuseumGoldbrand]=],
    ["museumhelmbearclaw"]=[=[Begin MuseumHelmBearclaw

if ("Torasa Aram".helmbearclaw < 2)
	Disable
endif

if ("Torasa Aram".helmbearclaw == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".helmbearclaw to 3
	Activate
	player->removeitem "helm_bearclaw_unique_x" 1
	player->additem "helm_bearclaw_unique" 1
endif


End MuseumHelmBearclaw]=],
    ["museumhelmbloodworm"]=[=[Begin MuseumHelmBloodworm

if ("Torasa Aram".helmbloodworm < 2)
	Disable
endif

if ("Torasa Aram".helmbloodworm == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".helmbloodworm to 3
	Activate
	player->removeitem "bloodworm_helm_unique_x" 1
	player->additem "bloodworm_helm_unique" 1
endif


End MuseumHelmBearclaw]=],
    ["museumiceblade"]=[=[Begin MuseumIceblade

if ("Torasa Aram".iceblade < 2)
	Disable
endif

if ("Torasa Aram".iceblade == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".iceblade to 3
	Activate
	player->removeitem "claymore_iceblade_unique_x" 1
	player->additem "claymore_iceblade_unique" 1
endif


End MuseumIceblade]=],
    ["museumlordsmail"]=[=[Begin MuseumLordsMail

if ("Torasa Aram".lordsmail < 2)
	Disable
endif

if ("Torasa Aram".lordsmail == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".lordsmail to 3
	Activate
	player->removeitem "lords_cuirass_unique_x" 1
	player->additem "lords_cuirass_unique" 1
endif


End MuseumLordsMail]=],
    ["museummacemolagbal"]=[=[Begin MuseumMaceMolagBal

if ("Torasa Aram".macemolagbal < 2)
	Disable
endif

if ("Torasa Aram".macemolagbal == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".macemolagbal to 3
	Activate
	player->removeitem "mace of molag bal_unique_x" 1
	player->additem "mace of molag bal_unique" 1
endif

End MuseumMaceMolagBal]=],
    ["museummaceslurring"]=[=[Begin MuseumMaceSlurring


if ("Torasa Aram".maceslurring < 2)
	Disable
endif

if ("Torasa Aram".maceslurring == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".maceslurring to 3
	Activate
	player->removeitem "mace of slurring_x" 1
	player->additem "mace of slurring" 1
endif

End MuseumMaceSlurring]=],
    ["museumringphynaster"]=[=[Begin MuseumRingPhynaster

if ("Torasa Aram".ringphynaster < 2)
	Disable
endif

if ("Torasa Aram".ringphynaster == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".ringphynaster to 3
	Activate
	player->removeitem "ring_phynaster_unique_x" 1
	player->additem "ring_phynaster_unique" 1
endif


End MuseumRingPhynaster]=],
    ["museumringvampiric"]=[=[Begin MuseumRingVampiric

if ("Torasa Aram".ringvampiric < 2)
	Disable
endif

if ("Torasa Aram".ringvampiric == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".ringvampiric to 3
	Activate
	player->removeitem "ring_vampiric_unique_x" 1
	player->additem "ring_vampiric_unique" 1
endif


End MuseumRingVampiric]=],
    ["museumringwarlock"]=[=[Begin MuseumRingWarlock

if ("Torasa Aram".ringwarlock < 2)
	Disable
endif

if ("Torasa Aram".ringwarlock == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".ringwarlock to 3
	Activate
	player->removeitem "ring_warlock_unique_x" 1
	player->additem "ring_warlock_unique" 1
endif


End MuseumRingWarlock]=],
    ["museumrobelich"]=[=[Begin MuseumRobeLich

if ("Torasa Aram".robelich < 2)
	Disable
endif

if ("Torasa Aram".robelich == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".robelich to 3
	Activate
	player->removeitem "robe_lich_unique_x" 1
	player->additem "robe_lich_unique" 1
endif


End MuseumRobeLich]=],
    ["museumsaviorshide"]=[=[Begin MuseumSaviorsHide


if ("Torasa Aram".saviorshide < 2)
	Disable
endif

if ("Torasa Aram".saviorshide == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".saviorshide to 3
	Activate
	player->removeitem "cuirass_savior_unique_x" 1
	player->additem "cuirass_savior_unique" 1
endif


End MuseumSaviorsHide]=],
    ["museumskullcrusher"]=[=[Begin MuseumSkullCrusher

if ("Torasa Aram".skullcrusher < 2)
	Disable
endif

if ("Torasa Aram".skullcrusher == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".skullcrusher to 3
	Activate
	player->removeitem "warhammer_crusher_unique_x" 1
	player->additem "warhammer_crusher_unique" 1
endif


End MuseumSkullCrusher]=],
    ["museumspellbreaker"]=[=[Begin MuseumSpellBreaker

if ("Torasa Aram".spellbreaker < 2)
	Disable
endif

if ("Torasa Aram".spellbreaker == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".spellbreaker to 3
	Activate
	player->removeitem "spell_breaker_unique_x" 1
	player->additem "spell_breaker_unique" 1
endif


End MuseumSpellBreaker]=],
    ["museumstaffhasedoki"]=[=[Begin MuseumStaffHasedoki

if ("Torasa Aram".staffhasedoki < 2)
	Disable
endif

if ("Torasa Aram".staffhasedoki == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".staffhasedoki to 3
	Activate
	player->removeitem "staff_hasedoki_unique_x" 1
	player->additem "staff_hasedoki_unique" 1
endif


End MuseumStaffHasedoki]=],
    ["museumstaffmagnus"]=[=[Begin MuseumStaffMagnus

if ("Torasa Aram".staffmagnus < 2)
	Disable
endif

if ("Torasa Aram".staffmagnus == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".staffmagnus to 3
	Activate
	player->removeitem "staff_magnus_unique_x" 1
	player->additem "staff_magnus_unique" 1
endif


End MuseumStaffMagnus]=],
    ["museumstendarhammer"]=[=[Begin MuseumStendarHammer

if ("Torasa Aram".stendarhammer < 2)
	Disable
endif

if ("Torasa Aram".stendarhammer == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".stendarhammer to 3
	Activate
	player->removeitem "stendar_hammer_unique_x" 1
	player->additem "stendar_hammer_unique" 1
endif


End MuseumStendarHammer]=],
    ["museumumbrasword"]=[=[Begin MuseumUmbraSword

if ("Torasa Aram".umbrasword < 2)
	Disable
endif

if ("Torasa Aram".umbrasword == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".umbrasword to 3
	Activate
	player->removeitem "longsword_umbra_unique_x" 1
	player->additem "longsword_umbra_unique" 1
endif

End MuseumUmbraSword]=],
    ["museumvelothjudgment"]=[=[Begin MuseumVelothJudgment


if ("Torasa Aram".velothjudgment < 2)
	Disable
endif

if ("Torasa Aram".velothjudgment == 2)
	Enable
endif

if (OnActivate == 1)
	set "Torasa Aram".velothjudgment to 3
	Activate
	player->removeitem "daedric warhammer_ttgd_x" 1
	player->additem "daedric warhammer_ttgd" 1
endif


End MuseumVelothJudgment]=],
}
