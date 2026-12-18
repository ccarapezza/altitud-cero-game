// Estudio visual de persecución. Sistema local en metros, +Z hacia la nariz.
class Vuelo {
  constructor(canvas) {
    this.canvas = canvas;
    this.ctx = canvas.getContext("2d", {alpha:false});
    this.sky = new Image();
    this.sky.src = "estudio/cielo.png";
    this.sea = this.waveTexture();
  }

  // Textura periódica de crestas para muestrear sobre el plano del mar.
  waveTexture() {
    const tile = document.createElement("canvas");
    tile.width = tile.height = 1024;
    const ctx = tile.getContext("2d");
    let seed = 82;
    const rand = () => (seed = seed * 16807 % 2147483647) / 2147483647;
    ctx.fillStyle = "#3b5264";
    ctx.fillRect(0,0,1024,1024);
    for (let i=0; i<19000; i++) {
      const x = rand()*1024, y = rand()*1024;
      const scale = i < 2000 ? 1 : .4;
      const w = (16+rand()*105)*scale, h = (1+rand()*11)*scale;
      const light = rand();
      ctx.fillStyle = light>.989 ? "#dae0d9ad" : light>.94 ? "#adbec77a" :
        light>.55 ? "#89a6bb38" : "#13283950";
      const k = (.5-rand())*w*.18;
      const p = new Path2D();
      p.moveTo(x,y);
      p.lineTo(x+w*.34,y+k*.42-h*.5);
      p.lineTo(x+w*.51,y+k*.5-h);
      p.lineTo(x+w,y+k);
      p.lineTo(x+w*.55,y+k*.57+h*.25);
      p.closePath();
      for (const a of x+w>1024 ? [0,-1024] : [0]) {
        for (const b of y<30 ? [0,1024] : y>994 ? [0,-1024] : [0]) {
          ctx.setTransform(1,0,0,1,a,b);
          ctx.fill(p);
        }
      }
    }
    return tile;
  }

  // La misma trayectoria alimenta la cámara, la actitud del modelo y los relojes.
  sample(t, reserve) {
    const {sin,cos,exp,atan,PI} = Math;
    const a = exp(-t/5.8);
    const alt = 35 + 119*a + 9*cos(.64*t) + 2*cos(1.42*t);
    const climb = -119*a/5.8 - 5.76*sin(.64*t) - 2.84*sin(1.42*t);
    const speed = 164 + 32*(1-a) + 8*sin(.38*t-.4);
    const bank = .35*sin(.54*t+.5) - .15*cos(.97*t) + .095*sin(.18*t);
    const pitch = atan(climb/speed);
    return {t,alt,climb,knots:speed*1.94384,feet:alt/.3048,reserve,
      pitch,bank,heading:112 - 1.85*cos(.54*t+.5) - .45*sin(.97*t) - 1.5*cos(.18*t),
      distance:196*t - 32*5.8*(1-a) + 8/.38*(cos(.4)-cos(.38*t-.4))};
  }

  paint(s) {
    const {canvas, ctx:c} = this;
    const scale = Math.min(1.7,window.devicePixelRatio || 1);
    const w = Math.min(1920,Math.round(canvas.clientWidth*scale));
    if (!w) return;
    const h = Math.round(w*canvas.clientHeight/canvas.clientWidth);
    if (w!==canvas.width || h!==canvas.height) { canvas.width=w; canvas.height=h; }
    c.resetTransform();
    const aspect = w/h;
    const {t,bank,pitch} = s;
    const horizon = h*(.371 + pitch*.45 + .004*Math.sin(t*2));
    const sway = w*(.018*Math.sin(.24*t)-.066*bank);
    const skyWidth = Math.max(w*1.17,h*2.06);
    c.save();
    c.translate(w/2,horizon);
    c.rotate(-bank*.15);
    if (this.sky.naturalWidth) {
      c.drawImage(this.sky,-skyWidth/2+sway,-skyWidth*731/1774,skyWidth,skyWidth/2);
    } else {
      c.fillStyle = "#9caaaf"; c.fillRect(-w,-h,2*w,h*2);
    }
    this.water(c,s,w,h,-skyWidth*.272+sway);
    this.merchant(c,s,w,h);
    c.restore();
    c.save();
    c.translate(w*(.5+bank*.067),h*(.526+.015*Math.sin(t*.92)));
    const size = Math.min(w*.043,h*.071);
    c.scale(size,size);
    this.aircraft(c,s);
    c.restore();
    const shade=c.createRadialGradient(w*.5,h*.43,h*.18,w*.5,h*.43,h*.6*aspect);
    shade.addColorStop(0,"#0f192400"); shade.addColorStop(1,"#0d172779");
    c.fillStyle=shade; c.fillRect(0,0,w,h);
  }

  water(c,s,w,h,sun) {
    const {t,alt,distance} = s;
    const length = w*.57;
    const fog = c.createLinearGradient(0,0,0,h*.53);
    fog.addColorStop(0,"#68717e");
    fog.addColorStop(.17,"#566574");
    fog.addColorStop(1,"#243d50");
    c.fillStyle=fog; c.fillRect(-length,-1,length*2,h);
    // Cada franja representa una distancia diferente. Al bajar, aumenta el flujo óptico.
    const focal = h*1.02;
    const row = Math.max(1,Math.round(h/560));
    for(let y=2; y<h*.82; y+=row) {
      const depth=(alt+6)*focal/y;
      const width = Math.min(1024, 5.2*length*depth/focal);
      const x0 = (1024-width)/2 + Math.sin(.36*t)*Math.min(65,(1024-width)*.42);
      const z = ((depth+distance)*2.6)%1024;
      const blur = Math.min(72, (alt+6)*focal*row*2.6/(y*y)+1.6);
      c.globalAlpha = Math.min(.91,y/(h*.32));
      c.drawImage(this.sea,x0,Math.max(0,1024-z-blur),width,blur,-length,y,length*2,row+.5);
    }
    c.globalAlpha=1;
    const glow=c.createRadialGradient(sun,0,1,sun,0,h*.54);
    glow.addColorStop(0,"#ffdb9abe"); glow.addColorStop(.23,"#ffdb9a46"); glow.addColorStop(1,"#ffdb9a00");
    c.save(); c.scale(.57,1); c.translate(sun*(1/.57-1),0);
    c.fillStyle=glow; c.fillRect(sun-h,0,2*h,h); c.restore();
    // Olas en el espacio del mundo. Reflejos de luz sobre el oleaje.
    for(let i=1;i<=570;i++){
      const z = 1350-(distance+i*47.113)%1350;
      const u = focal/(z+5);
      const y = (alt+6)*u;
      if(y>h*.79) continue;
      const x = (Math.sin(i*42.54)*420+18*Math.sin(.19*t))*u;
      if(Math.abs(x)>length) continue;
      const sunlit = Math.abs(x-sun)<h*(.07+.28*y/h);
      c.globalAlpha=Math.min(.53,y/h*.96)*(.6+.4*Math.cos(2.4*t+i));
      c.fillStyle = sunlit ? "#ffdfaa" : "#cfdae0";
      c.beginPath();
      c.moveTo(x,y); c.lineTo(x+u*4,y-u*.53); c.lineTo(x+u*11,y+u*.24);
      c.lineTo(x+u*5,y+u*.35); c.closePath();c.fill();
    }
    c.globalAlpha=1;
  }

  // Silueta civil de referencia. La distancia queda acotada durante la espera del informe.
  merchant(c,s,w,h) {
    const depth=950+3400*Math.exp(-s.distance/2000);
    const k=h*1.22/depth;
    c.save();
    c.translate(w*.208+110*k+Math.sin(s.t*.27)*w*.022,(s.alt+6)*k);
    c.scale(k,k);
    c.globalAlpha=Math.min(.87,.09+s.t*.043);
    c.fillStyle="#d3d6ce88";
    c.fill(new Path2D("M-94 -1 L-248 6 L-50 3 L86 2 L98 -1Z"));
    c.fillStyle="#262e36";
    c.fill(new Path2D("M-95 -16 L34 -15 L77 -20 L99 -21 L86 0 L-84 0Z"));
    c.fillStyle="#894b38";
    c.fillRect(-86,-4,172,4);
    c.fillStyle="#d5ccb3";
    c.fillRect(-73,-34,34,18); c.fillRect(-63,-39,22,6);
    c.fillStyle="#333a40";
    c.fillRect(-67,-46,9,12); c.fillRect(-64,-32,24,3);
    for(const x of [-24,17,58]) {
      c.fillRect(x,-40,2.4,25);
      c.strokeStyle="#32373d";c.lineWidth=1.4;
      c.beginPath();c.moveTo(x,-34);c.lineTo(x+17,-16);c.stroke();
    }
    c.restore();
  }

  aircraft(c,s) {
    const {t,bank,pitch}=s;
    const {sin,cos,PI}=Math;
    const roll=bank*.85, yaw=-.19*sin(.44*t)-bank*.19, view=.28+pitch*.23;
    // Malla de secciones, alas y cola. Rotación local seguida de proyección perspectiva.
    function project([x,y,z]){
      const a=x*cos(roll)+y*sin(roll), b=y*cos(roll)-x*sin(roll);
      const u=a*cos(yaw)+z*sin(yaw), v=z*cos(yaw)-a*sin(yaw);
      const f=23/(23+v*cos(view)-b*sin(view));
      return [f*u,-f*(b*cos(view)+v*sin(view))];
    }
    function path(points){
      c.beginPath();
      points.forEach((p,i)=>i?c.lineTo(...project(p)):c.moveTo(...project(p)));
    }
    function poly(fill,...pts){
      path(pts); c.closePath(); c.fillStyle=fill; c.fill();
      c.strokeStyle=fill; c.lineWidth=.012; c.stroke();
    }
    function line(color,width,...pts){
      path(pts); c.strokeStyle=color; c.lineWidth=width;c.stroke();
    }
    const olive="#777452", sand="#b0905c", metal="#3e443c", seam="#302f2877";
    // La cabina acristalada y el fuselaje son anillos elípticos.
    function shell(rings,palette){
      const n=palette.length;
      const point=([z,r,h,cy],i)=>[r*cos(2*PI*i/n),cy+h*sin(2*PI*i/n),z];
      for(let j=1;j<rings.length;j++){
        const prev=rings[j-1], next=rings[j];
        for(let i=n/2;i<n*1.5;i++){
          const k=(i+n/4)%n;
          poly(palette[k],point(prev,k),point(prev,k+1),point(next,k+1),point(next,k));
        }
        if(j%2===0) line(seam,.018,...Array.from({length:n/2+1},(_,i)=>point(next,i)));
      }
    }
    const skin=["#776d52","#8f845d","#9a895a","#b59d6c","#a89461","#b59e6b","#8a8060","#786b53",
      "#545443","#525143","#484639","#323731","#282e2e","#282a2c","#373935","#4a483b"];
    shell([[6,.04,.04,0],[5.3,.41,.43,0],[4,.57,.57,.04],[2.6,.63,.69,.03],[1,.76,.81,0]],skin);
    shell([[4.9,.02,.09,.47],[4.2,.32,.45,.57],[3.6,.43,.56,.62],[2.6,.44,.54,.62],[1.9,.37,.26,.68],[1.36,.07,.08,.76]],
      ["#384650","#58656a","#80919a","#afc1c5","#dbe2da","#99aeb5","#8fa6b2","#667d89",
        "#465e68","#334551","#3d4952","#242e31","#1f2528","#192124","#233541","#2d3c44"]);
    for (const d of [-1,1]){
      const wing=(x,z,y=0)=>[x*d,-.31+x*.052+y,z];
      poly(olive,wing(.48,2.5),wing(4.03,-1.06),wing(4.22,-1.47),wing(4.12,-2.22),wing(.46,-2.3));
      poly(sand,wing(1.18,1.8),wing(2.12,.83),wing(1.98,.02),wing(2.25,-.84),
        wing(1.41,-1.49),wing(1.19,-2.24),wing(.56,-2.29),wing(.61,-.48));
      poly("#a58b60",wing(2.5,.45),wing(3.73,-.77),wing(3.18,-1.22),wing(2.94,-2.22),wing(2.06,-2.22),wing(2.59,-.68));
      poly("#5d6048",wing(.64,-2.29),wing(4.12,-2.22),wing(4.05,-1.68),wing(.6,-1.74));
      line("#debf88",.032,wing(.6,2.32),wing(3.98,-1.03));
      line(metal,.048,wing(.7,-2.3),wing(4.1,-2.22),wing(4.2,-1.45));
      line(seam,.025,wing(.7,-1.75),wing(4.08,-1.68));
      for(let x=1;x<4;x+=.74)line(seam,.018,wing(x,2.88-x),wing(x,-2.25));
      for(const [r,color] of [[.47,"#6094a9"],[.315,"#e2ddd0"],[.145,"#55859b"]]){
        poly(color,...Array.from({length:24},(_,i)=>wing(3.05+r*cos(PI*i/12),-1.01+r*sin(PI*i/12),.025)));
      }
      line(d<0?"#ff7360":"#a2edbd",.057,wing(4.18,-1.57),wing(4.16,-1.83));
    }
    shell([[1.04,.76,.81,0],[.25,.8,.88,.01],[-1.3,.8,.87,.03],[-2.3,.71,.8,.06],
      [-3.7,.55,.62,.06],[-4.36,.48,.52,.02]],skin.map((v,i)=>i<8?["#534f38","#636044",olive,"#918764","#8b8058","#a79b77","#77754f","#51553f"][i]:v));
    shell([[-4.36,.485,.52,.02],[-4.55,.49,.51,.02],[-4.81,.445,.45,.02]],
      ["#373b3b","#5a5a50","#737365","#929383","#a6a18e","#75766b","#757564","#444747",
       "#272927","#272727","#222526","#222222","#1b1c1f","#1a1c20","#1e2222","#253030"]);
    for(const [r,color] of [[.447,"#978e7c"],[.415,"#232629"],[.35,"#111315"],[.235,"#221f20"],[.175,"#150f0b"]]){
      poly(color,...Array.from({length:32},(_,i)=>[r*cos(PI*i/16),.02+r*sin(PI*i/16),-4.82]));
    }
    for(const d of [-1,1]){
      const tail=(x,z)=>[x*d,.78+x*.08,z];
      poly(olive,tail(.04,-3.45),tail(1.85,-4.77),tail(1.85,-5.23),tail(0,-5.02));
      poly("#9e855a",tail(.3,-3.73),tail(.94,-4.14),tail(.69,-4.87),tail(.02,-4.6));
      line(metal,.032,tail(.04,-4.82),tail(1.85,-5.05));
      line("#383c33",.045,tail(.02,-5.02),tail(1.85,-5.23));
    }
    const side=yaw<0?1:-1;
    const fin=(y,z,k=1)=>[side*k*(.113-.028*y),y,z];
    poly("#434735",fin(.45,-2),fin(2.57,-4.53),fin(2.57,-5.14),fin(.55,-4.96));
    for(const k of [1,-1]){
      poly(k===side?"#968052":olive,fin(.46,-1.75,k),fin(2.57,-4.53,k),fin(2.57,-5.14,k),fin(.48,-4.96,k));
      for(let j=0;j<3;j++){
        const y=1.4+.26*j;
        poly(j===1?"#ded9c4":"#79aec4",fin(y,-2.95-.334*j,k),fin(y+.26,-3.284-.334*j,k),fin(y+.26,-5.06,k),fin(y,-5.06,k));
      }
    }
    poly("#54503d",fin(.46,-4.96),fin(2.57,-5.14),fin(2.57,-5.14,-1),fin(.46,-4.96,-1));
    line("#b8aa8c",.022,fin(2.56,-5.14),fin(.89,-5));
  }
}
