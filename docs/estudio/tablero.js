// Tablero de juego basado en relojes de vuelo. Escalas gráficas de demostración.
class Tablero {
  constructor(canvas) {
    this.canvas=canvas;
    this.ctx=canvas.getContext("2d");
    this.layout=[
      ["fuel",129,142,90],["speed",330,128,108],["adi",566,122,114],
      ["alt",802,128,108],["compass",1003,142,90]
    ];
    this.base=document.createElement("canvas");
    this.base.width=2264; this.base.height=500;
    const c=this.base.getContext("2d");
    c.scale(2,2);
    this.chassis(c);
    for (const [type,x,y,r] of this.layout) {
      c.save(); c.translate(x,y); c.scale(r/100,r/100);
      this.case(c);
      if(type!=="adi" && type!=="compass") this.scale(c,type);
      c.restore();
    }
  }
  circle(c,r,color,x=0,y=0) {
    c.fillStyle=color;c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.fill();
  }
  line(c,color,w,...points) {
    c.beginPath();c.lineWidth=w;c.strokeStyle=color;
    for(let j=0;j<points.length;j+=2)c.lineTo(points[j],points[j+1]);
    c.stroke();
  }
  label(c,word,x,y,size,color="#f6eed8") {
    c.fillStyle=color;c.font="bold "+size+"px Arial,sans-serif";
    c.textAlign="center";c.textBaseline="middle";c.fillText(word,x,y);
  }
  gradient(c,y,...colors) {
    const g=c.createLinearGradient(-y*.4,-y,y*.4,y);
    colors.forEach((color,i)=>g.addColorStop(i/(colors.length-1),color));return g;
  }
  screw(c,x,y) {
    c.save();c.translate(x,y);
    this.circle(c,6,"#101111"); this.circle(c,4.6,this.gradient(c,5,"#a3a69a","#242728"));
    c.rotate((x*3+y)%9);
    this.line(c,"#161919",1.9,-3.7,0,3.7,0); c.restore();
  }
  chassis(c) {
    const edge=new Path2D("M0 250 L0 101 Q0 64 35 51 L193 35 L241 15 L440 15 L462 1 L670 1 L692 15 L891 15 L939 35 L1097 51 Q1132 64 1132 101 L1132 250Z");
    c.save();c.clip(edge);
    c.fillStyle=this.gradient(c,250,"#4a5051","#3b4141","#171b1c"); c.fill(edge);
    let seed=31;const rand=()=> (seed=seed*16807%2147483647)/2147483647;
    for(let i=0;i<50000;i++){
      c.fillStyle=rand()>.6?"#fcf0cd18":"#00000031";
      c.fillRect(rand()*1132,rand()*250,1.4,1.3);
    }
    for (const [w,col] of [[18,"#0f1416"],[8,"#757871"],[4,"#292e30"]]) {
      c.lineWidth=w; c.strokeStyle=col; c.stroke(edge);
    }
    for(const x of [222,444,688,910]){
      this.line(c,"#101314",2,x,48,x,250);this.line(c,"#555b58",1,x+2,53,x+2,250);
    }
    for(const x of [14,1118]) for(const y of [98,216]) this.screw(c,x,y);
    c.restore();
  }
  case(c) {
    const g=(...cols)=>this.gradient(c,95,...cols);
    c.shadowColor="#000b"; c.shadowBlur=11; c.shadowOffsetY=7;
    this.circle(c,99,g("#989b90","#33383b","#0b1012"));
    c.shadowColor="transparent";c.shadowOffsetY=0;
    this.circle(c,97,g("#303838","#0c1012","#20272b"));
    this.circle(c,91,g("#17191d","#393e3e","#737978"));
    this.circle(c,89,"#090d10");
    this.circle(c,84,g("#212528","#13181a","#0b0e12"));
    for(const x of [-80,80])for(const y of [-78,78])this.screw(c,x,y);
  }
  tick(c,deg,from,to,w,color="#e8e3cf"){
    c.save();c.rotate(deg*Math.PI/180);
    this.line(c,color,w,0,-from,0,-to);c.restore();
  }
  radialLabel(c,word,deg,r,size) {
    const a=deg*Math.PI/180;
    this.label(c,word,r*Math.sin(a),-r*Math.cos(a),size);
  }
  scale(c,type) {
    if(type==="fuel"){
      c.beginPath();c.arc(0,0,77,Math.PI*.76,Math.PI*1.06);c.strokeStyle="#b4553c";c.lineWidth=7;c.stroke();
      for(let i=0;i<=20;i++){
        const a=-135+i*13.5;
        this.tick(c,a,i%5===0?62:72,82,i%5===0?3.4:1.8);
        if(i%5===0)this.radialLabel(c,5*i,a,51,15);
      }
      this.label(c,"FUEL",0,25,14); this.label(c,"%",0,49,13);
    } else if(type==="speed"){
      for(let i=0;i<=60;i++){
        const a=-150+i*5;
        this.tick(c,a,i%5===0?65:74,82,i%5===0?3:1.6);
        if(i%10===0)this.radialLabel(c,i*10,a,51,14);
      }
      this.label(c,"KNOTS",0,30,13);
    } else {
      for(let i=0;i<50;i++){
        this.tick(c,i*7.2,i%5===0?65:73,82,i%5===0?3:1.5);
        if(i%5===0)this.radialLabel(c,i/5,i*7.2,53,18);
      }
      this.label(c,"ALT",0,-25,14);
      this.label(c,"FT",0,37,10);
    }
  }
  needle(c,a) {
    c.save(); c.rotate(a*Math.PI/180);
    c.shadowColor="#000"; c.shadowBlur=5; c.shadowOffsetX=3; c.shadowOffsetY=4;
    c.fillStyle="#f2eed9"; c.fill(new Path2D("M-3 17 L-3 -55 L-5 -55 L0 -80 L5 -55 L3 -55 L3 17Z"));
    c.fillStyle="#717066";c.fillRect(-5,11,10,9);
    c.restore();
    this.circle(c,9,"#101113");this.circle(c,6,this.gradient(c,6,"#a39d90","#232629"));this.circle(c,3,"#242523");
  }
  counter(c,v) {
    c.save(); c.fillStyle="#6d6d62"; c.fillRect(-29,10,58,21);
    const digits=String(Math.round(v)).padStart(4,"0");
    for(let i=0;i<4;i++) {
      c.fillStyle="#050708";c.fillRect(-28+i*14,11,13,19);
      this.label(c,digits[i],-21.5+i*14,21,17);
    }
    c.restore();
  }
  attitude(c,s){
    c.save();c.rotate(-s.bank);
    c.save(); c.translate(0,s.pitch*196);
    c.fillStyle=this.gradient(c,96,"#204358","#6b9aaa");
    c.fillRect(-100,-170,200,170);
    c.fillStyle=this.gradient(c,86,"#bd773d","#5b3724");c.fillRect(-100,0,200,160);
    this.line(c,"#efe7d2",3,-95,0,95,0);
    for(let i=-4;i<=4;i++) {
      if(i===0)continue;
      const y=i*17, l=i%2?14:26;
      this.line(c,"#f5f1df",2,-l,y,l,y);
      if(i%2===0)for(const x of [-39,39])this.label(c,Math.abs(i)*5,x,y,11);
    }
    c.restore();
    c.beginPath();c.arc(0,0,79,0,2*Math.PI);
    c.lineWidth=13;c.strokeStyle="#11171c";c.stroke();
    for(const a of [-60,-45,-30,-20,-10,0,10,20,30,45,60])this.tick(c,a,83,a%30?76:69,2.8);
    c.fillStyle="#fff1cb";c.fill(new Path2D("M-6 -70 H6 L0 -81 Z"));
    c.restore();
    for(const [w,col] of [[9,"#121314"],[5,"#ffb746"]]){
      for(const d of [-1,1])this.line(c,col,w,d*65,0,d*18,0,d*18,9);
    }
    this.circle(c,6,"#1b1d1b");this.circle(c,3.5,"#ffb746");
  }
  compass(c,s){
    c.save(); c.rotate(-s.heading*Math.PI/180);
    for(let i=0;i<72;i++){
      this.line(c,"#eee9d7",i%2?1.4:2.3,0,-81,0,i%2?-74:-68);
      if(i%6===0)this.label(c,["N",3,6,"E",12,15,"S",21,24,"W",30,33][i/6],0,-53,18);
      c.rotate(Math.PI/36);
    }
    c.restore();
    c.fillStyle="#ffbf5a";c.fill(new Path2D("M-6 -82 H6 L0 -65Z M0 -36 L4 -29 L4 -7 L31 3 V8 L4 5 L2 24 L12 30 V33 H-12 V30 L-2 24 L-4 5 L-31 8 V3 L-4 -7 L-4 -29Z"));
  }
  paint(s) {
    const c=this.ctx;
    c.setTransform(2,0,0,2,0,0); c.clearRect(0,0,1132,250);
    c.drawImage(this.base,0,0,1132,250);
    for(const [type,x,y,r] of this.layout) {
      c.save();c.translate(x,y);c.scale(r/100,r/100);
      c.beginPath();c.arc(0,0,84,0,Math.PI*2);c.clip();
      switch(type){
        case "adi": this.attitude(c,s);break;
        case "compass": this.compass(c,s);break;
        case "alt": this.counter(c,s.feet);this.needle(c,s.feet*.36);break;
        case "speed": this.needle(c,s.knots*.5-150);break;
        case "fuel": this.needle(c,s.reserve*2.7-135);break;
      }
      const glass=c.createRadialGradient(-14,-17,15,0,0,87);
      glass.addColorStop(0,"#c6d7e100");glass.addColorStop(.78,"#afc8d013");glass.addColorStop(1,"#03070dc9");
      this.circle(c,84,glass);
      c.fillStyle=this.gradient(c,68,"#ede7ca25","#bed9e400","#ffffff00");
      c.fill(new Path2D("M-90 -90 H90 V-59 Q12 -39 -85 42 Z"));
      c.restore();
    }
  }
}
