-- Relay HUD. Hand-pixelled 24px field symbols, one editable layer per tile.
local base=PROJECT_ROOT or app.fs.joinPath(app.fs.filePath(app.scriptPath),"../..")
local sheet=Sprite(192,72,ColorMode.RGB)
local c={}
for key,h in pairs({
 k="08131c",d="172c39",s="344f5d",m="658491",l="96b7bb",i="c4dad5",w="fff3cc",
 r="6b3929",o="ad5c32",a="f29440",y="ffcd65",p="ffe9a1",
 t="134451",u="227583",v="42aca7",b="76dfc9",f="b8ffe1",
 g="365444",h="78904f",j="c0d376",q="913940",x="e65d53",z="ffa17b"
}) do
 c[key]=app.pixelColor.rgba(tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5),16),255)
end
local im=Image(24,24,ColorMode.RGB)
local function p(x,y,k)
 if x>=1 and y>=1 and x<=22 and y<=22 then im:putPixel(x,y,c[k]) end
end
local function b(x,y,w,h,k)
 for j=y,y+h-1 do for i=x,x+w-1 do p(i,j,k) end end
end
local function l(x,y,X,Y,k,w)
 local steps=math.max(1,math.abs(X-x),math.abs(Y-y))
 w=w or 1
 for n=0,steps do
  b(math.floor(x+.5+n*(X-x)/steps)-w//2,math.floor(y+.5+n*(Y-y)/steps)-w//2,w,w,k)
 end
end
local function disk(x,y,r,k)
 for j=-r,r do for i=-r,r do if i*i+j*j<=r*r+.2*r then p(x+i,y+j,k) end end end
end
local function plate(x,y,w,h,body,edge,shadow)
 b(x,y,w,h,shadow);b(x,y,w-1,h-1,body);b(x+1,y,w-2,1,edge);b(x,y+1,1,h-3,edge)
end
local function cross(x,y,k)
 b(x-1,y-4,3,9,k);b(x-4,y-1,9,3,k)
end
local function finish(n,name)
 local tile=Image(24,24,ColorMode.RGB)
 for y=0,23 do for x=0,23 do
  local value=im:getPixel(x,y)
  if value~=0 then tile:putPixel(x,y,value)
  else
   for _,dir in ipairs({{-1,0},{1,0},{0,-1},{0,1}}) do
    local i,j=x+dir[1],y+dir[2]
    if i>=0 and j>=0 and i<24 and j<24 and im:getPixel(i,j)~=0 then tile:putPixel(x,y,c.k);break end
   end
  end
 end end
 local layer=sheet:newLayer();layer.name=name
 sheet:newCel(layer,1,tile,Point(n%8*24,n//8*24));im=Image(24,24,ColorMode.RGB)
end
-- Canvas rucksack, side pouches and leather lash tabs.
plate(8,2,8,6,"m","i","d");b(10,4,4,3,"k")
plate(2,10,20,10,"o","a","r");plate(4,6,16,15,"g","h","d")
plate(5,5,14,8,"h","j","g");plate(6,13,12,7,"o","y","r")
for _,x in ipairs({7,15}) do b(x,6,2,10,"r");b(x,7,1,6,"a");plate(x-1,10,4,4,"y","w","r");p(x,11,"k") end
b(10,16,4,1,"y");b(10,17,3,1,"r");p(6,6,"w")
finish(0,"pack")
-- Punched metal identity badge with a bust and three registration bars.
plate(2,5,20,15,"m","i","d");plate(3,6,18,12,"t","s","k")
plate(9,2,6,5,"s","l","d");b(11,3,2,2,"y");b(8,6,8,1,"l")
disk(8,11,3,"u");disk(8,10,2,"w");b(7,12,3,1,"l")
b(5,14,7,3,"b");b(6,13,5,1,"f");b(4,15,1,2,"v");b(8,14,1,2,"t")
b(14,9,5,2,"y");b(14,13,4,1,"l");b(14,15,5,1,"l")
finish(1,"identity")
-- Folded map, dotted path and a bright location pin.
for i=0,18 do
 local j=math.abs(i%12-6)//2
 b(2+i,4+j,1,14,i<6 and "h" or (i<12 and "m" or "v"));p(2+i,4+j,"p");p(2+i,17+j,"s")
end
for _,x in ipairs({8,14}) do b(x,5+(x==14 and 2 or 0),1,13,"i") end
l(3,16,9,10,"w",2);l(9,10,13,14,"w",2);l(13,14,18,9,"w",2)
disk(16,7,5,"r");disk(16,6,4,"x");disk(16,6,2,"w")
b(15,10,3,2,"x");p(16,12,"a");p(14,4,"z")
finish(2,"chart")
-- Base gate flanked by two stepped concrete towers.
plate(2,10,20,10,"s","m","d");plate(7,9,10,11,"u","b","t")
b(9,13,6,7,"k");b(9,11,6,1,"y");b(10,14,1,5,"m")
for _,x in ipairs({3,16}) do
 plate(x,6,5,14,"m","l","s");plate(x-1,5,7,5,"u","i","d")
 b(x,7,4,1,"y");b(x,13,4,1,"s");p(x+1,14,"i")
end
l(11,9,11,2,"l");b(12,2,5,3,"o");b(12,2,4,2,"y")
finish(3,"base")
-- Daily ledger with an orange page marker.
plate(4,3,16,19,"o","a","r");plate(7,4,12,16,"l","w","s")
b(8,5,9,13,"i");b(9,7,7,2,"s");b(9,11,6,1,"m");b(9,14,5,1,"m")
for _,y in ipairs({6,11,16}) do plate(2,y,5,3,"m","w","d") end
b(14,14,4,7,"q");b(14,14,3,5,"x");p(14,19,"z");p(16,19,"z")
finish(4,"journal")
-- Branching circuit, insulated terminals and a lit top contact.
for _,a in ipairs({{12,19,12,5},{12,15,5,10},{12,15,19,10}}) do
 l(a[1],a[2],a[3],a[4],"s",4);l(a[1],a[2],a[3],a[4],"b",2)
end
for _,a in ipairs({{5,10},{19,10},{12,19}}) do
 disk(a[1],a[2],3,"u");disk(a[1],a[2],2,"b");disk(a[1],a[2],1,"t");p(a[1]-1,a[2]-1,"w")
end
disk(12,5,4,"o");disk(12,5,3,"y");disk(12,5,1,"w")
finish(5,"talent")
-- Worn armor vest, articulated shoulder bands and ceramic plates.
for _,x in ipairs({5,15}) do plate(x,3,4,10,"m","i","s");b(x,6,3,2,"a") end
plate(4,9,16,12,"s","m","d");plate(6,8,12,11,"m","l","s")
b(7,9,10,1,"i");b(11,10,2,9,"s");b(8,11,2,1,"i")
for _,y in ipairs({13,16}) do b(6,y,11,1,"s");b(7,y+1,4,1,"l");b(13,y+1,3,1,"l") end
b(3,12,2,6,"o");b(19,12,2,6,"o");b(5,19,13,1,"l")
finish(6,"armor")
-- Shield field with a solid rim and bright central arc.
for n=0,8 do
 local top=2+math.floor(n*.4);local low=21-math.floor((n/8)^2*7)
 for _,x in ipairs({12-n,12+n}) do
  b(x,top,1,low-top+1,"b");b(x,top+2,1,low-top-3,x<12 and "u" or "t")
  p(x,top,"f");p(x,low,"v")
 end
end
b(5,7,1,7,"b");b(19,7,1,7,"v");l(13,7,10,12,"f",3);b(10,11,6,2,"f");l(14,12,11,16,"b",2)
finish(7,"shield")
-- Two stacked capacitor rails with polarity teeth.
plate(5,5,15,14,"s","l","d")
for _,x in ipairs({7,14}) do
 plate(x,2,4,4,"l","w","s");plate(x-1,7,6,10,"u","v","t")
 b(x,8,3,7,"b");b(x,9,1,5,"f");plate(x,18,4,3,"o","y","r")
end
b(3,7,2,10,"m");b(19,8,2,9,"m");b(8,12,8,1,"t")
finish(8,"capacitor")
-- Relay dish and concentric signal arcs.
disk(12,16,3,"u");disk(12,15,2,"f")
b(11,17,3,5,"b");b(8,21,9,1,"v")
for _,a in ipairs({{10,3},{6,7},{3,11}}) do
 local r,y=a[1],a[2]
 for x=-r,r do
  local j=y+math.floor((x/r)^2*(r/2))
  b(x+12,j,1,2,"b");p(x+12,j,"f")
 end
end
finish(9,"wireless")
-- Condition wrench, a chipped jaw and copper ring.
l(6,18,17,7,"d",6);l(6,17,17,6,"m",5);l(5,17,16,6,"i",2)
disk(6,17,4,"o");disk(6,17,3,"y");disk(6,17,1,"r")
disk(16,7,5,"m");disk(16,7,4,"l")
l(16,7,21,2,"k",4);l(13,5,13,8,"w");p(12,6,"w");p(19,10,"i")
finish(10,"condition")
-- Sunrise over broken ground.
for _,a in ipairs({{12,2,12,5},{4,6,6,8},{18,8,20,6},{2,13,5,13},{19,13,22,13}}) do l(a[1],a[2],a[3],a[4],"y",2) end
disk(12,14,6,"o");disk(12,13,5,"y");disk(12,13,3,"p")
b(2,15,21,2,"r");b(3,15,18,1,"a");b(5,17,15,2,"d");b(8,18,8,1,"y");b(11,20,4,1,"a")
finish(11,"sun")
-- Crescent with distant lights.
for y=2,21 do for x=2,21 do
 local outer=(x-11)^2+(y-11)^2
 if outer<=92 and (x-15)^2+(y-8)^2>=62 then p(x,y,outer>68 and "v" or (x+y>22 and "b" or "f")) end
end end
b(15,4,1,6,"y");b(13,6,5,1,"p");p(15,6,"w");p(19,10,"w");p(10,8,"y")
finish(12,"moon")
-- Medical dressing.
l(5,18,18,5,"r",7);l(5,17,17,5,"y",6);l(5,16,16,5,"w",3)
plate(6,6,12,12,"q","x","r");cross(11,11,"w");b(9,10,6,1,"i")
finish(13,"heal")
-- Broken endurance circuit.
for _,a in ipairs({{3,12,5,7},{5,7,9,4},{15,4,19,7},{19,7,21,12},{4,15,7,19},{17,19,20,15}}) do l(a[1],a[2],a[3],a[4],"x",2) end
b(11,6,3,8,"y");b(11,16,3,3,"z");b(11,6,1,7,"w");p(11,16,"w")
finish(14,"exhausted")
-- Two charge contacts entering a ribbed coupler.
for _,x in ipairs({7,15}) do plate(x,2,3,7,"a","w","r") end
plate(5,8,15,8,"o","y","r");b(4,8,17,2,"p");b(7,11,10,2,"y");b(9,15,7,3,"m");b(11,18,3,4,"i")
b(8,15,8,1,"s");b(11,20,3,1,"m")
finish(15,"charge")
-- Gate / breached gate. Different silhouettes even in grayscale.
for v=0,1 do
 for _,x in ipairs({2,17}) do
  plate(x,6,5,14,"m","i","d");b(x+1,9,2,9,"s")
  plate(x,4,5,4,"s","l","d");b(x+1,5,3,2,v==0 and "y" or "x")
  b(x,19,5,2,"s");p(x+1,19,"l")
 end
 if v==0 then
  plate(5,3,14,4,"m","w","s")
  for x=7,16,3 do b(x,7,2,12,"o");b(x,7,1,11,"y") end
  b(7,12,10,2,"r");b(7,12,10,1,"a")
  finish(16,"gate")
 else
  l(5,3,10,6,"s",3);l(6,3,10,5,"l");l(18,4,15,6,"m",2)
  l(3,15,9,12,"k",4);l(9,12,16,12,"k",4)
  b(8,11,12,3,"x");b(7,12,12,1,"z")
  l(5,12,10,8,"x",3);l(5,12,10,16,"x",3);l(5,12,10,8,"p")
  b(12,19,4,2,"o");b(8,18,2,2,"m");p(14,2,"x")
  finish(17,"breach")
 end
end
-- Sandglass. Separate bronze caps and a single grain in flight.
for _,x in ipairs({4,18}) do plate(x,4,2,16,"o","y","r") end
for i=0,5 do
 local w=6-i
 for _,y in ipairs({5+i,18-i}) do
  b(12-w,y,w*2,1,"l");b(13-w,y,w*2-2,1,"t");p(12-w,y,"i")
 end
 if i>=2 then b(13-w,5+i,w*2-2,1,"y") end
 if i<4 then b(8+i,18-i,8-i*2,1,"a");p(8+i,18-i,"p") end
end
for _,y in ipairs({2,19}) do plate(3,y,18,3,"m","w","s") end
b(11,10,2,3,"y");p(12,14,"p")
finish(18,"pending")
-- Memorial marker and a low automated emplacement.
plate(8,3,8,16,"m","i","d");plate(4,7,16,6,"m","i","d")
b(9,6,6,9,"m");b(9,9,6,2,"q");b(11,7,2,6,"x");p(11,9,"z")
plate(6,17,12,3,"s","l","d");b(4,20,16,2,"s");b(4,20,4,1,"l");p(19,18,"o")
finish(19,"fallen")
plate(9,11,7,7,"m","i","d");plate(4,16,16,5,"s","l","d")
b(6,18,11,1,"k");b(7,18,3,1,"y");b(13,18,3,1,"o")
plate(3,5,12,9,"u","b","t");plate(12,7,10,4,"s","i","d");b(20,6,2,6,"m")
b(4,7,9,2,"t");b(6,7,4,1,"z");b(7,3,5,3,"m");b(8,3,3,1,"w")
finish(20,"emplacement")
sheet:deleteLayer(sheet.layers[1])
local src=app.fs.joinPath(base,"assets/source/relay/signals.aseprite")
local out=app.fs.joinPath(base,"assets/runtime/relay/signals.png")
sheet:saveAs(src)
sheet:saveCopyAs(out)
print(src,out,#sheet.layers)
