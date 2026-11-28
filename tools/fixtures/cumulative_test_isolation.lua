-- Focused helper models exercise one cumulative provisioner at a time. The
-- complete developer bundle has its own console test; keep unrelated native
-- inventory/creature requirements out of these narrow source-oracle fixtures.
return function(balance)
    local boot=balance.magic.alteration.testBootstrap
    boot.toolTestGrantCount=0
    boot.additionalTestItems={}
    boot.chargeTest={enabled=false}
    balance.enchantingMvp=balance.enchantingMvp or {}
    for _,key in ipairs({'sanguineArtifacts','glovePassives'}) do
        balance.enchantingMvp[key]={testGrantCount=0,profiles={}}
    end
    balance.offhandThrowTest={testGrantCount=0}
    local creatures=balance.creatures or {}
    if creatures.testBootstrap then creatures.testBootstrap.enabled=false end
    for _,key in ipairs({'smallAnimals','cliffRacers'}) do
        if creatures[key] and creatures[key].testBootstrap then creatures[key].testBootstrap.enabled=false end
    end
end
