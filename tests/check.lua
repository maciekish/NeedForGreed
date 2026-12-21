local root = os.getenv("SWICUI_DIR") or "../SwicUI"
dofile(root.."/tests/coverage.lua")("NeedForGreed",{"tests/rolls.lua","tests/overlap.lua","tests/panel.lua","tests/lifetime.lua","tests/escape.lua","tests/duplicates.lua","tests/reconcile.lua","tests/compact.lua","tests/winners.lua","tests/archive.lua","tests/rarity.lua","tests/countdown.lua","tests/dungeon.lua","tests/badges.lua"})
