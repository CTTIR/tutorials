// The table remains the authoritative source for the interactive view.
(() => {
  const palette = ['#14837e', '#bc5b3e', '#7861b6', '#a75079'];
  const element = (tag, cls, text) => {
    const node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text !== undefined) node.textContent = text;
    return node;
  };
  const makeSvg = (tag, attributes, text) => {
    const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
    for (const [k,v] of Object.entries(attributes)) node.setAttribute(k, v);
    if (text !== undefined) node.textContent = text;
    return node;
  };
  function mapControl(box, control, rows, selectRow) {
    const link = box.querySelector('a[href$="observations.csv"]');
    const open = element('button', 'example-reset', 'Explore the data grid');
    open.type = 'button';
    control.querySelector('.example-tools').append(open);
    const detail = element('section', 'example-map');
    detail.hidden = true;
    open.setAttribute('aria-expanded', 'false');
    control.insertBefore(detail, control.querySelector('.example-traces'));
    let display = null;
    let active = Math.floor(rows.length/2);
    open.addEventListener('click', async () => {
      detail.hidden = !detail.hidden;
      open.setAttribute('aria-expanded',String(!detail.hidden));
      open.textContent = detail.hidden ? 'Explore the data grid' : 'Close grid';
      if (detail.hidden || display) return;
      open.disabled = true;
      detail.textContent = 'Reading the numeric extract…';
      try {
        const response = await fetch(link.href);
        if (!response.ok) throw Error();
        const lines = (await response.text()).trim().split(/\r?\n/);
        if(lines.shift().replaceAll('"','') !== 'Index,Plane,Value') throw Error();
        const series = rows.map(()=>[]);
        const columns = new Map(rows.map((r,j)=>[+r[0],j]));
        for (const line of lines) {
          const [i, idx, v] = line.split(',');
          series[columns.get(+idx)][+i-1] = v === 'NA' ? NaN : Number(v);
        }
        let lo=Infinity,hi=-Infinity;
        for(const plane of series) for(const v of plane) if(Number.isFinite(v)){
          lo=Math.min(lo,v); hi=Math.max(hi,v);
        }
        const medians = rows.map(r=>+r[3]);
        const extent = Math.max(...medians.map(v=>Math.max(hi-v,v-lo)));
        const positions = series[0].length;
        const height = Math.min(180, positions);
        const canvas = element('canvas');
        const context = canvas.getContext('2d');
        canvas.width = 720;
        canvas.height = Math.min(480, Math.max(220, height*3));
        canvas.setAttribute('aria-hidden','true');
        const axis = element('div','example-map-axis');
        const labels = element('div','example-map-axis');
        for (const r of rows) labels.append(element('span',null,r[0]));
        const center = element('button','example-reset','Centre on each median');
        center.type='button';
        center.setAttribute('aria-pressed','false');
        const text = element('output');
        const cursor = element('input');
        cursor.type='range';cursor.min=0;cursor.max=height-1;cursor.step=1;cursor.value=0;
        cursor.setAttribute('aria-label','Select a displayed position');
        const note = element('p','example-hint',
          'Columns follow the selected plane indices. '+height+' of '+positions+
          ' positions shown from top to bottom. Grey marks missing values.');
        let centred=false;
        detail.replaceChildren(note, labels, canvas, axis, text, cursor, center);
        const knots = [[48,26,87],[56,81,139],[33,145,140],[109,205,89],[251,231,53]];
        const colour = t => {
          if(!Number.isFinite(t))return '#9daab3';
          const a=Math.max(0,Math.min(4,t*4)), j=Math.min(3,Math.floor(a));
          return 'rgb('+knots[j].map((v,k)=>Math.round(v+(a-j)*(knots[j+1][k]-v))).join(',')+')';
        };
        const position = i=>Math.round(i*(positions-1)/Math.max(height-1,1));
        const format = v=>Number.isFinite(v)?Number(v.toPrecision(6)).toString():'missing';
        display = () => {
          const min=centred?-extent:lo, max=centred?extent:hi;
          const dx=canvas.width/rows.length,dy=canvas.height/height;
          for(let j=0;j<rows.length;j++){
            for(let i=0;i<height;i++){
              const v=series[j][position(i)]-(centred?medians[j]:0);
              context.fillStyle=colour(max===min&&Number.isFinite(v) ? .5 : (v-min)/(max-min||1));
              context.fillRect(j*dx,i*dy,dx+1,dy+1);
            }
          }
          context.strokeStyle='white';context.lineWidth=3;
          context.strokeRect(active*dx+1.5,1.5,dx-3,canvas.height-3);
          context.fillStyle='#ff7841';
          context.fillRect(0,Math.min(canvas.height-4,+cursor.value*dy),canvas.width,4);
          const index=position(+cursor.value);
          const v=series[active][index];
          axis.replaceChildren(element('span',null,format(min)),element('i'),element('span',null,format(max)));
          text.textContent='Index '+(index+1)+' · plane '+rows[active][0]+' · value '+format(v)+
             (centred?' · centred '+format(v-medians[active]):'');
          cursor.setAttribute('aria-valuetext',text.textContent);
        };
        center.addEventListener('click',()=>{
          centred=!centred;
          center.setAttribute('aria-pressed',String(centred));
          center.textContent=centred?'Show original scale':'Centre on each median';
          display();
        });
        cursor.addEventListener('input',display);
        canvas.addEventListener('click',e=>{
          const rect=canvas.getBoundingClientRect();
          cursor.value=Math.floor((e.clientY-rect.top)/rect.height*height);
          selectRow(Math.min(rows.length-1,Math.floor((e.clientX-rect.left)/rect.width*rows.length)));
        });
        display();
      } catch {
        detail.textContent='Grid unavailable. Use the numeric extract and the R script below.';
      } finally { open.disabled=false; }
    });
    return j=>{active=j;if(display&&!detail.hidden)display();};
  }

  function linkedViews(control, data, selectRow) {
    const grid = element('div','example-traces');
    const points = [];
    const output = element('output','example-hint');
    const hint = element('p','example-hint','Drag across either plot to select records in both. Move the row slider to return to one record.');
    control.append(hint,grid,output);
    function highlight(indices) {
      for (const [dot,i] of points) {
        dot.setAttribute('fill',indices.includes(i) ? '#df763f' : '#14837e');
        dot.setAttribute('r',indices.includes(i) ? 6 : 3.8);
        dot.setAttribute('opacity',indices.includes(i) ? 1 : .65);
      }
      output.textContent = indices.length ? 'Selected · '+indices.map(i=>data[i][0]).join(', ') : 'No records in this area';
    }
    const scale = (col,a,b) => {
      const values = data.map(row=>Number(row[col]));
      const lo = Math.min(...values), hi = Math.max(...values);
      return value => a + (b-a)*(value-lo)/(hi-lo || 1);
    };
    for (const col of [1,3]) {
      const card = element('div','example-metric');
      const x = scale(col,20,288), y = scale(2,171,15);
      const svg = makeSvg('svg',{viewBox:'0 0 310 192','aria-hidden':'true'});
      svg.style.touchAction='none';
      svg.style.cursor='crosshair';
      svg.append(makeSvg('path',{d:'M10 8V181H300',fill:'none',stroke:'currentColor'}));
      const xy = data.map((row,i)=>{
        const a=x(+row[col]), b=y(+row[2]);
        const dot=makeSvg('circle',{cx:a,cy:b});
        dot.append(makeSvg('title',{},row[0]));
        points.push([dot,i]);
        svg.append(dot);
        return [a,b];
      });
      const rect=makeSvg('rect',{fill:'#18a89e33',stroke:'currentColor',visibility:'hidden'});
      svg.append(rect);
      const mouse=e=>new DOMPoint(e.clientX,e.clientY).matrixTransform(svg.getScreenCTM().inverse());
      let first=null;
      svg.onpointerdown=e=>{
        first=mouse(e);
        svg.setPointerCapture(e.pointerId);
      };
      svg.onpointermove=e=>{
        if (!first) return;
        const pos=mouse(e);
        const box={x:Math.min(first.x,pos.x),y:Math.min(first.y,pos.y),
          width:Math.abs(pos.x-first.x),height:Math.abs(pos.y-first.y),visibility:'visible'};
        for (const [k,v] of Object.entries(box)) rect.setAttribute(k,v);
        highlight(xy.flatMap(([a,b],i)=>a>=box.x && a<=box.x+box.width &&
          b>=box.y && b<=box.y+box.height ? [i] : []));
      };
      svg.onpointerup=e=>{
        if (!first) return;
        const pos=mouse(e);
        if (Math.hypot(pos.x-first.x,pos.y-first.y)<4) {
          const ds=xy.map(([a,b])=>Math.hypot(pos.x-a,pos.y-b));
          selectRow(ds.indexOf(Math.min(...ds)));
        } else svg.onpointermove(e);
        first=null;
        rect.setAttribute('visibility','hidden');
      };
      svg.onpointercancel=()=>{first=null;rect.setAttribute('visibility','hidden');};
      card.append(element('strong',null,col===1 ? 'Y against X' : 'Y against Z'),svg);
      grid.append(card);
    }
    return j=>highlight([j]);
  }


  function pairedView(control, names, data, selectRow) {
    const open = element('button', 'example-reset', 'Explore relationships');
    open.type = 'button';
    open.setAttribute('aria-expanded', 'false');
    control.querySelector('.example-tools').append(open);
    const section = element('section', 'example-pairs');
    section.setAttribute('aria-label', 'Two measures and their distributions');
    section.hidden = true;
    const selectors = element('div', 'pair-selectors');
    const measure = (axis,index) => {
      const field = element('label', null, axis);
      const select = element('select');
      names.forEach((name, i) => select.add(new Option(i ? name : 'Row number', i)));
      select.value = String(index);
      field.append(select);
      selectors.append(field);
      return select;
    };
    const x = measure('Horizontal', names.length > 2 ? 1 : 0);
    const y = measure('Vertical', names.length > 2 ? 2 : 1);
    const svg = makeSvg('svg', {viewBox:'0 0 450 298',role:'img'});
    const readout = element('p','pair-values');
    const caption = element('p','example-hint',
      'The edge bars count rows in each interval. Select a point or use the row slider. Coincident points share a location.');
    section.append(selectors,svg,readout,caption);
    control.insertBefore(section,control.querySelector('.example-traces'));
    let current=0, delta=false, points=[], cursor;
    const value = (i,j) => i ? +data[j][i] - (delta ? +data[0][i] : 0) : j + 1;
    const format = n => Number(n.toPrecision(4)).toString();
    function axis(i, start, end) {
      const values = data.map((_,j)=>value(i,j));
      let low = Math.min(...values), high = Math.max(...values);
      if (low===high) {
        const extent = Math.abs(low)*0.1 || 1;
        low-=extent; high+=extent;
      }
      const scale = v=>start+(v-low)/(high-low)*(end-start);
      const k = Math.max(3,Math.min(14,Math.ceil(Math.sqrt(data.length))));
      const counts = Array(k).fill(0);
      for (const v of values) counts[Math.min(k-1,Math.floor(k*(v-low)/(high-low)))]++;
      return {coord:values.map(scale),low,high,counts};
    }
    const add=(tag,attrs,text)=>svg.append(makeSvg(tag,attrs,text));
    function paint() {
      svg.replaceChildren();
      const xx = axis(+x.value,86,387), yy = axis(+y.value,257,55);
      const line = (x1,y1,x2,y2)=>add('line',{x1,y1,x2,y2,stroke:'currentColor',opacity:.18});
      const tick = (x,y,anchor,label)=>add('text',{x,y,'text-anchor':anchor,fill:'currentColor','font-size':15},format(label));
      for(let j=0;j<=2;j++) {
        const px=86+301*j/2, py=257-202*j/2;
        line(px,55,px,257); line(86,py,387,py);
        tick(px,284,'middle',xx.low+(xx.high-xx.low)*j/2);
        tick(78,py+5,'end',yy.low+(yy.high-yy.low)*j/2);
      }
      xx.counts.forEach((n,j)=>{
        const h=35*n/Math.max(...xx.counts), w=301/xx.counts.length;
        add('rect',{x:86+j*w,y:43-h,width:w-2,height:h,rx:2,fill:'var(--pair-x)'});
      });
      yy.counts.forEach((n,j)=>{
        const w=35*n/Math.max(...yy.counts), h=202/yy.counts.length;
        add('rect',{x:399,y:257-(j+1)*h+1,width:w,height:h-2,rx:2,fill:'var(--pair-y)'});
      });
      points=xx.coord.map((cx,j)=>{
        const cy=yy.coord[j];
        const node=makeSvg('circle',{cx,cy,r:5.7,fill:'var(--pair-x)','fill-opacity':.61,
          stroke:'currentColor','stroke-width':.85});
        node.append(makeSvg('title',{},data[j][0]));
        svg.append(node);
        return {cx,cy};
      });
      cursor=makeSvg('g',{'pointer-events':'none'});
      svg.append(cursor);
      svg.setAttribute('aria-label', (delta?'Changes in ':'Values of ')+
        y.selectedOptions[0].text+' against '+x.selectedOptions[0].text+' for '+data.length+' rows');
    }
    function highlight(j) {
      current=j;
      if(section.hidden) return;
      const {cx,cy}=points[j];
      cursor.replaceChildren(
        makeSvg('path',{d:'M86 '+cy+' H'+cx+' V257',stroke:'currentColor','stroke-dasharray':'4 4',fill:'none'}),
        makeSvg('circle',{cx,cy,r:9,stroke:'currentColor','stroke-width':2.5,fill:'var(--pair-y)'})
      );
      readout.textContent=(delta ? 'Change · ' : '') + data[j][0]+'   ·   '+
        [x,y].map(a=>a.selectedOptions[0].text+' '+format(value(+a.value,j))).join('   /   ');
    }
    function choose(event) {
      if(section.hidden || !svg.getScreenCTM())return;
      const {x:px,y:py}=new DOMPoint(event.clientX,event.clientY).matrixTransform(svg.getScreenCTM().inverse());
      const distances=points.map(({cx,cy})=>Math.hypot(cx-px,cy-py));
      const m=Math.min(...distances);
      if (m<28) selectRow(distances.indexOf(m));
    }
    const refresh=()=>{paint();highlight(current);};
    svg.addEventListener('pointermove',ev=>{if(ev.pointerType==='mouse')choose(ev);});
    svg.addEventListener('click',choose);
    x.onchange=refresh;
    y.onchange=refresh;
    open.onclick=()=>{
      section.hidden=!section.hidden;
      open.setAttribute('aria-expanded',String(!section.hidden));
      open.textContent=section.hidden ? 'Explore relationships' : 'Hide relationship';
      if(!section.hidden)refresh();
    };
    return (j,change)=>{
      if (delta!==change) {
        delta=change;
        if(!section.hidden)paint();
      }
      highlight(j);
    };
  }
  function enhance(box) {
    const table = box.querySelector('table');
    const region = table.closest('.example-table');
    if (region && 'ResizeObserver' in window) {
      const hint = element('p', 'example-hint example-scroll-hint',
        'Scroll sideways to read all columns.');
      hint.hidden = true;
      region.before(hint);
      const observer = new ResizeObserver(() => {
        hint.hidden = !region.clientWidth || region.scrollWidth <= region.clientWidth + 1;
      });
      observer.observe(region);
      observer.observe(table);
    }
    const names = Array.from(table.rows[0].cells, cell => cell.textContent);
    const rows = Array.from(table.tBodies[0].rows);
    const data = rows.map(r => Array.from(r.cells, c => c.textContent));
    if (rows.length < 2 || data.some(row => row.slice(1).some(x => !Number.isFinite(+x)))) return;
    let selected = Math.floor(rows.length/2);
    const control = element('div', 'example-control');
    const slide = element('input');
    slide.type = 'range';
    slide.min = 0;
    slide.max = data.length-1;
    slide.step = 1;
    slide.setAttribute('aria-label', 'Select a row by ' + names[0]);
    const heading = element('strong');
    const reset = element('button', 'example-reset', 'Reset');
    reset.type = 'button';
    const out = element('output', 'example-sr');
    const panel = element('div', 'example-traces');
    const mode = element('button', 'example-reset', 'Show changes');
    mode.type = 'button';
    let delta = false;
    const tools = element('div', 'example-tools');
    tools.append(heading, mode, reset);
    control.append(tools, slide, panel, out);
    const update = [];
    function render() {
      update.length = 0;
      panel.replaceChildren();
      for (let i=1;i<names.length;i++) {
        const card = element('div', 'example-metric');
        const colour = palette[(i-1)%4];
        const values = data.map(row => +row[i] - (delta ? +data[0][i] : 0));
        const metric = element('div', 'example-number');
        const value = element('b');
        metric.append(element('span', null, names[i].replaceAll('.', ' ')), value);
        const svg = makeSvg('svg', {viewBox:'0 0 310 113', 'aria-hidden':'true'});
        const lo = Math.min(0,...values);
        const hi = Math.max(0,...values);
        const x = j => 15 + j * 280 / (data.length-1);
        const y = n => 86 - 74 * (n-lo)/(hi-lo || 1);
        const barWidth = Math.min(25, 176/data.length);
        svg.append(makeSvg('line',{x1:3,x2:307,y1:y(0),y2:y(0),stroke:'currentColor',opacity:.36}));
        const dots = values.map((n,j) => {
          const stem = makeSvg('rect',{x:x(j)-barWidth/2,y:Math.min(y(n),y(0)),width:barWidth,
            height:Math.max(1,Math.abs(y(n)-y(0))),rx:Math.min(barWidth/3,3),fill:colour});
          svg.append(stem);
          return stem;
        });
        const ring = makeSvg('circle',{cy:0,cx:0,r:5,stroke:'currentColor','stroke-width':2,fill:colour});
        svg.append(ring);
        for (const j of [0,data.length-1]) svg.append(makeSvg('text',{x:j ? 306 : 4,y:107,
          'text-anchor':j ? 'end' : 'start',fill:'currentColor','font-size':12},data[j][0]));
        const pick = e => {
          const rect = svg.getBoundingClientRect();
          const fraction = ((e.clientX-rect.left)/rect.width*310-15)/280;
          show(Math.min(data.length-1,Math.max(0, Math.round(fraction*(data.length-1)))));
        };
        svg.addEventListener('pointermove', e=>{if(e.pointerType==='mouse') pick(e);});
        svg.addEventListener('click',pick);
        update.push(j=>{
          value.textContent = delta ? Number(values[j].toPrecision(5)).toString() : data[j][i];
          ring.setAttribute('cx',x(j)); ring.setAttribute('cy',y(values[j]));
          dots.forEach((node,k)=>node.setAttribute('opacity',k===j?1:.48));
        });
        card.append(metric,svg);
        panel.append(card);
      }
    }
    const geometry = location.pathname.match(/-roi-(overlaps|intersect|area|distance)\.html$/);
    const blocks = location.pathname.match(/(fracimagr|tbimagr|thoraximagr|vascimagr)-segmentation-agreement\.html$/);
    const square = location.pathname.endsWith('/thoraximagr-mask-area.html');
    const drawing = makeSvg('svg',{viewBox:'0 0 310 100',role:'img'});
    if (geometry || blocks || square) {
      drawing.style.cssText = 'display:block;width:100%;max-width:34rem;margin:auto';
      control.insertBefore(drawing,panel);
    }
    function shapes(index) {
      if (!geometry && !blocks && !square) return;
      const n = Number(data[index][0]);
      drawing.replaceChildren();
      function rect(x,y,width,height,colour) {
        drawing.append(makeSvg('rect',{x,y,width,height,fill:colour,stroke:colour,
          'stroke-width':1.4,'fill-opacity':0.36}));
      }
      const text = message => {
        drawing.setAttribute('aria-label',message);
        drawing.append(makeSvg('text',{x:155,y:94,'text-anchor':'middle',fill:'currentColor','font-size':12},message));
      };
      if (geometry) {
        if (geometry[1] === 'area') {
          rect(25,15,n*11,55,'#18a89e');
          text('Width '+n+' · height 5 · area '+5*n);
        } else {
          rect(20,15,110,55,'#18a89e');
          rect(20+n*11,15,110,55,'#dd754d');
          text('Offset '+n+' · '+(n===10?'edge contact':(n<10?'shared area '+(10-n)*5:'gap '+(n-10))));
        }
      } else if (blocks) {
        const name = blocks[1];
        const move = name==='thoraximagr' || name==='tbimagr';
        const start = 85 + (move ? 6*n : 0);
        const width = 66 + (name==='tbimagr' ? -6*n : name==='fracimagr' ? 6*n : 0);
        rect(85,7,66,66,'#18a89e');
        if(name==='vascimagr') {
          drawing.append(makeSvg('path',{d:'M85 7h66v66h-66V49h'+n*6+'V25H85Z',
            fill:'#dd754d',stroke:'#dd754d','fill-opacity':.38,'stroke-width':1.4}));
        } else rect(start,7,width,66,'#dd754d');
        text('One slice · step '+n+' · Dice '+data[index][1]);
      } else {
        const side = n*30;
        for (const i of [0,1]) for (const j of [0,1])
          rect(155 + (i-1)*side,40 + (j-1)*side,side,side,i===j?'#949ca4':'#18a89e');
        text('Square pixels · '+n+' mm per side · two foreground pixels');
      }
    }
    const paired = pairedView(control,names,data,show);
    const map = names.join(',') === 'Plane,Count,Mean,Median,Peak'
      ? mapControl(box,control,data,show) : null;
    const linked = names.join(',') === 'Key,X,Y,Z' ? linkedViews(control,data,show) : null;
    function show(j) {
      paired(j,delta);
      if (linked) linked(j);
      if (map) map(j);
      selected = j;
      shapes(j);
      slide.value = j;
      heading.textContent = names[0] + ' · ' + data[j][0];
      slide.setAttribute('aria-valuetext', data[j][0]);
      update.forEach(fn=>fn(j));
      rows.forEach((r,k)=>r.classList.toggle('is-chosen',j===k));
      out.textContent = (delta ? 'Change from first row. ' : '') +
        Array.from(panel.querySelectorAll('b'),(val,i)=>names[i+1]+' '+val.textContent).join(', ');
    }
    mode.addEventListener('click',()=>{
      delta=!delta;
      mode.textContent=delta?'Show values':'Show changes';
      hint.textContent=delta?'Differences from the first row. Each panel has its own scale.':'Select a row to compare values. Each panel has its own scale.';
      render(); show(selected);
    });
    const hint = element('p','example-hint','Select a row to compare values. Each panel has its own scale.');
    control.append(hint);
    slide.addEventListener('input',()=>show(+slide.value));
    reset.addEventListener('click',()=>{
      if(delta) mode.click();
      show(Math.floor(rows.length/2));
    });
    rows.forEach((r,j)=>r.addEventListener('click',()=>show(j)));
    render();show(selected);
    box.querySelector('.example-static').before(control);
    box.classList.add('has-controls');
  }
  function completionChart(root) {
    const grid = JSON.parse(root.dataset.lossGrid);
    const tools = element('div', 'completion-tools');
    const target = document.createElement('select');
    target.setAttribute('aria-label', 'Target power');
    for (const t of grid) target.add(new Option(t[0] + '% power', t[0]));
    target.value = '80';
    const rate = document.createElement('input');
    rate.type = 'range';
    rate.min = '0';
    rate.max = '30';
    rate.value = '10';
    rate.setAttribute('aria-label', 'Incomplete units in percent');
    const current = element('strong', 'completion-current');
    const reset = element('button', '', 'Reset scenario');
    reset.type = 'button';
    tools.append(target, current, reset);
    const draw = makeSvg('svg', {viewBox:'0 0 480 205',role:'img',
      'aria-label':'Starting units by percentage of incomplete observations. The same values are available with the slider and in the CSV.'});
    const result = element('div', 'completion-results');
    result.setAttribute('aria-live', 'polite');
    const cards = ['Expected count', '90% chance'].map((title,i) => {
      const card = element('div','completion-card');
      const value = element('strong','');
      const chance = element('small','');
      card.append(element('span','',title),value,chance);
      result.append(card);
      return {value, chance};
    });
    const caption = element('p', 'completion-caption');
    const host = root.querySelector('.completion-widget');
    host.append(tools,rate,caption,draw,result);
    const x = n => 56 + n * 12.95;
    function update() {
      const [power, minimum, groups, rows] = grid[target.selectedIndex];
      const j = Number(rate.value);
      current.textContent = rate.value + '% incomplete';
      rate.setAttribute('aria-valuetext',current.textContent);
      caption.textContent = 'Minimum complete units: ' + minimum + (groups > 1 ?
        ' (' + (minimum/groups) + ' per group across ' + groups + ' groups).' : '.');
      const top = Math.max(...rows.map(a=>Math.max(a[0],a[2])));
      const low = minimum;
      const y = n => 155 - (n - low) / Math.max(1,top - low) * 135;
      draw.replaceChildren();
      for (let n of [low,Math.round((low+top)/2),top]) {
        draw.append(makeSvg('line',{x1:x(0),x2:x(30),y1:y(n),y2:y(n),stroke:'currentColor',opacity:.23}));
        draw.append(makeSvg('text',{x:49,y:y(n)+7,'text-anchor':'end',fill:'currentColor','font-size':15},String(n)));
      }
      for (const tick of [0,5,10,15,20,25,30]) {
        draw.append(makeSvg('text',{x:x(tick),y:188,'text-anchor':'middle',fill:'currentColor','font-size':15},tick+'%'));
      }
      draw.append(makeSvg('line',{x1:x(j),x2:x(j),y1:10,y2:160,stroke:'currentColor','stroke-width':1.4,opacity:.65}));
      for (let i=0;i<2;++i) {
        const col = i*2;
        const path = rows.map((r,l)=>l===0?'M'+x(0)+' '+y(r[col]):'H'+x(l)+' V'+y(r[col])).join(' ');
        draw.append(makeSvg('path',{d:path,stroke:'var(--curve-'+i+')','stroke-width':3,
          'stroke-dasharray':i===1?'7 3':'none',fill:'none','stroke-linejoin':'round'}));
        draw.append(makeSvg('circle',{cx:x(j),cy:y(rows[j][col]),r:i===0?6:4,fill:'var(--curve-'+i+')',stroke:'currentColor','stroke-width':1}));
        cards[i].value.textContent = rows[j][col] + ' to start';
        cards[i].chance.textContent = (100*rows[j][col+1]).toFixed(1) + '% chance of reaching the minimum';
      }
    }
    const pick = e => {
      const box = draw.getBoundingClientRect();
      rate.value = String(Math.min(30,Math.max(0,Math.round(((e.clientX-box.left)*480/box.width-56)/12.95))));
      update();
    };
    draw.addEventListener('pointerdown', e => { draw.setPointerCapture(e.pointerId);pick(e); });
    draw.addEventListener('pointermove', e => { if (draw.hasPointerCapture(e.pointerId)) pick(e); });
    rate.addEventListener('input',update);
    target.addEventListener('change',update);
    reset.addEventListener('click',()=> {target.value='80';rate.value='10';update();});
    update();
  }
  document.querySelectorAll('.completion-experiment').forEach(completionChart);
  document.querySelectorAll('figure.example-lab').forEach(enhance);
})();
