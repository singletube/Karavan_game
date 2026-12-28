# Дорожная карта развития проекта «Идёт Караван из Ирана»

**Сеттинг:** Человечество проиграло войну киборгам-зомби и выживает на редких укреплённых базах в пустыне. Со временем большинство киборгов ржавеет, разряжается и впадает в спячку, пробуждаясь от близости человека или шума боя, но активные рейдовые отряды продолжают охоту на курьеров-ковбоев и их караваны.

---

## Этап 1 — Графика, шейдеры, погода и визуальный импакт стрельбы
- [x] **Бесшовный мульти-биомный шейдер пустыни** ([sand.gdshader](file:///c:/Users/user/Documents/идет-караван-из-ирана/shaders/sand.gdshader) + [desert_generator.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/desert_generator.gd)): органичные переходы Золотая пустыня → Красный каньон → Выжженная пустошь, утрамбованный тракт каравана с колеями, солнечное искрение песчинок (micro-glint), наземная позёмка при буре.
- [x] **Объёмный туман (Volumetric Fog) и динамические песчаные бури** ([world_setup.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/world_setup.gd)): плавное сгущение тумана, приглушение солнца, сетевая синхронизация и предупреждение на HUD перед бурей.
- [x] **Высота декалей по рельефу, атмосферный ветер и трассеры пуль** ([sand_effects.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/sand_effects.gd), [shoot_managers_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/Weapons/Scripts/shoot_managers_script.gd)): привязка следов колёс, копыт, ботинок и крови к `DesertGenerator.get_height()`, зацикленный `sand_wind_howl.wav` с реакцией на бурю, 3D-трассеры и искры/пыль попаданий.
- [x] **Фонари каравана, атмосферная виньетка HUD и фикс Крикуна** ([caravan_model_3d.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/caravan_model_3d.gd), [hud_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/PlayerCharacter/HUD/Scripts/hud_script.gd), [enemy.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/enemy.gd)): усиление света фонарей ночью и в бурю, виньетка бури/критического HP, исправление двойного урона Крикуна по каравану.

---

## Этап 2 — Спящие ржавеющие киборги, износ оружия и экономика вылазок
- [x] **Спящие киборги (`DORMANT`) и пробуждение** ([cyborg_model_3d.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/cyborg_model_3d.gd), [enemy.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/enemy.gd), [wave_spawner.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/wave_spawner.gd)): киборги в пустыне и данжах часто спят с тлеющими глазами, пробуждаются от близости игрока/каравана, шума выстрелов и цепной тревоги; активные рейдовые отряды.
- [x] **Инвентарь курьера и расширенный лут данжей** ([karavan_player.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/karavan_player.gd), [dungeon_loot_3d.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/dungeon_loot_3d.gd), [skull_drone.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/skull_drone.gd)): **Динары** и **Запчасти** с врагов/дронов и в данжах (ящики запчастей, тайники с динарами, оружейные кейсы).
- [x] **Износ и полевой ремонт оружия и каравана** ([weapon_resources_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/Weapons/Scripts/weapon_resources_script.gd), [weapon_manager_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/Weapons/Scripts/weapon_manager_script.gd), [shoot_managers_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/Weapons/Scripts/shoot_managers_script.gd)): потеря прочности при стрельбе, снижение урона и осечки при износе, ремонт оружия на `[T]` и полевой ремонт каравана на `[H]`.
- [x] **Индикаторы HUD** ([hud_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/PlayerCharacter/HUD/Scripts/hud_script.gd)): полоса прочности текущего оружия и панель динар/запчастей курьера.

---

## Этап 3 — Грузовые контракты, вес груза, прохожие и апгрейды на базах
- [x] Контракты доставки грузов до конкретных точек/баз с маркером дистанции на компасе; влияние тяжести груза на скорость каравана.
- [x] Случайные прохожие-путники на тракте (выдают попутные контракты, обмениваются запчастями, делятся слухами пустоши).
- [x] Магазин за динары у торговца Фарида, постоянные улучшения каравана и оружия у мастера Гассана, трекер контрактов у командира Башира ([camp_dialogue_ui.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/camp_dialogue_ui.gd)).

---

## Этап 4 — Реалистичный брутальный визуал (DOOM 2016), оружие в мире и боевой импакт
- [x] **Реалистичная суровая картинка и кровавая расчленёнка в стиле DOOM 2016** ([world_setup.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/world_setup.gd), [sand.gdshader](file:///c:/Users/user/Documents/идет-караван-из-ирана/shaders/sand.gdshader), [gore_gib.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/gore_gib.gd), [cyborg_model_3d.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/cyborg_model_3d.gd), [enemy.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/enemy.gd), [sand_effects.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/sand_effects.gd)): ACES-тональная компрессия, SSAO + SSIL, приглушённая выжженная палитра без мультяшности, физические 3D-ошмётки плоти/кости/брони, декапитация при хэдшотах, кровавый аэрозоль, брызги крови на визоре и микро-хитстоп.
- [x] **Модифицированное оружие в данжах, граната `[G]` и боевой импакт** ([frag_grenade.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/frag_grenade.gd), [dungeon_loot_3d.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/dungeon_loot_3d.gd), [camera_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/PlayerCharacter/Camera/camera_script.gd), [hud_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/PlayerCharacter/HUD/Scripts/hud_script.gd)): 3D `.glb` стволы в тайниках с повышением `upgrade_level`, метательная осколочная граната `[G]`, тряска камеры, динамический прицел, индикатор направления урона и серия хэдшотов.
- [x] **Тактический дрон-череп и PBR-апгрейд** ([skull_drone.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/skull_drone.gd), [skull_drone_model_3d.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/skull_drone_model_3d.gd)): пробуждение спящих киборгов лучом сканера и полный PBR-апгрейд модели дрона и лута.
- [x] **Детализированные 3D-модели данжей через Blender** ([road_events_3d.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/road_events_3d.gd), `models/dungeons/*.glb`, `tools/dungeons/*.py`): 5 высокополигональных `.glb`-руин с PBR Normal Maps, эрозией, болтами, фермами, турбиной, 24-каннелюрными колоннами и куполом.
- [x] **PBR-террейн, баланс яркости, точные хитбоксы и тактический HUD** ([sand.gdshader](file:///c:/Users/user/Documents/идет-караван-из-ирана/shaders/sand.gdshader), [desert_generator.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/desert_generator.gd), [cyborg_model_3d.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/scripts/cyborg_model_3d.gd), [hud_script.gd](file:///c:/Users/user/Documents/идет-караван-из-ирана/PlayerCharacter/HUD/Scripts/hud_script.gd)): 44×44 сетка чанков с PBR-текстурами песка/скал и смешиванием по уклону, выравнивание рельефа до коллизии, точный `HeadHitbox` на кости `Head` и строгий тактический HUD без мультяшных эмодзи.

---

## Этап 5 — Хроника проигранной войны, радиопереговоры, датапады и боссы
- [ ] Сюжетные радиопереговоры и датапады в руинах о падении человечества и вымирании киборгов.
- [ ] Мини-боссы («Последний Джаггернаут») и крупные целевые базы маршрута с итоговым экраном рейса.
- [x] **Графический апгрейд окружения, моделей и интерфейса (Blender `.glb` + PBR + Visor HUD)**:
  - Органические пустынные скалы, каменный завал и тур (`desert_rock_1..3.glb`, `rockfall_cluster.glb`, `stone_cairn.glb`) с конвексной коллизией вместо квадратных кубов.
  - Скульптурные мёртвые деревья и финиковая пальма (`dead_tree_1..2.glb`, `desert_palm.glb`) с ветвящимися стволами, корнями и 3D-веерами листьев.
  - Мягкий, плавный, нешумный песок пустыни (`desert_sand_*`, `shaders/sand.gdshader` с затуханием нормалей на дистанции).
  - Анатомически детализированный кибер-череп дрон (`skull_drone.glb`) с шарнирной челюстью, глазницами, имплантами, позвонками и турбинами.
  - Реалистичные высокополигональные люди-NPC (`npc_trader.glb`, `npc_mechanic.glb`, `npc_commander.glb`, `npc_traveler.glb`) с собственными 1024×1024 PBR-текстурами и анимацией.
  - Безрамочный минималистичный HUD-визор (`hud_script.gd`) со скошенными сегментами HP и затухающим геометрическим компасом.
- [x] **Полная переделка оружия, тела игрока и оставшихся пропсов (Post-Apoc Weapon Rig + Courier Body + Props V2)**:
  - Переписана система FPS-оружия с нуля (`weapon_manager_script.gd`, `animation_manager_script.gd`, `shoot_managers_script.gd`): процедурная пружинная отдача, прицеливание через мушку/оптику на ПКМ (ADS), выброс 3D-гильз, вспышка дульного среза и 6 новых постапокалиптических моделей с руками курьера (`models/weapons_v2/fp_*.glb`).
  - Заменена мультяшная модель игрока на реалистичного курьера пустоши (`models/player/courier_player.glb`, `player_model_3d.gd`).
  - Заменены все оставшиеся квадратные пропсы пустыни (`desert_bush.glb`, `wrecked_pickup.glb`, `saguaro_cactus.glb`, `desert_bones.glb`, `tumbleweed.glb`) и убран пересвет песка в `shaders/sand.gdshader`.
  - Полностью пересобран правый нижний HUD оружия и патронов (`PostApocAmmoHUD` с визуальными засечками патронов в обойме и горизонтальной строкой `магазин / резерв`).
- [x] **Модульные люди, прицелы, перезарядка, машины и оазис (Modular Humans + Weapon Polish + Realistic Wrecks)**:
  - Модульный 23-костный шаблон человека (`human_survivor_template.glb`, `HumanSurvivorCustomizer`) для игрока и всех 4 NPC (`Idle`, `Walk`, `Run`, `Wave`, `Kick`).
  - Точное совмещение мушки прицела с лучом камеры, исправленная перезарядка дробовика (6 патронов по 8 дробин + отмена выстрелом), оптический прицел ПСО-1 для снайперки, многофазные анимации перезарядки и центрированная ось барабана револьвера.
  - Детализированный пикап (`wrecked_pickup.glb`), баррикада из машин (`wreck_blockade.glb`), анатомические черепа (`prop_skull_human.glb`, `prop_skull_cyborg.glb`), шатёр оазиса (`oasis_tent.glb`), скульптурные камни/пальмы в оазисе и выразительный рельеф барханов.
