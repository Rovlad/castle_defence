export type Orientation = {alpha:number|null;beta:number|null;gamma:number|null};
const radians=Math.PI/180;
const wrap=(angle:number)=>Math.atan2(Math.sin(angle),Math.cos(angle));

/** Direction through the back of the phone: Rz(alpha) Rx(beta) Ry(gamma) * -Z.
 * Screen rotation is around this same normal, so portrait and either landscape
 * orientation need no screen-angle correction. Euler alpha alone is not heading.
 */
export function phoneAim(sample:Orientation):{yaw:number;pitch:number}|null {
    const {alpha,beta,gamma}=sample;
    if(alpha===null||beta===null||gamma===null||![alpha,beta,gamma].every(Number.isFinite))return null;
    const a=alpha*radians,b=beta*radians,c=gamma*radians;
    const x=-Math.cos(a)*Math.sin(c)-Math.sin(a)*Math.sin(b)*Math.cos(c);
    const y=-Math.sin(a)*Math.sin(c)+Math.cos(a)*Math.sin(b)*Math.cos(c);
    const z=-Math.cos(b)*Math.cos(c);
    // Heading is undefined when pointing almost straight up/down. Rebase on return.
    if(Math.hypot(x,y)<.1)return null;
    return {yaw:Math.atan2(x,y),pitch:-Math.asin(Math.max(-1,Math.min(1,z)))};
}

export class MotionAim {
    private previous:{yaw:number;pitch:number}|null=null;
    private time=0;
    private x=0;
    private y=0;
    reset(){this.previous=null;this.x=this.y=0;this.time=0;}
    sample(orientation:Orientation,time:number){
        const next=phoneAim(orientation);
        if(!next){this.reset();return false;}
        if(this.previous&&time-this.time<500){
            this.x+=wrap(next.yaw-this.previous.yaw);
            this.y+=next.pitch-this.previous.pitch;
        }else this.x=this.y=0;
        this.previous=next;this.time=time;return true;
    }
    take(dt:number){
        const fraction=1-Math.exp(-Math.max(0,dt)/.06);
        const delta={x:this.x*fraction,y:this.y*fraction};
        this.x-=delta.x;this.y-=delta.y;return delta;
    }
}

export interface MotionSource {
    secure:boolean;
    supported:boolean;
    requestPermission?:()=>Promise<string>;
    listen:(listener:(sample:Orientation)=>void)=>()=>void;
}

/** Owns permissions and listener lifetime; never restores access without a tap. */
export class MotionAccess {
    enabled=false;
    pending=false;
    private generation=0;
    private unlisten:(()=>void)|null=null;
    private timer:ReturnType<typeof setTimeout>|null=null;
    private source:MotionSource;
    private receive:(sample:Orientation)=>void;
    private status:(message:string)=>void;
    constructor(source:MotionSource,receive:(sample:Orientation)=>void,status:(message:string)=>void){
        this.source=source;this.receive=receive;this.status=status;
    }
    stop(message='Motion aiming off. Touch controls remain available.'){
        this.generation++;this.enabled=this.pending=false;
        this.unlisten?.();this.unlisten=null;
        if(this.timer!==null)clearTimeout(this.timer);
        this.timer=null;this.status(message);
    }
    async enable(){
        this.stop();
        if(!this.source.secure){this.status('Motion aiming needs HTTPS. Touch controls remain available.');return;}
        if(!this.source.supported){this.status('Motion aiming is unavailable on this device. Use touch controls.');return;}
        const generation=this.generation;
        this.pending=true;this.status('Waiting for motion access…');
        try{
            // Called immediately from the button gesture (required by iPhone Safari).
            if(this.source.requestPermission&&await this.source.requestPermission()!=='granted'){
                if(generation===this.generation)this.stop('Motion access denied. Allow motion access in your browser and try again, or use touch controls.');
                return;
            }
            if(generation!==this.generation)return;
            this.pending=false;this.enabled=true;
            this.status('Hold the phone upright in front of you. Waiting for motion…');
            this.timer=setTimeout(()=>this.stop('No usable motion readings. Hold the phone upright and try again, or use touch controls.'),8000);
            this.unlisten=this.source.listen(sample=>{
                if(!this.enabled)return;
                if(phoneAim(sample)&&this.timer!==null){
                    clearTimeout(this.timer);this.timer=null;
                    this.status('Motion aiming on. Turn to aim, tilt up/down, and tap FIRE. Recenter resets your hold position.');
                }
                this.receive(sample);
            });
        }catch{
            if(generation===this.generation)this.stop('Motion access could not start. Try again or use touch controls.');
        }
    }
}
