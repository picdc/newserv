.meta name="Revive NPCs"
.meta description="Revive dead NPCs\nspawned via $npc."
.meta visibility="hidden"

# Called by the $revive chat command and when the player uses the Medical
# Center (see ChatCommands.cc / ReceiveSubcommands.cc). Revives every dead NPC
# spawned via $npc; never touches humans or quest NPCs.
#
# Reverse-engineered on PSO v2 DC US (2OEF); see docs/npc-revive-re.md in the
# pso-solo-enhancement repo. The game deliberately excludes NPCs from Moon
# Atomizer / Reverser targeting, but the 6x31 ("use medical center") handler
# revives any slot by calling 0x8C027910(player): it restores the player
# (vtable +0x108), clears the death bits 0xE00 in player+0x34 and bit 1 in
# player+0x350. Sending 6x31 for an NPC slot was verified in game to revive it.
# This function makes the same call locally, only for players that are:
#   - not the local player (slot != local_slot),
#   - NPCs spawned via $npc (player type at +0x308 == 3; local = 1, remote
#     human = 2, other NPCs = 6),
#   - dead (player+0x34 & 0xE00 != 0; alive NPCs have none of these bits in
#     every RAM dump we have).
# Returns: number of NPCs revived (r0).

.versions 2OEF

entry_ptr:
reloc0:
  .data     start

start:
  sts.l     -[r15], pr
  mov.l     -[r15], r8
  mov.l     -[r15], r9
  mov.l     -[r15], r10
  mov.l     -[r15], r11
  mov.l     r8, [player_array_addr]  # r8 = &player_array[slot]
  mov.l     r9, [local_slot_addr]
  mov.l     r9, [r9]                 # r9 = local player's slot
  mov       r10, 0                   # r10 = slot
  mov       r11, 0                   # r11 = NPCs revived

slot_loop:
  cmpeq     r10, r9
  bt        next_slot                # skip the local (human) player
  mov.l     r4, [r8]                 # r4 = player_array[slot]
  test      r4, r4
  bt        next_slot
  mov.l     r0, [offset_player_type]
  mov.w     r0, [r0 + r4]            # r0 = player type
  cmpeq     r0, 3
  bf        next_slot                # only $npc NPCs
  mov.l     r0, [r4 + 0x34]
  mov.l     r1, [death_bits]
  test      r0, r1
  bt        next_slot                # not dead
  mov.l     r0, [revive_player_fn]
  calls     [r0]                     # revive_player(r4 = player)
  nop
  add       r11, 1

next_slot:
  add       r10, 1
  add       r8, 4
  mov       r0, 4
  cmpgt     r0, r10                  # T = (4 > slot)
  bt        slot_loop

  mov       r0, r11
  mov.l     r11, [r15]+
  mov.l     r10, [r15]+
  mov.l     r9, [r15]+
  mov.l     r8, [r15]+
  lds.l     pr, [r15]+
  rets
  nop

  .align    4
player_array_addr:
  .data     0x8C42D92C
local_slot_addr:
  .data     0x8C428D48
offset_player_type:
  .data     0x00000308
death_bits:
  .data     0x00000E00
revive_player_fn:
  .data     0x8C027910
