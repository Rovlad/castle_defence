import { Siege, STATION, SPAWN_RADIUS, DIFFICULTIES, UPGRADE_COSTS, KILL_POINTS, WAVE_BONUS, FLAWLESS_BONUS, bossCore, waveEncounter, segmentHit, aimDirection, flightHeight, flightMotion, UPGRADES, type Enemy } from './src/model.ts';
import { radarPoint, radarSector } from './src/radar.ts';
import { AimSmoother } from './src/controls.ts';
import { targetFeedback } from './src/feedback.ts';
import { loadDifficultyPreferences } from './src/preferences.ts';
function assert(condition:unknown,message:string) {if(!condition)throw Error(message);}
const advance=(g:Siege,seconds:number)=>{for(let i=0;i<Math.ceil(seconds/.025);i++)g.tick(.025);};
assert(segmentHit({x:0,y:0,z:0},{x:10,y:0,z:0},{x:5,y:0,z:0},1)===.4,'Swept bullet hits between frames');
assert(segmentHit({x:0,y:0,z:0},{x:10,y:0,z:0},{x:5,y:3,z:0},1)===null,'Miss stays a miss');
assert(segmentHit({x:0,y:0,z:0},{x:0,y:0,z:0},{x:0,y:0,z:0},1)===0,'Inside-hit handles zero-length segments');
const g=new Siege(()=>.25);g.start();advance(g,2.55);
assert(g.enemies.length===1&&g.spawned===1,'First enemy appears after 2.5 seconds');
assert(g.enemies[0].reveal>0,'Opening enemy appears inside searchlight');
const position=JSON.stringify(STATION);g.aim(1,.1);g.aim(-1,-.1);assert(JSON.stringify(STATION)===position,'Aim cannot change station position');
g.aim(0,100);assert(g.pitch===.6,'Pitch is clamped');g.aim(0,-100);assert(g.pitch===-.28,'Upward pitch is clamped');
g.pitch=.1;for(let i=0;i<5;i++){g.fire();g.tick(.15);}assert(g.bullets.length<=3,'Bullet slots are capped');
const target=(id:number,hp=1,x=0,z=20):Enemy=>({id,x,y:flightHeight('scout',0,id),z,hp,maxHp:hp,radius:1,speed:0,kind:'scout',reveal:1,age:0});
const combat=new Siege();combat.start();combat.enemies=[target(100)];combat.pitch=Math.atan2(STATION.y-combat.enemies[0].y,20);combat.fire();advance(combat,.4);
assert(combat.kills===1&&combat.enemies.length===0,'Aimed swept bullet kills target');
assert(combat.drainEvents().filter(e=>e.kind==='hit').every(e=>e.pos&&e.pos.y>2.7),'Impacts occur at flight height');
const below=new Siege();below.start();below.enemies=[target(200)];below.pitch=Math.atan2(STATION.y-1.35,20);below.fire();advance(below,.45);
assert(below.kills===0&&below.enemies[0].hp===1,'Shots at former ground hitbox pass below flying targets');
for(const kind of ['scout','armored','heavy'] as const)for(let age=0;age<15;age+=.1){
    const y=flightHeight(kind,age,42);assert(y>2.7&&y<4.1&&y<STATION.y,'All target tiers stay low above ground and below the turret');
}
const armor=new Siege();armor.start();armor.pitch=combat.pitch;armor.enemies=[target(100,2)];armor.fire();advance(armor,.4);
assert(armor.enemies[0].hp===1&&armor.kills===0,'Armor needs another hit');armor.fire();advance(armor,.4);assert(armor.kills===1,'Second hit kills armor');
const breaches=new Siege();breaches.start();breaches.enemies=[target(1,1,0,7),target(2,1,7,0)];breaches.tick(.025);
assert(breaches.health===1&&breaches.phase==='combat'&&breaches.enemies.length===0,'Two breaches keep combat running');
breaches.enemies=[target(3,1,0,7)];breaches.tick(.025);assert(breaches.health===0&&breaches.phase==='lost','Third breach ends combat');
const frozen=breaches.elapsed;advance(breaches,10);assert(breaches.elapsed===frozen,'Lost-state time freezes');
const waves=new Siege();waves.start();waves.health=2;waves.waveBreaches=1;waves.spawned=waves.waveSize;waves.enemies=[target(50)];waves.tick(.025);
assert(waves.phase==='combat','Surviving enemies prevent wave completion');waves.enemies=[];waves.tick(.025);
assert(waves.phase==='resupply'&&waves.health===3,'Clearing repairs and enters resupply');
const elapsed=waves.elapsed;assert(!waves.fire(),'No firing during resupply');assert(!waves.nextWave(),'Rest is required before continuing');
assert(waves.points===WAVE_BONUS,'Wave clear awards points once');
assert(!waves.upgrade('ammo')&&waves.capacity===3&&waves.points===WAVE_BONUS,'Unaffordable upgrade changes neither points nor loadout');
waves.points=80;assert(waves.upgrade('ammo')&&waves.capacity===4&&waves.points===30,'Purchase deducts its price');
assert(waves.upgrade('beam')&&waves.points===0,'Multiple affordable purchases are allowed in a break');
advance(waves,4.1);assert(waves.elapsed===elapsed,'Resupply does not inflate combat time');assert(waves.nextWave(),'Next wave after break and choice');
assert(waves.wave===2&&waves.waveSize===7&&waves.waveElapsed===0&&waves.spawned===0,'Next wave resets counters');
assert(waves.fire()&&waves.bullets.length===1,'Gun fires immediately in the next wave');
waves.brightnessLevel=3;waves.beam=Math.PI/2;waves.turnSpeed=2.9;waves.capacity=6;waves.damage=3;waves.projectileSpeed=100;waves.blastRadius=4;waves.jammerOwned=true;waves.spawned=waves.waveSize;waves.enemies=[];waves.tick(.025);advance(waves,4.1);
assert(waves.nextWave(),'All-maxed upgrades cannot soft-lock continuation');
const tiers=new Siege(()=>.25);tiers.wave=5;tiers.waveSize=3;tiers.start();
for(let i=0;i<3;i++){advance(tiers,3);tiers.enemies.forEach(e=>e.speed=0);}
assert(tiers.enemies.some(e=>e.kind==='armored')&&tiers.enemies.some(e=>e.kind==='heavy'),'Later waves include both armor tiers');
const direction=aimDirection(Math.PI/2,0);assert(Math.abs(direction.x-1)<1e-8,'Yaw points east');
const north=radarPoint(0,SPAWN_RADIUS),east=radarPoint(SPAWN_RADIUS,0),south=radarPoint(0,-SPAWN_RADIUS),west=radarPoint(-SPAWN_RADIUS,0);
assert(north.x===80&&north.y<80&&east.x>80&&east.y===80&&south.y>80&&west.x<80,'Radar cardinal directions match world coordinates');
assert(radarPoint(0,0).x===80&&radarPoint(0,0).y===80,'Castle stays at radar centre');
assert(Math.abs(radarPoint(0,20).y-80)<Math.abs(north.y-80),'Approaching targets move inward');
const sector=radarSector(Math.PI/2,Math.PI/5);
assert(Math.abs(sector.start+sector.end)<1e-8&&Math.abs(sector.end-sector.start-Math.PI/5)<1e-8,'Radar beam points east and matches searchlight width');
const smoother=new AimSmoother();smoother.add(.3,.1);const first=smoother.take(.016);
assert(first.x>0&&first.x<.3,'Touch input eases without an instant jump');const rest=smoother.flush();
assert(Math.abs(first.x+rest.x-.3)<1e-9&&Math.abs(first.y+rest.y-.1)<1e-9,'Firing flushes the full pending aim');
smoother.add(1,1);smoother.clear();assert(smoother.take(.1).x===0,'Pausing clears pending movement');
const assisted=new Siege();assisted.start();assisted.enemies=[target(1,1,Math.sin(.035)*20,Math.cos(.035)*20)];
assisted.pitch=Math.atan2(STATION.y-assisted.enemies[0].y,20);assisted.assistAim(.05);
assert(assisted.yaw>0&&assisted.yaw<.035,'Near-crosshair assistance is gentle');
assisted.yaw=0;assisted.enemies[0].reveal=0;assisted.assistAim(.05);assert(assisted.yaw===0,'Hidden drones receive no aim assistance');
assisted.enemies[0].reveal=1;assisted.enemies[0].x=12;assisted.assistAim(.05);assert(assisted.yaw===0,'Aim assistance does not snap toward distant bearings');
const warnings=new Siege();warnings.start();warnings.enemies=[{...target(10,1,0,-20),speed:4},{...target(11,1,9,0),speed:.2}];
assert(warnings.threat?.enemy.id===10&&Math.abs(warnings.threat.bearing)>3,'Warning selects earliest breach and points behind');
warnings.yaw=Math.PI;assert(Math.abs(warnings.threat!.bearing)<1e-8,'Warnings rotate with the turret');
warnings.enemies=[target(1,1,0,30)];assert(warnings.threat===null,'Distant drones do not crowd the HUD');
assert(flightMotion('scout',.7,2).drift>0&&flightMotion('scout',2,2).drift<0,'Scouts zigzag in both directions');
assert(flightMotion('scout',1,1).drift===0&&flightMotion('armored',1,5).drift===0,'Opening scouts and armored drones fly steadily');
assert(flightMotion('heavy',5,5).pace>flightMotion('heavy',3,5).pace,'Heavies have short attack runs');
for(const kind of ['scout','armored','heavy'] as const){
    const closing=new Siege();closing.wave=5;closing.waveSize=0;closing.start();closing.enemies=[{...target(55,1,0,46),kind,speed:3}];
    let previous=46;
    for(let i=0;i<500;i++){closing.tick(.025);if(!closing.enemies.length)break;const d=Math.hypot(closing.enemies[0].x,closing.enemies[0].z);assert(d<previous,'Each flight pattern makes progress toward the castle');previous=d;}
}
const upgradeLimits = {brightness:3,beam:11,turn:6,ammo:3,damage:2,velocity:2,blast:1,jammer:1};
const cappedValues = {brightness:3,beam:Math.PI/2,turn:2.9,ammo:6,damage:3,velocity:100,blast:4,jammer:true};
const loadoutValue=(g:Siege,kind:typeof UPGRADES[number])=>({brightness:g.brightnessLevel,beam:g.beam,turn:g.turnSpeed,ammo:g.capacity,damage:g.damage,velocity:g.projectileSpeed,blast:g.blastRadius,jammer:g.jammerOwned})[kind];
const clearWave=(g:Siege)=>{g.spawned=g.waveSize;g.enemies=[];g.tick(.025);assert(g.phase==='resupply','Fresh wave clear opens the shop');};
for(const kind of UPGRADES){
    const upgraded=new Siege();upgraded.points=10000;upgraded.start();clearWave(upgraded);
    for(let count=0;count<upgradeLimits[kind];count++){
        assert(upgraded.canUpgrade(kind),`${kind} remains available below its cap`);
        const balance=upgraded.points;assert(upgraded.upgrade(kind)&&upgraded.points===balance-UPGRADE_COSTS[kind],`${kind} upgrade equips at its price`);
        advance(upgraded,4.1);assert(upgraded.nextWave(),'Each upgrade gets a fresh resupply selection');clearWave(upgraded);
    }
    const value=loadoutValue(upgraded,kind),expected=cappedValues[kind];
    assert(typeof value==='number'&&typeof expected==='number'?Math.abs(value-expected)<1e-9:value===expected,`${kind} reaches its expected cap`);
    assert(!upgraded.canUpgrade(kind)&&!upgraded.upgrade(kind),`${kind} rejects another selection in a fresh break at its cap`);
    assert(loadoutValue(upgraded,kind)===value,`${kind} cap rejection preserves loadout`);
}
const strong=new Siege();strong.start();strong.damage=3;strong.enemies=[target(100,3)];strong.pitch=combat.pitch;strong.fire();advance(strong,.4);
assert(strong.kills===1,'Stronger shot destroys three-hit armor');
const fast=new Siege();fast.start();fast.projectileSpeed=100;fast.fire();fast.tick(.025);
assert(Math.abs(Math.hypot(fast.bullets[0].pos.x,fast.bullets[0].pos.y-STATION.y,fast.bullets[0].pos.z)-3.4)<1e-8,'Velocity upgrade changes physical projectile speed');
const explosive=new Siege();explosive.start();explosive.damage=2;explosive.blastRadius=4;explosive.enemies=[target(100,2),target(101,1,2,20),target(102,2,3,20),target(103,1,6,20)];
explosive.pitch=combat.pitch;explosive.fire();advance(explosive,.4);
assert(explosive.kills===2&&explosive.enemies.find(e=>e.id===102)?.hp===1&&explosive.enemies.find(e=>e.id===103)?.hp===1,'Splash damages nearby targets once and leaves distant targets intact');
const explosiveEvents=explosive.drainEvents();
assert(explosiveEvents.filter(e=>e.kind==='blast').length===1,'One explosive impact per shell');
assert(explosiveEvents.at(-1)?.kind==='hit'&&explosiveEvents.at(-1)?.hp===1,'Splash batch ends with damage to surviving armor');
for(const events of [explosiveEvents,[...explosiveEvents].reverse()]){
    const feedback=targetFeedback(events);
    assert(feedback?.text==='TARGET DOWN'&&feedback.duration===650,'Kill feedback wins over splash hits in either event order');
}
assert(targetFeedback([{kind:'hit',hp:2}])?.text==='ARMOR HIT · 2 HP','Surviving armor reports remaining health');
assert(targetFeedback([{kind:'hit',hp:0}])?.text==='HIT','Generic hit feedback remains available');
assert(targetFeedback([{kind:'shot'},{kind:'blast'}])===null,'Unrelated events do not replace target feedback');
const damaged=new Siege();damaged.start();damaged.enemies=[target(100,3)];damaged.pitch=combat.pitch;damaged.fire();advance(damaged,.30);
assert(damaged.enemies[0].hp===2&&(damaged.enemies[0].hitFlash||0)>0,'Armor impact starts a short damage flash');advance(damaged,.3);
assert(damaged.enemies[0].hitFlash===0,'Damage flash expires');
const jammer=new Siege();jammer.start();assert(!jammer.pulse(),'Jammer requires an upgrade');jammer.jammerOwned=true;
jammer.enemies=[{...target(1,1,0,40),speed:4}];assert(jammer.pulse()&&!jammer.pulse(),'Jammer starts once and enforces its cooldown');jammer.tick(.025);
assert(Math.abs(jammer.enemies[0].z-(40-4*.45*.025))<1e-8,'Active jammer slows incoming drones');
const active=jammer.jamRemaining,cooldown=jammer.jamCooldown;jammer.phase='resupply';jammer.tick(.05);
assert(jammer.jamRemaining===active&&jammer.jamCooldown===cooldown,'Ability timers freeze outside combat');jammer.phase='combat';advance(jammer,4.1);
assert(jammer.jamRemaining===0&&jammer.jamCooldown>0,'Slowdown expires before recharge');
jammer.enemies=[];jammer.waveSize=1000;advance(jammer,14);assert(jammer.jamCooldown===0&&jammer.pulse(),'Jammer recharges on combat time');
assert(new Siege().damage===1&&!new Siege().jammerOwned,'Restart begins with the base loadout');
console.log('PASS: stationary combat, swept hits, flying patterns, damage feedback, touch smoothing, aim assistance, directional warnings, waves, all eight upgrades, splash damage and jammer timing.');
const slowResupply=new Siege();slowResupply.start();slowResupply.spawned=slowResupply.waveSize;slowResupply.tick(.025);
slowResupply.points=50;assert(slowResupply.upgrade('ammo'),'Slow-frame resupply permits an upgrade');
slowResupply.tick(2);assert(!slowResupply.nextWave(),'Four seconds are still required');
slowResupply.tick(2);assert(slowResupply.nextWave(),'Resupply completes after four elapsed seconds even at low frame rates');
const combatElapsed=slowResupply.elapsed;slowResupply.tick(2);
assert(Math.abs(slowResupply.elapsed-combatElapsed-.05)<1e-8,'Long combat frames remain capped');
console.log('PASS: low-frame-rate resupply readiness and combat time cap.');

assert(SPAWN_RADIUS===65&&Math.abs(Math.hypot(g.enemies[0].x,g.enemies[0].z)-SPAWN_RADIUS)<1,'Drones spawn at the extended edge');
const skipShop=new Siege();skipShop.start();clearWave(skipShop);skipShop.tick(4);
assert(skipShop.nextWave()&&skipShop.points===WAVE_BONUS+FLAWLESS_BONUS,'Player can save points and continue without buying');
const outsideShop=new Siege();outsideShop.points=1000;
assert(!outsideShop.upgrade('beam'),'Cannot purchase before playing');outsideShop.start();assert(!outsideShop.upgrade('beam'),'Cannot purchase during combat');
for(const kind of ['scout','armored','heavy'] as const){
    const rewards=new Siege();rewards.start();rewards.enemies=[{...target(100),kind}];rewards.pitch=combat.pitch;rewards.fire();advance(rewards,.4);
    assert(rewards.points===KILL_POINTS[kind]&&rewards.earnedPoints===KILL_POINTS[kind],'Each drone tier awards its points only when destroyed');
    advance(rewards,.4);assert(rewards.points===KILL_POINTS[kind],'Dead targets do not award points twice');
}
assert(explosive.points===20&&explosive.earnedPoints===20,'Splash kills also award points');
const noReward=new Siege();noReward.start();noReward.enemies=[target(1,1,0,7)];noReward.tick(.025);assert(noReward.points===0,'Breaches award no kill points');
const pause=new Siege();pause.start();pause.jammerOwned=true;pause.pulse();pause.fire();advance(pause,2.6);
assert(pause.setPaused(true),'Combat can pause');
const pausedState=JSON.stringify(pause);pause.tick(10);assert(JSON.stringify(pause)===pausedState&&!pause.fire()&&!pause.pulse(),'Pause freezes enemies, bullets, combat, spawns and jammer timers and blocks actions');
pause.setPaused(false);pause.tick(.025);assert(pause.elapsed>JSON.parse(pausedState).elapsed,'Resume advances combat again');
clearWave(pause);pause.setPaused(true);const restTime=pause.resupplyElapsed,balance=pause.points;
assert(!pause.upgrade('beam')&&!pause.nextWave(),'Paused shop blocks purchases and continuation');pause.tick(10);
assert(pause.resupplyElapsed===restTime&&pause.points===balance,'Pause freezes resupply time and points');pause.setPaused(false);pause.tick(4);assert(pause.nextWave(),'Resume allows resupply to finish');
let previousSize=0,previousSpeed=0,previousDelay=Infinity;
for(const difficulty of Object.keys(DIFFICULTIES) as (keyof typeof DIFFICULTIES)[]){
    const mode=new Siege(()=>.25,difficulty);mode.start();advance(mode,mode.spawnDelay+.1);
    assert(mode.waveSize>previousSize&&mode.enemies[0].speed>previousSpeed&&mode.spawnDelay<previousDelay,'Difficulty progressively increases count/speed and reduces spawn interval');
    previousSize=mode.waveSize;previousSpeed=mode.enemies[0].speed;previousDelay=mode.spawnDelay;
    mode.wave=10;mode.spawned=mode.waveSize;mode.enemies=[];mode.tick(.025);mode.tick(4);mode.nextWave();
    assert(mode.waveSize===Math.round(23*mode.rules.enemies),'Difficulty scales later capped waves');
}
const fresh=new Siege(Math.random,'hard');assert(fresh.points===0&&fresh.earnedPoints===0&&!fresh.paused&&fresh.difficulty==='hard','New run resets economy, pause and upgrades while using selected difficulty');
console.log('PASS: extended arena, purchases, savings, kill and wave rewards, splash rewards, pause/resume and four difficulties.');
const preferences=new Map<string,string>([['night-siege-3d-best-hard','{broken'],['night-siege-3d-difficulty','normal']]);
const storage={getItem:(key:string)=>preferences.get(key)??null,setItem:(key:string,value:string)=>{preferences.set(key,value);}};
assert(loadDifficultyPreferences(storage,'hard')===null,'Malformed score is ignored');
assert(preferences.get('night-siege-3d-difficulty')==='hard','Malformed score does not prevent remembering Hard');
const remembered=preferences.get('night-siege-3d-difficulty') as 'hard';
loadDifficultyPreferences(storage,remembered);
assert(preferences.get('night-siege-3d-difficulty')==='hard','Remembered selection survives loading preferences again');
const validScore={wave:3,kills:12,time:40};preferences.set('night-siege-3d-best-normal',JSON.stringify(validScore));
assert(loadDifficultyPreferences(storage,'normal')?.kills===12,'Valid scores still load');
assert(loadDifficultyPreferences({...storage,setItem(){throw Error('Write denied');}},'normal')?.wave===3,'Failed difficulty write does not discard a valid score');
loadDifficultyPreferences({...storage,getItem(){throw Error('Read denied');}},'easy');
assert(preferences.get('night-siege-3d-difficulty')==='easy','Failed score read does not block independent difficulty write');
assert(loadDifficultyPreferences({getItem(){throw Error('Denied');},setItem(){throw Error('Denied');}},'hard')===null,'Unavailable storage does not prevent play');
preferences.delete('night-siege-3d-best-normal');preferences.set('night-siege-3d-best',JSON.stringify(validScore));
assert(loadDifficultyPreferences(storage,'normal')?.wave===3,'Legacy score remains available in Normal');
assert(loadDifficultyPreferences(storage,'suicide')===null,'Legacy Normal scores do not leak into other difficulties');
console.log('PASS: independent difficulty persistence, corrupted scores, denied storage and legacy score isolation.');

const light=new Siege();light.start();clearWave(light);light.points=39;
assert(!light.upgrade('brightness')&&light.brightnessLevel===0&&light.points===39,'Unaffordable brightness preserves balance and level');
light.points=120;const initialBeam=light.beam;
for(let level=1;level<=3;level++){
    assert(light.upgrade('brightness'),'Brightness level can be purchased');
    assert(Math.abs(light.searchlightIntensity-4.6*(1+level*.5))<1e-9&&light.beam===initialBeam,'Brightness raises light output without widening the beam');
}
assert(!light.upgrade('brightness')&&light.points===0,'Brightness is capped at three paid levels');
light.tick(4);light.nextWave();assert(light.brightnessLevel===3,'Brightness persists across waves');
assert(new Siege().brightnessLevel===0&&new Siege().searchlightIntensity===4.6,'New run restores starting brightness');
console.log('PASS: brightness purchases, intensity levels, cap, wave persistence and reset.');

// Exercise Babylon's actual projection update after each aim change, not just its direction.
const { NullEngine } = await import('@babylonjs/core/Engines/nullEngine.js');
const { Scene } = await import('@babylonjs/core/scene.js');
const { SpotLight } = await import('@babylonjs/core/Lights/spotLight.js');
const { Vector3 } = await import('@babylonjs/core/Maths/math.vector.js');
const { RawTexture } = await import('@babylonjs/core/Materials/Textures/rawTexture.js');
const { pointSearchlight } = await import('./src/searchlight.ts');
const engine = new NullEngine();
const scene = new Scene(engine);
const spotlight = new SpotLight('regression searchlight',new Vector3(STATION.x,STATION.y,STATION.z),new Vector3(0,-.1,1),Math.PI/5,1,scene);
spotlight.projectionTexture = RawTexture.CreateRGBATexture(new Uint8Array([255,255,255,255]),1,1,scene);
// NullEngine has no GPU readiness; the CPU projection path still needs a ready texture.
spotlight.projectionTexture.isReady = () => true;
let projected: InstanceType<typeof Vector3> | undefined;
let probe = new Vector3();
const effect = {
    setMatrix(_name:string,matrix:import('@babylonjs/core/Maths/math.vector.js').Matrix){projected=Vector3.TransformCoordinates(probe,matrix);},
    setTexture(){}
};
for(const [yaw,pitch] of [[0,.1],[Math.PI/2,.1],[Math.PI,.1],[-Math.PI/2,-.28],[0,.6],[0,.1]]){
    const direction=aimDirection(yaw,pitch);
    probe=spotlight.position.add(new Vector3(direction.x,direction.y,direction.z).scale(20));
    pointSearchlight(spotlight,direction);
    spotlight.transferTexturesToEffect(effect as unknown as import('@babylonjs/core/Materials/effect.js').Effect,'0');
    assert(projected&&Math.abs(projected.x-.5)<1e-5&&Math.abs(projected.y-.5)<1e-5,'Projected beam stays centered after yaw and pitch changes');
}
engine.dispose();
console.log('PASS: Babylon searchlight projection follows repeated yaw and pitch changes.');

const { droneSoundSources } = await import('./src/droneAudio.ts');
const audioTargets=[target(1001,1,65,0),target(1002,1,-20,0)];
let sources=droneSoundSources(audioTargets,0);
assert(sources.length===2&&sources[0].pan===-1&&sources[1].pan===1,'Separate left and right drones remain audible');
assert(sources[0].strength>sources[1].strength,'Nearer drones are louder');
assert(droneSoundSources([target(1,1,0,20)],Math.PI/2)[0].pan===-1,'Panning follows turret heading');
assert(droneSoundSources([target(1,1,8,0)],0)[0].strength===1,'Breach distance reaches full rotor volume');
assert(droneSoundSources([target(1,1,66,0)],0).length===0,'Sources beyond the arena are excluded');
assert(droneSoundSources(Array.from({length:8},(_,i)=>target(i,1,10+i,0)),0).length===3,'Drone source count is bounded');
assert(droneSoundSources([{...target(1),kind:'heavy'}],0)[0].pitch<droneSoundSources([target(1)],0)[0].pitch,'Heavy drones have lower rotor pitch');
console.log('PASS: multiple drone sources, approach volume, relative stereo, pitch and source cap.');

const { GameAudio } = await import('./src/audio.ts');
Object.defineProperty(globalThis,'document',{value:{hidden:false},configurable:true});
const rotorAudio=new GameAudio();rotorAudio.muted=false;
const ramps:number[]=[];const pans:number[]=[];const pitches:number[]=[];let starts=0,disconnects=0;
const ended:Array<()=>void>=[];
const node=()=>({connect(){},disconnect(){disconnects++;}});
const parameter=()=>({value:0,setValueAtTime(){},exponentialRampToValueAtTime(value:number){ramps.push(value);}});
rotorAudio.master=node() as unknown as GainNode;
rotorAudio.context={state:'running',currentTime:0,
    createOscillator(){const osc={...node(),type:'',frequency:{setValueAtTime(value:number){pitches.push(value);},exponentialRampToValueAtTime(){}},onended:()=>{},start(){starts++;},stop(){ended.push(()=>osc.onended());}};return osc;},
    createGain(){return {...node(),gain:parameter()};},
    createStereoPanner(){return {...node(),pan:{set value(value:number){pans.push(value);}}};}
} as unknown as AudioContext;
rotorAudio.drone(-.75,.8,135);
assert(starts===2&&pans.every(pan=>pan===-.75)&&pitches[1]>pitches[0],'Rotor layers preserve source pan and motor whine');
assert(ramps.length>20,'Blade-pass pulses are scheduled');
for(let i=0;i<20;i++)rotorAudio.drone(0,1,165);
assert(starts===18,'Synthesized voices stay bounded');
ended.forEach(end=>end());assert(disconnects===54,'Rotor oscillators, gains and panners disconnect');
rotorAudio.muted=true;rotorAudio.drone(0,1,165);assert(starts===18,'Muted rotors remain silent');
rotorAudio.muted=false;(document as unknown as {hidden:boolean}).hidden=true;rotorAudio.drone(0,1,165);assert(starts===18,'Hidden pages do not schedule rotors');
(document as unknown as {hidden:boolean}).hidden=false;
const buffers:number[]=[];let noiseStarts=0,filters=0;
const fakeContext=rotorAudio.context as unknown as Record<string,unknown>;
fakeContext.sampleRate=48000;
fakeContext.createBuffer=(_channels:number,length:number)=>{buffers.push(length);return {getChannelData(){return new Float32Array(length);}};};
fakeContext.createBufferSource=()=>{const source={...node(),buffer:null,onended:()=>{},start(){noiseStarts++;},stop(){ended.push(()=>source.onended());}};return source;};
fakeContext.createBiquadFilter=()=>{filters++;return {...node(),type:'',frequency:parameter(),Q:{value:0}};};
const pitchesBefore=pitches.length;rotorAudio.effect('shot');rotorAudio.effect('shot');
assert(noiseStarts===2&&filters===2&&buffers.length===1,'Shots use filtered noise and reuse their buffer');
assert(pitches[pitchesBefore]===155&&pitches[pitchesBefore+1]===1500,'Shots layer a low report and metallic bolt clack');
rotorAudio.muted=true;rotorAudio.effect('shot');assert(noiseStarts===2,'Muted gun does not create noise voices');
console.log('PASS: muzzle noise, buffer reuse, low report, bolt clack and muted shots.');
delete (globalThis as {document?:Document}).document;
console.log('PASS: rotor layers, blade pulses, stereo, voice limit, cleanup, mute and hidden-page silence.');

const { PlayableIntro } = await import('./src/intro.ts');
const training=new PlayableIntro();
assert(training.stage==='aim'&&training.game.phase==='combat','Training starts with a live aiming encounter');
advance(training.game,60);training.update();
assert(training.game.health===3&&training.game.enemies.length===1&&training.game.spawned===0,'Training neither spawns normal waves nor threatens the base');
const aimAtPractice=()=>{const enemy=training.game.enemies[0];training.game.yaw=Math.atan2(enemy.x,enemy.z);training.game.pitch=Math.atan2(STATION.y-enemy.y,24);};
aimAtPractice();training.game.tick(.01);training.update();assert(training.stage==='shoot','Revealing the drone advances aiming');
assert(training.game.fire(),'Practice uses real gun controls');advance(training.game,.5);training.update();
assert(training.stage==='radar'&&training.game.enemies.length===1&&training.game.enemies[0].reveal===0,'First kill introduces a radar target outside the beam');
aimAtPractice();training.game.tick(.01);assert(training.game.fire(),'Second practice target can be shot');advance(training.game,.5);training.update();
assert(training.stage==='complete'&&training.game.phase==='combat','Training finishes without opening the shop or defeat');
const freshRun=new Siege();freshRun.start();assert(freshRun.kills===0&&freshRun.points===0&&freshRun.wave===1,'A fresh run has no practice rewards');
console.log('PASS: playable introduction, safe practice, reveal/kill progression and isolated run state.');

{
assert([1,2,3,4,5,10].map(waveEncounter).join(',')==='standard,swarm,pincer,blackout,boss,boss','Encounter cycle and fifth-wave bosses');
const perfect=new Siege();perfect.start();perfect.waveSize=perfect.spawned=1;perfect.enemies=[target(801)];
perfect.pitch=Math.atan2(STATION.y-perfect.enemies[0].y,20);perfect.fire();advance(perfect,.5);
assert(perfect.lastResult?.flawless&&perfect.lastResult.kills===1&&perfect.lastResult.hits===1&&perfect.lastResult.shots===1,'Results count real kills and direct hits');
assert(perfect.points===80&&perfect.lastResult?.points===80,'Kill, clear and flawless rewards are included exactly once');
const snapshot=perfect.lastResult!;perfect.tick(4);perfect.upgrade('brightness');assert(snapshot.points===80&&perfect.lastResult===snapshot,'Purchases do not mutate wave results');
perfect.nextWave();assert(perfect.waveShots===0&&perfect.waveHits===0&&perfect.wavePoints===0&&perfect.lastResult===null,'Next wave resets results counters');
const damaged=new Siege();damaged.start();damaged.waveSize=damaged.spawned=1;damaged.enemies=[target(1,1,0,7)];damaged.tick(.025);
assert(damaged.lastResult?.breaches===1&&!damaged.lastResult.flawless&&damaged.points===20,'Breached wave has no flawless bonus');
const miss=new Siege();miss.start();miss.spawned=miss.waveSize;miss.enemies=[target(9,1,20,0)];miss.fire();advance(miss,1.4);assert(miss.waveShots===1&&miss.waveHits===0,'Misses lower accuracy');
const swarm=new Siege(()=>.2);swarm.wave=2;swarm.start();advance(swarm,3.2);assert(swarm.spawned===3,'First swarm arrives as a tight group');
assert(swarm.enemies.every(e=>Math.abs(Math.atan2(e.x,e.z)-Math.atan2(swarm.enemies[0].x,swarm.enemies[0].z))<.3),'Swarm approaches are clustered');
const twoFront=new Siege(()=>.25);twoFront.wave=3;twoFront.start();advance(twoFront,5.1);assert(twoFront.enemies.length>=2,'Two-front wave spawns both sectors');
assert(twoFront.enemies[0].x*twoFront.enemies[1].x+twoFront.enemies[0].z*twoFront.enemies[1].z<0,'Pincer sectors are opposite');
const dark=new Siege();dark.wave=4;dark.start();dark.spawned=dark.waveSize;dark.enemies=[target(2,1,0,30)];dark.waveElapsed=7.99;dark.tick(.025);
assert(dark.blackoutActive&&dark.searchlightIntensity===0,'Scheduled blackout cuts the searchlight');
dark.setPaused(true);const darkTime=dark.waveElapsed;dark.tick(10);assert(dark.waveElapsed===darkTime&&dark.blackoutActive,'Pause freezes blackout');
dark.setPaused(false);assert(dark.fire(),'Weapons remain active in blackout');dark.waveElapsed=12;dark.tick(.025);assert(!dark.blackoutActive&&dark.searchlightIntensity>0,'Light returns after blackout');
const carrier=new Siege(()=>.25);carrier.wave=5;carrier.start();advance(carrier,2.55);const carrierTarget=carrier.enemies.find(e=>e.kind==='boss')!;
assert(carrierTarget&&carrierTarget.hp===10,'Wave five opens with a ten-HP carrier');carrierTarget.speed=0;
const initialSize=carrier.waveSize;advance(carrier,16.5);
assert(carrierTarget.launches===2&&carrier.waveSize===initialSize+2,'Carrier deployments are bounded and included in wave totals');
const deployedSize=carrier.waveSize;advance(carrier,5);assert(carrier.waveSize===deployedSize,'Carrier cannot deploy indefinitely');
function carrierHit(core:boolean){
 const g=new Siege();g.start();g.spawned=g.waveSize;const enemy={...target(400,10,0,20),kind:'boss' as const,radius:2.4,maxHp:10};enemy.y=flightHeight('boss',0,enemy.id);g.enemies=[enemy];
 const pos=core?bossCore(enemy):enemy;g.yaw=Math.atan2(pos.x,pos.z);g.pitch=Math.atan2(STATION.y-pos.y,Math.hypot(pos.x,pos.z));g.fire();advance(g,.5);return {g,enemy};
}
const bodyHit=carrierHit(false),coreHit=carrierHit(true);
assert(bodyHit.enemy.hp===9&&coreHit.enemy.hp===8,'Carrier core takes double direct damage');
assert(coreHit.g.drainEvents().some(e=>e.kind==='hit'&&e.weak),'Core hit produces distinct feedback');
const splashCount=new Siege();splashCount.start();splashCount.spawned=splashCount.waveSize;splashCount.blastRadius=4;splashCount.enemies=[target(1),target(2,1,2,20)];splashCount.pitch=Math.atan2(STATION.y-splashCount.enemies[0].y,20);splashCount.fire();advance(splashCount,.5);
assert(splashCount.waveHits===1&&splashCount.waveKills===2,'Splash kills do not inflate direct-shot accuracy');
assert(coreHit.g.waveHits===1,'Double-damage core hit counts as one accurate shot');
const bossReward=carrierHit(true);bossReward.enemy.hp=1;bossReward.g.cooldown=0;bossReward.g.fire();advance(bossReward.g,.5);
assert(bossReward.g.kills===1&&bossReward.g.points===KILL_POINTS.boss+WAVE_BONUS+FLAWLESS_BONUS,'Carrier kill reward and wave bonuses are paid once');
const splashBoss=new Siege();splashBoss.start();splashBoss.blastRadius=4;splashBoss.spawned=splashBoss.waveSize;
const splashCarrier={...target(33,10,3.5,20),kind:'boss' as const,radius:2.4,maxHp:10};splashCarrier.y=flightHeight('boss',0,33);
splashBoss.enemies=[target(32),splashCarrier];splashBoss.pitch=Math.atan2(STATION.y-splashBoss.enemies[0].y,20);splashBoss.fire();advance(splashBoss,.5);
assert(splashCarrier.hp===9&&splashBoss.waveHits===1,'Splash damages the carrier without weak-point multiplication');
console.log('PASS: flawless/results accounting, encounter cycle, swarms, pincer, blackout pause/restore, carrier deployments and weak-point damage.');

}

{
const {hardwareScale}=await import('./src/display.ts');
assert(hardwareScale('auto',3,true)===1/1.5,'Mobile auto renders above CSS resolution instead of below it');
assert(hardwareScale('low',3,true)===1&&hardwareScale('high',3,true)===.5,'Quality presets bound render resolution');
assert(hardwareScale('high',1,true)===1,'Standard density screens keep native resolution');
const {TurretRoller}=await import('./src/controls.ts');const roller=new TurretRoller();
assert(roller.move(40)===0&&roller.move(80)===.48,'Right swipe turns right without a jump on contact');
assert(roller.move(60)===-.24,'Left swipe turns left');
assert(roller.move(60)===0,'Vertical movement with unchanged horizontal position does not turn');
roller.reset();assert(roller.move(200)===0,'New gesture reanchors after release or cancellation');
assert(roller.move(300)===1.2,'Long swipe stays proportional without angular seams or hub crossings');
console.log('PASS: mobile render density and horizontal roller direction, proportional movement and reset.');
}

{
const {DoubleTap}=await import('./src/controls.ts');const taps=new DoubleTap();
assert(!taps.tap(100,100,1000)&&taps.tap(105,102,1200),'Nearby quick taps fire once');
assert(!taps.tap(100,100,1300),'Third tap starts a new pair');
assert(!taps.tap(100,100,1700),'Slow taps do not fire');
assert(!taps.tap(200,100,1800),'Distant taps do not fire');
taps.reset();assert(!taps.tap(200,100,1900),'Reset clears pending tap');
assert(taps.tap(200,100,2100)&&!taps.tap(200,100,2200),'Successful pairs are consumed');
console.log('PASS: double-tap timing, spatial tolerance, pair consumption and reset.');
}

{
const {droneRole}=await import('./src/model.ts');const {radarEchoes}=await import('./src/radar.ts');
assert(droneRole(5,2)===null&&droneRole(6,2)==='repair'&&droneRole(8,3)==='shield'&&droneRole(10,4)==='decoy','Support roles unlock gradually');
const support=(id:number,kind:Enemy['kind'],x:number,z:number):Enemy=>({...target(id,2,x,z),kind,maxHp:2,y:flightHeight(kind,0,id)});
const repair=new Siege();repair.start();repair.spawned=repair.waveSize;const medic=support(901,'repair',3,25),ally=support(902,'heavy',0,25);ally.hp=1;repair.enemies=[medic,ally];
advance(repair,3.9);assert(ally.hp===1,'Repairs have a cooldown');advance(repair,.2);assert(ally.hp===2&&repair.drainEvents().some(e=>e.kind==='heal'),'Repair restores one HP to an injured ally');
advance(repair,4.1);assert(ally.hp===2,'Repair cannot exceed maximum HP');ally.hp=1;ally.x=30;advance(repair,4.1);assert(ally.hp===1,'Repair range is bounded');
ally.x=0;repair.setPaused(true);const supportTime=medic.supportTime;advance(repair,8);assert(medic.supportTime===supportTime&&ally.hp===1,'Support abilities pause');repair.setPaused(false);repair.enemies=[ally];advance(repair,4.1);assert(ally.hp===1,'Destroyed repair source cannot heal');
const defended=new Siege();defended.start();defended.spawned=defended.waveSize;const emitter=support(910,'shield',4,20),victim=support(911,'armored',0,20);defended.enemies=[emitter,victim];defended.pitch=Math.atan2(STATION.y-victim.y,20);
for(let i=0;i<3;i++){defended.cooldown=0;defended.fire();advance(defended,.5);}
assert(victim.hp===2&&emitter.shieldCharge===0,'Shield absorbs three one-damage shots');
assert(defended.shieldFor(emitter)===undefined&&defended.shieldFor(victim)===undefined,'Emitter is unprotected and exhausted fields switch off');
defended.cooldown=0;defended.fire();advance(defended,.5);assert(victim.hp===1,'Exhausted shield allows damage');advance(defended,4.1);assert(emitter.shieldCharge===3&&defended.shieldFor(victim)===emitter,'Shield recharges on combat time');
emitter.x=30;assert(!defended.shieldFor(victim),'Shield range is bounded');emitter.x=4;defended.enemies=[victim];assert(!defended.shieldFor(victim),'Destroying emitter removes protection');
const echoes=[support(920,'decoy',20,20)];assert(radarEchoes(echoes).length===2&&echoes.length===1,'Decoy echoes do not add combat enemies');assert(radarEchoes([]).length===0,'Destroying decoy removes false contacts');assert(radarEchoes(echoes).every(e=>Math.hypot(e.x,e.z)<=SPAWN_RADIUS),'Echoes remain inside radar range');
for(const [kind,number,wave] of [['repair',2,6],['shield',3,8],['decoy',4,10]] as const){const g=new Siege(()=>.2);g.wave=wave;g.start();g.spawned=number-1;g.spawnElapsed=10;g.tick(.025);assert(g.enemies.some(e=>e.kind===kind),'Unlocked support drone actually spawns');}
defended.enemies=[emitter,victim];victim.hp=victim.maxHp=3;emitter.shieldCharge=3;defended.damage=3;defended.cooldown=0;defended.fire();advance(defended,.5);assert(victim.hp===1,'Strong shots penetrate one point of shield absorption');
for(const kind of ['repair','shield','decoy'] as const){
 const g=new Siege();g.start();g.waveSize=999;const e=support(930,kind,0,20);e.hp=1;g.enemies=[e];g.pitch=Math.atan2(STATION.y-e.y,20);g.fire();advance(g,.5);
 assert(g.kills===1&&g.points===KILL_POINTS[kind]&&g.waveHits===1,'Support drone awards its tier reward exactly once');
 if(kind==='decoy')assert(radarEchoes(g.enemies).length===0,'Killing a decoy clears actual radar echoes');
}
console.log('PASS: support unlocks/spawning, repair cooldown/cap/range/pause/removal, shield depletion/recharge/range/removal and radar-only decoys.');
}

// Motion uses the phone's viewing direction, not Euler alpha or screen orientation.
const {MotionAim,MotionAccess,phoneAim}=await import('./src/motion.ts');
const near=(a:number,b:number)=>Math.abs(a-b)<1e-6;
const upright=(alpha=0,beta=90)=>({alpha,beta,gamma:0});
assert(near(phoneAim(upright())!.yaw,0),'Upright phone faces forward');
for(const pose of [{alpha:90,beta:0,gamma:-90},{alpha:270,beta:0,gamma:90}]){
    const aim=phoneAim(pose)!;
    assert(near(aim.yaw,0)&&near(aim.pitch,0),'Both landscape grips preserve forward aim');
    const right=phoneAim({...pose,alpha:pose.alpha-30})!;
    assert(near(right.yaw,Math.PI/6),'Landscape body turn rotates right');
}
assert(near(phoneAim(upright(330))!.yaw,Math.PI/6),'Portrait body turn rotates right');
assert(near(phoneAim(upright(0,110))!.pitch,-Math.PI/9),'Tilting up raises the gun');
assert(near(phoneAim({alpha:90,beta:0,gamma:-60})!.pitch,Math.PI/6),'Landscape tilt down lowers the gun');
for(const pose of [{alpha:null,beta:90,gamma:0},{alpha:NaN,beta:90,gamma:0},{alpha:0,beta:0,gamma:0}])assert(phoneAim(pose)===null,'Invalid or vertical readings cannot steer');
const motion=new MotionAim();
motion.sample(upright(1),0);assert(near(motion.take(1).x,0),'First reading calibrates without a jump');
motion.sample(upright(359),16);
const firstMotion=motion.take(.016);
assert(firstMotion.x>0&&firstMotion.x<2*Math.PI/180,'Wraparound takes the short path with smoothing');
assert(near(firstMotion.x+motion.take(2).x,2*Math.PI/180),'Smoothing preserves one-to-one motion');
motion.reset();motion.sample(upright(),0);
let rotation=0;
for(let i=1;i<=36;i++){motion.sample(upright((360-i*10)%360),i*16);rotation+=motion.take(.016).x;}
rotation+=motion.take(2).x;assert(near(rotation,2*Math.PI),'A complete body turn rotates a full 360 degrees');
motion.reset();motion.sample(upright(200),0);assert(near(motion.take(1).x,0),'Recenter/pause clears queued movement and recalibrates');
motion.sample(upright(100),1000);assert(near(motion.take(1).x,0),'Sensor interruption cannot jump on resume');
motion.sample({alpha:null,beta:null,gamma:null},1010);motion.sample(upright(50),1020);
assert(near(motion.take(1).x,0),'Invalid reading clears the baseline');
type MotionListener=(sample:{alpha:number|null;beta:number|null;gamma:number|null})=>void;
let listener:MotionListener|null=null;
let received=0,removed=0,status='';
const source={secure:true,supported:true,listen:(fn:MotionListener)=>{listener=fn;return ()=>{removed++;listener=null;};}};
const access=new MotionAccess(source,()=>received++,message=>status=message);
await access.enable();assert(access.enabled&&listener,'Permission-free platforms subscribe after a tap');
(listener as unknown as MotionListener)(upright());
assert(received===1&&status.includes('on.'),'Usable data activates motion status');
access.stop();assert(!access.enabled&&removed===1&&listener===null,'Disabling removes the sensor listener');
for(const permission of ['denied','error']){
    const denied=new MotionAccess({...source,requestPermission:async()=>{if(permission==='error')throw Error('denied');return permission;}},()=>{},message=>status=message);
    await denied.enable();assert(!denied.enabled&&!denied.pending&&listener===null,'Denied or rejected permission leaves touch fallback');
}
const granted=new MotionAccess({...source,requestPermission:async()=>'granted'},()=>{},()=>{});
await granted.enable();assert(granted.enabled,'iPhone permission grant enables motion');granted.stop();
let grant:(value:string)=>void=()=>{};
const cancelled=new MotionAccess({...source,requestPermission:()=>new Promise<string>(resolve=>{grant=resolve;})},()=>{},()=>{});
const enabling=cancelled.enable();assert(cancelled.pending,'Permission request is pending');cancelled.stop();grant('granted');await enabling;
assert(!cancelled.enabled&&listener===null,'Late permission grant after cancellation cannot enable sensors');
for(const flags of [{secure:false,supported:true},{secure:true,supported:false}]){
    const unavailable=new MotionAccess({...source,...flags},()=>{},()=>{});await unavailable.enable();
    assert(!unavailable.enabled&&listener===null,'Unsupported and insecure browsers retain touch controls');
}
console.log('PASS: phone aiming in portrait/landscape, tilt, 360-degree wrap, smoothing, recalibration, permission grants/denials/cancellation and sensor cleanup.');
