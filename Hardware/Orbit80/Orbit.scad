// RoadLens Orbit 80 • mm. Front = -Y. X along phone length.
part="assembly"; // assembly, tape, cup, cradle, jaw, knob, gauge
$fn=64;
gap=74; // raw jaw spacing including TWO edge pads
pitch=-10; // top moves away from screen viewer with negative rotation
stud=6.7;
depth=13; // bare pocket depth
module block(w,d,h,y,z,r=2){
 translate([0,y,z]) linear_extrude(h) offset(r=r) square([w-2*r,d-2*r],center=true);
}
module axle(d,l){rotate([0,90,0]) cylinder(d=d,h=l,center=true);}
module foot(cup){
 difference(){
  union(){
   cylinder(d=80,h=6,$fn=120);
   translate([0,0,6]) cylinder(d1=80,d2=76,h=2,$fn=120);
   for(s=[-1,1]) translate([s*13,14,0]) hull(){
    translate([0,0,69]) axle(21,8);
    translate([0,3,8]) cube([8,27,4],center=true);
   }
  }
  translate([0,14,69]) axle(5.6,50);
  if(cup) translate([0,0,-1]) cylinder(d=stud,h=11);
 }
}
module shelf(){
 block(62,12,6,-26,-41,3);
 block(34,depth+6,6,-32-depth/2,-41,3);
 block(34,3,10,-33.5-depth,-41,1);
}
module fixed(){
 difference(){
  union(){
   block(62,6,70,-29,-41);
   shelf();
   hull(){axle(22,16); translate([0,-27,0]) cube([16,3,30],center=true);}
   for(s=[-1,1]) translate([s*24,0,0]) block(13,17,13,-20,-41);
  }
  axle(5.6,40);
  for(s=[-1,1]) translate([s*24,-19,-45]) cylinder(d=4.6,h=25);
 }
}
module slider(){
 difference(){
  union(){
   block(62,21,7,-22,0,3);
   block(34,depth+6,6,-32-depth/2,0,3);
   block(34,3,10,-33.5-depth,-4,1);
   for(s=[-1,1]) translate([s*24,0,0]) block(14,15,13,-19,0);
  }
  for(s=[-1,1]) translate([s*24,-19,-1]) cylinder(d=4.8,h=20);
 }
}
module knob(){
 difference(){
  cylinder(d=18,h=8);
  for(i=[0:11]) rotate([0,0,i*30]) translate([9.5,0,-1]) cylinder(d=2.6,h=10);
  translate([0,0,-1]) cylinder(d=4.8,h=10);
  translate([0,0,4.5]) cylinder(d=7.35/cos(30),h=5,$fn=6);
 }
}
module gauge(){
 difference(){
  block(34,14,5,0,0);
  for(i=[0:2]) translate([11*(i-1),0,-1]) cylinder(d=[4.6,5.6,stud][i],h=7);
 }
}
module moving(){
 color("#23465a") fixed();
 color("#30898a") translate([0,0,gap-35]) slider();
 for(s=[-1,1]) translate([s*24,-19,0]){
  color("silver") translate([0,0,-47]) cylinder(d=4,h=115);
  color("#344455") translate([0,0,gap-21]) knob();
 }
 %translate([0,-38,-35+gap/2]) cube([150,9,gap-2],center=true);
}
if(part=="tape") foot(false);
if(part=="cup") foot(true);
if(part=="cradle") translate([0,0,41]) fixed();
if(part=="jaw") translate([0,0, -11.5]) rotate([-90,0,0]) slider();
if(part=="knob") knob();
if(part=="gauge") gauge();
if(part=="assembly"){
 color("#23465a") foot(true);
 translate([0,14,69]) rotate([pitch,0,0]) moving();
 color("silver") translate([0,14,69]) axle(5,45);
}
