import trimesh as t, numpy as np, manifold3d as m,glob
P={}
for f in glob.glob('STL/*.stl'):
 a=t.load(f)
 print(f,round(a.volume/1000,3),a.is_volume,a.extents,len(a.split()))
 assert a.is_volume and len(a.split())==1
 a.export(f)
 P[f.split('/')[1][:-4]]=m.Manifold(m.Mesh(a.vertices.astype('f'),a.faces.astype('uint32')))
def cyl(r,h,x,y,z):return m.Manifold.cylinder(h,r,quality=32).translate((x,y,z))
for gap in [72,75,78,80]:
 jaw=P['jaw'].rotate((90,0,0)).translate((0,-13,gap-35))
 cradle=P['cradle'].translate((0,0,-40))
 assert (jaw^cradle).volume()<1e-5
 moving=jaw+cradle
 for x in [-24,24]:
  moving+=cyl(5,6,x,-19,gap-26)+cyl(2,110,x,-19,-46)+cyl(4.6,6,x,-19,-46)
 phone=m.Manifold.cube((150,10,gap-2),center=True).translate((0,-38,gap/2-35))
 assert (moving^phone).volume()<1e-5
 for i in range(-22,10):
  pose=(moving+phone).rotate((i,0,0)).translate((0,14,64))
  for base in ["tape"]:
   v=(pose^P[base]).volume()
   assert v<0.0001,(gap,i,base,v)
print('done')
