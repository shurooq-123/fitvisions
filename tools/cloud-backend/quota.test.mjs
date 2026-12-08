import {test} from 'node:test';
import assert from 'node:assert/strict';
import {consumeAiQuota,quotaMessage} from './src/worker.mjs';
test('checks and generations use independent raised limits',async()=>{
 const calls=[]; const env={DB:{prepare(){return {bind(...args){calls.push(args);return {async first(){return {count:1}}}}}}}};
 await consumeAiQuota(env,'test','check');
 await consumeAiQuota(env,'test','image');
 assert.ok(calls[1][0].startsWith('check-user:')); assert.equal(calls[1][3],100);
 assert.ok(calls[4][0].startsWith('image-user:')); assert.equal(calls[4][3],50);
 assert.equal(calls[2][3],8000); assert.equal(calls[5][3],8000);
 assert.ok(calls.every(c=>!c[0].startsWith('ai-user:')));
});
test('minute and daily messages distinguish application quota from provider',()=>{
 assert.match(quotaMessage('image-minute:x',6,60),/60 seconds/);
 assert.match(quotaMessage('image-user:x',50,86400),/50/);
 assert.match(quotaMessage('check-user:x',100,86400),/do not count/);
 assert.match(quotaMessage('ai-budget',8000,86400),/not a Cloudflare/);
 assert.match(quotaMessage('image-user:x',50,86400),/04:00 Oman/);
});
