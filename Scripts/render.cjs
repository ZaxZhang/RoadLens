const { Resvg } = require('@resvg/resvg-js')
const fs=require('fs')
for(const [key,name,width] of [['Icon','AppIcon.appiconset',1024],['Mark','Mark.imageset',160],['NightRoad','NightRoad.imageset',2100]]){
 const render=new Resvg(fs.readFileSync('Scripts/'+key+'.svg'),{fitTo:{mode:'width',value:width}})
 fs.writeFileSync('RoadLens/Resources/Assets.xcassets/'+name+'/'+key+'.png',render.render().asPng())
}
