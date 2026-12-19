const assert = require('node:assert/strict');
const {before, after, test} = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {initializeTestEnvironment, assertSucceeds, assertFails} = require('@firebase/rules-unit-testing');
const {Bytes,doc, setDoc, getDoc, getDocs, collection, query, where, orderBy, updateDoc, serverTimestamp, writeBatch, deleteDoc} = require('firebase/firestore');
const {ref, uploadBytes, getBytes} = require('firebase/storage');
let env, alice, bob, admin, guest;
const profile = (uid, role='user') => ({uid, email:`${uid}@example.com`, firstName:'Test', lastName:'User', phone:'91234567', role, createdAt:serverTimestamp()});
const identity = uid => ({uid, email:`${uid}@example.com`});
test('device registration accepts supported languages and remains owner-only', async () => {
 const record={token:'device-test',language:'ar',updatedAt:serverTimestamp()};
 const target=ctx=>doc(ctx.firestore(),'users/alice/devices/device-test');
 await assertSucceeds(setDoc(target(alice),record));
 await assertSucceeds(setDoc(target(alice),{...record,language:'en'}));
 await assertFails(setDoc(target(alice),{...record,language:'invalid'}));
 await assertFails(setDoc(target(bob),record));
 await assertFails(setDoc(target(guest),record));
 await assertFails(setDoc(target(alice),{...record,role:'admin'}));
});
before(async () => {
  env = await initializeTestEnvironment({projectId:'demo-fitvisions',
    firestore:{host:'127.0.0.1',port:8085,rules:fs.readFileSync(path.join(__dirname,'../../firestore.rules'),'utf8')},
    storage:{host:'127.0.0.1',port:9195,rules:fs.readFileSync(path.join(__dirname,'../../storage.rules'),'utf8')},
  });
  alice = env.authenticatedContext('alice',{email:'alice@example.com'});
  bob = env.authenticatedContext('bob',{email:'bob@example.com'});
  admin = env.authenticatedContext('admin',{email:'admin@example.com'});
  guest = env.unauthenticatedContext();
  await env.withSecurityRulesDisabled(async ctx => {
    for (const uid of ['alice','bob','admin']) await setDoc(doc(ctx.firestore(),'users',uid),profile(uid,uid==='admin'?'admin':'user'));
    await setDoc(doc(ctx.firestore(),'plans','basic'),{name:'Basic',price:3,duration:'1 Month',durationMonths:1,features:'Preview'});
  });
});
after(async () => { if(env) await env.cleanup(); });

test('owner profile access, no guest access or cross-user listing', async () => {
  await assertSucceeds(getDoc(doc(alice.firestore(),'users','alice')));
  await assertFails(getDoc(doc(guest.firestore(),'users','alice')));
  await assertFails(getDoc(doc(bob.firestore(),'users','alice')));
  await assertFails(getDocs(collection(alice.firestore(),'users')));
  await assertSucceeds(getDocs(collection(admin.firestore(),'users')));
});
test('email choice requires the matching secret and can only be recorded once', async () => {
  await env.withSecurityRulesDisabled(async ctx => {
    const db=ctx.firestore();
    for (const id of ['approve','decline','expired']) {
      await setDoc(doc(db,'registrationDecisions',id),{
        decision:'pending', yesProof:'yes-secret', noProof:'no-secret',
        expiresAt:new Date(Date.now()+(id==='expired'?-60000:60000)),
      });
    }
  });
  const db=guest.firestore();
  const approve=doc(db,'registrationDecisions','approve');
  await assertFails(getDoc(approve));
  await assertFails(updateDoc(approve,{decision:'approved',submittedProof:'no-secret'}));
  await assertFails(updateDoc(approve,{decision:'approved',submittedProof:'yes-secret',extra:true}));
  await assertSucceeds(updateDoc(approve,{decision:'approved',submittedProof:'yes-secret'}));
  await assertFails(updateDoc(approve,{decision:'declined',submittedProof:'no-secret'}));
  await assertSucceeds(updateDoc(doc(db,'registrationDecisions','decline'),{
    decision:'declined',submittedProof:'no-secret',
  }));
  await assertFails(updateDoc(doc(db,'registrationDecisions','expired'),{
    decision:'approved',submittedProof:'yes-secret',
  }));
});
test('only a verified email can create its own non-admin profile', async () => {
  const ctx=env.authenticatedContext('new',{email:'new@example.com'});
  const verified=env.authenticatedContext('new',{email:'new@example.com',email_verified:true});
  const db=verified.firestore();
  const user=doc(db,'users','new');
  await assertFails(setDoc(doc(ctx.firestore(),'users','new'),{...profile('new'),requiresEmailVerification:true}));
  await assertFails(setDoc(user,profile('new')));
  await assertFails(setDoc(user,{...profile('new','admin'),requiresEmailVerification:true}));
  const registration=writeBatch(db);
  registration.set(user,{...profile('new'),requiresEmailVerification:true});
  registration.set(doc(db,'recent/users/entries/new'),{uid:'new',sourceId:'new',record:user,createdAt:serverTimestamp()});
  await assertSucceeds(registration.commit());
  await assertSucceeds(getDoc(user));
  await assertFails(updateDoc(user,{role:'admin'}));
  await assertFails(updateDoc(user,{requiresEmailVerification:false}));
  await assertFails(getDoc(doc(ctx.firestore(),'plans','basic')));
  await assertSucceeds(getDoc(doc(db,'plans','basic')));
});
test('measurement and history batch saves atomically with owner isolation',async()=>{
  const db=alice.firestore(),batch=writeBatch(db);
  batch.set(doc(db,'measurements','alice'),{...identity('alice'),measurementType:'bodyOnly',height:'170',weight:'65',chest:'90',waist:'75',hip:'95',imageStorage:'local_only',updatedAt:serverTimestamp()});
  batch.set(doc(db,'history','measurement'),{...identity('alice'),title:'Measurements saved',editData:{measurements:{height:'170',chest:'90',waist:'75',hip:'95'}},createdAt:serverTimestamp()});
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDoc(doc(db,'measurements','alice')));
  await assertFails(getDoc(doc(bob.firestore(),'measurements','alice')));
  await assertSucceeds(getDocs(query(collection(db,'history'),where('uid','==','alice'))));
  await assertFails(getDocs(collection(db,'history')));
  await assertSucceeds(getDocs(query(collection(admin.firestore(),'history'),where('uid','==','alice'))));
  await assertFails(getDocs(query(collection(bob.firestore(),'history'),where('uid','==','alice'))));
});
test('uploads metadata is private and cannot impersonate another user',async()=>{
  const data={...identity('alice'),clothImagePath:'gs://test/users/alice/cloth/x.jpg',imageStorage:'firebase_storage',updatedAt:serverTimestamp()};
  await assertSucceeds(setDoc(doc(alice.firestore(),'user_uploads','alice'),data));
  await assertFails(setDoc(doc(bob.firestore(),'user_uploads','alice'),data));
  await assertFails(getDoc(doc(bob.firestore(),'user_uploads','alice')));
});
test('feedback rating and owner are checked, admin can read',async()=>{
  const data={...identity('alice'),message:'Helpful',rating:5,createdAt:serverTimestamp()};
  await assertSucceeds(setDoc(doc(alice.firestore(),'feedback','one'),data));
  await assertFails(setDoc(doc(alice.firestore(),'feedback','bad'),{...data,rating:9}));
  await assertSucceeds(getDocs(collection(admin.firestore(),'feedback')));
  await assertFails(getDoc(doc(bob.firestore(),'feedback','one')));
});
test('plans are readable by members and writable only by admins',async()=>{
  await assertSucceeds(getDocs(collection(alice.firestore(),'plans')));
  await assertFails(updateDoc(doc(alice.firestore(),'plans','basic'),{price:0}));
  await assertSucceeds(updateDoc(doc(admin.firestore(),'plans','basic'),{features:'Updated',updatedAt:serverTimestamp()}));
});
test('subscription uses catalog price and cannot self-activate',async()=>{
  const data={...identity('alice'),planId:'basic',plan:'Basic',price:3,durationMonths:1,features:'Updated',status:'selected',createdAt:serverTimestamp()};
  await assertFails(setDoc(doc(alice.firestore(),'subscriptions','tampered'),{...data,price:0}));
  await assertSucceeds(setDoc(doc(alice.firestore(),'subscriptions','sub'),data));
  await assertFails(updateDoc(doc(alice.firestore(),'subscriptions','sub'),{status:'active'}));
});
test('payment requests cannot claim paid, change amount, or store card details',async()=>{
  const db=alice.firestore();
  await assertSucceeds(getDoc(doc(db,'payments','sub')));
  const data={...identity('alice'),subscriptionId:'sub',planId:'basic',plan:'Basic',amount:3,durationMonths:1,features:'Updated',status:'pending',createdAt:serverTimestamp()};
  await assertFails(setDoc(doc(db,'payments','forged'),{...data,status:'paid'}));
  await assertFails(setDoc(doc(db,'payments','cheap'),{...data,amount:0}));
  await assertFails(setDoc(doc(db,'payments','card'),{...data,cvv:'123'}));
  await assertSucceeds(setDoc(doc(db,'payments','sub'),data));
  await assertFails(updateDoc(doc(db,'payments','sub'),{status:'paid'}));
  await assertFails(getDoc(doc(bob.firestore(),'payments','sub')));
  await assertSucceeds(getDocs(collection(admin.firestore(),'payments')));
});
test('cloud image access is private and rejects non-image files',async()=>{
  const imagePath='users/alice/cloth/test.jpg';
  await assertSucceeds(uploadBytes(ref(alice.storage(),imagePath),new Uint8Array([1,2,3]),{contentType:'image/jpeg'}));
  await assertSucceeds(getBytes(ref(alice.storage(),imagePath)));
  await assertFails(getBytes(ref(bob.storage(),imagePath)));
  await assertFails(uploadBytes(ref(alice.storage(),'users/alice/cloth/test.txt'),new Uint8Array([1]),{contentType:'text/plain'}));
  await assertFails(uploadBytes(ref(bob.storage(),'users/alice/cloth/forged.jpg'),new Uint8Array([1]),{contentType:'image/jpeg'}));
});
test('generation previews remain private to owner and admin', async()=>{
 const payload={...identity('alice'),title:'Generated Avatar',kind:'avatar',previewBase64:'aGVsbG8=',createdAt:serverTimestamp()};
 await assertSucceeds(setDoc(doc(alice.firestore(),'history','preview'),payload));
 await assertSucceeds(getDoc(doc(admin.firestore(),'history','preview')));
 await assertFails(getDoc(doc(bob.firestore(),'history','preview')));
 await assertFails(getDoc(doc(guest.firestore(),'history','preview')));
 await assertFails(setDoc(doc(bob.firestore(),'history','spoof'),payload));
 await assertFails(setDoc(doc(alice.firestore(),'history','oversize'),{...payload,previewBase64:'a'.repeat(700001)}));
 await assertFails(setDoc(doc(alice.firestore(),'history','bad-kind'),{...payload,kind:'admin'}));
});

test('editing catalogue does not change purchased subscription snapshot', async()=>{
 await assertSucceeds(updateDoc(doc(admin.firestore(),'plans','basic'),{price:5,durationMonths:2,duration:'2 Months'}));
 const sub=(await getDoc(doc(alice.firestore(),'subscriptions','sub'))).data();
 if(sub.price!==3 || sub.durationMonths!==1) throw Error('Snapshot changed');
 await assertFails(updateDoc(doc(admin.firestore(),'subscriptions','sub'),{price:5}));
 await assertFails(updateDoc(doc(admin.firestore(),'plans','basic'),{price:'abc'}));
 await assertFails(updateDoc(doc(admin.firestore(),'plans','basic'),{price:-1}));
});
test('clients cannot delete users or forge notifications, owner can mark read',async()=>{
 await assertFails(deleteDoc(doc(admin.firestore(),'users','bob')));
 await assertFails(setDoc(doc(alice.firestore(),'notifications','fake'),{uid:'alice',read:false}));
 await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'notifications','notice'),{uid:'alice',title:'Payment',body:'Test',read:false,createdAt:serverTimestamp()}));
 await assertSucceeds(updateDoc(doc(alice.firestore(),'notifications','notice'),{read:true}));
 await assertFails(updateDoc(doc(alice.firestore(),'notifications','notice'),{body:'Forged'}));
 await assertFails(getDoc(doc(bob.firestore(),'notifications','notice')));
});

test('idempotent generation save can inspect a missing own ID but not another users record',async()=>{
 await assertSucceeds(getDoc(doc(alice.firestore(),'history','alice_new')));
 await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'history','alice_bob'),{...identity('bob'),title:'Private',createdAt:serverTimestamp()}));
 await assertFails(getDoc(doc(alice.firestore(),'history','alice_bob')));
});

test('history editing context is owner-scoped and does not allow foreign fields',async()=>{
 const record={...identity('alice'),title:'Generated avatar',kind:'avatar',previewBase64:'image',createdAt:serverTimestamp(),editData:{measurements:{Height:'170',Waist:'80'},gender:'female',prompt:'Preserve clothing',outfitDetails:''}};
 await assertSucceeds(setDoc(doc(alice.firestore(),'history','alice_editable'),record));
 await assertFails(getDoc(doc(bob.firestore(),'history','alice_editable')));
 await assertFails(setDoc(doc(alice.firestore(),'history','alice_invalid'),{...record,editData:{role:'admin'}}));
});

test('reviewer sees new edits with measurements and exact feedback, never another member',async()=>{
 const db=alice.firestore(), staff=admin.firestore();
 const batch=writeBatch(db);
 const edit={...identity('alice'),kind:'avatar',title:'Edited avatar',createdAt:serverTimestamp(),editData:{measurements:{Waist:'92'},outfitDetails:{action:'edit',sourceHistoryId:'alice_previous',previousMeasurements:{Waist:'80'}}}};
 batch.set(doc(db,'history','alice_revision'),edit);
 batch.set(doc(db,'measurements','alice'),{...identity('alice'),waist:'92',updatedAt:serverTimestamp(),imageStorage:'local_only'},{merge:true});
 await assertSucceeds(batch.commit());
 await assertSucceeds(setDoc(doc(db,'history','alice_login'),{...identity('alice'),title:'Signed in',createdAt:serverTimestamp()}));
 const results=await assertSucceeds(getDocs(query(collection(staff,'history'),orderBy('createdAt','desc'))));
 const revision=results.docs.find(d=>d.id==='alice_revision').data();
 assert.deepEqual(revision.editData,edit.editData);
 assert.ok(revision.createdAt.toMillis()>0);
 const saved=(await getDoc(doc(db,'measurements','alice'))).data();
 assert.equal(saved.waist,'92');
 assert.equal(saved.updatedAt.toMillis(),revision.createdAt.toMillis());
 await assertFails(getDoc(doc(bob.firestore(),'history','alice_revision')));
 const ids=results.docs.map(d=>d.id);
 if(ids.indexOf('alice_login')<0 || ids.indexOf('alice_revision')<ids.indexOf('alice_login'))throw Error('history order');
 await assertSucceeds(setDoc(doc(db,'feedback','specific_review'),{...identity('alice'),message:'Test review',rating:4,createdAt:serverTimestamp()}));
 await assertSucceeds(getDocs(query(collection(staff,'feedback'),orderBy('createdAt','desc'))));
 await assertSucceeds(getDoc(doc(staff,'feedback','specific_review')));
 await assertFails(getDoc(doc(bob.firestore(),'feedback','specific_review')));
});

test('archive atomic owner-only original and linked timelines',async()=>{
 const db=alice.firestore(), b=writeBatch(db);
 const original = fs.readFileSync(path.join(__dirname,'../../images/bridal_satin.png'));
 const base={...identity('alice'),createdAt:serverTimestamp()};
 b.set(doc(db,'history/archive'),{...base,title:'Avatar',archiveId:'archive',imageRef:'firestore://archive',partCount:3});
 for(const group of ['generated_avatars','edit_history','measurement_history','clothing_designs'])
   b.set(doc(db,group,'archive'),{...base,historyId:'archive'});
 b.set(doc(db,'image_storage/archive'),{...base,kind:'avatar',byteLength:original.length,partCount:3});
 const partPath='image_storage/archive/parts/';

 const parts = ['00','01','02'];
 for(const [i,part] of parts.entries())
   b.set(doc(db,partPath+part),{bytes:Bytes.fromUint8Array(original.subarray(i*700000,(i+1)*700000))});
 await assertSucceeds(b.commit());
 const restored = await Promise.all(parts.map(async part =>
   (await getDoc(doc(db,partPath+part))).data().bytes.toUint8Array()));
 assert.deepEqual(Buffer.concat(restored),original);
 for(const other of [bob,guest,admin])await assertFails(getDoc(doc(other.firestore(),partPath+'00')));
 await assertFails(getDoc(doc(bob.firestore(),'edit_history/archive')));
 await assertFails(setDoc(doc(db,partPath+'03'),{bytes:Bytes.fromUint8Array(Uint8Array.from([1]))}));
 await assertFails(setDoc(doc(bob.firestore(),'measurement_history/fake'),{...identity('bob'),createdAt:serverTimestamp(),historyId:'archive'}));
 const del=writeBatch(db);
 for(const key of [...parts.map(part=>partPath+part),'image_storage/archive'])del.delete(doc(db,key));
 await assertSucceeds(del.commit());
});

test('demo payment dates, masked card, subscription link and chronological reference',async()=>{
 const db=alice.firestore(), sub=doc(db,'subscriptions/calendar'), pay=doc(db,'payments/calendar');
 await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'plans/calendar'),{name:'Basic',price:3,duration:'1 Month',durationMonths:1,features:'Updated'}));
 const base={...identity('alice'),planId:'calendar',plan:'Basic',durationMonths:1,features:'Updated',currency:'OMR',createdAt:serverTimestamp()};
 await assertSucceeds(setDoc(sub,{...base,price:3,status:'selected'}));
 const startsAt=new Date(Date.now()-30000),expiresAt=new Date(startsAt.getTime()+4*3600000);
 const day=expiresAt.getUTCDate();
 expiresAt.setUTCDate(1);expiresAt.setUTCMonth(expiresAt.getUTCMonth()+1);
 expiresAt.setUTCDate(Math.min(day,new Date(Date.UTC(expiresAt.getUTCFullYear(),expiresAt.getUTCMonth()+1,0)).getUTCDate()));
 expiresAt.setTime(expiresAt.getTime()-4*3600000);
 const demoCard={brand:'Visa',last4:'0042'};
 const data={...base,amount:3,status:'pending',subscriptionId:'calendar',method:'demo_card',demoCard,startsAt,expiresAt};
 await assertFails(setDoc(pay,{...data,demoCard:{...demoCard,cvv:'123'}}));
 await assertFails(setDoc(pay,{...data,demoCard:{...demoCard,last4:'4242424242424242'}}));
 await assertFails(setDoc(pay,{...data,expiresAt:new Date(+expiresAt+86400000)}));
 const b=writeBatch(db);
 b.set(pay,data);
 b.update(sub,{paymentId:'calendar',registeredAt:serverTimestamp(),startsAt,expiresAt});
 const ptr=doc(db,'recent/payments/entries/new_payment');
 b.set(ptr,{uid:'alice',sourceId:pay.id,record:pay,createdAt:serverTimestamp()});
 await assertSucceeds(b.commit());
 await assertFails(getDoc(doc(bob.firestore(),ptr.path)));
 await assertSucceeds(getDoc(doc(admin.firestore(),ptr.path)));
 await assertFails(updateDoc(pay,{status:'paid'}));
 await assertFails(updateDoc(sub,{status:'demo_active'}));
});

test('recent pointers cannot refer to another account or stale activity',async()=>{
 const db=alice.firestore(),b=writeBatch(db),feedback=doc(db,'feedback/archiveTest');
 const pointer={uid:'alice',sourceId:feedback.id,record:feedback,createdAt:serverTimestamp()};
 b.set(feedback,{...identity('alice'),message:'Feedback',rating:5,createdAt:serverTimestamp()});
 b.set(doc(db,'recent/feedback/entries/a'),pointer);
 await assertSucceeds(b.commit());
 await assertFails(setDoc(doc(db,'recent/feedback/entries/b'),pointer));
 await assertFails(setDoc(doc(db,'recent/feedback/entries/c'),{...pointer,record:doc(db,'users/bob')}));
 const prefs=doc(db,'preferences/alice');
 await assertSucceeds(setDoc(prefs,{uid:'alice',language:'ar',darkMode:true,updatedAt:serverTimestamp()}));
 await assertFails(getDoc(doc(bob.firestore(),prefs.path)));
});

test('notification pointer uses the original time and owner',async()=>{
 const db=alice.firestore(),createdAt=new Date();
 await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),'notifications/notice1'),{uid:'alice',createdAt}));
 const key=(9999999999999-createdAt.getTime())+'_notice1';
 const data={uid:'alice',record:doc(db,'notifications/notice1'),sourceId:'notice1',createdAt};
 await assertFails(setDoc(doc(db,'recent/notifications/entries/fake'),data));
 await assertSucceeds(setDoc(doc(db,'recent/notifications/entries/'+key),data));
});

test('Live admin listeners receive verified sign-up, login, edits, feedback, plan and payment', async () => {
  const {onSnapshot,getDocFromServer}=require('firebase/firestore');
  const uid='live-review';
  const user=env.authenticatedContext(uid,{email:uid+'@example.com',email_verified:true}).firestore();
  const staff=admin.firestore();
  const row=identity(uid);
  const mine=c=>query(collection(staff,c),where('uid','==',uid));
  // Start the listener before the write. Do not accept cached snapshots.
  async function live(name,q,change,check){
    let stop,timeout;
    try{
      await new Promise((resolve,reject)=>{
        let started,previous;
        timeout=setTimeout(()=>reject(Error('Timeout: '+name)),15000);
        stop=onSnapshot(q,{includeMetadataChanges:true},snap=>{
          if(snap.metadata.fromCache || snap.metadata.hasPendingWrites)return;
          if(!started){
            previous=snap.docs;
            started=Date.now();
            change().catch(reject);
          }else if(check(snap.docs,previous)){
            console.log('LIVE',name,Date.now()-started,'ms');
            resolve();
          }
        },reject);
      });
    }finally{clearTimeout(timeout);stop?.();}
  }
  const history=(id,title)=>setDoc(doc(user,'history',id),{...row,title,createdAt:serverTimestamp()});
  const active=docs=>docs.filter(d=>!d.data().archived).length;
  await live('registration',collection(staff,'users'),()=>setDoc(doc(user,'users',uid),{...profile(uid),requiresEmailVerification:true}),
    (docs,prior)=>active(docs)===active(prior)+1 && docs.some(d=>d.id===uid));
  await live('login',mine('history'),()=>history('live-login','Signed in'),docs=>docs.some(d=>d.data().title==='Signed in'));
  for(const waist of ['75','83']){
    const m={measurementType:'bodyOnly',height:'170',weight:'65',chest:'93',waist,hip:'99'};
    await live('measurements '+waist,mine('history'),async()=>{
      const b=writeBatch(user);
      b.set(doc(user,'measurements',uid),{...row,...m,updatedAt:serverTimestamp()});
      b.set(doc(user,'history','live-'+waist),{...row,title:'Measurements saved / updated',editData:{measurements:m},createdAt:serverTimestamp()});
      await b.commit();
    },docs=>docs.some(d=>d.data().editData?.measurements.waist===waist));
    assert.equal((await getDocFromServer(doc(user,'measurements',uid))).data().waist,waist);
  }
  await live('feedback',query(collection(staff,'feedback'),orderBy('createdAt','desc')),async()=>{
    const b=writeBatch(user);
    b.set(doc(user,'feedback','live-test'),{...row,message:'Live check',rating:5,createdAt:serverTimestamp()});
    b.set(doc(user,'history','live-feedback'),{...row,title:'Feedback sent',createdAt:serverTimestamp()});
    await b.commit();
  },docs=>docs[0]?.data().uid===uid && docs[0].data().rating===5);
  const plan=(await getDocFromServer(doc(user,'plans','basic'))).data();
  const common={...row,planId:'basic',plan:plan.name,durationMonths:plan.durationMonths,features:plan.features,createdAt:serverTimestamp()};
  const sub=doc(user,'subscriptions','live-sub');
  await live('selected plan',mine('subscriptions'),()=>setDoc(sub,{...common,status:'selected',price:plan.price}),docs=>docs.some(d=>d.id==='live-sub'));
  const startsAt=new Date(),expiresAt=new Date(startsAt.getTime()+14400000);
  const day=expiresAt.getUTCDate();
  expiresAt.setUTCMonth(expiresAt.getUTCMonth()+plan.durationMonths+1,0);
  expiresAt.setUTCDate(Math.min(day,expiresAt.getUTCDate()));
  expiresAt.setTime(expiresAt.getTime()-14400000);
  await live('payment',collection(staff,'payments'),async()=>{
    const b=writeBatch(user);
    b.update(sub,{startsAt,expiresAt,paymentId:'live-sub',registeredAt:serverTimestamp()});
    b.set(doc(user,'payments','live-sub'),{...common,subscriptionId:'live-sub',status:'pending',amount:plan.price,startsAt,expiresAt});
    await b.commit();
  },docs=>docs.some(d=>d.id==='live-sub'&&d.data().amount===plan.price));
  assert.equal((await getDocFromServer(doc(staff,'subscriptions','live-sub'))).data().expiresAt.toMillis(),expiresAt.getTime());
});

test('A replayed login creates one history event and one recent pointer',async()=>{
  const {runTransaction,getDocFromServer}=require('firebase/firestore');
  const db=alice.firestore();
  const ref=doc(db,'history','alice_login_once');
  const pointer=doc(db,'recent/history/entries/999_alice_login_once');
  async function record(){
    return runTransaction(db,async tx=>{
      if((await tx.get(ref)).exists())return false;
      tx.set(ref,{...identity('alice'),title:'Signed in',createdAt:serverTimestamp()});
      tx.set(pointer,{uid:'alice',sourceId:ref.id,record:ref,createdAt:serverTimestamp()});
      return true;
    });
  }
  assert.equal(await record(),true);
  assert.equal(await record(),false);
  assert.equal((await getDocFromServer(doc(admin.firestore(),ref.path))).data().title,'Signed in');
  assert.equal((await getDocFromServer(doc(admin.firestore(),pointer.path))).data().record.path,ref.path);
  await assertFails(getDocFromServer(doc(bob.firestore(),ref.path)));
});
