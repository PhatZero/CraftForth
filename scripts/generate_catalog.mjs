// Node.js: node scripts/generate_catalog.mjs /path/to/recipes.json
// Input: MIT-licensed ExcEssIv3/profit export/recipes.json; see docs/profession-data.md.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
function generate(d,sha){
 const ids={Alchemy:171,Blacksmithing:164,Cooking:185,Enchanting:333,Engineering:202,"First Aid":129,Leatherworking:165,Mining:186,Tailoring:197};
 const nonneg=v=>Number.isSafeInteger(v)&&v>=0?v:null;
 const pos=v=>Number.isSafeInteger(v)&&v>0?v:null;
 const text=v=>typeof v==="string"&&v.length?v:null;
 const lua=v=>v===null||v===undefined?"nil":typeof v==="string"?JSON.stringify(v).replace(/\u2028|\u2029/g," "):typeof v==="number"||typeof v==="boolean"?String(v):Array.isArray(v)?"{"+v.map(lua).join(",")+"}":"{"+Object.keys(v).filter(k=>v[k]!=null).map(k=>"["+lua(k)+"]="+lua(v[k])).join(",")+"}";
 if(!/^1\.60\.\d+\.\d+$/.test(d.build)||!Array.isArray(d.recipes)||!d.recipes.length)throw Error("Invalid Forever snapshot");
 const groups={},items={},seen=new Map(),counts={},refs=new Set(); let duplicates=0,partial=0,outputless=0,unknownLearn=0,missingThreshold=0,aboveCap=0,conflicts=0;
 for(const r of d.recipes){
   if(!ids[r.profession]||!pos(r.spell)||!text(r.name)||!Array.isArray(r.reagents))throw Error("Malformed recipe");
   const pid=ids[r.profession], key=pid+":"+r.spell;
   const reagents=r.reagents.map(x=>{if(!pos(x.item)||!pos(x.count))throw Error("Malformed reagent");refs.add(x.item);return {itemID:x.item,quantity:x.count};});
   const y=nonneg(r.skill?.yellow),g=nonneg(r.skill?.grey);
   const thresholds=y!==null&&g!==null&&g>=y;
   const issues=Array.isArray(r.issues)?r.issues.filter(x=>typeof x==="string"):[];
   const sources=(r.sources||[]).filter(x=>["trainer","trainer_inferred","item","unknown","quest","drop"].includes(x));
   const teaching=(r.recipe_items||[]).filter(x=>pos(x.item)).map(x=>({itemID:x.item,learnSkillHint:nonneg(x.learn_skill)}));
   for(const t of teaching)refs.add(t.itemID);
   const output=pos(r.makes?.item),count=pos(r.makes?.count);
   if(output)refs.add(output);
   const record={id:r.spell,professionID:pid,name:r.name,reagents,outputItemID:output,outputQuantity:output?count:null,
    yellow:thresholds?y:null,gray:thresholds?g:null,green:thresholds?Math.floor((y+g)/2):null,
    greenDerived:thresholds?true:null,learnSkillHint:nonneg(r.skill?.learn),trainerSkillHint:nonneg(r.skill?.trainer),
    sourceHints:sources,teachingItems:teaching,tools:(r.tools||[]).filter(x=>typeof x==="string"),station:text(r.station),
    issues,staticOnly:true,availability:"unverified",complete:issues.length===0&&thresholds&&(!output||count!==null)};
   if(seen.has(key)){
      duplicates++;
      if(JSON.stringify(seen.get(key))!==JSON.stringify(record)){conflicts++;seen.get(key).complete=false;seen.get(key).issues.push("conflicting_duplicate");}
      continue;
   }
   seen.set(key,record);(groups[pid]??=[]).push(record);counts[r.profession]=(counts[r.profession]||0)+1;
 }
 for(const r of seen.values()){if(!r.complete)partial++;if(!r.outputItemID)outputless++;if(r.learnSkillHint==null)unknownLearn++;if(r.yellow==null)missingThreshold++;if((r.yellow??0)>300)aboveCap++;}
 for(const id of [...refs].sort((a,b)=>a-b)){const x=d.items?.[id];if(!x)continue;items[id]={id,name:text(x.name),quality:nonneg(x.quality),vendorSell:nonneg(x.sell_price),vendorBuyHint:nonneg(x.buy_price),vendorStockHint:["limited","unlimited"].includes(x.vendor)?x.vendor:null};}
 const meta={build:d.build,source:"ExcEssIv3/profit export/recipes.json",blobSHA:sha,license:"MIT",recipeCount:seen.size,sourceCount:d.recipes.length,duplicates,conflicts,partial,outputless,unknownLearn,missingThreshold,aboveCap,itemCount:Object.keys(items).length,counts};
 const files={};
 for(const [pid,rs] of Object.entries(groups)){
    rs.sort((a,b)=>a.id-b.id);
    files["CraftForth/Data/Generated/P"+pid+".lua"]="-- Generated from Forever client-derived data; see THIRD_PARTY_LICENSE.txt.\\n".replace("\\n","\n")+"local _, ns = ...\nns.StaticRecipes = ns.StaticRecipes or {}\nns.StaticRecipes["+pid+"] = {\n"+rs.map(r=>lua(r)+",").join("\n")+"\n}\n";
 }
 files["CraftForth/Data/Generated/Items.lua"]="-- Generated; see THIRD_PARTY_LICENSE.txt.\nlocal _, ns = ...\nns.StaticItems = {\n"+Object.entries(items).map(([id,r])=>"["+id+"]="+lua(r)+",").join("\n")+"\n}\n";
 files["CraftForth/Data/Generated/Meta.lua"]="local _, ns = ...\nns.StaticMeta = "+lua(meta)+"\n";
 files["data/catalog-summary.json"]=JSON.stringify(meta,null,2)+"\n";
 return {files,meta};
}
const bytes=fs.readFileSync(process.argv[2]);
const sha=crypto.createHash('sha1').update('blob '+bytes.length+'\0').update(bytes).digest('hex');
const result=generate(JSON.parse(bytes.toString('utf8')),sha);
if(process.argv.includes('--check')){
 for(const [file,content] of Object.entries(result.files)) if(fs.readFileSync(file,'utf8')!==content)throw Error('Generated mismatch: '+file);
}else for(const [file,content] of Object.entries(result.files)){fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,content);}
console.log(JSON.stringify(result.meta,null,2));
