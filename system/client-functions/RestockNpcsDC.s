.meta name="Restock NPCs"
.meta description="Refill the consumable\nstacks of NPCs spawned\nvia $npc."
.meta visibility="hidden"

# Called by the $restock chat command (see ChatCommands.cc). Refills every
# stackable consumable (Monomate, Monofluid, Sol Atomizer, ...) held by every
# non-local player object, i.e. the NPCs of a solo game.
#
# Reverse-engineered on PSO v2 DC US (2OEF); see
# docs/pso-decompilation-research.md §4 in the pso-solo-enhancement repo.
#
# Live inventory layout (from the decompiled 6x27 "use item" handler):
#   player   = player_array[slot]              (0x8C42D92C)
#   item_mgr = *(player + 0xBC8)               "TPlyItem"
#   root     = *(item_mgr + 0x1AC)             "TItemList"
#   node     = root->m_down (+0x14), then node->m_next (+0x0C)
#   item     = *(node + 0x20)                  "TItemObjHpRecover", ...
#
# Stackable consumables share the vtable methods
#   +0x90 get_count  = 0x8C0E7640
#   +0x94 remove(n)  = 0x8C0E76D4
#   +0x98 add(n)     = 0x8C0E7714   (refuses count >= 11)
# and store their count XORed with its own address:
#   *(u32*)(item + 0x144) = count ^ (item + 0x144)
#
# Only stacks that still exist are refilled. Whether a stack that reaches 0 is
# destroyed (and then cannot be refilled here) is not known yet.
#
# Label written by the server:
#   restock_count: new stack size (1-10, default 10)
# Returns: number of stacks refilled (r0).

.versions 2OEF

entry_ptr:
reloc0:
  .data     start

start:
  mov.l     r1, [player_array_addr]  # r1 = &player_array[slot]
  mov.l     r2, [local_slot_addr]
  mov.l     r2, [r2]                 # r2 = local player's slot
  mov       r3, 0                    # r3 = slot
  mov       r7, 0                    # r7 = stacks refilled

slot_loop:
  cmpeq     r3, r2
  bt        next_slot                # skip the local (human) player
  mov.l     r4, [r1]                 # r4 = player_array[slot]
  test      r4, r4
  bt        next_slot
  mov.l     r0, [r4 + 0x18]          # vtable must be TObjPlayer's
  mov.l     r5, [tobjplayer_vtable]
  cmpeq     r0, r5
  bf        next_slot
  mov.l     r0, [offset_item_mgr]
  mov.l     r5, [r0 + r4]            # r5 = TPlyItem
  test      r5, r5
  bt        next_slot
  mov.l     r0, [offset_item_list]
  mov.l     r5, [r0 + r5]            # r5 = TItemList root
  test      r5, r5
  bt        next_slot
  mov.l     r5, [r5 + 0x14]          # r5 = root->m_down (first node)

node_loop:
  test      r5, r5
  bt        next_slot
  mov.l     r6, [r5 + 0x20]          # r6 = item
  test      r6, r6
  bt        next_node
  mov.l     r4, [r6 + 0x18]          # r4 = item vtable
  mov.l     r0, [offset_get_count]
  mov.l     r0, [r0 + r4]            # r0 = vtable->get_count
  mov.l     r4, [stack_get_count_fn]
  cmpeq     r0, r4
  bf        next_node                # not a stackable item
  mov.l     r0, [offset_count]
  add       r0, r6                   # r0 = &item->encoded_count
  mov.l     r4, [restock_count]
  xor       r4, r0                   # r4 = count ^ address
  mov.l     [r0], r4
  add       r7, 1

next_node:
  bs        node_loop
  mov.l     r5, [r5 + 0x0C]          # (delay slot) node = node->m_next

next_slot:
  add       r3, 1
  add       r1, 4
  mov       r0, 4
  cmpgt     r0, r3                   # T = (4 > slot)
  bt        slot_loop
  rets
  mov       r0, r7                   # (delay slot) return stacks refilled

  .align    4
player_array_addr:
  .data     0x8C42D92C
local_slot_addr:
  .data     0x8C428D48
tobjplayer_vtable:
  .data     0x8C26C83C
stack_get_count_fn:
  .data     0x8C0E7640
offset_item_mgr:
  .data     0x00000BC8
offset_item_list:
  .data     0x000001AC
offset_get_count:
  .data     0x00000090
offset_count:
  .data     0x00000144
restock_count:
  .data     10
