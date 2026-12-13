# labsw: WoWSims Forever Stat Weights from the command line

The research runs in `docs/research/snapshots/` (Protection Paladin, Mage, Warlock) come from this small Go command.
It calls `core.StatWeights`, the code wowsims.com/forever runs for its Stat Weights button, on WoWSims' own setups.
It is ours (MIT); WoWSims Forever is MIT too.

## Build

1. Clone github.com/wowsims/forever and generate its protos (`make proto`, or protoc with protoc-gen-go).
2. Copy `main.go.txt` to `cmd/labsw/main.go` in the clone.
3. `go build -tags=with_db -o labsw ./cmd/labsw` (with_db holds the item names the `.siml` files use).

## Run

```
labsw -siml ui/specs/paladin/protection/defaults.siml -iters 25000 -stats StatHitRating,StatStamina,... -ref StatStrength
labsw -siml ui/specs/paladin/protection/defaults.siml -hit-to 6 -stats StatHitRating,StatSpellDamage,StatStamina,StatStrength,StatArmor
labsw -siml ui/specs/warlock/dps/builds/destro.build.json -iters 12500 -stats ... -ref StatSpellDamage
python tools/labsw/mage_setups.py /tmp && labsw -siml /tmp/mage_arcane.json -iters 12500 -stats ... -ref StatSpellDamage
```

`-relics 0,23203,...` runs a plain sim with each relic (0: none) in the relic slot and prints its DPS, TPS, DTPS and
TMI. `-apl x.apl.siml` sims with that APL, for a page whose rotation the site builds in the browser (Retribution).

`-siml` takes a `.siml` setup or an IndividualSimSettings JSON (a build file); with no encounter it uses the site's
default fight. `-hit-to` lowers the hit rating so melee hit is that percent, for the hit row below the cap. `-show`
prints the setup's hit, expertise and Defense and stops. The output is raw weights per point with WoWSims' spread;
the snapshot files hold them per 1% against a reference stat (see each file's `units`).
