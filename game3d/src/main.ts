import { upgradeLevel } from './upgradeLevels';
import { PlayableIntro } from './intro';
import { droneSoundSources } from './droneAudio';
import './style.css';
import { Arena } from './arena';
import { Siege, DIFFICULTIES, UPGRADE_COSTS, ENCOUNTERS, DRONE_ROLES, roleBriefing, waveEncounter, type Difficulty, type Upgrade } from './model';
import { GameAudio } from './audio';
import { Radar } from './radar';
import { AimSmoother, TurretRoller, DoubleTap } from './controls';
import { MotionAim, MotionAccess } from './motion';
import { targetFeedback } from './feedback';
import { loadDifficultyPreferences, type BestScore } from './preferences';

const el = <T extends HTMLElement = HTMLElement>(id:string) => document.getElementById(id) as T;
const canvas = el<HTMLCanvasElement>('world');
const radarCanvas = el<HTMLCanvasElement>('radarCanvas');
const radar = new Radar(radarCanvas);
const touchAim = new AimSmoother();
const doubleTap=new DoubleTap();
const turretRoller=new TurretRoller();
const motionAim=new MotionAim();
let motionFocused=true;
const orientationAPI=(window as Window & {DeviceOrientationEvent?:{requestPermission?:()=>Promise<string>}}).DeviceOrientationEvent;
const motionAccess=new MotionAccess({
    secure:window.isSecureContext,
    supported:!!orientationAPI,
    requestPermission:orientationAPI?.requestPermission?()=>orientationAPI.requestPermission!():undefined,
    listen:listener=>{
        window.addEventListener('deviceorientation',listener);
        return ()=>window.removeEventListener('deviceorientation',listener);
    }
},sample=>{
    if(blocked()||!motionFocused){motionAim.reset();return;}
    motionAim.sample(sample,performance.now());
},message=>{
    motionAim.reset();
    el('motionStatus').textContent=message;
    el('motionBtn').textContent=motionAccess.pending?'Cancel motion access':motionAccess.enabled?'Disable motion aiming':'Enable motion aiming';
    el('motionBtn').setAttribute('aria-pressed',String(motionAccess.enabled));
    el('recenterBtn').hidden=!motionAccess.enabled;
});
let wheelPointer:number|null=null;
let aimAssist = matchMedia('(pointer:coarse)').matches;
const pauseDialog = el<HTMLDialogElement>('pauseDialog');
const difficultySelect = el<HTMLSelectElement>('difficulty');
const settings = el<HTMLDialogElement>('settings'),resupply = el<HTMLDialogElement>('resupply'),defeat = el<HTMLDialogElement>('defeat');
let game = new Siege(), arena: Arena | null = null;
const audio = new GameAudio();
let intro:PlayableIntro|null=null;
let introSeen=false;
try{introSeen=localStorage.getItem('night-siege-3d-intro-v1')==='done';}catch{}
function updateIntro(){
    el('introGuide').hidden=!intro;el('hud').classList.toggle('practicing',!!intro);
    if(!intro)return;
    const titles={aim:'1 / 3 · Sweep the searchlight',shoot:'2 / 3 · Shoot the drone',radar:'3 / 3 · Follow the radar',complete:'Training complete'};
    const title=el('introTitle'),message=el('introMessage');
    if(title.textContent!==titles[intro.stage])title.textContent=titles[intro.stage];
    if(message.textContent!==intro.message)message.textContent=intro.message;
    el('introContinueBtn').hidden=intro.stage!=='complete';
    el('introSkipBtn').hidden=intro.stage==='complete';
    el('radarPanel').classList.toggle('trainingRadar',intro.stage==='radar');
}
function beginRun(){
    if(!arena)return;
    intro=null;updateIntro();el('radarPanel').classList.remove('trainingRadar');
    arena?.reset();game=new Siege(Math.random,difficultySelect.value as Difficulty);startSession();
}
function startSession(){
    clearInput();game.start();hitUntil=damageUntil=0;lastWarning=-9;lastStep=0;el('targetFeedback').textContent='';el('screen').classList.add('hidden');lastTime=performance.now();void audio.unlock();
    canvas.focus();updateHud();if(!intro)toast(game.briefing.title);
}
function practice(){
    if(!arena)return;
    arena.reset();intro=new PlayableIntro();game=intro.game;startSession();updateIntro();
}

let lastTime = performance.now(), sensitivity = 1, toastUntil = 0, hitUntil = 0, damageUntil = 0, lastStep = 0, lastWarning = -9;
const held = {left:false,right:false,up:false,down:false,fire:false};
let drag: {id:number;x:number;y:number;distance:number;started:number} | null = null;
let best: BestScore | null = null;
try {
    sensitivity = Math.max(.5,Math.min(2,Number(localStorage.getItem('night-siege-3d-sensitivity'))||1));
    const assist = localStorage.getItem('night-siege-3d-assist');
    if (assist !== null) aimAssist = assist === 'true';
} catch {}
el<HTMLInputElement>('sensitivity').value=String(sensitivity);
el<HTMLInputElement>('aimAssist').checked=aimAssist;
function formatTime(seconds:number){const n=Math.floor(seconds);return `${Math.floor(n/60)}:${String(n%60).padStart(2,'0')}`;}
function toast(message:string){el('toast').textContent=message;toastUntil=performance.now()+2200;}
function clearInput(){motionAim.reset();Object.keys(held).forEach(key=>held[key as keyof typeof held]=false);drag=null;touchAim.clear();doubleTap.reset();turretRoller.reset();wheelPointer=null;}
function blocked(){return document.hidden||settings.open||game.paused||game.phase!=='combat';}
function soundStatus(){
    el('soundBtn').textContent=audio.muted?'Sound off':'Sound on';
    el('soundBtn').setAttribute('aria-pressed',String(audio.muted));
    el('soundStatus').textContent=audio.muted?'Sound is muted.':'Tap Test sound. If silent, check media volume and connected headphones.';
}
function showBest(){el('best').textContent=best?`Best ${DIFFICULTIES[difficultySelect.value as Difficulty].label} defence: wave ${best.wave} · ${best.kills} kills · ${formatTime(best.time)}`:'';}
function shoot(){
    if(blocked())return;
    doubleTap.reset();
    const pending=touchAim.flush();game.aim(pending.x,pending.y);
    if(aimAssist)game.assistAim(.025);
    const wasRunning=audio.context?.state==='running';
    const ready=audio.unlock();
    if(game.fire()){
        if(!wasRunning)void ready.then(ok=>{if(ok)audio.effect('shot');});
        consumeEvents();updateHud();
    } else if(game.bullets.length>=game.capacity)toast('All bullet slots are in flight');
}
function start(){
    if(!arena)return;
    if(!introSeen)practice();else beginRun();
}
function saveBest(){
    const result={wave:game.wave,kills:game.kills,time:Math.floor(game.elapsed)};
    if(!best||result.wave>best.wave||(result.wave===best.wave&&(result.kills>best.kills||(result.kills===best.kills&&result.time<best.time)))){
        best=result;try{localStorage.setItem(`night-siege-3d-best-${game.difficulty}`,JSON.stringify(best));}catch{}
    }
    showBest();
}
function updateHud(){
    const encounter=el('encounterStatus');encounter.hidden=!!intro||game.phase!=='combat';
    const boss=game.enemies.find(enemy=>enemy.kind==='boss');
    const encounterText=game.blackoutActive?`BLACKOUT · ${Math.ceil(12-game.waveElapsed)}s · Radar and weapons active`:`${game.briefing.title}${boss?` · Carrier ${boss.hp} / ${boss.maxHp} HP`:''}`;
    if(encounter.textContent!==encounterText)encounter.textContent=encounterText;
    el('points').textContent=intro?'—':String(game.points);
    el<HTMLButtonElement>('pauseBtn').disabled=game.phase!=='combat'&&game.phase!=='resupply';
    el('wave').textContent=intro?'Practice':String(game.wave);el('health').textContent=`${game.health} / 3`;
    el('ammo').textContent=`${game.capacity-game.bullets.length} / ${game.capacity}`;
    el('gunStatus').textContent=game.bullets.length>=game.capacity?'IN FLIGHT':game.cooldown>0?'CYCLING':'READY';
    el<HTMLButtonElement>('recenterBtn').disabled=blocked();
    const jamBtn=el<HTMLButtonElement>('jamBtn');jamBtn.hidden=!game.jammerOwned;
    jamBtn.disabled=blocked()||game.jamCooldown>0;
    jamBtn.textContent=game.jamRemaining>0?`JAM · ${Math.ceil(game.jamRemaining)}s ACTIVE`:game.jamCooldown>0?`JAM · ${Math.ceil(game.jamCooldown)}s`:'JAM · READY';
    jamBtn.classList.toggle('active',game.jamRemaining>0);
    el('progressText').textContent=`${game.resolved} / ${game.waveSize}`;
    el<HTMLProgressElement>('progress').max=game.waveSize;el<HTMLProgressElement>('progress').value=game.resolved;
    el('time').textContent=formatTime(game.waveElapsed);el('remaining').textContent=String(game.remaining);
    el('arrival').textContent=game.phase==='ready'?`Next in ${game.spawnDelay.toFixed(1)}s`:game.phase==='resupply'?'Resupplying':game.phase==='lost'?'Run ended':
        game.nextArrival===null?'All spawned':`Next in ${game.nextArrival.toFixed(1)}s`;
    const degrees=(Math.round(game.yaw*180/Math.PI)+360)%360,points=['N','NE','E','SE','S','SW','W','NW'];
    const wheel=el('turretWheel');
    wheel.style.setProperty('--roller-offset',`${game.yaw/.012}px`);
    const bearingText=`${degrees} degrees`;
    if(wheel.getAttribute('aria-valuenow')!==String(degrees)){
        wheel.setAttribute('aria-valuenow',String(degrees));wheel.setAttribute('aria-valuetext',bearingText);
    }
    el('bearing').textContent=`${points[Math.round(degrees/45)%8]} · ${String(degrees).padStart(3,'0')}°`;
    el('radarTargets').textContent=`${game.enemies.length} ${game.enemies.length===1?'target':'targets'}`;
    radarCanvas.setAttribute('aria-label',`Radar: ${game.enemies.length} approaching targets. Searchlight bearing ${degrees} degrees. North is up.`);
    const threat=game.threat;el('threatIndicator').hidden=!!intro||!threat;
    if(threat){
        const side=Math.abs(threat.bearing)>Math.PI*.65?'behind':threat.bearing<-.3?'left':threat.bearing>.3?'right':'ahead';
        const label=`Drone closing from ${side}`;if(el('threatText').textContent!==label)el('threatText').textContent=label;
        el('threatArrow').style.transform=`rotate(${threat.bearing*180/Math.PI}deg)`;
    }
    if(game.phase==='resupply'){
        el('loadout').textContent=`Loadout: ${game.damage} damage · ${game.projectileSpeed}m/s rounds · ${game.capacity} slots · light ${1+game.brightnessLevel*.5}×${game.blastRadius?' · explosive shells':''}${game.jammerOwned?' · radar jammer':''}`;
        const wait=Math.max(0,Math.ceil(4-game.resupplyElapsed));
        el<HTMLButtonElement>('nextBtn').disabled=game.paused||wait>0;
        el('resupplyStatus').textContent=wait>0?`Resupply: ${wait}s · Buy upgrades or save your points`:'Ready when you are. Purchases are optional.';
        const balance=el('shopBalance'),balanceText=`${game.points} points`;
        if(balance.textContent!==balanceText)balance.textContent=balanceText;
        const conditions:Record<Upgrade,string>={
            beam:`${Math.round(game.beam*180/Math.PI)}° beam`,
            brightness:`${(1+game.brightnessLevel*.5).toFixed(1)}× brightness`,
            turn:`${Math.round(game.turnSpeed*180/Math.PI)}°/s turn speed`,
            ammo:`${game.capacity} bullet slots`,
            damage:`${game.damage} damage per hit`,
            velocity:`${game.projectileSpeed}m/s rounds`,
            blast:game.blastRadius?`Equipped · 1 splash damage within ${game.blastRadius}m`:'Not equipped · Direct hits only',
            jammer:game.jammerOwned?'Equipped · 4s slow, 18s recharge':'Not equipped'
        };
        document.querySelectorAll<HTMLButtonElement>('[data-upgrade]').forEach(button=>{
            const kind=button.dataset.upgrade as Upgrade,cost=UPGRADE_COSTS[kind],maxed=!game.canUpgrade(kind);
            button.disabled=game.paused||maxed||game.points<cost;
            const {level,max}=upgradeLevel(game,kind);
            const meter=button.querySelector<HTMLElement>('[data-meter]')!,caption=button.querySelector('[data-level]')!;
            if(meter.dataset.value!==String(level)){
                meter.dataset.value=String(level);meter.classList.toggle('full',level===max);
                meter.setAttribute('aria-label',max===1?(level?'Equipped':'Not equipped'):`Upgrade level ${level} of ${max}`);
                meter.replaceChildren(...Array.from({length:max},(_,i)=>{
                    const segment=document.createElement('i');segment.className=i<level?'charged':'';segment.setAttribute('aria-hidden','true');return segment;
                }));
                caption.textContent=max===1?(level?'EQUIPPED':'NOT EQUIPPED'):level===max?'MAX LEVEL':level===0?'BASE LEVEL':`LEVEL ${level} / ${max}`;
            }
            const current=button.querySelector('[data-current]')!;
            if(current.textContent!==conditions[kind])current.textContent=conditions[kind];
            button.querySelector('[data-price]')!.textContent=maxed?'MAXED':`${cost} points${game.points<cost?' · Not enough points':''}`;
        });
    }
}
function consumeEvents(){
    const events=game.drainEvents();
    for(const event of events){
        arena?.event(event);
        if(event.kind==='shot')audio.effect('shot');
        if(event.kind==='hit')audio.effect('hit');
        if(event.kind==='kill')audio.effect('explosion');
        if(event.kind==='blast')audio.effect('explosion');
        if(event.kind==='spawn'&&event.targetKind&&event.targetKind in DRONE_ROLES){const role=DRONE_ROLES[event.targetKind as keyof typeof DRONE_ROLES];toast(`${role.label} incoming · ${event.targetKind==='repair'?'Heals allies':event.targetKind==='shield'?'Protects nearby allies':'Creates radar echoes'}`);}
        if(event.kind==='launch')toast('Carrier deployed a scout · Check radar');
        if(event.kind==='pulse'){audio.effect('clear');toast('Jammer active · drones slowed for 4 seconds');}
        if(event.kind==='breach'){audio.effect('breach');damageUntil=performance.now()+550;toast(`${game.health} castle health remaining`);}
        if(event.kind==='clear'&&!intro){
            clearInput();audio.effect('clear');el('waveTitle').textContent=`Wave ${game.wave} secured`;
            el('repairText').textContent=`Castle condition · ${game.health} / 3 health`;
            document.querySelectorAll<HTMLButtonElement>('[data-upgrade]').forEach(button=>button.disabled=!game.canUpgrade(button.dataset.upgrade as Upgrade));
            const result=game.lastResult;
            if(result){
                el('resultKills').textContent=String(result.kills);
                el('resultBreaches').textContent=String(result.breaches);
                el('resultAccuracy').textContent=`${result.shots?Math.round(result.hits/result.shots*100):0}%`;
                el('resultHits').textContent=`${result.hits} / ${result.shots} shots hit`;
                el('resultTime').textContent=formatTime(result.time);
                el('resultPoints').textContent=`+${result.points}`;
                el('defenceRating').textContent=result.flawless?'FLAWLESS DEFENCE':'WAVE SURVIVED';
                el('defenceDetail').textContent=result.flawless?'Every approach stopped. Perimeter intact.':'Regroup and rearm. Hold the next perimeter.';
                el('flawlessBonus').textContent=result.flawless?'+50 BONUS':'NO BONUS';
                el('flawlessBonus').setAttribute('aria-label',result.flawless?'Flawless defence bonus: 50 points':'No flawless bonus. Zero breaches earns 50 points.');
                el('resupply').classList.toggle('flawless',result.flawless);
            }
            const next=ENCOUNTERS[waveEncounter(game.wave+1)];
            el('nextWaveLabel').textContent=`NEXT MISSION · WAVE ${game.wave+1}`;
            el('nextEncounterTitle').textContent=next.title;
            el('nextEncounter').textContent=next.description;
            el('droneIntel').textContent=roleBriefing(game.wave+1);el('droneIntel').hidden=!el('droneIntel').textContent;
            resupply.showModal();
        }
        if(event.kind==='lost'&&!intro){
            clearInput();saveBest();el('result').textContent=`${game.rules.label} · Wave ${game.wave} · ${game.kills} kills · ${game.earnedPoints} points earned · ${formatTime(game.elapsed)} in combat`;
            defeat.showModal();
        }
    }
    const feedback=targetFeedback(events);
    if(feedback){hitUntil=performance.now()+feedback.duration;el('targetFeedback').textContent=feedback.text;}
}
el('startBtn').addEventListener('click',start);
el('practiceBtn').addEventListener('click',practice);
el('skipOpeningBtn').addEventListener('click',beginRun);
el('introSkipBtn').addEventListener('click',beginRun);
el('introContinueBtn').addEventListener('click',()=>{
    if(intro?.stage!=='complete')return;
    introSeen=true;try{localStorage.setItem('night-siege-3d-intro-v1','done');}catch{}
    beginRun();
});
function jam(){if(blocked())return;void audio.unlock();if(game.pulse()){consumeEvents();updateHud();}}
el('jamBtn').addEventListener('click',jam);
el('restartBtn').addEventListener('click',()=>{defeat.close();beginRun();});
el('nextBtn').addEventListener('click',()=>{if(game.nextWave()){resupply.close();clearInput();lastTime=performance.now();lastStep=game.elapsed;canvas.focus();void audio.unlock();toast(`Wave ${game.wave} · ${game.briefing.title}`);updateHud();}});
document.querySelectorAll<HTMLButtonElement>('[data-upgrade]').forEach(button=>button.addEventListener('click',()=>{
    if(game.upgrade(button.dataset.upgrade as Upgrade)){
        audio.effect('clear');
        toast(`Upgrade purchased · ${UPGRADE_COSTS[button.dataset.upgrade as Upgrade]} points`);updateHud();
    }
}));
resupply.addEventListener('cancel',event=>event.preventDefault());defeat.addEventListener('cancel',event=>event.preventDefault());
function togglePause(){
    if(!game.setPaused(!game.paused))return;
    clearInput();lastTime=performance.now();
    if(game.paused){pauseDialog.showModal();audio.suspend();}
    else {pauseDialog.close();if(!resupply.open)canvas.focus();void audio.unlock();}
    updateHud();
}
el('pauseBtn').addEventListener('click',togglePause);el('shopPauseBtn').addEventListener('click',togglePause);el('resumeBtn').addEventListener('click',togglePause);
pauseDialog.addEventListener('cancel',event=>{event.preventDefault();togglePause();});
function loadDifficulty(){
    const difficulty=difficultySelect.value as Difficulty;
    best=null;try{best=loadDifficultyPreferences(localStorage,difficulty);}catch{}
    const descriptions={easy:'Fewer drones, slower approaches, longer spawn intervals.',normal:'Standard waves and enemy speed.',hard:'More drones, faster approaches, shorter spawn intervals.',suicide:'Overwhelming waves, much faster drones and rapid spawning.'};
    el('difficultyHelp').textContent=descriptions[difficulty];
    game=new Siege(Math.random,difficulty);showBest();updateHud();
}
try{const saved=localStorage.getItem('night-siege-3d-difficulty');if(saved&&saved in DIFFICULTIES)difficultySelect.value=saved;}catch{}
difficultySelect.addEventListener('change',loadDifficulty);loadDifficulty();
el('motionBtn').addEventListener('click',()=>{
    if(motionAccess.enabled||motionAccess.pending)motionAccess.stop();
    else void motionAccess.enable();
});
el('recenterBtn').addEventListener('click',()=>{
    if(blocked())return;
    clearInput();game.aim(0,-game.pitch);
    toast('Recentered. Hold the phone toward your forward direction.');
    canvas.focus();
});
function openSettings(){clearInput();settings.showModal();soundStatus();}
el('settingsBtn').addEventListener('click',openSettings);el('startSettingsBtn').addEventListener('click',openSettings);
el('closeSettingsBtn').addEventListener('click',()=>{settings.close();canvas.focus();});
settings.addEventListener('close',()=>{clearInput();lastTime=performance.now();canvas.focus();});
el('soundBtn').addEventListener('click',()=>{audio.toggle();soundStatus();});
el('testSoundBtn').addEventListener('click',async()=>{
    if(audio.muted)audio.toggle();
    const ready=await audio.unlock();soundStatus();
    if(ready){audio.effect('clear');el('soundStatus').textContent='Test chime played. Check media volume if you cannot hear it.';}
    else el('soundStatus').textContent='Audio could not start. Try tapping Test sound again.';
});
el<HTMLInputElement>('sensitivity').addEventListener('input',event=>{
    sensitivity=Number((event.target as HTMLInputElement).value);try{localStorage.setItem('night-siege-3d-sensitivity',String(sensitivity));}catch{}
});
el<HTMLInputElement>('aimAssist').addEventListener('change',event=>{
    aimAssist=(event.target as HTMLInputElement).checked;
    try{localStorage.setItem('night-siege-3d-assist',String(aimAssist));}catch{}
});
el<HTMLSelectElement>('quality').addEventListener('change',event=>arena?.setQuality((event.target as HTMLSelectElement).value));
canvas.tabIndex=0;
canvas.addEventListener('pointerdown',event=>{
    if(blocked())return;
    if(drag){drag.distance=Infinity;doubleTap.reset();return;}
    void audio.unlock();canvas.setPointerCapture(event.pointerId);
    drag={id:event.pointerId,x:event.clientX,y:event.clientY,distance:0,started:event.timeStamp};
});
canvas.addEventListener('pointermove',event=>{
    if(blocked()||!drag||drag.id!==event.pointerId)return;
    const dx=event.clientX-drag.x,dy=event.clientY-drag.y;
    drag.distance+=Math.abs(dx)+Math.abs(dy);drag.x=event.clientX;drag.y=event.clientY;
    const factor=(event.pointerType==='touch'?.0045:.003)*sensitivity*(game.turnSpeed/1.4);
    if(event.pointerType==='touch')touchAim.add(dx*factor,dy*factor);
    else game.aim(dx*factor,dy*factor);
});
canvas.addEventListener('pointerup',event=>{
    if(drag?.id!==event.pointerId)return;
    const movement=drag.distance+Math.abs(event.clientX-drag.x)+Math.abs(event.clientY-drag.y);
    const duration=event.timeStamp-drag.started;drag=null;
    if(blocked()){doubleTap.reset();return;}
    if(event.pointerType==='mouse'){doubleTap.reset();if(movement<5)shoot();return;}
    if(event.pointerType==='touch'&&movement<12&&duration<=250){
        if(doubleTap.tap(event.clientX,event.clientY,event.timeStamp))shoot();
    }else doubleTap.reset();
});
const cancelAim=(event:PointerEvent)=>{if(drag?.id===event.pointerId){drag=null;doubleTap.reset();}};
canvas.addEventListener('pointercancel',cancelAim);canvas.addEventListener('lostpointercapture',cancelAim);
function bindHold(id:string,key:'left'|'right'|'fire'){
    const button=el(id);
    button.addEventListener('pointerdown',event=>{event.preventDefault();if(blocked())return;button.setPointerCapture(event.pointerId);held[key]=true;if(key==='fire')shoot();else void audio.unlock();});
    const release=()=>held[key]=false;
    button.addEventListener('pointerup',release);button.addEventListener('pointercancel',release);button.addEventListener('lostpointercapture',release);
    if(key==='fire')button.addEventListener('click',()=>{if(!held.fire)shoot();});
}
bindHold('fireBtn','fire');
const wheel=el('turretWheel');
function wheelMove(event:PointerEvent){
    const delta=turretRoller.move(event.clientX);
    touchAim.add(delta*sensitivity*(game.turnSpeed/1.4),0);
}
wheel.addEventListener('pointerdown',event=>{
    event.preventDefault();if(blocked()||wheelPointer!==null)return;
    doubleTap.reset();wheelPointer=event.pointerId;turretRoller.reset();wheel.setPointerCapture(event.pointerId);wheelMove(event);void audio.unlock();
});
wheel.addEventListener('pointermove',event=>{if(!blocked()&&wheelPointer===event.pointerId){event.preventDefault();wheelMove(event);}});
const releaseWheel=(event:PointerEvent)=>{if(wheelPointer===event.pointerId){turretRoller.reset();wheelPointer=null;}};
wheel.addEventListener('pointerup',releaseWheel);wheel.addEventListener('pointercancel',releaseWheel);wheel.addEventListener('lostpointercapture',releaseWheel);
wheel.addEventListener('keydown',event=>{
    if(!['ArrowLeft','ArrowRight'].includes(event.code))return;
    event.preventDefault();event.stopPropagation();if(blocked())return;
    game.aim((event.code==='ArrowRight'?1:-1)*game.turnSpeed*.08,0);updateHud();
});
const keyMap:Record<string,'left'|'right'|'up'|'down'>={ArrowLeft:'left',ArrowRight:'right',ArrowUp:'up',ArrowDown:'down'};
window.addEventListener('keydown',event=>{
    if(event.code==='Escape'&&!event.repeat&&!settings.open&&!defeat.open){event.preventDefault();togglePause();return;}
    if(settings.open||resupply.open||defeat.open||game.paused)return;
    if(event.target instanceof HTMLInputElement||event.target instanceof HTMLSelectElement)return;
    if(event.target instanceof HTMLButtonElement && event.target!==el('fireBtn'))return;
    if(event.code==='Enter'&&game.phase==='ready'){event.preventDefault();start();return;}
    if(blocked())return;
    if(event.code==='KeyP'&&!event.repeat){event.preventDefault();jam();}
    if(keyMap[event.code]){held[keyMap[event.code]]=true;event.preventDefault();}
    if(event.code==='Space'){event.preventDefault();held.fire=true;if(!event.repeat)shoot();}
});
window.addEventListener('keyup',event=>{if(keyMap[event.code])held[keyMap[event.code]]=false;if(event.code==='Space'){held.fire=false;if(event.target===el('fireBtn'))event.preventDefault();}});
window.addEventListener('blur',()=>{motionFocused=false;clearInput();});
window.addEventListener('focus',()=>{motionFocused=true;clearInput();});
window.addEventListener('pagehide',()=>motionAccess.stop());
window.screen.orientation?.addEventListener('change',clearInput);
window.addEventListener('orientationchange',clearInput);
document.addEventListener('visibilitychange',()=>{clearInput();lastTime=performance.now();if(document.hidden)audio.suspend();else if(!game.paused)void audio.unlock();});
window.addEventListener('resize',()=>{clearInput();arena?.engine.resize();radar.resize();});
soundStatus();showBest();updateHud();
try{
    arena=new Arena(canvas);
    for(const id of ['startBtn','skipOpeningBtn','practiceBtn'])el<HTMLButtonElement>(id).disabled=false;
    el('startBtn').textContent=introSeen?'Take your position':'Learn to defend · Play intro';
    const render=()=>{
        const now=performance.now(),elapsed=Math.max(0,(now-lastTime)/1000),dt=Math.min(.05,elapsed);lastTime=now;
        if(!document.hidden&&!settings.open&&!game.paused){
            if(game.phase==='combat'){
                const smooth=touchAim.take(dt);game.aim(smooth.x,smooth.y);
                if(motionAccess.enabled&&motionFocused){const motion=motionAim.take(dt);game.aim(motion.x,motion.y);}
                game.aim(((held.right?1:0)-(held.left?1:0))*game.turnSpeed*dt,((held.down?1:0)-(held.up?1:0))*game.turnSpeed*.45*dt);
                if(aimAssist&&(drag||held.fire))game.assistAim(dt);
                game.tick(dt);if(intro){intro.update();updateIntro();}if(held.fire&&game.cooldown===0)shoot();consumeEvents();
                if(game.elapsed-lastStep>.26){
                    for(const source of droneSoundSources(game.enemies,game.yaw))audio.drone(source.pan,source.strength,source.pitch);
                    lastStep=game.elapsed;
                }
                const threat=game.threat;if(!intro&&threat&&game.elapsed-lastWarning>1.4){audio.effect('warning',Math.sin(threat.bearing));lastWarning=game.elapsed;}
            } else game.tick(elapsed);
        }
        arena!.update(game,document.hidden||settings.open||game.paused?0:dt);arena!.render();radar.draw(game);updateHud();
        el('hitFlash').style.opacity=now<hitUntil?'1':'0';el('damageFlash').style.opacity=now<damageUntil?'1':'0';
        if(now>hitUntil)el('targetFeedback').textContent='';
        if(now>toastUntil)el('toast').textContent='';
    };
    arena.engine.runRenderLoop(render);
}catch(error){
    console.error(error);el('startBtn').textContent='3D is unavailable';
    el('screen').querySelector('.instructions')!.textContent='This browser could not start the 3D battlefield. Try Safari or Chrome with WebGL enabled, or play the original game.';
}
