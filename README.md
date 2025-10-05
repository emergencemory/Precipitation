# Precipitation

*Battle in space with high stakes and razor thin margins.*

## Overview

- **Elevator Pitch:** A tactical spaceship sim inspired by FTL and The Expanse. Manage crew, battle ships, and board enemy vessels in turn-based tactical scenarios instead of pausing where every choice matters.
- **Genre:** Phase-based (navigation, defense, offense, crew members, etc)Turn-Based Tactical Roguelike.
- **Platform:** Browser.
- **Target Audience:** Fans of Hard sci-fi spaceship and boarding combat
- **Inspirations:**
    - https://store.steampowered.com/app/212680/FTL_Faster_Than_Light/
    - https://store.steampowered.com/app/294100/RimWorld/ [](https://store.steampowered.com/app/294100/RimWorld/)(https://steamcommunity.com/workshop/filedetails/?id=1909914131 mod)
    - https://en.wikipedia.org/wiki/The_Expanse_(TV_series)
    - [Starships Unlimited](https://apezone.com/posts/201114/) https://apezone.com/posts/201114/.

[Expanse: High-stakes space combat](attachment:ac32d859-5560-47ea-b565-53e91818db9d:HdOeUN31VUgmDA9SBYrUK279ck.avif)

Expanse: High-stakes space combat

![maxresdefault.jpg](attachment:4691a006-5fea-4ed0-9e54-e56bf41c2307:maxresdefault.jpg)

---

## Vision & Player Experience

- **Player Fantasy:** Command a starship crew across hostile space, plundering enemy vessels and doing whatever it takes to survive
- **Core Loop:** Prep Crew/Ship → Encounter Event → Battle/Board → Salvage → Upgrade → Repeat.
- **Progression Loop:** Crew members leveling up, ship upgrades, meta-progression

![Starships Unlimited: Weapon Loadouts/System Status](attachment:e611739d-926f-44d7-8bfc-a14750ac173a:Starships-Unlimited-V3-Shot.jpg)

Starships Unlimited: Weapon Loadouts/System Status

![Starships Unlimited: Maneuvers](attachment:24b69e49-49f1-48ee-b695-bea9cc4750c3:00001323.jpg)

Starships Unlimited: Maneuvers

---

## Game Systems

- **Primary Mechanics**
    - Phase-based turn system (navigation, engines, offence, defence, crew action.
    - Ship to ship combat (weapons from long to short range (torpedoes, rail guns, gatling turrets), effectiveness of engagement determined by maneuvering, speed, and defensive systems (mix of ship upgrade tier and crew member skill)
    - Boarding action inside enemy ships. (ships join as one map, turn initiative based)
- **Secondary Mechanics**
    - Crew progression
    - Ship upgrades (weapons etc)
    - **Ship-building (modules, crew quarters, weapons).**
    - Crew equipment
    - Resource system.
    - Objective beyond winning battles and looting ships.
    - Meta-progression
- **Controls:** Mostly point-and-click with some hotkeys.
- **UI:** Player ship in the middle, enemy ship and info panels move based on relative bearing and aspect

![SOS2 combat: Point defense and weapon range](attachment:cc70d2e5-ca14-4a6a-82df-afef3a4a1e9e:hq720.jpg)

SOS2 combat: Point defense and weapon range

![Heat/Energy/Distance from enemy (bottom right)](attachment:39368597-da99-4f54-b650-dc20e7c0da88:fsumgn49nho51.webp)

Heat/Energy/Distance from enemy (bottom right)

---

## Content & Presentation

- **Art Direction:** Angled Top-down square grid (Rimworld), minimalist sci-fi, not much animation for character sprites or anything

**Audio Direction:** 

- Soundtrack (Battle: Tense outrun/electronic + ship building: atmospheric hums) - Possible inspirations:
    - https://music.youtube.com/playlist?list=PLeRKoD9LQiPhthrEMbG9PAIrW5kJv1jXk&si=4bBywOQuYw5I2rzx
    - https://music.youtube.com/watch?v=HMT9ecdRHBc&si=cHLn-NgVcFRhQy_N
    - https://music.youtube.com/watch?v=Ni0f4LBeVqU&si=4YXoXFZOiSfsdQHB
    - https://music.youtube.com/watch?v=eeU0-91dbNY&si=pDx6CmZoNON1ebPf
    - https://music.youtube.com/watch?v=1M45qxMtABw&si=UxN4c0RhQ8abzCqo
- Gritty minimalist combat sounds, sounds in space muffled/muted (dampen soundtrack during these sounds?)

![FTL: manning ship systems](attachment:205f0ee3-3f74-4056-af4f-10ecb6eb722c:u38hcnazf0061.png)

FTL: manning ship systems

![FTL: Boarding](attachment:7592f5c6-5cfe-41d1-8109-6a0e27b873d9:steamworkshop_webupload_previewfile_266502670_preview.jpg)

FTL: Boarding

---

## Technical & Production

- **Engine:** Godot
- **Constraints:** For multiplayer phases/turns need to resolve on a timer
- **Development Timeline:**
    - **MVP:**
        - Local (not multiplayer) only
        - Phase/Turn system and crew control
        - Ship to ship combat
        - Maneuvers affect gravity/movement for characters on the ship (see [Figure 9](https://www.notion.so/Figure-9-282a07d46e0b800e8221f97c18dc17b2?pvs=21))
        - Boarding, take/defend the objective cargo.
        - Reactive UI to aspect/relative bearing
    - **Stretch:**
        - Ship Upgrades
        - Crew Progression
        - Crew Equipment
        - Resource System
        - Meta-Progression
        - Story
        - Ship-building
        - Multiplayer

![Maneuvering affects engagement effectiveness through aspect to the enemy and relative bearing](attachment:ea434257-788f-4d04-bb41-a3c98230deef:rbi_en.png)

Maneuvering affects engagement effectiveness through aspect to the enemy and relative bearing

![images.jpg](attachment:2d05bcf3-13d2-4771-afbe-3a3c5aede16b:images.jpg)

![aspect-of-vessel-real-situation.jpg](attachment:b2c2d8a9-1f1a-4be3-a877-f7fd3bf73f31:aspect-of-vessel-real-situation.jpg)

---

### MVP Feedback

- Not created yet

---

### Future & Stretch Goals

- Not created yet
