.meta name="NPC revive"
.meta visibility="all"
.meta description="Moon Atomizer and\nReverser can revive\ndead NPCs."

# Reverse-engineered from PSO v2 DC US (2OEF); see docs/npc-revive-re.md in the
# pso-solo-enhancement repo.
#
# Player type (player+0x308): 1 local, 2 remote human, 3 $npc NPC, 6 other NPC.
#
# Block 1 - targeting (validated in game on 2026-09-26: the Moon Atomizer
# reticle appears on a dead $npc NPC and using it revives the NPC). Every
# player offers itself as a lock-on candidate each frame, and
# LockOn_test_target_candidate (0x8C0DA570) rejects a target whose hitbox flags
# contain any bit of the action's hitbox exclusion mask. Moon Atomizer (item
# 4/9) and Reverser (technique 0x11) get their masks from
# LockOn_set_revive_target_masks (0x8C0D9ED0); the exclusion mask literal
# 0x00078000 at 0x8C0D9EE8 contains bit 0x8000, which every NPC hitbox has
# (NPC hitbox flags 0xC093, player 0x4013). It becomes 0x00070000. The "target
# is dead" requirement (object flags & 0x800) is unchanged.
#
# Blocks 2-5 - "revivable" sparkle effect on dead NPCs.
# Player_create_revivable_effect (0x8C03B930) creates the effect object (ctor
# 0x8C03B9AC, effect 0xAF; it destroys itself once player+0x310 & 0x8000, the
# dead state, is cleared) but refuses player types 3 and 6. It is only called
# from the 6x4E handler and from state-restore paths, never when a NPC dies
# locally, so:
#   - block 2: the type-3 test at 0x8C03B94E becomes cmp/eq #0x7F (never
#     true), so $npc NPCs are accepted (type 6 still refused);
#   - blocks 3-4: FUN_8c1ef724 ("enter the lying/revivable pose", called once
#     per death when the fall animation ends, by the dying-state update
#     FUN_8c1ef5e8, or directly by FUN_8c1ef4ec when there is no fall
#     animation) is reached through two literals, 0x8C1EF654 and 0x8C1EF5C4,
#     each loaded by a single instruction. Both are redirected to the
#     trampoline below;
#   - block 5: the trampoline, in the zero-filled padding at 0x8C296C80
#     (ExpShare uses 0x8C296BA0, NpcInfiniteItems 0x8C296C00), calls the
#     original FUN_8c1ef724(player), then Player_create_revivable_effect(player)
#     if the player is a $npc NPC.

.versions 2OEF

entry_ptr:
reloc0:
  .data     start
start:
  .include  WriteCodeBlocks

  .align    4
  .data     0x8C0D9EE8
  .data     4
  .data     0x00070000

  .align    4
  .data     0x8C03B94E
  .data     2
  .binary   7F88

  .align    4
  .data     0x8C1EF654
  .data     4
  .data     0x8C296C80

  .align    4
  .data     0x8C1EF5C4
  .data     4
  .data     0x8C296C80

  .align    4
  .data     0x8C296C80
  .data     tramp_end - tramp_start
tramp_start:
  sts.l     -[r15], pr
  mov.l     -[r15], r8
  mov       r8, r4                   # r8 = player
  mov.l     r0, [t_enter_lying_fn]
  calls     [r0]                     # FUN_8c1ef724(player), original behavior
  nop
  mov.l     r0, [t_offset_player_type]
  mov.w     r0, [r0 + r8]
  cmpeq     r0, 3
  bf        t_done                   # only $npc NPCs
  mov       r4, r8
  mov.l     r0, [t_create_effect_fn]
  calls     [r0]                     # Player_create_revivable_effect(player)
  nop
t_done:
  mov.l     r8, [r15]+
  lds.l     pr, [r15]+
  rets
  nop

  .align    4
t_enter_lying_fn:
  .data     0x8C1EF724
t_offset_player_type:
  .data     0x00000308
t_create_effect_fn:
  .data     0x8C03B930
tramp_end:

  .align    4
  .data     0x00000000
  .data     0x00000000
