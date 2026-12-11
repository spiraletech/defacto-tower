#pragma once
#ifdef __cplusplus
extern "C" {
#endif
void town_reset(void);
int town_room(void);
int town_restore_location(int room,int x,int y);
int town_approach_door(int id);
int town_enter(int id);
int town_approach_exit(void);
int town_exit(void);
int town_restore(int x,int y);
int town_walkable(int x,int y);
int town_target(int x,int y);
int town_approach(int id);
int town_step(void);
int town_x(void); int town_y(void);
int town_npc_visible(int id);
int town_npc_x(int id); int town_npc_y(int id);
int town_near(int id);
int town_tick_npc(int id);
int town_has_path(void);
#ifdef __cplusplus
}
#endif
