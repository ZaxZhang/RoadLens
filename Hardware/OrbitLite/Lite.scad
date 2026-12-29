// RoadLens Orbit Lite, adhesive only. Millimetres. Viewer at -Y.
part="assembly"; // tape, cradle, jaw, assembly
$fn=56;
module pad(w,d,h,y,z,r=2){
 translate([0,y,z]) linear_extrude(h) offset(r=r) square([w-2*r,d-2*r],center=true);
}
module axis(d,l){rotate([0,90,0]) cylinder(d=d,h=l,center=true);}
module tape(){
 difference(){
  union(){
   cylinder(d=72,h=2.6,$fn=120);
   for(s=[-1,1]) translate([s*11.75,0,0]){
    hull(){
     translate([0,14,64]) axis(17,5.5);
     translate([0,13,3]) cube([5.5,24,2],center=true);
    }
    hull(){
     translate([0,13,2.5]) cube([11,28,1],center=true);
     translate([0,13,10]) cube([5,22,1],center=true);
    }
    hull(){
     translate([0,-12,2.5]) cube([3,25,1],center=true);
     translate([0,4,18]) cube([3,2,1],center=true);
    }
   }
   for(y=[-12,22]) pad(25,3,3,y,2,1);
  }
  translate([0,14,64]) axis(5.6,40);
  hull(){
   translate([0,13,15]) axis(13,45);
   translate([0,14,49]) axis(9,45);
  }
 }
}
module cradle(){
 difference(){
  union(){
   pad(33,4,64,-30,-40,1.5);
   pad(60,10,5,-27,-40);
   pad(30,18,5,-37,-40);
   pad(30,3,9,-46.5,-40,1);
   for(s=[-1,1]) translate([s*24,0,0]) pad(12,16,10,-21,-40);
   hull(){
    axis(17,16);
    translate([0,-29,0]) cube([11,2,23],center=true);
   }
  }
  axis(5.6,42);
  hull(){
   translate([0,-13,0]) axis(8,36);
   translate([0,-21,0]) axis(11,36);
  }
  for(s=[-1,1]){
   translate([s*24,-19,-45]) cylinder(d=4.6,h=22);
   hull()for(z=[-27,16])translate([s*10.7,-30,z])rotate([90,0,0])cylinder(d=5,h=12,center=true);
  }
 }
}
module jaw(){
 difference(){
  union(){
   pad(60,10,5,-27,0);
   pad(30,18,4.5,-37,0);
   pad(30,3,8.5,-46.5,-4,1);
   for(s=[-1,1])translate([s*24,0,0])pad(12,16,9,-21,0);
  }
  for(s=[-1,1])translate([s*24,-19,-2])cylinder(d=4.8,h=14);
 }
}
if(part=="tape")tape();
if(part=="cradle")translate([0,0,40])cradle();
if(part=="jaw")translate([0,0,-13])rotate([-90,0,0])jaw();
if(part=="assembly"){
 tape();
 translate([0,14,64])rotate([-10,0,0]){
  cradle();
  translate([0,0,39])jaw();
  for(s=[-1,1])color("silver")translate([s*24,-19,-46])cylinder(d=4,h=110);
  %translate([0,-38,2])cube([150,10,72],center=true);
 }
}
