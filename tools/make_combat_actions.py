#!/usr/bin/env python3
"""Generate Manners: Combat's exact, trigger-backed action catalog.

Only non-passive learned spells with a runtime signal Manners implements are
written. This deliberately excludes rotation, proc and context-only rows.
"""

import argparse
import os
import re
import sys
import tempfile

from audit_combat import owners, index_rows
from audit_ids import CLASS_BIT, Client, FLAVOURS, build_for, num, rows as table_rows

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Modules", "Combat", "ActionsData.lua")
CLASSES = {
    "camelot": ("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN",
                "MAGE", "WARLOCK", "DRUID"),
    "vanilla": ("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN",
                "MAGE", "WARLOCK", "DRUID"),
    "tbc": ("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN",
            "MAGE", "WARLOCK", "DRUID"),
    "mists": ("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT",
              "SHAMAN", "MAGE", "WARLOCK", "DRUID", "MONK"),
    "mainline": ("WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT",
                 "SHAMAN", "MAGE", "WARLOCK", "DRUID", "MONK", "DEMONHUNTER", "EVOKER"),
}
ENEMY_TARGETS = {2, 6, 15, 16, 24, 28, 31, 53, 54, 59, 79, 104, 126}
SELF_TARGETS = {1}
# 132: the target and their party (Forever's Prayer of Healing).
FRIEND_TARGETS = {21, 25, 35, 45, 57, 61, 90, 105, 118, 132}
# Of those, your party or raid alone, yourself in it (Buffs.lua reads it so too).
GROUP_TARGET = 57
PARTY_TARGETS = {3, 4, 20, 30, 31, 33, 34, 56, 58, 59}
RAID_HEAL_TARGETS = {56, 57, 58, 59, 61, 70, 118}
HEAL_EFFECTS = {10, 67, 75, 136}
PURGE_EFFECTS = {38, 126}
RESOURCE_EFFECTS = {30, 137}
# The powers a class's own bar may show, which is what the need `lowpower` reads
# (UnitPowerType): mana, rage, focus, energy, runic power, lunar power, maelstrom,
# insanity, fury, pain. Never combo points, runes, soul shards, holy power, chi or
# arcane charges: a spell that gives those does nothing for a low bar.
BAR_POWERS = {0, 1, 2, 3, 6, 8, 11, 13, 17, 18}
DEFENSE_AURAS = {
    37, 38, 39, 40, 41, 47, 49, 51, 69, 74, 113, 114, 125, 126,
    147, 194, 229, 255, 295, 310, 316, 381, 393, 414, 421, 422,
    436, 507, 528, 529,
    # Feign Death, damage taken cut (Shield Wall, Pain Suppression), Mana Shield.
    66, 87, 97,
}
# A shield laid on a friend (Power Word: Shield, Blessing of Protection, Pain
# Suppression): offered with the heals, when a friend is low.
FRIEND_GUARD_AURAS = {39, 69, 87, 97}
# Any unit, friend or foe (Banish): not a friend's shield.
ANY_TARGET = {25}
# Spells for the pet alone: Mend Pet's button and the pet's own bar keep them.
PET_ONLY = {"Health Funnel", "Bestial Wrath"}
FORM_AURAS = {36, 56, 110, 223, 268, 293, 311, 668}
DAMAGE_EFFECTS = {2, 7, 8, 9, 17, 31, 58, 121}
DISPEL_NAMES = {1: "Magic", 2: "Curse", 3: "Disease", 4: "Poison", 9: "Enrage"}
# A class's defence whose effects say nothing of it: Vanish is a script and two
# trigger spells. Only the ranks a skill line teaches (457437, of the same name, is
# somebody else's).
UNSEEN_DEFENCES = {"Vanish": "ROGUE"}
# The auras that forbid a spell for a while after it, or another of its family:
# Forbearance and Weakened Soul. A spell's own text names the one it meets
# ("$25771d", its length, Spell.Description_lang).
LOCKOUTS = (25771, 6788)
# What lets one spell through its lockout: a talent you know (Light's Revocation) or an
# aura on you (Divine Insight). By the lowest rank of the spell.
LOCK_FREE = {642: 146956}
LOCK_BUFF = {17: 123266}
# The talents that take seconds off one, by their effect on how long a spell lasts (aura
# 107, 1; Sacred Duty's other is a cooldown's): Sacred Duty and Holy Reprieve.
LOCK_SHORTER = {25771: (1224697, 469445)}
# The heals that take time off Weakened Soul on the one they land on: Divine Grace all of
# it; those Renewed Hope names what its second effect says (Classic Era's has none).
SOUL = 6788
SOUL_ENDED_BY = ("Divine Grace",)
RENEWED_HOPE = 425280
RENEWED_HEALS = ("Flash Heal", "Lesser Heal", "Heal", "Greater Heal", "Penance")
# How long the prompt itself takes a hidden aura to be on you after your own cast
# (MomentsSense.lua, HELD_SECONDS): a shorter one is written down.
HELD_SECONDS = 30
# A shield or a beacon left on a friend for this long is asked for once a person: a heal
# over time, which is worth casting again, is far shorter on every client.
LASTING_SECONDS = 300


def slug(text):
    word = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return word[:64] or "action"


def internal_name(name):
    lower = name.lower()
    return (
        re.search(r"\b(test|debug|qa)\b", lower) is not None
        or "coefficient" in lower
        or "damage check" in lower
        or "<nnf>" in lower
        or "considering " in lower
        or "hella " in lower
    )


def silences(name, classes, effects):
    """A priest's Silence: it carries no interrupt effect (68), only the apply
    aura "Silence" (27) on an enemy, but it is the priest's answer to a caster
    and is offered with the interrupts. Nobody else's silence is taken in."""
    return name == "Silence" and "PRIEST" in classes and any(
        num(effect.get("effect")) == 6 and num(effect.get("aura")) == 27
        and effect["t0"] in ENEMY_TARGETS for effect in effects)


def target_set(effects, field="t0"):
    return {num(effect.get(field)) for effect in effects}


def passive(misc, spell):
    for row in misc.get(spell, ()):
        if num(row.get("DifficultyID")) == 0:
            return bool(num(row.get("Attributes_0")) & 0x40)
    return False


def defense_aura(effect):
    aura = num(effect.get("aura"))
    if aura not in DEFENSE_AURAS:
        return False
    if aura in {87, 113, 114, 125, 126, 147, 255, 295, 381, 436, 507}:
        base = effect.get("base")
        # An integer with a die of one side is one less than the amount (Righteous
        # Fury's -1 is nothing at all, and it only draws attacks to you).
        if base is not None and effect.get("die") == 1:
            base += 1
        basef = effect.get("basef") or 0
        return (base is not None and base < 0) or basef < 0
    return True


def fills_bar(effects, costs):
    """Whether the spell fills a bar of yours it does not spend: `costs` is its
    SpellPower rows, where a cost below nothing is a gain (Empower Rune Weapon)."""
    gives = {num(effect.get("misc0")) for effect in effects if effect["effect"] in RESOURCE_EFFECTS}
    spends = set()
    for cost in costs:
        power, amount = num(cost.get("PowerType")), num(cost.get("ManaCost"))
        if amount < 0:
            gives.add(power)
        elif amount > 0 or any(float(cost.get(field) or 0) > 0 for field in (
                "ManaCostPerLevel", "ManaPerSecond", "PowerCostPct", "PowerCostMaxPct", "PowerPctPerSecond")):
            spends.add(power)
    return bool((gives & BAR_POWERS) - spends)


def classify(effects, costs=()):
    targets = target_set(effects)
    effect_ids = {num(effect.get("effect")) for effect in effects}
    auras = {num(effect.get("aura")) for effect in effects}
    if any(effect["effect"] == 68 and effect["t0"] in ENEMY_TARGETS for effect in effects):
        return "interrupt"
    if any(effect["effect"] in PURGE_EFFECTS and effect["t0"] in ENEMY_TARGETS for effect in effects):
        return "enemy_dispel"
    heal_targets = {effect["t0"] for effect in effects if effect["effect"] in HEAL_EFFECTS}
    if heal_targets & PARTY_TARGETS and not (targets & ENEMY_TARGETS) and not (effect_ids & DAMAGE_EFFECTS):
        return "party_heal"
    if heal_targets & FRIEND_TARGETS and not (targets & ENEMY_TARGETS) and not (effect_ids & DAMAGE_EFFECTS):
        return "target_heal"
    if not (targets & ENEMY_TARGETS) and not (effect_ids & DAMAGE_EFFECTS) \
            and any(effect["effect"] == 6 and effect["t0"] in FRIEND_TARGETS - ANY_TARGET
                    and num(effect.get("aura")) in FRIEND_GUARD_AURAS and defense_aura(effect)
                    for effect in effects):
        return "target_heal"
    if heal_targets & SELF_TARGETS:
        if targets & ENEMY_TARGETS:
            return "enemy_self_heal"
        return "self_heal"
    resource_targets = {effect["t0"] for effect in effects if effect["effect"] in RESOURCE_EFFECTS}
    if resource_targets and resource_targets <= SELF_TARGETS \
            and not (targets & (ENEMY_TARGETS | {87})) and not (effect_ids & DAMAGE_EFFECTS) \
            and fills_bar(effects, costs):
        return "self_resource"
    if (not (targets & ENEMY_TARGETS)) and not (auras & FORM_AURAS) \
            and any(effect["effect"] == 6 and effect["t0"] in SELF_TARGETS and defense_aura(effect)
                    for effect in effects):
        return "self_defense"
    return None


def category_row(key, name, ranks, category, effects, cooldown, extra):
    row = {
        "key": key, "name": name, "ranks": ranks, "category": category,
        "cooldown": max(0, cooldown / 1000),
    }
    # A cast on yourself is written so only where the spell has something for a
    # friend too: one that lands on nobody else needs no target line, which would
    # take your target away and hand it back at every press.
    onself = {"self": True} if any(effect["t0"] in FRIEND_TARGETS for effect in effects) else {}
    if category == "interrupt":
        row.update(needs=("fight", "ready", "enemy", "casting", "interruptible", "inrange", "usable"),
                   stop=True, fast=True, guard="twice", blind="weak")
    elif category == "enemy_dispel":
        kinds = set()
        purge = False
        for effect in effects:
            if effect["effect"] not in PURGE_EFFECTS:
                continue
            dispel = num(effect.get("misc0"))
            if effect["effect"] == 126 or dispel == 1:
                kinds.add("Magic")
                purge = True
            elif dispel in DISPEL_NAMES:
                kinds.add(DISPEL_NAMES[dispel])
            if dispel == 9:
                kinds.add("")
        row.update(needs=("fight", "ready", "usable", "enemy", "inrange", "removable"),
                   stop=True, guard="twice", kinds=sorted(kinds), purge=purge)
    elif category == "self_heal":
        row.update(needs=("fight", "ready", "usable", "lowhealth"), stop=True, fast=True,
                   guard="twice", **onself)
    elif category == "enemy_self_heal":
        row.update(needs=("fight", "ready", "usable", "lowhealth", "enemy", "inrange"),
                   stop=True, fast=True, guard="twice")
    elif category == "target_heal":
        # Every effect it has for a friend is for the group's alone: refused for a stranger.
        friends = {effect["t0"] for effect in extra["taught"] if effect["t0"] in FRIEND_TARGETS}
        needs = ("fight", "ready", "usable", "friendly", "friendlowhealth", "inrange")
        if friends == {GROUP_TARGET}:
            needs = ("fight", "ready", "usable", "friendly", "ingroup", "friendlowhealth", "inrange")
        row.update(needs=needs, stop=True, fast=True, guard="twice")
    elif category == "party_heal":
        row.update(needs=("fight", "ready", "usable", "partylowhealth"), stop=True, fast=True,
                   guard="twice")
        heal_targets = {effect["t0"] for effect in effects if effect["effect"] in HEAL_EFFECTS}
        if not (heal_targets & RAID_HEAL_TARGETS):
            row["partyOnly"] = True
    elif category == "self_resource":
        needs = ["fight", "ready", "usable", "lowpower"]
        if any(effect["aura"] == 301 for effect in effects):
            needs.append("healthabove")
        row.update(needs=tuple(needs), stop=True, fast=True, guard="twice", **onself)
    elif category == "self_defense":
        row.update(needs=("fight", "ready", "usable", "lowhealth", "missingown"), stop=True, fast=True,
                   guard="twice", **onself)
        # Shorter than the prompt would hold it for, and ready again before that.
        if 0 < extra["lasts"] < HELD_SECONDS and row["cooldown"] < HELD_SECONDS:
            row["lasts"] = extra["lasts"]
        # Still on you when it could be cast again, its aura the spell's own.
        if extra["worn"] and extra["stays"] > row["cooldown"]:
            row["tile"] = True
    if category == "target_heal" and extra["laid"] and extra["stays"] >= LASTING_SECONDS:
        row["needs"] += ("missingon",)
    lock = extra["lockout"]
    if lock:
        row["lockout"] = dict(lock, on="target") if category == "target_heal" else lock
        after = "friendly" if category == "target_heal" else "usable"
        needs = list(row["needs"])
        needs.insert(needs.index(after) + 1, "nolockout")
        row["needs"] = tuple(needs)
    if extra["with"]:
        row["with"] = extra["with"]
    return row


CLASS_SKILLS = 7   # SkillLine.CategoryID: a class's own; 9 is a race's
FROM_A_RUNE = 3    # SkillLineAbility.AcquireMethod: Season of Discovery's


def still_to_learn(client, class_name, ranks):
    """Whether the class is taught any of these as it levels, or has it as a talent: True, the races that are (a
    mask), or None. A rune's, a race's, an item's and a creature's are not."""
    own = {num(row["ID"]) for row in table_rows(client.path("SkillLine"))
           if num(row["CategoryID"]) == CLASS_SKILLS}
    races = [ability["race"] for spell in ranks for ability in client.sla.get(spell, ())
             if ability["class"] & CLASS_BIT[class_name] and ability["line"] in own
             and ability["acquire"] != FROM_A_RUNE]
    # A talent is no class's by its skill line, only by its tree.
    if 0 in races or client.talent_spells.intersection(ranks):
        return True
    if not races:
        return None
    mask = 0
    for race in races:
        mask |= race
    return mask if mask > 0 else True


def action_rows(flavour, cache, sister=None):
    """Each class's rows on one client. `sister`: {spell: (name, category)} of the other
    old-world client (sisters), for a spell this one has under the same name and
    whose effects here say too little to file it by."""
    sister = sister or {}
    client = Client(flavour, cache, False)
    names = client.names
    misc = index_rows(client, "SpellMisc")
    cooldowns = index_rows(client, "SpellCooldowns")
    powers = index_rows(client, "SpellPower")
    cast_times = index_rows(client, "SpellCastTimes", "ID")
    lengths = index_rows(client, "SpellDuration", "ID")
    categories = index_rows(client, "SpellCategories")
    families = index_rows(client, "SpellCategory", "ID")
    texts = index_rows(client, "Spell", "ID")
    spell_owners = owners(client)

    def seconds(spell):
        """How long the spell's aura lasts, or 0."""
        return max([0] + [num(row.get("Duration")) / 1000 for own in misc.get(spell, ())
                          for row in lengths.get(num(own.get("DurationIndex")), ())])

    def stays(spell):
        """The same, one with no end lasting for ever."""
        endless = any(num(row.get("Duration")) < 0 for own in misc.get(spell, ())
                      for row in lengths.get(num(own.get("DurationIndex")), ()))
        return float("inf") if endless else seconds(spell)

    def leaves(spell, targets):
        """Whether the spell's own aura is what it leaves on one of these targets."""
        return any(num(effect.get("effect")) == 6 and effect["t0"] in targets
                   for effect in client.effects.get(spell, ()))

    def shared(spell):
        """(category, seconds) of the wait a spell shares with others, or None."""
        wait = max([0] + [num(row.get("CategoryRecoveryTime")) for row in cooldowns.get(spell, ())])
        for row in categories.get(spell, ()):
            if num(row.get("DifficultyID")) == 0 and num(row.get("Category")) and wait > 1500:
                return num(row["Category"]), wait / 1000
        return None

    def charge(spell):
        """What one charge of the spell takes to come back, in milliseconds: its real
        wait where the cooldown says a second (SpellCategory, ChargeRecoveryTime)."""
        return max([0] + [num(family.get("ChargeRecoveryTime")) for row in categories.get(spell, ())
                          for family in families.get(num(row.get("ChargeCategory")), ())])

    def names_lock(spell, aura):
        """Whether the spell is this client's and its text speaks of the lockout: an id
        may be another spell, or an empty one, on another."""
        return spell in names and any(names[aura] in (row.get("Description_lang") or "")
                                      for row in texts.get(spell, ()))

    def cut(spell, kind):
        """The seconds an effect of a talent takes off (counted in milliseconds), of the
        effects with this (aura, misc)."""
        return max([0] + [-value / 1000 for effect in client.effects.get(spell, ())
                          if (num(effect.get("aura")), num(effect.get("misc0"))) == kind
                          for value in (effect.get("base") or 0, effect.get("basef") or 0) if value <= -1000])

    def cast_by_name(wanted):
        """The spells of those names a skill line teaches, without what they trigger
        (Penance's bolts cost nothing and wait for nothing)."""
        return sorted(spell for spell in client.sla if names.get(spell) in wanted
                      and (powers.get(spell) or cooldowns.get(spell)))

    def lockout(ranks):
        """The aura every rank's own text says forbids it, with what lets the spell
        through or ends the aura early on this client, or None."""
        for aura in LOCKOUTS:
            if not (ranks and all(any("$%dd" % aura in (row.get("Description_lang") or "")
                                      for row in texts.get(spell, ())) for spell in ranks)):
                continue
            lock = {"aura": aura, "seconds": seconds(aura)}
            free, buff = LOCK_FREE.get(min(ranks)), LOCK_BUFF.get(min(ranks))
            if names_lock(free, aura):
                lock["free"] = free
            if names_lock(buff, aura):
                lock["buff"] = buff
            shorter = {talent: cut(talent, (107, 1)) for talent in LOCK_SHORTER.get(aura, ())
                       if names_lock(talent, aura)}
            if shorter:
                lock["shorter"] = shorter
            eased = []
            if aura == SOUL and cast_by_name(SOUL_ENDED_BY):
                eased.append({"ranks": cast_by_name(SOUL_ENDED_BY), "seconds": seconds(aura)})
            if aura == SOUL and cut(RENEWED_HOPE, (4, 0)):
                eased.append({"known": RENEWED_HOPE, "ranks": cast_by_name(RENEWED_HEALS),
                              "seconds": cut(RENEWED_HOPE, (4, 0))})
            if eased:
                lock["eased"] = eased
            return lock
        return None

    # The spells a class is taught, by the wait they share.
    waits = {}
    for spell, classes in spell_owners.items():
        if client.sla.get(spell) and shared(spell):
            for class_name in classes:
                waits.setdefault((class_name, shared(spell)[0]), {})[spell] = shared(spell)[1]
    grouped = {}
    priority = {
        "interrupt": 0, "enemy_dispel": 1, "party_heal": 2, "target_heal": 3,
        "self_defense": 4, "self_heal": 5, "enemy_self_heal": 6, "self_resource": 7,
    }
    for spell, classes in spell_owners.items():
        if spell not in names or passive(misc, spell):
            continue
        if internal_name(names[spell]) or names[spell] in PET_ONLY:
            continue
        casting = False
        for row in misc.get(spell, ()):
            index = num(row.get("CastingTimeIndex"))
            casting = casting or any(num(cast.get("Base")) > 0 for cast in cast_times.get(index, ()))
        has_cost = any(any(num(cost.get(field)) != 0 for field in (
            "ManaCost", "ManaCostPerLevel", "ManaPerSecond", "PowerCostPct",
            "PowerCostMaxPct", "PowerPctPerSecond", "OptionalCost",
        )) for cost in powers.get(spell, ()))
        has_cooldown = any(max(num(row.get("RecoveryTime")), num(row.get("CategoryRecoveryTime"))) > 0
                           for row in cooldowns.get(spell, ()))
        borrowed = sister.get(spell)
        if borrowed and not (borrowed[0] == names[spell] and client.sla.get(spell)):
            borrowed = None
        if not (casting or has_cost or has_cooldown or borrowed):
            continue
        category = classify(client.effects.get(spell, ()), powers.get(spell, ()))
        if UNSEEN_DEFENCES.get(names[spell]) in classes:
            category = "self_defense" if client.sla.get(spell) else None
        if not category and borrowed:
            category = borrowed[1]
        if not category and silences(names[spell], classes, client.effects.get(spell, ())):
            category = "interrupt"
        if not category:
            continue
        for class_name in CLASSES[flavour]:
            if class_name not in classes:
                continue
            name = names[spell]
            group = grouped.setdefault((class_name, name, category), {
                "key": "", "name": name,
                "category": category, "ranks": [], "effects": [], "cooldown": 0,
            })
            if priority[category] < priority[group["category"]]:
                group["category"] = category
            group["ranks"].append(spell)
            group["effects"].extend(client.effects.get(spell, ()))
            group["cooldown"] = max(group["cooldown"], charge(spell))
            for row in cooldowns.get(spell, ()):
                group["cooldown"] = max(group["cooldown"], num(row.get("RecoveryTime")),
                                        num(row.get("CategoryRecoveryTime")))
    by_class = {class_name: [] for class_name in CLASSES[flavour]}
    for (class_name, _, _), group in grouped.items():
        group["key"] = "combat-" + group["category"] + "-" + slug(group["name"])
        group["ranks"].sort(key=lambda spell: (
            client.levels.get(spell, (0, 0))[1], client.levels.get(spell, (0, 0))[0], spell
        ), reverse=True)
        # What the class is taught: by a skill line, or, where none teaches any of it
        # (a spec's own spells on Mists and retail), the lowest id. An item's or a
        # creature's spell of the same name says nothing of the player's.
        taught = [spell for spell in group["ranks"] if client.sla.get(spell)] or [min(group["ranks"])]
        together = {}
        for spell in group["ranks"]:
            if shared(spell):
                together.update(waits.get((class_name, shared(spell)[0]), {}))
        by_class[class_name].append(category_row(
            group["key"], group["name"], group["ranks"], group["category"],
            group["effects"], group["cooldown"], {
                "taught": [effect for spell in taught for effect in client.effects.get(spell, ())],
                "lasts": max(seconds(spell) for spell in taught),
                "stays": max(stays(spell) for spell in taught),
                "worn": all(leaves(spell, SELF_TARGETS) for spell in taught),
                "laid": all(leaves(spell, FRIEND_TARGETS) for spell in taught),
                "lockout": lockout(taught),
                "with": {spell: wait for spell, wait in together.items() if names[spell] != group["name"]},
            }))
    order = {"interrupt": 0, "enemy_dispel": 1, "self_heal": 2, "enemy_self_heal": 3,
             "self_defense": 4, "target_heal": 5, "party_heal": 6, "self_resource": 7}
    for class_name, rows in by_class.items():
        # A name filed both as cast on yourself and on a friend (Mana Shield, Barkskin,
        # the wards; Power Word: Shield) stays one row, the one with the class's own
        # spell: the lowest id, an item's or a creature's namesake having come later.
        first = {}
        for row in rows:
            if row["category"] in ("self_defense", "target_heal"):
                first[row["name"]] = min(first.get(row["name"], min(row["ranks"])), min(row["ranks"]))
        rows[:] = [row for row in rows if row["category"] not in ("self_defense", "target_heal")
                   or first[row["name"]] in row["ranks"]]
        rows.sort(key=lambda row: (order[row["category"]], row["name"]))
    for class_name, rows in by_class.items():
        for row in rows:
            learned = still_to_learn(client, class_name, row["ranks"])
            if learned:
                row["later"] = learned
    if any(len(rows) + 11 > 64 for rows in by_class.values()):
        raise ValueError("%s has a class with more than 64 combat action slots" % flavour)
    if client.missing:
        raise RuntimeError("%s: combat action tables missing: %s"
                           % (flavour, ", ".join(client.missing)))
    return by_class


def sisters(data):
    """What Forever's and Classic Era's lists have to lend each other: two versions of
    one spell book, where one's effects show what the other's hide in a script (Era's
    Flash of Light and Barkskin; Forever's Riptide, Earth Shield, Elune's Grace)."""
    return {flavour: {spell: (row["name"], row["category"]) for rows in data[other].values()
                      for row in rows for spell in row["ranks"]}
            for flavour, other in (("camelot", "vanilla"), ("vanilla", "camelot"))}


def lua(value, depth=0):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, float):
        if value.is_integer():
            return str(int(value))
        return repr(value)
    if isinstance(value, str):
        return '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    if isinstance(value, (tuple, list)):
        if not value:
            return "{}"
        indent = "\t" * depth
        body = ", ".join(lua(item, depth + 1) for item in value)
        return "{" + body + "}"
    if isinstance(value, dict):
        if not value:
            return "{}"
        parts = []
        for key in sorted(value):
            name = key if isinstance(key, str) else "[%d]" % key
            parts.append(("%s = %s" % (name, lua(value[key], depth + 1))))
        return "{ " + ", ".join(parts) + " }"
    raise TypeError(type(value))


def render(data):
    out = [
        "-- Generated by tools/make_combat_actions.py from each client's exact DB2 build.",
        "-- Only spells with a runtime detection signal are included; never edit this file.",
        "",
        'local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")',
        "local GENERATED = {",
    ]
    for flavour in FLAVOURS:
        out.append('\t' + flavour + " = {")
        for class_name, rows in data[flavour].items():
            if rows:
                rendered = []
                for row in rows:
                    fields = {key: value for key, value in row.items() if key != "name"}
                    needs = fields.pop("needs")
                    kinds = fields.pop("kinds", None)
                    together = fields.pop("with", None)
                    bit = []
                    bit.append("key = " + lua(fields.pop("key")))
                    bit.append("category = " + lua(fields.pop("category")))
                    bit.append("ranks = " + lua(fields.pop("ranks")))
                    bit.append("needs = " + lua(needs))
                    bit.extend("%s = %s" % (key, lua(fields[key])) for key in sorted(fields))
                    if kinds:
                        bit.append("kinds = " + "{ " + ", ".join("[%s] = true" % lua(kind) for kind in kinds) + " }")
                    if together:
                        bit.append("with = " + "{ " + ", ".join(
                            "[%d] = %s" % (spell, lua(together[spell])) for spell in sorted(together)) + " }")
                    rendered.append("{ " + ", ".join(bit) + " }")
                out.append("\t\t%s = {" % class_name)
                for row in rendered:
                    out.append("\t\t\t" + row + ",")
                out.append("\t\t},")
        out.append("\t},")
    out.extend([
        "}",
        "",
        "-- A spell a row written by hand has already (MomentsData.lua), by id or by name,",
        "-- is not added twice; that row learns the spells its own wait is shared with.",
        "local function Named(key) return key and key:match(\"^combat%-[%w_]+%-(.+)$\") end",
        "local function Split(old, category) return (old == \"self_heal\" and category == \"target_heal\")",
        "\tor (old == \"target_heal\" and category == \"self_heal\") end",
        "local function Seen(categories, category)",
        "\tif not categories then return false end",
        "\tif categories[category] then return true end",
        "\tfor old in pairs(categories) do if not Split(old, category) then return true end end",
        "\treturn false",
        "end",
        "for _, catalogue in ipairs({ \"camelot\", \"vanilla\", \"tbc\", \"mists\", \"mainline\" }) do",
        "\tfor class, rows in pairs(GENERATED[catalogue] or {}) do",
        "\t\tlocal existing = ns.MOMENT_SETS[catalogue][class] or {}",
        "\t\tns.MOMENT_SETS[catalogue][class] = existing",
        "\t\tlocal used, named, last = {}, {}, 0",
        "\t\tfor _, row in ipairs(existing) do",
        "\t\t\tlast = math.max(last, row.slot or 0)",
        "\t\t\tfor _, id in ipairs(row.ranks or {}) do used[id] = row end",
        "\t\t\tlocal name = Named(row.key)",
        "\t\t\tif name then named[name] = named[name] or {}; named[name][row.category] = true end",
        "\t\tend",
        "\t\tfor _, row in ipairs(rows) do",
        "\t\t\tlocal name = Named(row.key)",
        "\t\t\tlocal new = not Seen(named[name], row.category)",
        "\t\t\tfor _, id in ipairs(row.ranks) do",
        "\t\t\t\tif used[id] then",
        "\t\t\t\t\tused[id].with = used[id].with or row.with",
        "\t\t\t\t\tnew = false",
        "\t\t\t\tend",
        "\t\t\tend",
        "\t\t\tif new then",
        "\t\t\t\tlast = last + 1",
        "\t\t\t\trow.slot = last",
        "\t\t\t\texisting[#existing + 1] = row",
        "\t\t\t\tns.MOMENT_DEFAULTS[row.key] = false",
        "\t\t\t\tns.MOMENT_KEYS[#ns.MOMENT_KEYS + 1] = row.key",
        "\t\t\t\tfor _, id in ipairs(row.ranks) do used[id] = row end",
        "\t\t\t\tnamed[name] = named[name] or {}; named[name][row.category] = true",
        "\t\t\tend",
        "\t\tend",
        "\tend",
        "end",
        "if ns.KeepOwnClient then ns.KeepOwnClient(ns.MOMENT_SETS) end",
        "",
    ])
    return "\n".join(out)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cache", default=os.environ.get("MANNERS_AUDIT_CACHE")
                        or os.path.join(tempfile.gettempdir(), "manners-audit-cache"))
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = {flavour: action_rows(flavour, args.cache) for flavour in FLAVOURS}
    for flavour, lent in sisters(data).items():
        data[flavour] = action_rows(flavour, args.cache, lent)
    text = render(data)
    if args.check:
        old = open(OUT, encoding="utf-8").read() if os.path.exists(OUT) else ""
        if old != text:
            print("ActionsData.lua is stale; run python tools/make_combat_actions.py", file=sys.stderr)
            return 1
        print("combat actions: exact DB2 catalog is current")
        return 0
    with open(OUT, "w", encoding="utf-8", newline="") as handle:
        handle.write(text)
    for flavour in FLAVOURS:
        classes = data[flavour]
        print("%s: %d trigger-backed actions" % (
            flavour, sum(len(rows) for rows in classes.values())))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
