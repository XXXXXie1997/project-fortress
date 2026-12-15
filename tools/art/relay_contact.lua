-- Aseprite 1.3. Contact restored, hand-built pixel skyline in six depth planes.
local base=PROJECT_ROOT or app.fs.joinPath(app.fs.filePath(app.scriptPath),"../..")
local W,H=352,120
local scene=Sprite(W,H,ColorMode.RGB)
local rgb=app.pixelColor.rgba
local im,name
local seed=1215
local function rnd(n)
 seed=(1664525*seed+1013904223)%4294967296
 return (seed>>12)%n
end
local palette={}
local function color(hex)
 if palette[hex]==nil then
  palette[hex]=rgb(tonumber(hex:sub(1,2),16),tonumber(hex:sub(3,4),16),tonumber(hex:sub(5),16),255)
 end
 return palette[hex]
end
local function layer(id)
 if im then local l=scene:newLayer();l.name=name;scene:newCel(l,1,im) end
 name=id
 im=Image(W,H,ColorMode.RGB)
end
local function p(x,y,c)
 if x>=0 and y>=0 and x<W and y<H then im:putPixel(x,y,color(c)) end
end
local function b(x,y,w,h,c)
 for j=y,y+h-1 do for i=x,x+w-1 do p(i,j,c) end end
end
local function path(x,y,xx,yy,c)
 local m=math.max(1,math.abs(xx-x),math.abs(yy-y))
 for n=0,m do p(x+math.floor(.5+(xx-x)*n/m),y+math.floor(.5+(yy-y)*n/m),c) end
end
local function disk(x,y,r,c)
 for j=-r,r do
  local dx=math.floor(math.sqrt(r*r-j*j)+.25)
  b(x-dx,y+j,2*dx+1,1,c)
 end
end
local function cable(a,h,z,v,bow,c)
 for x=a,z do
  local t=(x-a)/(z-a)
  p(x,math.floor(h+(v-h)*t+4*t*(1-t)*bow+.5),c)
 end
end
local dark,iron,lit="101921","202e36","a87a59"
local coral,gold,bright="db6240","f89c58","ffe5a1"
layer("01   Ash and sunrise")
local sky={"324758","415464","51606c","666e74","817a77","998576","b19074","d69d72","eaad78","fac686","ffd497"}
for y=0,H-1 do
 for x=0,W-1 do
  local u=y*1.05-((x-211)/55)^2+2*math.sin(x*.045)+rnd(4)
  local n=math.max(1,math.min(#sky,1+math.floor(u/7)))
  p(x,y,sky[n])
 end
end
disk(209,54,17,"ffc282");disk(209,54,16,"ffe19b");disk(209,54,14,"ffe6ac")
-- Flat, wind-sheared cloud shelves, with a lit edge below each bank.
local function cloud(x,y,length,depth,shadow,light)
 for j=0,depth-1 do
  local start=x+rnd(math.max(2,length//5))-j*2
  local endx=x+length-rnd(math.max(2,length//5))-j*2
  b(start,y+j,endx-start,1,shadow)
  if j==depth-1 then
   b(start+rnd(9),y+j+1,(endx-start)//2,1,light)
   b(endx+3,y+j,2+rnd(11),1,shadow)
  end
 end
end
for i=1,31 do cloud(rnd(W+50)-30,rnd(18)-3,19+rnd(84),2+rnd(6),"455762","69757b") end
for i=1,18 do cloud(rnd(W+60)-24,22+rnd(14),12+rnd(65),1+rnd(4),"687079","a28a7b") end
for i=1,35 do cloud(rnd(W+30)-15,38+rnd(22),6+rnd(42),1+rnd(2),"af8973","e2a574") end
b(179,52,38,1,"e4a575");b(214,59,26,1,"f4b477")
for x=0,W-1 do
 local y=math.floor(65+math.sin(x*.026)*5+math.sin(x*.091)*2)+rnd(2)
 b(x,y,1,H-y,"af8270")
end
layer("02   Outer districts")
local function blocks(y,height,span,c,edge,depth)
 local x=-4
 while x<W do
  local wide=span+rnd(span+3)
  local roof=y-rnd(height)
  b(x,roof,wide,H-roof,c)
  b(x,roof,wide,1,edge)
  local side=x<209 and x+wide-2 or x
  b(side,roof,2,H-roof,edge)
  if rnd(3)==0 then b(x+2,roof-3,wide//2,3,c);b(x+4,roof-6-rnd(6),1,13,c) end
  if depth>0 then
   for yy=roof+3,H-2,4 do for xx=x+2,x+wide-3,3 do
    if rnd(6)~=0 then b(xx,yy,1+rnd(2),2,rnd(27)==0 and "e5ad70" or edge) end
   end end
  end
  x=x+wide+rnd(3)
 end
end
blocks(77,14,4,"976e66","c28b70",0)
blocks(87,21,7,"665862","8f6e69",1)
-- Skeleton of a crane near the wrecked high rises.
local function crane(x,y,c)
 b(x,y,3,42,c);b(x-13,y,43,2,c);b(x-13,y-2,6,4,c)
 path(x-10,y,x,y-8,c);path(x+1,y-8,x+25,y,c)
 b(x,y-9,2,11,c);b(x+19,y,1,11,c);b(x+18,y+11,3,1,c)
end
crane(273,55,"695260")
for i=0,1 do
 local x=152+i*12
 b(x,47+i*7,9,40,"63525b");b(x+7,47+i*7,2,40,"ad7862")
 for y=49+i*7,72,4 do b(x,y,7,1,"916963") end
 b(x+2,44+i*7,5,4,"63525b");b(x+3,41+i*7,1,4,"63525b")
end
layer("03   Service roofs")
blocks(98,25,11,"3b404e","59515a",1)
blocks(117,26,17,"252f3c","3a4149",1)
for _,x in ipairs({4,26,111,258,338}) do
 local top=47+rnd(31)
 b(x,top,5,65,"363a46");b(x+4,top,1,60,"7f5d56")
 for y=top,top+7,4 do b(x-1,y,7,2,"534953") end
 b(x,top-1,5,1,"272f3b")
end
local function building(x,y,w,c,rim)
 b(x,y,w,H-y,c);b(x-2,y,w+4,3,dark);b(x-1,y-1,w+3,1,rim)
 for xx=x+3,x+w-3,8 do
  b(xx,y+5,5,7,dark);b(xx,y+5,4,3,"43505a");b(xx,y+9,4,2,rnd(4)==0 and "e49b54" or iron)
 end
end
building(287,86,66,iron,"745858")
building(0,80,57,"293746","755654")
for y=0,2 do b(15,66+y*4,17,3,"35424a");b(16,66+y*4,3,3,"4b4a51");b(30,66+y*4,2,3,"715757") end
b(14,65,19,2,iron);b(21,62,7,3,iron);b(37,56,1,24,dark)
path(36,56,45,51,iron);path(37,56,42,59,iron)
for k=0,4 do b(282+k*13,74,1,12,dark) end
b(282,74,53,1,dark);b(282,79,53,1,dark)
layer("04   Mast, relays and aerials")
for _,x in ipairs({-43,14,191,261}) do path(86,20,x,114,"423c45") end
for y=18,105 do
 local width=2+math.floor((y-18)*.14)
 b(86-width,y,2,1,dark);b(85+width,y,2,1,iron);p(87+width,y,lit)
 p(83+width,y,dark)
end
for y=21,96,10 do
 local d=math.floor((y-18)*.14)+2
 path(86-d,y,86+d+1,y+10,dark)
 path(86+d,y,86-d-1,y+10,iron)
 b(86-d,y,2*d+1,1,iron)
end
b(85,8,2,26,dark);b(87,9,1,21,lit)
for _,a in ipairs({{29,8},{53,13},{83,18}}) do
 local y,d=a[1],a[2]
 b(86-d,y,2*d+1,3,dark);b(86,y,1+d,1,lit)
 b(86-d,y-5,2*d+1,1,iron)
 for i=-d,d,4 do b(86+i,y-5,1,5,dark) end
 b(86-d,y-1,2,1,coral)
end
b(80,15,2,13,iron);b(79,14,3,8,"283744")
b(92,12,1,17,dark);b(92,15,2,8,"b89875")
b(97,33,2,18,dark);b(96,32,3,12,iron);b(98,32,1,11,"c29b71")
for _,a in ipairs({{73,43,6},{96,69,7},{74,74,5}}) do
 local x,y,r=a[1],a[2],a[3]
 disk(x,y,r+1,dark);disk(x,y,r,"4b484c");disk(x-1,y,r-1,iron)
 path(x-r+2,y+r//2,x+r-2,y-r//2,lit)
 b(x,y-1,2,3,dark)
end
-- Illuminated service beacon.
for _,a in ipairs({{86,8},{99,50},{69,81}}) do
 local x,y=a[1],a[2]
 disk(x,y,3,"9e5648");disk(x,y,2,coral);disk(x,y,1,gold)
 b(x-5,y,11,1,gold);b(x-1,y,3,1,"fff4ce");p(x,y-1,bright)
end
layer("05   A few birds")
for _,a in ipairs({{161,28},{173,31},{180,25},{154,34},{137,33},{189,29}}) do
 local x,y=a[1],a[2]
 path(x-3,y-1,x,y+1,"343441");path(x,y+1,x+3,y-1,"343441")
end
layer("06   Power lines, signal station")
b(0,110,W,10,dark);b(0,109,W,1,"876450")
b(44,98,97,22,dark);b(45,96,97,2,iron);b(91,96,51,1,lit)
for x=51,131,18 do
 b(x,103,13,9,iron)
 for i=0,2 do b(x+2+i*3,104,2,4,rnd(4)==0 and "4a5154" or "c8834b") end
end
for x=141,273,18 do b(x,99,2,13,dark) end
b(141,99,132,2,dark);b(141,104,132,1,iron)
b(310,30,5,90,dark);b(313,31,1,67,"49393c")
for y=37,72,16 do
 b(297,y,31,3,dark);b(297,y,13,1,lit)
 path(301,y+3,311,y+9,dark);path(323,y+3,313,y+9,dark)
 for _,x in ipairs({299,305,320,325}) do
  b(x,y-5,2,5,iron);b(x-1,y-4,4,1,dark);b(x-1,y-2,4,1,dark)
 end
end
cable(97,35,299,34,36,iron);cable(97,38,305,50,34,iron)
cable(91,54,300,65,40,dark);cable(92,55,299,66,42,dark)
cable(325,33,402,2,12,dark);cable(320,50,360,49,5,dark)
cable(-12,28,80,21,23,dark);cable(-12,33,81,22,24,iron)
building(265,92,66,"19242b","a87853")
for x=272,313,12 do b(x,97,7,3,"f3b862");b(x,97,3,2,bright) end
b(256,106,96,14,"10181f")
for x=0,46,6 do b(x,100+rnd(11),5,14,dark) end
layer("end")
scene:deleteLayer(scene.layers[1])
local src=app.fs.joinPath(base,"assets/source/relay/contact.aseprite")
local out=app.fs.joinPath(base,"assets/runtime/relay/contact.png")
app.fs.makeAllDirectories(app.fs.filePath(src))
app.fs.makeAllDirectories(app.fs.filePath(out))
scene:saveAs(src)
scene:saveCopyAs(out)
print(src,out,#scene.layers)
