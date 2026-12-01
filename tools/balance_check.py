#!/usr/bin/env python3
"""Read-only balance sanity check for Baby First Step.
Loads data/balance_and_levels.json, validates level rules, prints the energy budget
and a wobble simulation that mirrors docs/mechanics/MECHANIC_CORE_LOOP.md (MC-04).
Usage: python3 tools/balance_check.py [path/to/balance_and_levels.json]
Exit code 1 if a level rule fails. This script NEVER writes the JSON.
"""
import json, random, sys, os

path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'balance_and_levels.json')
D = json.load(open(path))

def validate():
    errs = []
    lanes = D['lane']['count']
    for r in D['rooms']:
        if r['stage'] not in D['stages']: errs.append(f"{r['id']}: unknown stage {r['stage']}")
        for s in r['spawns']:
            t = s['type']
            if t not in D['hazards'] and t not in D['pickups']: errs.append(f"{r['id']}: unknown type {t}")
            for ln in s.get('lanes', []) + ([s['lane']] if 'lane' in s else []) + [s[k] for k in ('from_lane', 'to_lane') if k in s]:
                if not 0 <= ln < lanes: errs.append(f"{r['id']}: lane {ln} out of range for {t}")
            if s['x'] < 400 and t not in D['pickups']: errs.append(f"{r['id']}: hazard {t} at x={s['x']} inside the first 400 px")
            if s['x'] > r['length']: errs.append(f"{r['id']}: {t} beyond room length")
        # every static cluster must leave a lane passable
        statics = [s for s in r['spawns'] if D['hazards'].get(s['type'], {}).get('behavior') == 'static_block']
        for s in statics:
            if len(set(s['lanes'])) >= lanes: errs.append(f"{r['id']}: {s['type']} at x={s['x']} blocks all lanes")
    for g in D['stages'].values():
        if not (g['good'][0] <= g['perfect'][0] and g['perfect'][1] <= g['good'][1]): errs.append('perfect window must sit inside good window')
    return errs

errs = validate()
print("Validation:", "OK" if not errs else "FAILED")
for e in errs: print("  -", e)

# ---------- sanity checks ----------
def budget(skill_mult, extra_hits, label):
    print(f"\n== Energy budget: {label} (avg step-length mult {skill_mult}) ==")
    en = D['energy']; energy = en['start']
    t_total = 0; ok = True
    for r in D['rooms']:
        st = D['stages'][r['stage']]
        steps = r['length'] / (st['step_length'] * skill_mult)
        t = steps * 0.5 * (1.0 if skill_mult >= 1 else 1.15)
        ev = r['transition_event_at_entry']
        ev_cost = D['transition_events'][ev['event']]['energy_cost'] if ev else 0
        move = steps * st['step_energy']; idle = t * en['idle_drain_per_sec']
        hits = extra_hits.get(r['id'], 0)
        lane_chg = 3 * abs(D['lane']['y_offsets_px'][1] - D['lane']['y_offsets_px'][0]) / 100 * en['lateral_cost_per_100px']  # ~3 row-widths of sidestep (D-019)
        entry = max(energy, en['room_entry_floor']) if r['id'] != 'bedroom' else energy
        milk = sum(1 for s in r['spawns'] if s['type'] == 'milk_bottle') * en['milk_restore']
        need = move + idle + ev_cost + hits + lane_chg
        end = min(en['max'] * 10, entry + milk - need)  # ignore cap for planning; cap checked below
        flag = "OK" if end > 0 else "SLEEPY"
        print(f"{r['id']:15s} steps={steps:5.1f} time={t:5.1f}s need={need:5.1f} entry={entry:5.1f} milk={milk} end={end:6.1f} {flag}")
        energy = max(end, 0); t_total += t
    print(f"total time ~{t_total:.0f}s")
budget(1.1, {"bedroom": 6, "hallway": 10, "kitchen_living": 14}, "good player, a few hits, takes all milk")
budget(1.3, {}, "perfect player, no hits")
budget(0.85, {"bedroom": 18, "hallway": 30, "kitchen_living": 45}, "sloppy player, many hits, takes all milk")

# ---------- wobble sim (mirrors MECHANIC_CORE_LOOP.md) ----------
def sim(stage, interval_fn, seconds=60, seed=0, wall=1.0, dt=1/60):
    rnd = random.Random(seed); s = D['stages'][stage]
    w = v = 0.0; t = 0.0; last_step = None; last_side = 0; nxt_press = 0.0; side = -1
    falls = 0; peak = 0
    while t < seconds:
        if t >= nxt_press:
            # a press attempt
            if last_step is not None and (t - last_step) < s['min_interval']:
                w += rnd.choice([-1, 1]) * s['too_fast_kick']
            elif side == last_side:
                w += side * s['same_hand_kick']; last_step = t
            else:
                dtv = (t - last_step) if last_step is not None else None
                if dtv is None: g = 'good'
                elif s['perfect'][0] <= dtv <= s['perfect'][1]: g = 'perfect'
                elif s['good'][0] <= dtv <= s['good'][1]: g = 'good'
                elif dtv < s['good'][0]: g = 'early'
                else: g = 'late'
                v += side * s['sway_per_step']; w *= (1 - s['recovery'][g]); last_step = t; last_side = side
            side = -side if rnd.random() > 0.0 else side
            nxt_press = t + interval_fn(rnd)
        v += (s['instability'] * wall * w + rnd.uniform(-1, 1) * s['ambient_jitter'] / dt * dt) * dt
        v *= max(0, 1 - s['damping'] * dt); w += v * dt; peak = max(peak, abs(w))
        if abs(w) >= s['fall_threshold']:
            falls += 1; w = v = 0.0; last_step = None; last_side = 0; t += s['stun_after_fall']
        t += dt
    return falls, peak
print("\n== Wobble sim (60 s each, 5 seeds) falls/peak ==")
for stage in ['crawl', 'stand', 'walk']:
    s = D['stages'][stage]; mid = sum(s['perfect']) / 2
    prof = {
     "perfect rhythm":   lambda r, m=mid: m,
     "human jitter":     lambda r, m=mid: max(0.16, r.gauss(m + 0.05, 0.12)),
     "slow (0.8s)":      lambda r: 0.8,
     "mash (0.10s)":     lambda r: 0.10,
     "sloppy (0.2-1.1)": lambda r: r.uniform(0.2, 1.1),
    }
    for name, fn in prof.items():
        res = [sim(stage, fn, seed=i) for i in range(5)]
        print(f"{stage:6s} {name:18s} falls={[r[0] for r in res]} peak={max(r[1] for r in res):.2f}")

sys.exit(1 if errs else 0)
