import type {FastifyPluginAsync} from "fastify";
import {z} from "zod";
import {actionSchema,startStoryBattle,actStoryBattle,resumeStoryBattle,abandonStoryBattle,storyTransactionAdmission} from "../world/story-combat-service.js";
import {verifiedStoryVictories,TUTORIAL_GROUP} from "../world/story-progression-proof.js";
import {villageGroups,villageProgress,villageAdmission,villageOrderAdmission,publicVillageEnabled,villageRecruit} from "../world/village-progression.js";
type Outcome={ok:true;[key:string]:unknown}|{ok:false;reason:string};
type Claims={sub?:string;playerId?:string;tokenVersion?:number};
const group=z.string().refine(g=>villageGroups.includes(g));
const schema=z.discriminatedUnion("operation",[
 z.object({operation:z.literal("status")}).strict(),
 z.object({operation:z.literal("recruit"),groupId:group}).strict(),
 z.object({operation:z.literal("start"),groupId:group}).strict(),
 z.object({operation:z.literal("act"),groupId:group,battleId:z.string().uuid(),sequence:z.number().int().min(1).max(256),action:actionSchema}).strict(),
 z.object({operation:z.literal("resume"),groupId:group,battleId:z.string().uuid()}).strict(),
 z.object({operation:z.literal("abandon"),groupId:group,battleId:z.string().uuid()}).strict()
]);
export const villageStoryPilotRoutes:FastifyPluginAsync=async app=>{
 app.post("/",{config:{rateLimit:{max:90,timeWindow:"1 minute"}}},async(req,reply)=>{
  reply.header("Cache-Control","no-store");
  let c:Claims;try{await req.jwtVerify();c=req.user as Claims;}catch{return reply.code(401).send({ok:false,reason:"authentication_required"});}
  if(!c.sub||!c.playerId||!Number.isInteger(c.tokenVersion))return reply.code(401).send({ok:false,reason:"authentication_required"});
  const parsed=schema.safeParse(req.body);if(!parsed.success)return reply.code(400).send({ok:false,reason:"invalid_action"});
  const id=c.playerId,op=parsed.data;
  // Public solo story has no shared-world position lease. Only the gateway
  // may supply the alpha header; its account-enrollment hook remains required.
  const solo=req.headers["x-reverie-alpha"]==="1"&&publicVillageEnabled();
  if(req.headers["x-reverie-alpha"]==="1"&&!solo)return reply.code(404).send({ok:false,reason:"encounter_not_enabled"});
  if(!solo&&process.env.REVERIE_VILLAGE_PROGRESSION_PILOT!=="1")return reply.code(404).send({ok:false,reason:"encounter_not_enabled"});
  const result=await storyTransactionAdmission.run<Outcome>(id,async db=>{
   const identity=await db.query("SELECT p.id FROM players p JOIN accounts a ON a.id=p.account_id WHERE p.id=$1 AND a.id=$2 AND a.status='active' AND a.token_version=$3 FOR UPDATE OF p",[id,c.sub,c.tokenVersion]);
   if(!identity.rowCount)return {ok:false,reason:"authentication_required"};
   const wins=await verifiedStoryVictories(db,id,[TUTORIAL_GROUP,...villageGroups]);
   if(!wins.includes(TUTORIAL_GROUP))return {ok:false,reason:"story_progression_required"};
   const recruitedGroups=(await db.query<{group_id:string}>("SELECT DISTINCT group_id FROM story_battle_sessions WHERE player_id=$1 AND group_id=ANY($2::text[]) AND status='victory' AND settled_at IS NOT NULL AND COALESCE(state->>'villageRecruitmentPending','false')<>'true'",[id,wins.filter(g=>villageRecruit(g)!==null)])).rows.map(r=>r.group_id);
   if(op.operation==="recruit"){
    const recruit=villageRecruit(op.groupId);
    if(!recruit||!wins.includes(op.groupId))return {ok:false,reason:"story_progression_required"};
    if(recruitedGroups.includes(op.groupId))return {ok:true,groupId:op.groupId,replayed:true};
    if(op.groupId==="village_nyx_encounter"&&!recruitedGroups.includes("village_crimson_encounter"))return {ok:false,reason:"story_progression_required"};
    await db.query("INSERT INTO owned_characters(player_id,char_id) VALUES($1,$2) ON CONFLICT DO NOTHING",[id,recruit]);
    const ids=recruit==="nyx"?["kael","crimson_witch_legendary","nyx"]:["kael","crimson_witch_legendary"];
    const members=(await db.query<{id:string;char_id:string}>("SELECT id,char_id FROM owned_characters WHERE player_id=$1 AND char_id=ANY($2::text[])",[id,ids])).rows;
    if(members.length!==ids.length)throw new Error("village_recruitment_party_missing");
    await db.query("DELETE FROM party_members WHERE player_id=$1",[id]);
    for(let i=0;i<ids.length;i++)await db.query("INSERT INTO party_members(player_id,slot,character_id) VALUES($1,$2,$3)",[id,i+1,members.find(m=>m.char_id===ids[i])!.id]);
    await db.query("UPDATE story_battle_sessions SET state=jsonb_set(state,'{villageRecruitmentPending}','false'::jsonb,true) WHERE player_id=$1 AND group_id=$2 AND status='victory' AND settled_at IS NOT NULL",[id,op.groupId]);
    return {ok:true,groupId:op.groupId,replayed:false};
   }
   if(op.operation==="status"){
    const active=(await db.query<{id:string;group_id:string}>("SELECT id,group_id FROM story_battle_sessions WHERE player_id=$1 AND status='active' AND group_id=ANY($2::text[]) LIMIT 1",[id,villageGroups])).rows[0];
    return {ok:true,wins:wins.filter(g=>villageGroups.includes(g)),recruitedGroups,quests:villageProgress(wins.filter(g=>villageRecruit(g)===null||recruitedGroups.includes(g))),active:active?{battleId:active.id,groupId:active.group_id}:null};
   }
   if(op.operation==="start"){
    if(!wins.includes("gerald_boss_encounter")&&((op.groupId==="village_nyx_encounter"&&!recruitedGroups.includes("village_crimson_encounter"))||(op.groupId==="gerald_boss_encounter"&&(!recruitedGroups.includes("village_crimson_encounter")||!recruitedGroups.includes("village_nyx_encounter")))))return {ok:false,reason:"story_progression_required"};
    const active=(await db.query<{id:string}>("SELECT id FROM story_battle_sessions WHERE player_id=$1 AND group_id=$2 AND status='active' LIMIT 1",[id,op.groupId])).rows[0];
    if(active)return resumeStoryBattle(db,id,active.id);
    // Gerald victory can be recovered to finish his existing cinematic, even after reconnect.
    if(op.groupId==="gerald_boss_encounter"&&wins.includes(op.groupId)){
     const won=(await db.query<{id:string}>("SELECT id FROM story_battle_sessions WHERE player_id=$1 AND group_id=$2 AND status='victory' AND settled_at IS NOT NULL ORDER BY finished_at DESC LIMIT 1",[id,op.groupId])).rows[0];
     if(won)return resumeStoryBattle(db,id,won.id);
    }
    if(solo){
     const reason=villageOrderAdmission(op.groupId,wins);if(reason)return {ok:false,reason};
     return startStoryBattle(db,id,op.groupId);
    }
    const pos=(await db.query<{x:number;y:number}>(`SELECT p.x,p.y FROM game_server_player_state p JOIN game_servers s ON s.id=p.server_id JOIN game_server_players a ON a.server_id=s.id AND a.player_id=p.player_id WHERE p.player_id=$1 AND s.region_id='story_village' AND s.status='online' AND s.heartbeat_at>now()-interval '60 seconds' AND p.updated_at>now()-interval '15 seconds' AND EXISTS(SELECT 1 FROM game_server_player_connections c WHERE c.server_id=s.id AND c.player_id=p.player_id AND c.lease_expires_at>now())`,[id])).rows[0];
    const reason=villageAdmission(op.groupId,wins,pos??null);if(reason)return {ok:false,reason};
    return startStoryBattle(db,id,op.groupId);
   }
   if(!(await db.query("SELECT 1 FROM story_battle_sessions WHERE id=$1 AND player_id=$2 AND group_id=$3",[op.battleId,id,op.groupId])).rowCount)return {ok:false,reason:"battle_not_found"};
   if(op.operation==="resume")return resumeStoryBattle(db,id,op.battleId);
   if(op.operation==="abandon")return abandonStoryBattle(db,id,op.battleId);
   return actStoryBattle(db,id,op.battleId,op.sequence,op.action);
  });
  if(!result.ok)return reply.code(result.reason==="authentication_required"?401:result.reason==="battle_not_found"?404:result.reason.startsWith("story_worker")||result.reason.endsWith("_busy")?503:409).send(result);
  return {...result,playerId:id};
 });
};
