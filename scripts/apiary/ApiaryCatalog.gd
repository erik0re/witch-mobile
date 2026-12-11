class_name ApiaryCatalog
extends RefCounted
## Two outdoor hives. The beekeeper tends a hive for TEND_SECONDS, it waits
## WAIT_SECONDS, then the pet tends it again. After a wait, PRODUCE_CHANCE of
## the time the hive has honey or wax (HONEY_CHANCE honey, otherwise wax). The
## pet harvests that (TEND_SECONDS) before the next tend. Beekeeping level
## shortens tend, wait, and harvest together.

const HIVE_COUNT := 2
const TEND_SECONDS := 10.0
const WAIT_SECONDS := 20.0
const PRODUCE_CHANCE := 0.25
const HONEY_CHANCE := 0.25
const HONEY_ID := "honey"
const WAX_ID := "wax"
const PHASE_TEND := "tend"
const PHASE_WAIT := "wait"
const PHASE_HARVEST := "harvest"
