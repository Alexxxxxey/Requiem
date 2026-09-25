Requiem v0.96z81ae

Enchanting UI availability pass
- Disenchanting: items whose learnable enchantment is already known remain visible, are sorted with unavailable items and are gray; they cannot be disenchanted again.
- Test fixture now grants two distinct Frost Blade items that share the same enchantment record. Disenchant one; the second should immediately become "already known" and gray.
- Enchanting Effects section now shows incompatible known effects instead of hiding them. Compatible effects are sorted first; incompatible effects are gray, placed below, and cannot be selected.
- Enchanting Item section: clicking the selected item again deselects it.
- Enchanting Soul Gem section: clicking the selected soul gem again deselects it.
- Shared item-row disabled state now stays gray even if the row itself is selected.
