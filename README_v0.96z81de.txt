Morrowind Requiem v0.96z81de — PHYSICAL MATERIAL SAFE MODEL ASSIGNMENTS

Изменения:
- Добавлен отдельный scripts/Requiem/equipment_physical_material.lua.
- Физический material теперь является отдельным слоем и применяется после equipment_set_manifest.
- Он не меняет craftable / upgradeable / smithingPolicy.
- По v0.96z81dd автоматически зафиксированы только 112 безопасных совпадений:
  53 оружия + 59 элементов брони.
- Автоматический критерий: exact model + native stats -> ровно один уже известный материал.
- 3 неоднозначных совпадения и 71 запись без прямого аналога не изменялись.
- OAAB/TR продолжают учитываться только если supported=true в equipment_set_manifest.
- Автоматический MaterialModelAudit оставлен включённым, чтобы следующий лог показал только остаток.

Полный список назначений:
PHYSICAL_MATERIAL_ASSIGNMENTS_v0.96z81de_RU.txt

Ожидаемый остаток реальных unresolved после запуска:
74 = 31 weapon + 43 armor.
