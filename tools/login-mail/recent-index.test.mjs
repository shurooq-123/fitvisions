import test from 'node:test';
import assert from 'node:assert/strict';
import {Timestamp} from '@google-cloud/firestore';
import {eventTime,indexKey,missingLinks} from './recent-index.mjs';

function sample(id,data={}) {
 return {id,ref:{path:'users/'+id},get:k=>data[k],createTime:new Timestamp(12,0),updateTime:new Timestamp(19,0)};
}
test('Newest keys sort first including simultaneous events and distinct accounts',()=>{
 const doc=sample('a');
 assert.ok(indexKey(doc,new Timestamp(10,0))<indexKey(doc,new Timestamp(9,0)));
 assert.ok(indexKey(doc,new Timestamp(10,500000))<indexKey(doc,new Timestamp(10,400000)));
 assert.notEqual(indexKey(doc,doc.createTime),indexKey(sample('b'),doc.createTime));
});
test('An old profile without a date keeps its original server creation time',()=>{
 const doc=sample('a');
 assert.equal(eventTime(doc),doc.createTime);
 assert.equal(eventTime(doc,true),doc.updateTime);
});
test('A renewal moves up and a repeat scan does not duplicate an index entry',()=>{
 const registeredAt=new Timestamp(16,0);
 const doc=sample('a',{registeredAt,createdAt:new Timestamp(13,0),email:'private'});
 const [link]=missingLinks([doc],[]);
 assert.equal(link.data.createdAt,registeredAt);
 assert.deepEqual(Object.keys(link.data).sort(),['createdAt','record','sourceId']);
 const existing=[sample('entry',link.data)];
 assert.equal(missingLinks([doc],existing).length,0);
 assert.equal(missingLinks([doc],existing,true).length,1);
});
