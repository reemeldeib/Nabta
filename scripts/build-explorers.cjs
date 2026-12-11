/* Curated static output. Does not execute SQL or contact Supabase. */
'use strict';
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),crypto=require('node:crypto');
const root=path.resolve(__dirname,'..'),output=path.join(root,'dist');
const sandbox={window:{}};vm.runInNewContext(fs.readFileSync(path.join(root,'frontend/explorer/schema.js'),'utf8'),sandbox);
for(const source of sandbox.window.NabtaSchema.sources){const digest=crypto.createHash('sha256').update(fs.readFileSync(path.join(root,source.file),'utf8').replace(/\r\n/g,'\n')).digest('hex');if(digest!==source.sha256)throw new Error('Stale schema documentation: regenerate metadata after reviewing '+source.file);}
if(path.dirname(output)!==root||path.basename(output)!=='dist')throw new Error('Unsafe build output path');
if(fs.existsSync(output)&&fs.lstatSync(output).isSymbolicLink())throw new Error('Build output must not be a symlink');
fs.rmSync(output,{recursive:true,force:true});fs.mkdirSync(output,{recursive:true});
const files=['index.html','styles.css','i18n.js','supabase-client.js','api.js','auth.js','app.js','views.js','simulation.js',
  'backend/index.html','database/index.html','vendor/supabase-2.120.0.js','vendor/supabase-LICENSE.txt',
  ...['styles.css','schema.js','transport.js','words.js','diagram.js','ui.js','navigation.js'].map(f=>'explorer/'+f)];
for(const file of files){
  const input=path.join(root,'frontend',file),target=path.join(output,file);
  if(fs.lstatSync(input).isSymbolicLink())throw new Error('Browser assets must not be symlinks: '+file);
  if(file.endsWith('.js'))new vm.Script(fs.readFileSync(input,'utf8'),{filename:file});
  fs.mkdirSync(path.dirname(target),{recursive:true});fs.copyFileSync(input,target);
}
fs.writeFileSync(path.join(output,'404.html'),'<!doctype html><html lang="en"><meta charset="utf-8"><title>Nabta · Not found</title><body><h1>Page not found</h1><p><a href="/">Application</a> · <a href="/backend/">Backend API</a> · <a href="/database/">Database</a></p></body></html>');
process.stdout.write('Built dist/: application, backend explorer, database explorer. Tests, SQL, admin scripts and docs excluded.\n');
