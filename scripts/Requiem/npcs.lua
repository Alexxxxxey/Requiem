-- Morrowind Requiem v0.96z81gq
-- Canonical developer-facing NPC character sheets.
--
-- Persistent NPC design data belongs here.  Perks are intentionally a flat
-- list of active perk IDs: NPC sheets do NOT validate prerequisite links or
-- whether the corresponding player perk tree could legally reach that state.
-- That lets hand-authored NPCs represent unusual builds without fake perk
-- progression.
--
-- Keys are lower-case NPC record IDs.  Instance-local runtime overrides are
-- stored by scripts/Requiem/actor_perks.lua and do not mutate this file.

return {
    -- Only the GLOBAL activation handler needs the compiled numeric sheets.
    getStatBases = function(recordId)
        return require('scripts.Requiem.npc_stat_sheets')[recordId]
    end,
    byRecordId = {
        -- Example (disabled):
        -- ['some npc id'] = {
        --     perks = {
        --         'requiem.conjuration.novice',
        --         'requiem.conjuration.apprentice',
        --         'requiem.conjuration.empowered_casting',
        --         'requiem.conjuration.stabilized_binding',
        --     },
        -- },
    },
}
