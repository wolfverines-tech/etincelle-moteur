// Programmateur ESP32 — page du tableau de bord servie par l'ESP32 (téléphone, tablette, PC sur le même WiFi)
#pragma once
static const char PAGE_TDB[] PROGMEM = R"rawliteral(<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Tableau de bord</title>
<style>
:root{--f:#14181d;--c:#1f252d;--b:#323b46;--t:#e8edf2;--p:#93a1b0;--a:#ffb347}
*{box-sizing:border-box}body{margin:0;background:var(--f);color:var(--t);font:16px system-ui,sans-serif}
header{display:flex;align-items:center;gap:10px;padding:12px 16px;background:var(--c);border-bottom:1px solid var(--b)}
header b{font-size:18px}header span{color:var(--p);font-size:13px;margin-left:auto}
#g{display:grid;grid-template-columns:repeat(auto-fill,minmax(160px,1fr));gap:12px;padding:14px}
.w{background:var(--c);border:1px solid var(--b);border-radius:12px;padding:14px;display:flex;flex-direction:column;align-items:center;gap:10px;min-height:120px;justify-content:center}
.l{color:var(--p);font-size:14px;text-align:center}
.bp{width:96px;height:96px;border-radius:50%;border:4px solid #0003;font-size:15px;font-weight:700;color:#fff;touch-action:none;user-select:none}
.bp.on{filter:brightness(1.35);transform:scale(.95)}
.in{width:84px;height:44px;border-radius:22px;background:#444d58;position:relative;border:0}
.in::after{content:"";position:absolute;top:4px;left:4px;width:36px;height:36px;border-radius:50%;background:#fff;transition:.15s}
.in.on{background:#3fae5a}.in.on::after{left:44px}
.vo{width:54px;height:54px;border-radius:50%;background:#2a2f36;border:3px solid #0005}
.n{font:700 34px ui-monospace,monospace}.n small{font-size:15px;color:var(--p);margin-left:4px}
.j{width:100%;height:18px;background:#2a2f36;border-radius:9px;overflow:hidden}.j div{height:100%;background:var(--a)}
input[type=range]{width:100%}
#e{color:#ff7b6b;padding:0 16px}
</style></head><body>
<header><b>⚡ Tableau de bord</b><span id="nom"></span></header>
<div id="e"></div><div id="g"></div>
<script>
const COUL=['#3fae5a','#d94b3f','#e88a2e','#e6c32e','#3c8dde','#e8edf2'];
let el=[],refs=[],occupe=false;
const $=(t,c,h)=>{const e=document.createElement(t);if(c)e.className=c;if(h!==undefined)e.innerHTML=h;return e};
const fmt=(x,d)=>Number(x).toFixed(d||0).replace('.',',');
function ecrire(v,x){fetch('/ecrire?v='+v+'&x='+x).catch(()=>{})}
async function charger(){
  try{const r=await fetch('/tdb');const ct=r.headers.get('content-type')||'';const j=JSON.parse(new TextDecoder(/8859/.test(ct)?'iso-8859-1':'utf-8').decode(await r.arrayBuffer()));document.getElementById('nom').textContent=j.nom;el=j.elements;construire();}
  catch(e){document.getElementById('e').textContent='ESP32 injoignable : nouvel essai…';setTimeout(charger,2000)}
}
function construire(){
  const g=document.getElementById('g');g.innerHTML='';refs=[];
  if(!el.length)g.innerHTML='<p class="l">Aucun élément de tableau de bord dans le programme de l\'ESP32.</p>';
  el.forEach((t,i)=>{
    const w=$('div','w');w.appendChild($('div','l',t.lib));let maj=()=>{};
    if(t.t==1){const b=$('button','bp',t.lib);b.style.background=COUL[t.o]||COUL[4];
      const on=e=>{e.preventDefault();b.classList.add('on');ecrire(t.v,1)},off=e=>{b.classList.remove('on');ecrire(t.v,0)};
      b.onpointerdown=on;b.onpointerup=off;b.onpointerleave=off;b.onpointercancel=off;w.appendChild(b)}
    else if(t.t==2){const b=$('button','in');b.onclick=()=>{const v=b.classList.contains('on')?0:1;b.classList.toggle('on',!!v);ecrire(t.v,v)};w.appendChild(b);maj=x=>b.classList.toggle('on',x>0)}
    else if(t.t==3){const n=$('div','n');const c=$('input');c.type='range';c.min=t.min;c.max=t.max;c.step=t.pas||'any';
      c.oninput=()=>{n.innerHTML=fmt(c.value,t.pas%1?2:0)+'<small>'+t.u+'</small>';ecrire(t.v,c.value)};w.appendChild(n);w.appendChild(c);
      maj=x=>{if(document.activeElement!==c){c.value=x;n.innerHTML=fmt(x,t.pas%1?2:0)+'<small>'+t.u+'</small>'}}}
    else if(t.t==4){const v=$('div','vo');w.appendChild(v);maj=x=>{v.style.background=x>0?COUL[t.o]:'#2a2f36';v.style.boxShadow=x>0?'0 0 18px '+COUL[t.o]:'none'}}
    else if(t.t==5){const n=$('div','n');w.appendChild(n);maj=x=>n.innerHTML=fmt(x,t.o)+'<small>'+t.u+'</small>'}
    else if(t.t==6){const n=$('div','n');const j=$('div','j');const d=$('div');j.appendChild(d);w.appendChild(n);w.appendChild(j);
      maj=x=>{n.innerHTML=fmt(x,0)+'<small>'+t.u+'</small>';d.style.width=Math.max(0,Math.min(100,(x-t.min)/((t.max-t.min)||1)*100))+'%'}}
    refs.push(maj);g.appendChild(w);
  });
}
async function suivre(){
  if(!occupe){occupe=true;try{const r=await fetch('/etat');const j=await r.json();document.getElementById('e').textContent='';
    if(j.v.length!==refs.length){occupe=false;return charger()}j.v.forEach((x,i)=>refs[i](x))}catch(e){document.getElementById('e').textContent='Liaison perdue…'}occupe=false}
}
charger();setInterval(suivre,300);
</script></body></html>)rawliteral";
