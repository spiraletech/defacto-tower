#include "TownCore.h"
#include <array>
#include <deque>
#include <algorithm>
#include <cstdlib>
namespace {
constexpr int N=12;
struct Point { int x,y; bool operator==(const Point&)const=default; };
constexpr std::array<Point,4> dirs{{{1,0},{-1,0},{0,1},{0,-1}}};
Point player{5,8}; std::deque<Point> route; int room=0;
constexpr std::array<Point,2> doors{{{2,4},{8,4}}};
constexpr Point threshold{2,5};
constexpr std::array<std::array<Point,4>,3> patrol{{{{{1,1},{2,1},{2,2},{1,2}}},{{{4,1},{4,2},{5,2},{5,1}}},{{{10,4},{10,5},{9,5},{9,4}}}}};
std::array<int,3> phase{};
int dist(Point a,Point b){return std::abs(a.x-b.x)+std::abs(a.y-b.y);}
bool in(int x,int y,int a,int b,int c,int d){return x>=a&&x<=b&&y>=c&&y<=d;}
struct Footprint {int x0,x1,y0,y1,depth;};
constexpr Footprint buildings[]={
#define LAYOUT(name,x0,x1,y0,y1,depth) {x0,x1,y0,y1,depth},
#include "WorldLayout.def"
#undef LAYOUT
};
bool building_blocked(int x,int y){for(const auto& b:buildings){if(x>=b.x0&&x<=b.x1&&y<=b.y1&&(b.y1*100+48-y*100)*100<=((b.y1-b.y0)*100+96)*b.depth)return true;}return false;}
bool valid(Point p){int x=p.x,y=p.y; if(room!=0)return x>=0&&x<6&&y>=0&&y<6; return x>=0&&x<N&&y>=0&&y<N&&!building_blocked(x,y)&&!in(x,y,10,10,10,10)&&!(x==0&&y==4)&&!(x==11&&y==8)&&!(x==5&&y==10);}
Point npc(int id){return patrol[id][phase[id]];}
bool visible(int id){return id>=0&&id<3&&room==(id<2?1:0);}
bool free(Point p){if(!valid(p))return false;for(int i=0;i<3;i++)if(visible(i)&&npc(i)==p)return false;return true;}
int index(Point p){return p.y*N+p.x;}
bool path(Point goal){if(!free(goal))return false;std::array<int,N*N> prev;prev.fill(-1);std::deque<Point> q{player};prev[index(player)]=index(player);while(!q.empty()){auto p=q.front();q.pop_front();if(p==goal)break;for(auto d:dirs){Point n{p.x+d.x,p.y+d.y};if(free(n)&&prev[index(n)]<0){prev[index(n)]=index(p);q.push_back(n);}}} if(prev[index(goal)]<0)return false;std::deque<Point> next;for(int i=index(goal);i!=index(player);i=prev[i])next.push_front({i%N,i/N});route=std::move(next);return true;}
}
extern "C" {
void town_reset(){room=0;player={5,8};route.clear();phase.fill(0);}
int town_restore(int x,int y){Point p{x,y};if(!free(p))return 0;player=p;route.clear();return 1;}
int town_room(){return room;}
int town_restore_location(int r,int x,int y){if(r<0||r>2)return 0;int old=room;room=r;if(!town_restore(x,y)){room=old;return 0;}return 1;}
int town_approach_door(int id){if(room!=0||id<1||id>2)return 0;auto p=doors[id-1];return town_target(p.x,p.y);}
int town_enter(int id){if(room!=0||id<1||id>2||player!=doors[id-1]||!route.empty())return 0;room=id;player=threshold;return 1;}
int town_approach_exit(){if(room==0)return 0;return town_target(threshold.x,threshold.y);}
int town_exit(){if(room==0||player!=threshold||!route.empty())return 0;int previous=room;room=0;auto p=doors[previous-1];if(!free(p)){room=previous;return 0;}player=p;return 1;}
int town_walkable(int x,int y){return valid({x,y});}
int town_target(int x,int y){route.clear();return path({x,y});}
int town_approach(int id){route.clear();if(!visible(id))return 0;auto p=npc(id);if(dist(player,p)<=1)return 1;auto choices=dirs;std::sort(choices.begin(),choices.end(),[&](Point a,Point b){return dist(player,{p.x+a.x,p.y+a.y})<dist(player,{p.x+b.x,p.y+b.y});});for(auto d:choices)if(path({p.x+d.x,p.y+d.y}))return 1;return 0;}
int town_step(){if(route.empty())return 0;if(!free(route.front())){auto goal=route.back();route.clear();if(!path(goal)||route.empty())return 0;}player=route.front();route.pop_front();return 1;}
int town_x(){return player.x;}int town_y(){return player.y;}
int town_npc_visible(int id){return visible(id);}
int town_npc_x(int id){return visible(id)?npc(id).x:-1;}int town_npc_y(int id){return visible(id)?npc(id).y:-1;}
int town_near(int id){return visible(id)&&dist(player,npc(id))<=1;}
int town_tick_npc(int id){if(!visible(id))return 0;int next=(phase[id]+1)%4;auto p=patrol[id][next];if(p==player||!free(p)||std::find(route.begin(),route.end(),p)!=route.end())return 0;phase[id]=next;return 1;}
int town_has_path(){return !route.empty();}
}
