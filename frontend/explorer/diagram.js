(() => {
  const order=['farm','profiles','block','zone','planting','crop','crop_nutrient_target','product','machine','contract','contract_machine','payment','maintenance','scan','zone_reading','application_plan','plan_item','mission','application_record','task_checklist','tank_load','alert'];
  window.ExplorerDiagram=(schema,esc)=>{
    const positions=Object.fromEntries(order.map((name,i)=>[name,{x:26+(i%4)*265,y:32+Math.floor(i/4)*122}]));
    const lines=schema.tables.flatMap(table=>table.constraints.filter(c=>c.type==='f').map(c=>{
      const from=positions[table.name],to=positions[c.references?.replace(/^public\./,'')];if(!from||!to)return '';
      return `<path d="M${from.x+110},${from.y+38} L${to.x+110},${to.y+38}" fill="none" stroke="#a6b7ac" stroke-width="1.2"><title>${esc(table.name+' → '+c.references+': '+c.columns.join(', '))}</title></path>`;
    })).join('');
    const nodes=order.map(name=>{const t=schema.tables.find(t=>t.name===name),p=positions[name];if(!t)return '';
      return `<g data-table="${name}" role="button" tabindex="0" aria-label="${name}"><rect x="${p.x}" y="${p.y}" width="230" height="76" rx="12" fill="${t.records?'#163e2b':'#fff'}" stroke="#8ea896"/><text x="${p.x+12}" y="${p.y+28}" fill="${t.records?'#fff':'#163e2b'}" font-family="system-ui" font-size="13" font-weight="700">${esc(name)}</text><text x="${p.x+12}" y="${p.y+53}" fill="${t.records?'#c4dfce':'#53695c'}" font-family="system-ui" font-size="11">PK: ${esc(t.primary.join(', '))}</text></g>`;
    }).join('');
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1100 760" width="1100" height="760" role="img" aria-label="Nabta public entity relationships"><title>Nabta public schema: ${schema.tables.length} entities and their foreign keys</title>${lines}${nodes}</svg>`;
  };
})();
