-- Reviewed Morrowind.esm MWScript source snapshots; fixture data only.
return {
    enablenotice=[=[begin enableNotice

if ( GetJournalIndex A2_6_Incarnate < 50 )
    if ( GetDisabled == 0 )
        Disable
    endif
    Return
endif
 
if ( GetJournalIndex B8_MeetVivec < 50 )
    if ( GetDisabled == 1 )
        Enable
    endif
    Return
endif
 
if ( GetDisabled == 0 )
    Disable
endif

end enableNotice]=],
    expelledmg=[=[Begin expelledMG

;this is just a model
;it is supposed to be on an item in each of the Mages Guilds.

short myDay
short temp

if ( PCExpelled "Mages Guild" == 0 )
	return
endif

if ( ExpMagesGuild == 0 )
	Set ExpMagesGuild to 1
endif

if ( myDay == 0 )
	Set myDay to Day
endif

if ( myDay == Day )
	return
endif

if ( Day > myDay )
	Set temp to ( Day - myDay )
else
	Set temp to ( myDay - Day )
endif

Set myDay to Day

Set temp to ( temp + 2 )

Set ExpMagesGuild to ( ExpMagesGuild + temp )

if ( ExpMagesGuild > 30 )
	Set ExpMagesGuild to 0
	PCClearExpelled "Mages Guild"
	return
endif

End]=],
    legionuniform=[=[begin LegionUniform

short OnPCEquip
short OnPC				;this is needed since this script also runs on the armor pieces the NPC wears

if ( OnPCEquip == 1 )
	set WearingLegionUni to 1
	set OnPC to 1
endif

;this one has been equipped by PC ast some point, so check for it being unequipped

if ( OnPC == 1 )

	;oops, now he took it off
	if ( OnPCEquip == 0 )
		set WearingLegionUni to 0
		set OnPC to 0						;start looking again if he has it on
	endif

endif

end LegionUniform]=],
    ordinatoruniform=[=[begin OrdinatorUniform

;script for ordinator armor so people can react to you wearing it

short OnPCEquip
short OnPC				;this is needed since this script also runs on the armor pieces the NPC wears

if ( OnPCEquip == 1 )
	set WearingOrdinatorUni to 1
	set OnPC to 1
endif

;this one has been equipped by PC ast some point, so check for it being unequipped

if ( OnPC == 1 )

	;oops, now he took it off
	if ( OnPCEquip == 0 )
		set WearingOrdinatorUni  to 0
		set OnPC to 0						;start looking again if he has it on
	endif

endif

end OrdinatorUniform
]=],
}
