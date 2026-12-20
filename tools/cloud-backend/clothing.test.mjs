import test from 'node:test';
import assert from 'node:assert/strict';
import {clothingResult} from './src/clothing.mjs';
test('Complete outfits and ambiguous responses never request a missing item',()=>{
  for (const part of ['top','bottom','complete','separates']) {
    assert.deepEqual(clothingResult('female '+part),{category:'female',part,twoPiece:part==='separates'});
  }
  for (const raw of ['unisex single','female','male top bottom','not top','unknown unknown','']) {
    assert.equal(clothingResult(raw).part,'unknown');
  }
});
