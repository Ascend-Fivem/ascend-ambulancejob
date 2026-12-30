-- The hospitals are not in this file. In game, an admin types /hospital and places every point: they are kept in
-- data/hospitals.json.
Config = {}

-- Doctors
Config.MinimalDoctors = 2             -- With this many doctors on duty, checking in calls one of them instead of healing the player
Config.DocCooldown = 1                -- Minutes between two calls to the doctors
Config.CallBlipTime = 180             -- Seconds a call stays on the map of the doctors

-- Hospital
Config.WipeInventoryOnRespawn = true  -- Players lose their items when they respawn at the hospital, not their cash
Config.RespawnAtNearestHospital = true -- false: always at the first hospital of the list
Config.BillCost = 2000                -- Price of checking in and of a respawn, taken from the bank
Config.AIHealTimer = 20               -- Seconds in the bed before the player is healed
Config.BedCamera = true               -- The camera looks at the bed from above
Config.BedScenario = 'SIT_GROUND_EXHAUSTED' -- What the player does in the bed. It shows with "set 6m_animations 1" in config.cfg

-- Death
Config.ReviveInterval = 360           -- Seconds of last stand, before the player bleeds out
Config.MinimumRevive = 300            -- Anyone can use a first aid kit on them once this many seconds are left. Doctors never wait
Config.HoldToRespawn = 5              -- Seconds to hold E to respawn after bleeding out
Config.LeaveWhileDown = true          -- Leaving the server while down: the player pays the hospital when they come back

-- Items
Config.PainkillerInterval = 60        -- Seconds one painkiller lasts
Config.HealPoints = 10                -- Health one ifak gives back, out of 100
Config.LockerSlots = 50
Config.LockerWeight = 100000
Config.Cabinet = {                    -- What the medicine cabinet of a hospital sells to doctors
    { name = 'firstaid', price = 25 },
    { name = 'bandage', price = 5 },
    { name = 'painkillers', price = 10 },
    { name = 'ifaks', price = 15 }
}

-- Injuries. The damage is in points of health, out of 100.
Config.HealthDamage = 5               -- Under this, a hit causes no injury
Config.ForceInjury = 35               -- From this, a hit always causes one
Config.MaxInjuryChanceMulti = 3       -- So does a hit bigger than HealthDamage this many times
Config.ArmorDamage = 5                -- A vest that lost this much stopped a bullet in the chest
Config.DamageMinorToMajor = 35        -- From this, any weapon causes a major injury
Config.AlwaysBleedChance = 70         -- Chance, in percent, that a small bullet wound bleeds
Config.MajorArmoredBleedChance = 45   -- Chance, in percent, that a major injury bleeds through armor
Config.AlertShowInfo = 2              -- With more injuries than this, the message no longer names them
Config.MessageTimer = 12              -- Seconds between two messages about the injuries

-- A weapon with one of these words in its name always causes a major injury.
Config.MajorWeapons = { 'shotgun', 'sniper', 'rifle', 'musket', 'launcher', 'minigun', 'revolver' }

-- Effects of the injuries
Config.HeadInjuryTimer = 30           -- Seconds between two effects of a head injury
Config.HeadInjuryChance = 25          -- In percent: the player blacks out
Config.ArmInjuryTimer = 30            -- Seconds between two moments without shooting
Config.LegInjuryTimer = 15            -- Seconds between two chances to stumble
Config.LegInjuryChance = {            -- In percent
    Running = 50,
    Walking = 15
}

-- Bleeding
Config.BleedTickRate = 30             -- Seconds between two losses of health
Config.BleedTickDamage = 8            -- Points of health lost each time, multiplied by the bleed level (1 to 4)
Config.BleedMovementTick = 10         -- Moving while bleeding a lot brings the next loss this many seconds closer
Config.BleedMovementAdvance = 3       -- ... and the next bleed level this many ticks closer
Config.AdvanceBleedTimer = 10         -- Ticks before the bleed level goes up
Config.FadeOutTimer = 2               -- Ticks before the screen goes black for a moment
Config.BlackoutTimer = 10             -- Fades before the player falls

-- Vehicles. The grade is the key: a grade also gets the vehicles of the lower ones.
Config.AuthorizedVehicles = {
    [0] = {
        ['ambulance'] = 'Ambulance'
    }
}
Config.Helicopter = 'polmav'

-- Asks Medal (medal.tv) to save a clip when the player goes down, if Medal runs on their PC. See README.md.
Config.Medal = {
    Enabled = true
}

-- The parts of the body. limp: the player can't run. critical: without armor, it always bleeds.
-- stagger: chance, in percent, that a minor or a major hit makes the player fall.
Config.BodyParts = {
    HEAD = { label = Lang:t('body.head') },
    NECK = { label = Lang:t('body.neck') },
    SPINE = { label = Lang:t('body.spine'), limp = true, critical = true, stagger = { armored = true, major = 60, minor = 30 } },
    UPPER_BODY = { label = Lang:t('body.upper_body'), critical = true, stagger = { armored = false, major = 60, minor = 30 } },
    LOWER_BODY = { label = Lang:t('body.lower_body'), limp = true, critical = true },
    LARM = { label = Lang:t('body.left_arm') },
    LHAND = { label = Lang:t('body.left_hand') },
    LFINGER = { label = Lang:t('body.left_fingers') },
    LLEG = { label = Lang:t('body.left_leg'), limp = true, stagger = { armored = true, major = 100, minor = 85 } },
    LFOOT = { label = Lang:t('body.left_foot'), limp = true, stagger = { armored = true, major = 100, minor = 100 } },
    RARM = { label = Lang:t('body.right_arm') },
    RHAND = { label = Lang:t('body.right_hand') },
    RFINGER = { label = Lang:t('body.right_fingers') },
    RLEG = { label = Lang:t('body.right_leg'), limp = true, stagger = { armored = true, major = 100, minor = 85 } },
    RFOOT = { label = Lang:t('body.right_foot'), limp = true, stagger = { armored = true, major = 100, minor = 100 } }
}

-- ZexM tells where a bullet hit in three words, and nothing for a fall, a car or a punch. One of these parts is picked.
Config.HitZones = {
    head = { 'HEAD', 'HEAD', 'HEAD', 'NECK' },
    body = { 'UPPER_BODY', 'UPPER_BODY', 'LOWER_BODY', 'SPINE', 'LARM', 'RARM', 'LHAND', 'RHAND', 'LFINGER', 'RFINGER' },
    legs = { 'LLEG', 'LLEG', 'RLEG', 'RLEG', 'LFOOT', 'RFOOT' },
    fall = { 'LLEG', 'RLEG', 'LFOOT', 'RFOOT', 'LOWER_BODY' },
    crash = { 'HEAD', 'NECK', 'UPPER_BODY', 'LARM', 'RARM' },
    other = { 'HEAD', 'UPPER_BODY', 'UPPER_BODY', 'LOWER_BODY', 'LARM', 'RARM', 'LLEG', 'RLEG' }
}

Config.WoundStates = {
    Lang:t('states.irritated'),
    Lang:t('states.quite_painful'),
    Lang:t('states.painful'),
    Lang:t('states.really_painful')
}

Config.BleedingStates = {
    { label = Lang:t('states.little_bleed') },
    { label = Lang:t('states.bleed') },
    { label = Lang:t('states.lot_bleed') },
    { label = Lang:t('states.big_bleed') }
}
