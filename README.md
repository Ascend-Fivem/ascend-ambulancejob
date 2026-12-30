# ascend-ambulancejob

The EMS job, death, last stand and injuries for `ascend-base`, on ZexM.

It needs `ascend-base`, `ox_lib`, `ox_target` and `ox_inventory`, started before it:

```cfg
ensure ascend-ambulancejob
```

While it runs, `ascend-base` leaves the dead players to it. Stop it, and `ascend-base` gets them up again as before.

## Placing the hospitals

No hospital is set at the start: the places of GTA V don't exist in GTA VI. In game, as an admin:

1. Stand at the check-in desk and type `/hospital`, then **New hospital here**.
2. Go to each other point, type `/hospital` again, open the hospital and choose what to add: beds, on/off duty, lockers, medicine cabinet, ambulance garage, helicopter pad, elevator (ground floor and roof), beds for prisoners.
3. For a garage or a helicopter pad, park a vehicle where the ambulance must come out.

Placed one wrong? **Remove the closest point** in the same menu. Everything is kept in `data/hospitals.json`.

Without a hospital, a player respawns at the place of `Death.Places` in the `config.lua` of `ascend-base`. Without a bed, at the check-in desk.

## Going down

- **Last stand** (6 minutes): the player is on the ground. A doctor can revive them at once. After one minute, anybody with a first aid kit can.
- **Dead**: the player holds E to respawn at the hospital. It costs `BillCost` and, with `WipeInventoryOnRespawn`, their items. Not their cash.
- Leaving the server while down doesn't help: they come back at the hospital, and pay.

All the times and prices are in `config.lua`.

## Commands

| Command | Who | What |
|---|---|---|
| `/911e <message>` | everybody | Calls the doctors on duty |
| `/status` | doctors | The injuries of the closest player |
| `/heal` | doctors | Treats the closest player, with a bandage |
| `/revivep` | doctors | Revives the closest player, with a first aid kit |
| `/hospital` | admins | Places the hospitals |
| `/revive [id]` | admins | From `ascend-base` |
| `/aheal [id]`, `/kill [id]`, `/setpain [id]` | admins | Heals, kills, hurts |

Doctors can also aim at a player with `ox_target`. The job is `ambulance`: `/setjob <id> ambulance <grade>`.

## What ZexM can't do yet

- It says where a bullet hit (head, body or legs), but not what a fall, a car or a punch did. The hurt part of the body is then picked at random, among those that fit.
- These effects show only with a line in `config.cfg`. Without it, the rest works the same:

| Line | What it shows |
|---|---|
| `set 6m_demarches 1` | the player limps |
| `set 6m_natives_joueur 1` | the player falls when a leg gives way |
| `set 6m_animations 1` | the gestures, and sitting on the bed. Careful: the items of `ox_inventory` that still have a gesture of GTA V, such as the bandage, then stop working |

## For your scripts

Server: `exports['ascend-ambulancejob']:GetDoctorCount()`. The events `hospital:client:Revive`, `hospital:client:HealInjuries` (`'full'` or `'partial'`), `hospital:client:KillPlayer` and `hospital:client:SetPain` still work, sent by a server script. To revive somebody, use `exports['ascend-base']:RevivePlayer(source)`.

# Medal clip

Asks [Medal](https://medal.tv) to save a clip when a player goes down. **This is on by default.** It only does something for the players who have Medal running. The clip goes to their own Medal library, tagged `ascend`: neither your server nor this resource receives it. To turn it off:

```lua
Config.Medal = { Enabled = false }
```

# License

    Ascend Framework
    Copyright (C) 2021 Joshua Eger

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <https://www.gnu.org/licenses/>
