#using scripts\mp\zombie_intel;

// Classic Radios: Zombies audio logs stay in the map and can be replayed forever.
// level.var_d269a296de42db6b = intel locations, level.var_bb461868542d6ed3 = spawned intel objects
// object.var_7c9b22441aa0927b = the game's own "replayable audio" switch

autoexec zmpr_init()
{
    if (isdefined(level.zmpr_on))
    {
        return;
    }
    level.zmpr_on = 1;
    level.zmpr_recs = [];
    level.zmpr_jobs = [];
    level.zmpr_placed = [];
    level.zmpr_hook = 0;
    level thread zmpr_boot();
}

// Local variables can read back undefined right after a script starts or resumes from a wait
// (documented by Sunn in Song Replay): the main loop only uses level fields, and every
// function that works with locals calls this first.
zmpr_warm()
{
    a = 1;
    b = a + 1;
    return b;
}

zmpr_boot()
{
    level endon(#"game_ended");
    waitframe();
    zmpr_setup();
    if (!level.zmpr_zombies)
    {
        return;
    }
    // each on its own: if one stops, the others go on
    level thread zmpr_watch_sound();
    level thread zmpr_watch_stat();
    level thread zmpr_watch_event();
    level thread zmpr_watch_end();
    for (;;)
    {
        wait 0.5;
        if (!zmpr_running())
        {
            continue;
        }
        zmpr_hook();
        zmpr_mark();
        zmpr_records();
        zmpr_taken();
        zmpr_jobs();
        zmpr_restore();
        zmpr_restore_specials();
        zmpr_records();
        zmpr_mark();
    }
}

// nothing during the load and the intro: only once round 1 has begun
zmpr_running()
{
    if (!isdefined(level.var_d269a296de42db6b) || !isdefined(level.var_bb461868542d6ed3) || !isdefined(level.var_6781718da4f78d1c))
    {
        return 0;
    }
    return istrue(level.var_6781718da4f78d1c.var_5b96cad4afd0a955);
}

zmpr_setup()
{
    zmpr_warm();
    level.zmpr_map = getdvar(@"g_mapname", "");
    level.zmpr_zombies = issubstr(level.zmpr_map, "zm_");
    level.zmpr_hornet = issubstr(level.zmpr_map, "zm_sat_hornet");
    zmpr_specials();
}

// Kowakujo main quest tapes: the game moves them to the shelf and already makes them replayable there.
zmpr_is_quest(name)
{
    if (!level.zmpr_hornet)
    {
        return 0;
    }
    list = ["zmintel_sat_hornet_audiolog_1", "zmintel_sat_hornet_audiolog_2", "zmintel_sat_hornet_audiolog_3", "zmintel_sat_hornet_audiolog_4", "zmintel_sat_hornet_audiolog_5", "zmintel_sat_hornet_audiolog_12"];
    foreach (n in list)
    {
        if (name == n)
        {
            return 1;
        }
    }
    return 0;
}

zmpr_is_audio(m)
{
    if (!isdefined(m) || !isdefined(m.s_intel) || !isdefined(m.s_intel.ref) || !isdefined(m.s_intel.inteltype))
    {
        return 0;
    }
    return m.s_intel.inteltype == #"audiolog";
}

// Turns on replay in every audio log present in the map.
zmpr_mark()
{
    zmpr_warm();
    foreach (m in level.var_bb461868542d6ed3)
    {
        if (!zmpr_is_audio(m) || zmpr_is_quest(m.s_intel.ref))
        {
            continue;
        }
        m.var_7c9b22441aa0927b = 1;
        m.b_ignore_delete = 1;
        if (level.zmpr_hornet)
        {
            // without this Kowakujo deletes any audio log once it ends
            m.var_b6cb9607222e92b = 1;
        }
    }
}

zmpr_has_object(player, name)
{
    foreach (m in level.var_bb461868542d6ed3)
    {
        if (!zmpr_is_audio(m) || m.s_intel.ref != name)
        {
            continue;
        }
        if (!isdefined(m.owningplayer) || m.owningplayer == player)
        {
            return 1;
        }
    }
    return 0;
}

zmpr_missing(name)
{
    foreach (p in level.players)
    {
        if (isdefined(p) && !isbot(p) && !zmpr_has_object(p, name))
        {
            return 1;
        }
    }
    return 0;
}

zmpr_collected(player, name)
{
    if (!isdefined(level.sharedfuncs) || !isdefined(level.sharedfuncs[#"intel"]))
    {
        return 0;
    }
    f = level.sharedfuncs[#"intel"][#"get_intel_collected"];
    if (!isdefined(f))
    {
        return 0;
    }
    has = player [[ f ]](name);
    return isdefined(has) && has;
}

// The first time, the game's collect function switches the object it receives to "collected",
// which takes it off the map. The mod's function goes in between: it asks the game to collect
// the intel without handing it the object, only as the place the audio comes from. So the radio
// stays as it is, smoke included.
zmpr_hook()
{
    if (level.zmpr_hook)
    {
        return;
    }
    zmpr_warm();
    if (!isdefined(level.sharedfuncs) || !isdefined(level.sharedfuncs[#"intel"]) || !isdefined(level.sharedfuncs[#"intel"][#"collect_intel"]))
    {
        return;
    }
    level.zmpr_collect_original = level.sharedfuncs[#"intel"][#"collect_intel"];
    level.sharedfuncs[#"intel"][#"collect_intel"] = &zmpr_collect;
    level.zmpr_hook = 1;
}

zmpr_collect(name, m, source, skip)
{
    zmpr_warm();
    if (isdefined(source) || istrue(skip) || !zmpr_is_audio(m) || zmpr_is_quest(m.s_intel.ref) || !isplayer(self) || isbot(self))
    {
        self [[ level.zmpr_collect_original ]](name, m, source, skip);
        return;
    }
    job = self zmpr_keep(m);
    start = gettime();
    self [[ level.zmpr_collect_original ]](name, undefined, m);
    // back at once: it was already collected, so the game's own replay does the rest
    if (isdefined(start) && gettime() == start)
    {
        job.cancelled = 1;
        self [[ level.zmpr_collect_original ]](name, m);
    }
}

// Can't be used while its audio plays; zmpr_jobs turns it on again when it ends.
zmpr_keep(m)
{
    zmpr_records();
    foreach (rec in level.zmpr_recs)
    {
        if (isdefined(rec.object) && rec.object == m)
        {
            rec.kept = 1;
        }
    }
    job = spawnstruct();
    job.object = m;
    job.owner = self;
    job.name = m.s_intel.ref;
    job.stays = 1;
    job.heard = 0;
    job.quiet = 0;
    job.age = 0;
    job.off = 0;
    m disablescriptableplayeruse(self);
    level.zmpr_jobs[level.zmpr_jobs.size] = job;
    return job;
}

// Safety net, for a radio that is taken off the map anyway.
// The first time an audio log is collected, the game switches that object to its "collected"
// state: it plays, but it is gone from the map and can't be used again, even when it is marked
// as replayable. So the mod keeps a record of every object, notices when one is taken, leaves
// it aside, and zmpr_restore places a new one, as with the logs collected in other matches.
zmpr_records()
{
    zmpr_warm();
    foreach (m in level.var_bb461868542d6ed3)
    {
        if (!zmpr_is_audio(m) || zmpr_is_quest(m.s_intel.ref) || !isdefined(m.owningplayer) || isbot(m.owningplayer) || zmpr_recorded(m))
        {
            continue;
        }
        rec = spawnstruct();
        rec.object = m;
        rec.owner = m.owningplayer;
        rec.name = m.s_intel.ref;
        rec.taken = 0;
        rec.fresh = 0;
        rec.kept = 0;
        // placed by the mod: already collected, it replays by itself
        rec.mine = isdefined(level.zmpr_placed[rec.name]);
        level.zmpr_recs[level.zmpr_recs.size] = rec;
    }
}

zmpr_recorded(m)
{
    foreach (rec in level.zmpr_recs)
    {
        if (isdefined(rec.object) && rec.object == m)
        {
            return 1;
        }
    }
    return 0;
}

zmpr_open(rec)
{
    return !rec.taken && !rec.kept && isdefined(rec.object) && isdefined(rec.owner);
}

// 1. the game keeps a sound object on the player while an audio log plays
zmpr_playing(player, name)
{
    if (!isdefined(player.var_1da75b5b0386a82))
    {
        return 0;
    }
    return isdefined(player.var_1da75b5b0386a82[name]);
}

zmpr_watch_sound()
{
    level endon(#"game_ended");
    for (;;)
    {
        wait 0.25;
        zmpr_check_sound();
    }
}

zmpr_check_sound()
{
    zmpr_warm();
    foreach (rec in level.zmpr_recs)
    {
        if (zmpr_open(rec) && !rec.mine && zmpr_playing(rec.owner, rec.name))
        {
            rec.taken = 1;
        }
    }
}

// 2. the player's intel list
zmpr_watch_stat()
{
    level endon(#"game_ended");
    for (;;)
    {
        wait 0.5;
        zmpr_check_stat();
    }
}

zmpr_check_stat()
{
    zmpr_warm();
    foreach (rec in level.zmpr_recs)
    {
        if (!zmpr_open(rec))
        {
            continue;
        }
        if (!zmpr_collected(rec.owner, rec.name))
        {
            rec.fresh = 1;
        }
        else if (rec.fresh)
        {
            rec.taken = 1;
        }
    }
}

// 3. the notice the game gives the player the first time an intel is collected
zmpr_watch_event()
{
    level endon(#"game_ended");
    for (;;)
    {
        wait 1;
        zmpr_ears();
    }
}

zmpr_ears()
{
    zmpr_warm();
    foreach (p in level.players)
    {
        if (isdefined(p) && !isbot(p) && !isdefined(p.zmpr_ear))
        {
            p.zmpr_ear = 1;
            p thread zmpr_ear();
        }
    }
}

zmpr_ear()
{
    level endon(#"game_ended");
    self endon(#"disconnect");
    for (;;)
    {
        self waittill(#"intel_collected");
        self zmpr_check_event();
    }
}

// the one just collected is the player's nearest
zmpr_check_event()
{
    zmpr_warm();
    best = undefined;
    best_distance = 300;
    foreach (rec in level.zmpr_recs)
    {
        if (!zmpr_open(rec) || rec.owner != self)
        {
            continue;
        }
        d = distance(self.origin, rec.object.origin);
        if (d < best_distance)
        {
            best_distance = d;
            best = rec;
        }
    }
    if (isdefined(best))
    {
        best.taken = 1;
    }
}

// Leaves the taken objects out of the game's lists (the audio still plays from them).
zmpr_taken()
{
    zmpr_warm();
    level.zmpr_keep = [];
    level.zmpr_out = [];
    foreach (rec in level.zmpr_recs)
    {
        if (!isdefined(rec.object) || !isdefined(rec.owner))
        {
            continue;
        }
        if (rec.taken)
        {
            level.zmpr_out[level.zmpr_out.size] = rec;
        }
        else
        {
            level.zmpr_keep[level.zmpr_keep.size] = rec;
        }
    }
    level.zmpr_recs = level.zmpr_keep;
    foreach (rec in level.zmpr_out)
    {
        zmpr_set_aside(rec);
    }
}

zmpr_set_aside(rec)
{
    zmpr_warm();
    rec.found = 0;
    foreach (loc in level.var_d269a296de42db6b)
    {
        if (!isdefined(loc) || !isstruct(loc) || !isdefined(loc.a_mdl_intel))
        {
            continue;
        }
        level.zmpr_list = [];
        level.zmpr_hit = 0;
        foreach (x in loc.a_mdl_intel)
        {
            if (!isdefined(x))
            {
                continue;
            }
            if (x == rec.object)
            {
                level.zmpr_hit = 1;
            }
            else
            {
                level.zmpr_list[level.zmpr_list.size] = x;
            }
        }
        if (level.zmpr_hit)
        {
            loc.a_mdl_intel = level.zmpr_list;
            loc.zmpr_tries = 0;
            rec.found = 1;
        }
    }
    level.zmpr_list = [];
    level.zmpr_same = [];
    foreach (x in level.var_bb461868542d6ed3)
    {
        if (!isdefined(x) || x == rec.object)
        {
            continue;
        }
        level.zmpr_list[level.zmpr_list.size] = x;
        if (zmpr_is_audio(x) && x.s_intel.ref == rec.name)
        {
            level.zmpr_same[level.zmpr_same.size] = x;
        }
    }
    level.var_bb461868542d6ed3 = level.zmpr_list;
    if (!rec.found)
    {
        // a few come from outside the location list: give them a location in the same place
        loc = spawnstruct();
        loc.script_noteworthy = "zombie_intel";
        loc.origin = rec.object.origin;
        loc.angles = rec.object.angles;
        loc.str_intel_name = rec.name;
        loc.str_intel_type = #"audiolog";
        loc.a_mdl_intel = level.zmpr_same;
        level.var_d269a296de42db6b[level.var_d269a296de42db6b.size] = loc;
    }
    rec.heard = 0;
    rec.quiet = 0;
    rec.age = 0;
    rec.off = 0;
    level.zmpr_jobs[level.zmpr_jobs.size] = rec;
}

// The radio comes back when its audio ends: the player's sound object is gone, or the old
// object has switched its audio off. After 5 minutes it comes back in any case.
zmpr_jobs()
{
    zmpr_warm();
    level.zmpr_keep = [];
    foreach (job in level.zmpr_jobs)
    {
        if (!isdefined(job.owner) || istrue(job.cancelled))
        {
            continue;
        }
        job.age = job.age + 1;
        if (zmpr_playing(job.owner, job.name))
        {
            job.heard = 1;
            job.quiet = 0;
        }
        else
        {
            job.quiet = job.quiet + 1;
        }
        if (job.off || job.age >= 600 || job.quiet >= 30 || (job.heard && job.quiet >= 1))
        {
            if (istrue(job.stays) && isdefined(job.object))
            {
                job.object enablescriptableplayeruse(job.owner);
            }
            continue;
        }
        level.zmpr_keep[level.zmpr_keep.size] = job;
    }
    level.zmpr_jobs = level.zmpr_keep;
}

zmpr_waiting(name)
{
    foreach (job in level.zmpr_jobs)
    {
        if (job.name == name)
        {
            return 1;
        }
    }
    return 0;
}

zmpr_watch_end()
{
    level endon(#"game_ended");
    for (;;)
    {
        wait 0.5;
        zmpr_check_end();
    }
}

zmpr_check_end()
{
    zmpr_warm();
    foreach (job in level.zmpr_jobs)
    {
        if (!job.heard || !isdefined(job.object) || !job.object getscriptablehaspart("audio"))
        {
            continue;
        }
        state = job.object getscriptablepartstate("audio");
        if (!isdefined(state))
        {
            continue;
        }
        if (!isdefined(job.sounding))
        {
            job.sounding = state;
        }
        else if (job.sounding != state)
        {
            job.off = 1;
        }
    }
}

// Puts back the audio logs the game left out because they were already collected.
// Only locations the game has already processed: quest ones keep appearing at their moment.
zmpr_restore()
{
    zmpr_warm();
    foreach (loc in level.var_d269a296de42db6b)
    {
        if (!isdefined(loc) || !isstruct(loc) || !isdefined(loc.a_mdl_intel) || !isdefined(loc.str_intel_name) || !isdefined(loc.str_intel_type))
        {
            continue;
        }
        if (loc.str_intel_type != #"audiolog" || zmpr_is_quest(loc.str_intel_name))
        {
            continue;
        }
        if (zmpr_waiting(loc.str_intel_name))
        {
            continue;
        }
        if (!zmpr_missing(loc.str_intel_name))
        {
            loc.zmpr_tries = 0;
            continue;
        }
        if (!isdefined(loc.zmpr_tries))
        {
            loc.zmpr_tries = 0;
        }
        if (loc.zmpr_tries >= 5)
        {
            continue;
        }
        loc.zmpr_tries = loc.zmpr_tries + 1;
        level.zmpr_placed[loc.str_intel_name] = 1;
        intel::spawn_intel_at_location(loc, undefined, undefined, undefined, undefined, loc.v_landing, 1);
    }
}

// Kowakujo 6, 10 and 11 are not in the location list; positions from zm_sat_hornet_intel_create_script.
zmpr_specials()
{
    level.zmpr_special = [];
    if (!level.zmpr_hornet)
    {
        return;
    }
    zmpr_special("zmintel_sat_hornet_audiolog_6", (824.75, -17176.2, 1376.5), (0, 191.27, 0), 0);
    zmpr_special("zmintel_sat_hornet_audiolog_10", (-244, -19280.2, 1169.25), (24.7, 359.96, -2.52), 150);
    zmpr_special("zmintel_sat_hornet_audiolog_11", (-752.5, -17956.5, 1059), (0, 198.42, 0), 0);
}

zmpr_special(name, pos, ang, near)
{
    s = spawnstruct();
    s.name = name;
    s.pos = pos;
    s.ang = ang;
    s.near = near;
    s.seen = 0;
    s.done = 0;
    level.zmpr_special[level.zmpr_special.size] = s;
}

zmpr_all_have(name)
{
    humans = 0;
    foreach (p in level.players)
    {
        if (!isdefined(p) || isbot(p))
        {
            continue;
        }
        if (!isalive(p) || !zmpr_collected(p, name))
        {
            return 0;
        }
        humans = humans + 1;
    }
    return humans > 0;
}

zmpr_someone_near(pos, near)
{
    if (near <= 0)
    {
        return 1;
    }
    foreach (p in level.players)
    {
        if (isdefined(p) && !isbot(p) && distance(p.origin, pos) < near)
        {
            return 1;
        }
    }
    return 0;
}

zmpr_restore_specials()
{
    zmpr_warm();
    foreach (s in level.zmpr_special)
    {
        if (s.done)
        {
            continue;
        }
        if (zmpr_waiting(s.name) || !zmpr_missing(s.name) || !zmpr_all_have(s.name) || !zmpr_someone_near(s.pos, s.near))
        {
            s.seen = 0;
            continue;
        }
        // a few seconds of margin so the game's own copy goes first
        s.seen = s.seen + 1;
        if (s.seen < 8)
        {
            continue;
        }
        s.done = 1;
        level.zmpr_placed[s.name] = 1;
        intel::spawn_intel_at_location(undefined, undefined, s.pos, s.ang, s.name, undefined, 1);
    }
}
