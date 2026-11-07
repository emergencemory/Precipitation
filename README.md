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
    - https://en.wikipedia.org/wiki/The_Expanse_(TV_series) High-stakes space combat
    - https://en.wikipedia.org/wiki/Starships_Unlimited

---

## Vision & Player Experience

- **Player Fantasy:** Command a starship crew across hostile space, plundering enemy vessels and doing whatever it takes to survive
- **Core Loop:** Prep Crew/Ship → Encounter Event → Battle/Board → Salvage → Upgrade → Repeat.
- **Progression Loop:** Crew members leveling up, ship upgrades, meta-progression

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

---

## Content & Presentation

- **Art Direction:** Angled Top-down square grid (Rimworld), minimalist sci-fi, not much animation for character sprites or anything

**Audio Direction:** 

- Soundtrack:
Battle: Tense outrun/electronic
Menus: atmospheric hums
- SFX:
Gritty minimalist combat sounds, sounds in space muffled/muted
Beeps/Chirps/Clicks for UI sounds


---

## Technical & Production

- **Engine:** Godot
- **Constraints:** For multiplayer phases/turns need to resolve on a timer or by fully asynchronous
- **Development Timeline:**
    - **MVP:**
        - Local (not multiplayer) only
        - Phase/Turn system and crew control
        - Ship to ship combat
        - Maneuvers affect gravity/movement for characters on the ship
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

