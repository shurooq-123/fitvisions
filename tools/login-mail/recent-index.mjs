import {Firestore,Timestamp} from '@google-cloud/firestore';
import {OAuth2Client} from 'google-auth-library';
import {firebaseAccessToken} from './recovery.mjs';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';

// Reuse the local Firebase CLI session. No credentials are sent to the app.
export function openIndexDatabase() {
 const authClient=new OAuth2Client();
 authClient.refreshHandler=async()=>({access_token:await firebaseAccessToken(),expiry_date:Date.now()+600000});
 return new Firestore({projectId:'fitvisions-33e6d',authClient});
}

// Use the document's own timestamp for legacy rows, never the backfill time.
export function eventTime(doc,live=false) {
 if(live) return doc.updateTime;
 const times=['updatedAt','registeredAt','createdAt'].map(k=>doc.get(k))
   .filter(t=>t instanceof Timestamp);
 return times.sort((a,b)=>b.toMillis()-a.toMillis())[0] ?? doc.createTime;
}
export function indexKey(doc,time) {
 const suffix=createHash('sha256').update(doc.ref.path).digest('hex');
 const millis=Math.floor(time.toMillis());
 const nanos=String(999999-time.nanoseconds%1000000).padStart(6,'0');
 return String(9999999999999-millis).padStart(13,'0')+'_'+nanos+'_'+suffix;
}
export function missingLinks(docs,entries,live=false) {
 const latest=new Map();
 for(const row of entries){
   const stamp=row.get('createdAt'), ref=row.get('record');
   if(stamp instanceof Timestamp && ref?.path)
     latest.set(ref.path,Math.max(latest.get(ref.path)??0,stamp.toMillis()));
 }
 return docs.flatMap(doc=>{
   const time=eventTime(doc,live);
   if((latest.get(doc.ref.path)??0)>=time.toMillis())return [];
   return [{id:indexKey(doc,time),data:{record:doc.ref,sourceId:doc.id,createdAt:time}}];
 });
}

// Only add pointers. No source document, photo, token or payment data is copied.
async function syncGroup(db,source,docs,live,apply) {
 if(!docs.length)return 0;
 const entries=db.collection('recent').doc(source.id).collection('entries');
 const existing=live && docs.length<=30
     ?await entries.where('sourceId','in',docs.map(doc=>doc.id)).get()
     :await entries.select('createdAt','record').get();
 const links=missingLinks(docs,existing.docs,live);
 if(apply && links.length){
   const writer=db.bulkWriter();
   const tasks=links.map(link=>writer.create(entries.doc(link.id),link.data)
      .catch(e=>{if(e.code!==6)throw e;}));
   await Promise.all([...tasks,writer.close()]);
 }
 return links.length;
}

export async function scan(db,apply=false) {
 let count=0;
 for(const source of await db.listCollections()){
   if(source.id==='recent')continue;
   const snap=await source.select('createdAt','updatedAt','registeredAt').get();
   const gaps=await syncGroup(db,source,snap.docs,false,apply);
   count+=gaps;
   console.log(source.id,snap.size,apply?'added':'missing',gaps);
 }
 return count;
}

// One listener per top-level collection. Reconcile on startup and reconnect.
let running=false;
export function startRecentIndex() {
 if(running)return;
 running=true;
 const db=openIndexDatabase(), active=new Set();
 async function discover(){
  try{
   for(const source of await db.listCollections()){
    if(source.id==='recent'||active.has(source.id))continue;
    active.add(source.id);
    let initial=true, queue=Promise.resolve();
    const retry=()=>{active.delete(source.id);console.warn('Index listener retry',source.id);};
    const off=source.onSnapshot(snapshot=>{
      const live=!initial;
      initial=false;
      const docs=snapshot.docChanges().filter(change=>change.type!=='removed').map(change=>change.doc);
      queue=queue.then(async()=>{
        const added=await syncGroup(db,source,docs,live,true);
        if(!live||added)console.log('Recent index',source.id,live?'updated':'ready',added);
      }).catch(()=>{off();retry();});
    },retry);
   }
  }catch{console.warn('Index connection unavailable. Retrying.');}
 }
 void discover();
 setInterval(discover,60000);
}

if(process.argv[1]===fileURLToPath(import.meta.url)){
 if(process.argv.includes('--watch')){
  startRecentIndex();
  // Stop the temporary companion when the original mail server exits.
  const parent=Number(process.env.FITVISIONS_MAIL_PID);
  if(Number.isSafeInteger(parent)&&parent>0)setInterval(()=>{
   try{process.kill(parent,0);}catch{process.exit(0);}
  },15000);
 }
 else{
  const db=openIndexDatabase();
  try{await scan(db,process.argv.includes('--apply'));}
  finally{await db.terminate();}
 }
}
