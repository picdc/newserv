.meta name="NPC infinite items"
.meta visibility="all"
.meta description="NPCs spawned via $npc\nnever run out of\nconsumables."

# Reverse-engineered from PSO v2 DC US (2OEF); see docs/restock-npcs-patch.md
# and docs/pso-decompilation-research.md §4 in the pso-solo-enhancement repo.
#
# Stackable consumables (TItemObjHpRecover, TItemObjTpRecover,
# TItemObjRecovery...) share TItemObj::remove_count(this, n) at 0x8C0E76D4
# (vtable +0x94). It returns false if count < n, otherwise stores count - n
# (XOR-encoded at this+0x144) and returns true. When a stack reaches 0 the game
# destroys the item object, so a stack that ran out cannot be refilled later
# (tested in game on 2026-09-25: this is why $restock alone is not enough).
#
# This patch hooks remove_count: if the item's owner (this+0x13C, a TObjPlayer)
# is set and is not the local player (player_array[local_slot]), it returns
# true without decrementing. NPC stacks therefore never shrink. Items of the
# local player, and items without an owner, go through the original code.
#
# Solo only: on a multiplayer client, remote humans are also "not the local
# player", so their consumable counts would no longer decrease locally.
#
# Block 1 replaces the first 12 bytes of remove_count (six position-independent
# instructions) with a jump to the trampoline:
#   8C0E76D4: D001  mov.l  r0, [8C0E76DC]
#   8C0E76D6: 402B  jmp    [r0]
#   8C0E76D8: 0009  nop
#   8C0E76DA: 0009  nop
#   8C0E76DC: 8C296C00 (trampoline address)
# Block 2 is the trampoline, in the zero-filled padding at 0x8C296BA0-0x8C299673
# (ExpShare uses 0x8C296BA0-0x8C296BCB). It replays the displaced instructions
# before resuming at 0x8C0E76E0.

.versions 2OEF

entry_ptr:
reloc0:
  .data     start
start:
  .include  WriteCodeBlocks

  .align    4
  .data     0x8C0E76D4
  .data     12
  .binary   01D02B400900090000 6C298C

  .align    4
  .data     0x8C296C00
  .data     tramp_end - tramp_start
tramp_start:
  mov.l     r0, [t_owner_offset]
  mov.l     r0, [r0 + r4]            # r0 = this->owner
  test      r0, r0
  bt        t_original               # no owner: original behavior
  mov.l     r1, [t_local_slot_addr]
  mov.l     r1, [r1]
  shl       r1, 2
  mov.l     r2, [t_player_array_addr]
  add       r1, r2
  mov.l     r1, [r1]                 # r1 = player_array[local_slot]
  cmpeq     r0, r1
  bt        t_original               # local player: original behavior
  rets                               # NPC: report success, keep the count
  mov       r0, 1

t_original:
  mov.l     -[r15], r14              # displaced instructions from 8C0E76D4
  mov.l     -[r15], r13
  mov       r14, r5
  sts.l     -[r15], pr
  mov       r13, r4
  mov.l     r0, [r4 + 0x18]
  mov.l     r1, [t_resume_addr]
  bs        [r1]                     # jmp 8C0E76E0
  nop

  .align    4
t_owner_offset:
  .data     0x0000013C
t_local_slot_addr:
  .data     0x8C428D48
t_player_array_addr:
  .data     0x8C42D92C
t_resume_addr:
  .data     0x8C0E76E0
tramp_end:

  .align    4
  .data     0x00000000
  .data     0x00000000
