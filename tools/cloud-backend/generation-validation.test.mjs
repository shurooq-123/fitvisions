import {test} from 'node:test';
import assert from 'node:assert/strict';
import worker, {validateGeneration} from './src/worker.mjs';

test('composed regional instructions over the old 6000 limit remain intact',()=>{
 const prompt='Preserve Omani construction and embroidered lihaf. '.repeat(180);
 assert.ok(prompt.length>6000);
 assert.doesNotThrow(()=>validateGeneration({prompt,images:['YWJj'],seed:42}));
});
test('oversized and malformed designs retain bounded validation with useful errors',()=>{
 assert.throws(()=>validateGeneration({prompt:'x'.repeat(24001),images:[]}),/too long/);
 assert.throws(()=>validateGeneration({prompt:' ',images:[]}),/missing/);
 assert.throws(()=>validateGeneration(null),/missing/);
 assert.throws(()=>validateGeneration({prompt:'Dress',images:Array(5).fill('YWJj')}),/four reference/);
 assert.throws(()=>validateGeneration({prompt:'Dress',images:['not base64']}),/Invalid image/);
 assert.throws(()=>validateGeneration({prompt:'Dress',images:[],model:'unknown'}),/Unsupported model/);
});

test('all mobile AI routes exist and require authentication before processing', async()=>{
 for (const path of ['/generate','/skin-tone','/face-check','/clothing-category','/chat','/recommendations']) {
  const response=await worker.fetch(new Request(`https://example.test${path}`,{method:'POST'}),{FIREBASE_API_KEY:'test',DB:{}},{});
  assert.equal(response.status,401,path);
 }
});
