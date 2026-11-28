Morrowind Requiem v0.96z77a — Pickpocket session cleanup hotfix

Исправлена скрытая Lua-ошибка при закрытии окна Pickpocket через Inventory Extender: clearSession() снова определён локально и очищает currentTarget/currentSource/pendingSteal.

Игровая логика v0.96z77 не изменена: детерминированные тиры, проверка обнаружения жертвой, преступление при обнаружении и Pickpocket XP работают как раньше.
