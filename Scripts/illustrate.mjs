// Original vector artwork for the standby view and logo. Run from the project root.
import { writeFileSync as save } from 'node:fs'
const dir = 'RoadLens/Resources/Assets.xcassets'
const gradient=(id,colors,x=0,y=1)=>'<linearGradient id="'+id+'" x2="'+x+'" y2="'+y+'">'+colors.map((color,i)=>'<stop offset="'+i/(colors.length-1)+'" stop-color="'+color+'"/>').join('')+'</linearGradient>'
const wrap=(w,h,body)=>`<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${body}</svg>`
const mark=`<defs>${gradient('ink',['#a4fff6','#48edda','#17bddb'],0.5,1)}</defs>
<path d="M82 728 A 482 482 0 1 1 942 728 L858 679 A386 386 0 1 0 166 679Z" fill="url(#ink)"/>
<path d="M91 928 L421 334 Q438 308 465 304 L305 928 Z M933 928 L603 334 Q586 308 559 304 L719 928 Z" fill="url(#ink)"/>
<path fill="#edffff" d="M504 355 H520 L525 425 H499Z M496 492 H528 L534 610 H490Z M482 708 H542 L553 928 H471Z"/>`
save('Scripts/Mark.svg',wrap(1024,1024,mark))
save('Scripts/Icon.svg',wrap(1024,1024,`<defs>${gradient('night',['#143750','#061020'],0.3,1)}</defs><rect width="1024" height="1024" fill="url(#night)"/><g transform="translate(127 133) scale(.75)">${mark}</g>`))
let seed=136
const rand=()=>((seed=(seed*16807)%2147483647)/2147483647)
let city=''
for(let i=0;i<168;i++){
 const x=rand()*1600-50,y=rand()*246,r=rand()*1.7
 city+=`<circle cx="${x}" cy="${y}" r="${r}" fill="white" opacity="${rand()*.5}"/>`
}
city+='<circle cx="1075" cy="193" r="34" fill="#fff8e2"/><circle cx="1075" cy="193" r="62" filter="url(#soft)" fill="#ffe9aa" opacity=".35"/>'
for(let z=0;z<3;z++){
 let points='-20,460'
 for(let x=-20;x<=1520;x+=17)points+=' '+x+','+(365+z*24+42*Math.sin(x/162+z)-rand()*18)
 city+='<polygon points="'+points+' 1520,460" fill="'+['#727fa1','#445778','#2b405b'][z]+'" opacity=".56"/>'
}
for(let z=0;z<3;z++){
 for(let x=-20;x<1510;){
 const w=Math.ceil(9+rand()*29),h=Math.floor(22+rand()*(54+Math.abs(x-750)*.18)*(1-z*.18)),y=447-h
 city+=`<g fill="${['#364c70','#213657','#10233e'][z]}"><rect x="${x}" y="${y}" width="${w}" height="${h}"/><rect x="${x+3}" y="${y-5}" width="${w/2}" height="8"/></g>`
 if(h>125) city+=`<path d="M${x+w/2} ${y}v-27" stroke="#283c59" stroke-width="2"/><circle cx="${x+w/2}" cy="${y-27}" r="1.7" fill="#ff835a"/>`
 for(let row=y+6;row<440;row+=7) for(let col=x+3;col<x+w-3;col+=6)
 if(rand()<.34)city+=`<rect x="${col}" y="${row}" width="3" height="2" fill="${rand()>.7?'#ffd79d':'#90c6ec'}" opacity="${.25+rand()*.65}"/>`
 x+=w+rand()*11
 }}
let side=''
for(let i=1;i<12;i++){
 let t=1.58**(i-10)
 side+=`<g transform="translate(${747-t*660} ${442+t*83}) scale(${t})"><path d="M-5 0L-2 -312 Q-1 -350 50 -352L105 -352L105 -346L52 -345Q5 -344 5 -311L6 0" fill="#182337"/><path d="M52 -347H113" stroke="#fffbd3" stroke-width="8"/><ellipse cx="78" cy="-344" rx="58" ry="25" fill="#ffcf87" opacity=".43" filter="url(#soft)"/></g>`
}
side+='<path d="M0 470L752 439L0 530Z" fill="#11223a"/><path d="M0 470L750 440L0 487" fill="#8696b4"/><path d="M0 497L750 441L0 512" fill="#53657e"/>'
for(let i=1;i<11;i++){
 let t=1.48**(i-10)
 side+=`<path d="M${750-742*t} ${440+40*t}v${44*t}" stroke="#17273c" stroke-width="${16*t}"/><circle cx="${750-742*t}" cy="${440+49*t}" r="${6*t}" fill="#ffce91"/>`
}
side+='<path d="M0 548L750 440L0 560" fill="#ffcd96"/>'
for(let i=0;i<8;i++){
 let t=1.84**(i-7),x=750-t*1100,y=440+t*375
 side+=`<path d="M${x} ${y}l${t*380} ${-129*t}l${t*13} 0l${-367*t} ${129*t}" fill="#e6f4ff" opacity=".75"/>`
}
side+='<path d="M747 442L208 900H166Z" fill="#2ff7e3" filter="url(#blur)"/><path d="M749 442L198 900H185Z" fill="#a0fff9"/><path d="M741 451L242 900H214Z" fill="#18eade" opacity=".46"/>'
const halfCar=`<rect x="-178" y="-42" width="45" height="50" rx="11" fill="#070912"/>
<path d="M0 -206 Q-103 -206 -126 -183 L-154 -124 Q-195 -104 -184 -55 L-177 -18 Q-165 0 -100 0 H2" fill="url(#metal)"/>
<path d="M-146 -136L-162 -147Q-176 -149 -190 -143Q-195 -125 -157 -127L-150 -120" fill="#b7d0e2"/>
<path d="M-190 -138L-160 -137L-149 -127L-150 -121L-189 -131Z" fill="#263d53"/>
<path d="M-153 -125L-122 -181Q-103 -202 1 -201V-119Z" fill="#edfaff"/>
<path d="M-134 -132L-113 -177Q-99 -194 2 -193V-127Z" fill="url(#glass)"/>
<path d="M-158 -87Q-147 -110 -152 -123L-140 -132L-155 -175L-169 -152L-178 -137Z" fill="#d5edfc" opacity=".09"/>
<path d="M-173 -106Q-118 -128 -120 -128L2 -125V-93Z" fill="#fcffff"/>
<path d="M-185 -107L-112 -98L1 -93V-67L-113 -69L-182 -81Z" fill="#101829"/>
<path d="M-181 -102L-112 -94L1 -90V-84L-120 -87L-145 -90L-133 -82L-161 -86Z" fill="#ff1643" filter="url(#blur)"/>
<path d="M-181 -102L-112 -94L1 -90V-84L-120 -87L-145 -90L-133 -82L-161 -86Z" fill="#ff2547"/>
<path d="M-172 -99L-108 -92L1 -89" stroke="#ffd1bd" stroke-width="2.2" fill="none"/>
<path d="M-184 -78Q-166 -55 -130 -52Q-128 -30 -90 -25L-170 -30L-184 -51Z" fill="#415571"/>
<path d="M-174 -33Q-162 -48 -135 -37Q-88 -23 2 -27V-1H-135Q-172 -6 -174 -33" fill="#0e1624"/>
<path d="M-170 -34L-133 -30" stroke="#ff353a" stroke-width="4"/>
<path d="M-165 -17Q-130 -13 -94 -12L-108 -4L-146 -8Z" fill="#69788a"/>
<path d="M-130 -125L-107 -176L-44 -184Z" fill="#abcce5" opacity=".16"/>`
let svg=`<defs>
${gradient('sky',['#061124','#192f56','#48659b','#e6a8a2','#ffcfac'])}
${gradient('street',['#485675','#212e46','#101b2c','#09121f'])}
${gradient('metal',['#88a3bd','#e8f7ff','#7794ad','#f8fbff','#879bb1','#607993','#a8bfd2','#526986','#33465c'])}
${gradient('glass',['#071321','#324767','#0a1729'])}
${gradient('cyan',['#aafcff','#29b4c9','#1c869c','#0a2336'])}
<filter id="blur" x="-70%" y="-70%" width="240%" height="240%"><feGaussianBlur stdDeviation="7"/></filter>
<filter id="soft" x="-100%" y="-100%" width="300%" height="300%"><feGaussianBlur stdDeviation="22"/></filter>
<g id="side">${side}</g><g id="half">${halfCar}</g>
<g id="car"><ellipse cy="5" rx="218" ry="27" fill="#050a12" opacity=".8" filter="url(#blur)"/><use xlink:href="#half"/><use xlink:href="#half" transform="scale(-1 1)"/>
<path d="M-119 -187Q-95 -206 0 -206T119 -187Q0 -201 -119 -187" fill="#182030"/>
<path d="M-38 -193H38" stroke="#ff3140" stroke-width="4"/>
<rect x="-38" y="-62" width="76" height="24" fill="#121c2c" rx="5"/><rect x="-29" y="-53" width="58" height="5" fill="#6a8aa6" rx="2"/>
<circle cy="-87" r="12" fill="#182439"/><path d="M-6 -82L0 -93L6 -82L0 -86Z" fill="#69f7ec"/></g></defs>
<rect width="1500" height="462" fill="url(#sky)"/>${city}
<rect y="440" width="1500" height="460" fill="url(#street)"/>
<path d="M750 438L180 900H1320Z" fill="url(#cyan)" opacity=".59"/>
<use xlink:href="#side"/><use xlink:href="#side" transform="translate(1500) scale(-1 1)"/>
<use xlink:href="#car" transform="translate(410 516) scale(.31)"/>
<use xlink:href="#car" transform="translate(965 488) scale(.205)"/>
<g fill="none" stroke="#88fdf5" opacity=".72"><path d="M632 562L750 547L868 562" stroke-width="6"/><path d="M674 530L750 521L826 530" stroke-width="4"/><path d="M700 508L750 500L800 508" stroke-width="3"/></g>
<use xlink:href="#car" transform="translate(750 718) scale(.78)"/>`
save('Scripts/NightRoad.svg',wrap(1500,900,svg))
for(const [key,name,scale] of [['Icon','AppIcon.appiconset',1],['Mark','Mark.imageset',1],['NightRoad','NightRoad.imageset',1]]){
 const files=[{filename:key+'.png',idiom:'universal',...(key=='Icon'?{platform:'ios',size:'1024x1024'}:{scale:'1x'})}]
 save(dir+'/'+name+'/Contents.json',JSON.stringify({images:files,info:{author:'xcode',version:1}}))
}
save(dir+'/Contents.json',JSON.stringify({info:{author:'xcode',version:1}}))
