-- Aseprite 1.3: 32 px construction, workshop and night controls, one layer per tile.
local base=PROJECT_ROOT or app.fs.joinPath(app.fs.filePath(app.scriptPath),"../..")
local sheet=Sprite(256,160,ColorMode.RGB)
local c={}
for k,h in pairs({
 k="07121a",d="162935",s="324858",m="536f7c",l="8ba7ab",i="c7d5c5",w="fff4d6",
 r="572e2a",o="a75930",a="ec8c39",y="ffcd65",p="ffe7a4",
 t="153e48",u="216675",v="37a1a1",b="72d9c4",f="b6ffe0",
 g="325744",h="719758",j="bcd979",q="913c3c",x="e86750",z="ffa975"
}) do
 c[k]=app.pixelColor.rgba(tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5),16),255)
end
local im=Image(32,32,ColorMode.RGB)
local function p(x,y,k)
 if x>0 and y>0 and x<31 and y<31 then im:putPixel(x,y,c[k]) end
end
local function b(x,y,w,h,k)
 for j=y,y+h-1 do for i=x,x+w-1 do p(i,j,k) end end
end
local function line(x,y,X,Y,k,width)
 local steps=math.max(1,math.abs(X-x),math.abs(Y-y))
 local w=width or 1
 for i=0,steps do
  b(math.floor(x+.5+i*(X-x)/steps)-w//2,math.floor(y+.5+i*(Y-y)/steps)-w//2,w,w,k)
 end
end
local function disk(x,y,r,k)
 for j=-r,r do for i=-r,r do if i*i+j*j<=r*r+.26*r then p(x+i,y+j,k) end end end
end
local function plate(x,y,w,h,k,top,shade)
 b(x,y,w,h,shade);b(x,y,w-1,h-1,k);b(x+1,y,w-2,1,top);b(x,y+1,1,h-3,top)
end
local function bolt(x,y)
 b(x,y,2,2,"d");p(x,y,"i")
end
local function finish(n,name)
 local dest=Image(32,32,ColorMode.RGB)
 for y=1,30 do for x=1,30 do
  local col=im:getPixel(x,y)
  if col~=0 then dest:putPixel(x,y,col)
  elseif (im:getPixel(x-1,y)|im:getPixel(x+1,y)|im:getPixel(x,y-1)|im:getPixel(x,y+1))~=0 then
   dest:putPixel(x,y,c.k)
  end
 end end
 local layer=sheet:newLayer();layer.name=name
 sheet:newCel(layer,1,dest,Point(n%8*32,n//8*32))
 im=Image(32,32,ColorMode.RGB)
end

-- 00 Survey mat with a staked boundary and extended corner.
for i=0,9 do
 local v=math.min(i,9-i)*2+3
 b(15-v,17+i,2*v+2,3,"s");b(15-v,15+i,2*v+2,2,"v")
end
for i=0,2 do
 line(5+i*5,19-i*2,15+i*5,24-i*2,"u");line(6+i*5,19+i*2,16+i*5,14+i*2,"t")
end
for _,xy in ipairs({{5,19},{16,24},{25,19}}) do
 local x,y=xy[1],xy[2];plate(x-1,y-8,3,10,"a","p","r");b(x,y-6,1,2,"d");b(x,y-3,1,1,"d")
end
line(13,14,22,5,"r",5);line(12,14,21,5,"a",4);line(11,12,19,4,"p")
b(15,4,10,3,"y");b(22,4,3,10,"y");b(15,4,10,1,"w");b(24,5,1,9,"o");b(23,10,1,3,"a")
finish(0,"expand")

-- 01 Repair crew's steel cantilever box, articulated lid, enamel cross.
plate(10,4,12,7,"m","i","d");b(12,6,8,4,"k");b(12,4,8,2,"o");b(13,4,6,1,"y")
plate(4,9,24,17,"s","l","k");plate(3,9,26,7,"o","y","r")
b(4,10,23,2,"a");b(5,10,10,1,"p");b(5,16,22,1,"k")
for _,x in ipairs({6,22}) do
 plate(x,13,4,6,"m","i","d");p(x+1,15,"w");b(x,20,3,3,"d");b(x,20,3,1,"m")
end
b(10,14,12,11,"r");b(11,15,10,9,"q");b(12,18,8,3,"i");b(15,16,3,7,"w");b(12,18,7,2,"w")
b(5,25,21,1,"m");b(6,26,4,1,"d");b(22,26,4,1,"d")
finish(1,"service")

-- 02 Lockable cargo case, steel strapping and two brass latches.
plate(4,10,24,16,"m","i","d");b(5,12,22,12,"s");plate(6,14,20,9,"t","m","d")
for i=1,3 do b(8,13+i*2,16,1,"u") end
for i=0,4 do b(7-i//2,6+i,18+i,1,"l") end
b(7,6,18,1,"w");b(9,8,14,1,"m");plate(3,10,26,4,"l","i","d")
for _,x in ipairs({7,22}) do
 b(x,7,3,18,"d");b(x,7,2,17,"l");b(x,8,1,3,"i");plate(x-1,12,5,6,"a","p","r");b(x,14,2,2,"o")
 bolt(x,21);plate(x-2,23,6,4,"s","m","d")
end
b(12,15,8,5,"d");b(13,16,6,2,"i");b(14,17,4,1,"m");b(15,19,3,1,"b")
finish(2,"warehouse")

-- 03 Four-direction hoist indicator.
for a=0,3 do
 local function dot(x,y,k)
  for i=1,a do x,y=31-y,x end
  p(x,y,k)
 end
 for j=0,5 do
  for i=-j,j+1 do dot(15+i,3+j,i==-j and "w" or i==j+1 and "u" or "b") end
 end
 for j=9,14 do for i=14,17 do dot(i,j,i==14 and "f" or i==17 and "u" or "v") end end
end
disk(16,16,5,"d");disk(16,16,4,"o");disk(15,15,3,"y");disk(15,15,1,"s");p(14,13,"w")
finish(3,"move")

-- 04 Open spanner and drilled handle.
line(7,24,21,10,"s",6);line(7,23,21,9,"l",5);line(6,22,20,8,"w");line(12,21,19,14,"m")
disk(8,23,5,"s");disk(7,22,4,"i");disk(7,22,2,"d")
line(10,21,18,13,"o",3);line(10,20,17,13,"y")
disk(21,10,7,"m");disk(21,9,6,"l");line(15,9,20,4,"w",2);b(23,12,3,1,"i")
for j=0,9 do for i=0,10 do
 if i>=j-3 and i>=1 and j<=8 and (i-j<=5 or j<=4) then im:putPixel(19+i,2+j,0) end
end end
line(19,7,22,10,"d",2);line(19,8,22,11,"i");line(23,12,27,8,"m",3);line(23,11,27,7,"w");line(19,6,22,3,"i",2);p(22,3,"w")
finish(4,"repair")

-- 05 Stacked brass chevrons on an industrial shoulder patch.
for i=0,21 do
 local y=math.abs(10-i)*2//3
 b(5+i,5+y,1,15,"s");b(5+i,4+y,1,13,"d")
 for j=0,1 do
  b(5+i,5+y+j*8,1,6,"o");b(5+i,5+y+j*8,1,4,i<11 and "y" or "a");p(5+i,5+y+j*8,"p")
 end
end
b(12,22,7,3,"s");b(13,22,5,2,"i");p(14,22,"w")
finish(5,"upgrade")

-- 06 A demolition mallet striking broken bricks.
plate(3,22,11,6,"o","z","r");plate(4,17,8,5,"q","a","r");plate(15,24,9,4,"o","z","r")
b(14,19,3,3,"x");p(17,18,"y");p(6,13,"p");b(9,11,2,3,"y");p(11,15,"a")
line(27,22,15,10,"r",4);line(26,21,15,10,"a",3);line(27,20,16,9,"p")
for i=0,2 do line(21+2*i,19+2*i,24+2*i,16+2*i,"s",2) end
line(13,13,21,5,"d",7);line(13,12,21,4,"m",6);line(11,10,19,2,"i",2)
line(10,12,15,17,"s",2);line(9,11,14,16,"w");line(19,3,24,8,"l",2)
finish(6,"salvage")

-- 07 Bench gear, enamel hub, steel mounting teeth.
for n=0,7 do
 local a=n*math.pi/4
 line(16+math.floor(8*math.cos(a)),16+math.floor(8*math.sin(a)),16+math.floor(11*math.cos(a)),16+math.floor(11*math.sin(a)),"m",5)
end
disk(16,16,11,"s");disk(15,15,10,"l");disk(16,16,8,"d");disk(16,16,7,"o")
disk(15,15,6,"a");disk(15,15,4,"p");disk(16,16,3,"t");disk(16,16,2,"k")
line(6,12,12,6,"w");b(14,3,4,1,"i");b(3,14,1,4,"i");line(19,25,23,21,"m")
finish(7,"bench")
-- 08 Ruled construction drawing, curled edges and a white isometric block.
plate(6,6,21,21,"u","b","t");b(8,7,16,17,"t")
for i=0,3 do b(8+i*4,8,1,16,"u");b(8,8+i*4,16,1,"u") end
for i=0,6 do
 local y=10+i//2
 p(16-i,y,"i");p(16+i,y,"f");p(16-i,16-i//2,"b");p(16+i,16-i//2,"f")
 p(16-i,22-i//2,"b");p(16+i,22-i//2,"l")
end
for _,x in ipairs({10,16,22}) do b(x,x==16 and 16 or 13,1,7,"f") end
plate(4,4,5,23,"m","i","s");b(5,6,1,18,"w");plate(24,5,4,22,"v","b","d");b(5,23,2,2,"t")
finish(8,"plans")

-- 09 Two leaves and a split plug of moist soil.
plate(7,21,19,7,"r","o","d");b(10,19,13,4,"o");b(12,18,7,2,"a")
b(8,22,4,1,"a");b(17,24,4,1,"o");p(12,25,"a");p(21,21,"y")
line(15,21,17,10,"g",3);line(15,20,17,10,"j")
for i=0,10 do
 local w=math.min(i+2,12-i)
 b(17+i-i//2,14-i,w,2,"g");b(17+i-i//2,13-i,w,1,"h")
 b(14-i,15-i//2,1,w,"g");b(14-i,14-i//2,1,w-1,"h")
end
line(16,14,25,6,"h",3);line(16,15,26,4,"j");line(16,17,5,10,"j");line(6,10,11,10,"b")
line(20,8,24,4,"b");b(24,4,3,1,"f");p(17,10,"f")
finish(9,"plant")

-- 10 Exchange counter.
for i=0,1 do
 local function rect(x,y,w,h,k)
  if i==1 then x,y=32-x-w,32-y-h end
  b(x,y,w,h,k)
 end
 rect(4,8,19,6,i==0 and "o" or "u")
 rect(4,8,19,4,i==0 and "a" or "v")
 rect(4,8,19,1,i==0 and "p" or "b")
 for j=0,6 do
  rect(21+j,4+j,1,13-2*j,i==0 and "y" or "b")
  rect(21+j,4+j,1,1,"w")
 end
end
b(6,9,2,2,"y");b(24,21,2,2,"f")
finish(10,"trade")

-- 11 Bent return arrow.
plate(13,9,15,15,"u","i","t");b(11,13,12,7,"k")
for j=13,19 do for i=11,22 do im:putPixel(i,j,0) end end
b(9,8,15,5,"b");b(11,8,13,1,"f");b(23,10,3,10,"v");b(13,20,12,3,"v")
b(14,20,7,1,"b");b(24,12,1,6,"b")
for i=0,8 do b(3+i,10-i,1,i*2+1,i<6 and "i" or "l");p(3+i,10-i,"w") end
finish(11,"return")

-- 12 Power plant, ribbed housing and amber bolt.
plate(5,8,22,19,"s","l","k");plate(7,5,5,11,"m","i","d");plate(20,5,5,11,"m","i","d")
plate(4,10,24,15,"t","m","d")
for _,x in ipairs({6,23}) do for j=0,3 do b(x,13+3*j,3,1,"l") end end
for i=0,8 do b(16-i*2//3,5+i,6,2,"o");b(16-i*2//3,5+i,5,1,"y") end
for i=0,11 do b(16-i//3,14+i,math.max(1,7-i//2),1,"a") end
line(11,14,21,14,"p",2);line(12,26,20,15,"y",2);line(16,5,11,13,"w")
finish(12,"power")

-- 13 Shield over a concrete barricade.
plate(4,20,24,7,"m","i","d")
for i=0,3 do line(6+i*5,24,8+i*5,21,"o",2) end
for i=0,19 do
 local w=math.min(9,21-i,5+(i+1)*2)
 b(16-w,4+i,w*2,1,"d"); b(16-w,3+i,w*2,1,"i")
 if i>1 and w>2 then b(18-w,3+i,2*w-4,1,"t");b(18-w,3+i,w-2,1,"u") end
end
line(11,15,16,10,"v",3);line(16,10,20,15,"v",3)
line(11,14,16,9,"f",2);line(16,9,20,14,"b",2)
finish(13,"guard")

-- 14 Tape measure and carpenter's square.
plate(4,4,6,23,"m","w","d");plate(4,22,23,6,"l","w","s")
for i=0,4 do b(5,7+i*3,i%2+2,1,"s");b(11+i*3,23,1,i%2+2,"s") end
disk(19,12,9,"r");disk(19,11,8,"o");disk(18,10,7,"y");disk(18,10,5,"a");disk(18,10,4,"s");disk(18,10,2,"l")
b(22,15,7,4,"o");b(22,15,7,2,"y");b(28,13,2,6,"i");p(17,9,"w");bolt(6,24)
finish(14,"build")

-- 15 Finished parcel on a receiving tray.
plate(3,23,26,5,"s","m","d");plate(6,7,20,17,"o","y","r")
b(7,8,16,14,"a");b(14,8,4,14,"p");b(7,13,18,2,"o");b(19,9,4,2,"p")
b(8,18,4,3,"r");b(9,19,2,1,"w");b(11,4,11,3,"o");b(12,4,8,1,"y")
line(15,18,19,22,"d",4);line(19,22,27,12,"d",4)
line(15,18,19,22,"b",2);line(19,22,27,12,"f",2)
finish(15,"collect")

-- 16/17 The same keyed board with a green insertion or orange removal arrow.
for i=0,1 do
 plate(4,7,16,18,"u","b","t")
 b(5,9,13,12,"t")
 for j=0,3 do
  b(6+j*3,5,2,3,"o");b(6+j*3,5,1,2,"p");b(6+j*3,23,2,4,"a");b(6+j*3,23,1,3,"p")
  b(5,10+j*3,3,1,"v");b(15,10+j*3,3,1,"v")
 end
 plate(7,11,9,9,"s","l","k");b(9,13,5,5,"d");p(10,14,"i");b(8,21,4,1,"b")
 local function stripe(x,y,w,h,k)
  if i==1 then y=32-y-h end
  b(x,y,w,h,k)
 end
 stripe(19,4,8,13,"k");stripe(20,5,6,12,i==0 and "u" or "o")
 stripe(21,5,4,12,i==0 and "b" or "y");stripe(21,5,1,10,"w")
 for n=0,6 do
  stripe(15+n,15+n,16-2*n,2,"k")
  stripe(16+n,15+n,14-2*n,1,i==0 and "b" or "y")
  stripe(16+n,15+n,1,1,"w")
 end
 if i==0 then b(17,25,12,2,"v");b(17,25,12,1,"b")
 else b(17,5,12,2,"o");b(17,5,12,1,"y") end
 finish(16+i,i==0 and "install" or "uninstall")
end

-- 18 Bench inspector, a glass lens with a knurled ochre grip.
line(17,18,26,27,"r",6);line(18,18,27,27,"o",5);line(21,19,28,26,"y",2)
for n=0,2 do line(19+n*2,22+n*2,22+n*2,19+n*2,"s") end
disk(13,13,11,"s");disk(13,12,10,"l");disk(13,12,9,"i");disk(13,12,8,"d")
disk(13,12,7,"u");disk(12,11,6,"t");line(7,10,11,6,"b",2);b(12,6,3,1,"f")
line(8,10,11,7,"w");line(15,17,19,13,"v")
b(10,12,6,1,"b");b(13,9,1,7,"b");p(13,12,"w")
finish(18,"pick")

-- 19 Acceptance stamp.
disk(16,16,13,"t");disk(16,15,12,"b");disk(16,15,10,"u");disk(16,16,9,"t")
line(8,16,13,21,"d",5);line(13,21,25,9,"d",5)
line(8,15,13,20,"b",4);line(13,20,25,8,"b",4)
line(8,14,13,19,"w",2);line(13,19,24,8,"f",2)
finish(19,"approve")

-- 20 Cancel badge.
for i=0,19 do
 local a=math.max(0,5-i,i-14)
 b(5+a,6+i,22-a*2,2,"r");b(5+a,5+i,22-a*2,1,"x")
 if i>1 and i<18 then b(7+a,5+i,18-a*2,1,"q") end
end
line(10,11,21,22,"r",4);line(21,11,10,22,"r",4)
line(10,10,21,21,"w",3);line(21,10,10,21,"p",3);line(21,9,10,20,"w")
finish(20,"cancel")

-- 21/22 Merchants' tags. Arrows point toward or out of the crate.
for i=0,1 do
 plate(5,14,22,13,"o","p","r");plate(3,12,26,5,"a","y","r")
 b(7,17,18,8,"r");b(8,18,16,6,"o")
 for x=9,23,4 do b(x,18,1,6,"a");bolt(x,22) end
 local function arrow(x,y,w,h,k)
  if i==1 then y=21-y-h end
  b(x,y,w,h,k)
 end
 arrow(12,3,8,10,"k");arrow(13,3,6,9,i==0 and "v" or "a");arrow(14,3,2,8,"w")
 for j=0,6 do
  arrow(8+j,10+j,16-2*j,2,"k");arrow(9+j,10+j,14-2*j,1,i==0 and "b" or "y")
  arrow(9+j,10+j,1,1,"w")
 end
 finish(21+i,i==0 and "buy" or "sell")
end

-- 23 Rolled receipt and marked ledger.
plate(7,4,17,22,"i","w","m");b(8,5,13,19,"p")
plate(4,3,21,5,"l","w","s");b(6,5,16,1,"i")
for i=0,3 do b(10,10+3*i,7+i%2*3,1,"m");b(19,10+3*i,2,1,"o") end
plate(7,21,19,6,"l","w","s");b(9,23,14,2,"i")
line(15,21,19,25,"d",4);line(19,25,28,14,"d",4)
line(15,20,19,24,"b",2);line(19,24,28,13,"f",2)
finish(23,"receipt")

-- 24 Follow the broken lane into the sunrise.
disk(16,12,8,"o");disk(16,12,7,"y");disk(16,12,5,"p")
b(5,12,9,1,"w");b(18,10,10,1,"a")
for i=0,6 do
 b(3+i*4,16-i%3*2,4,9,"s");b(3+i*4,15-i%3*2,4,2,"m")
end
b(3,18,26,7,"g");b(5,20,5,1,"h");b(19,21,9,1,"h")
for i=0,10 do
 local x=16-i+(i<4 and i//2 or 2)
 b(x,17+i,3+2*i,1,"i");b(x+1,17+i,1+2*i,1,"s")
 if i==1 or i==4 or i>7 then b(17,17+i,1+i//6,1,"y") end
end
b(5,7,2,17,"d");b(5,8,1,16,"l");plate(3,8,10,6,"u","b","t")
line(6,10,10,10,"f");p(9,9,"f");p(9,11,"f")
finish(24,"depart")

-- 25 A silhouette of the district against the last light.
disk(16,14,11,"r");disk(16,14,10,"o");disk(16,14,8,"a")
disk(16,15,6,"y");disk(16,16,4,"w")
b(6,9,9,1,"y");b(19,12,9,1,"p");b(9,17,14,1,"a")
for i,h in ipairs({11,8,3,4,8,14,9}) do
 local x=4*i-1
 b(x,24-h,4,h,"d");b(x,23-h,4,1,"m");b(x+3,24-h,1,h,"s")
 b(x+1,26-h,1,2,i%2==0 and "y" or "s")
end
b(23,5,1,6,"d");p(23,4,"x");b(3,24,26,3,"s")
b(7,24,15,1,"o");b(12,24,7,1,"y");b(15,26,6,1,"a");b(10,28,5,1,"m")
finish(25,"dusk")

-- 26 Searchlight above a braced watchtower.
for i=0,12 do b(16+i,11-i//3,1,2+i*2//3,i>8 and "o" or "y") end
for _,x in ipairs({7,16}) do plate(x,16,3,12,"m","i","d") end
line(9,17,16,26,"s",3);line(9,17,16,26,"l")
line(16,17,9,26,"d",3);line(16,17,9,26,"m")
b(7,5,1,6,"i");b(7,4,6,3,"x");b(10,6,4,2,"q")
plate(5,9,16,9,"s","l","d");b(7,11,12,4,"k")
for i=0,2 do b(8+i*4,12,3,2,"a");b(8+i*4,12,2,1,"w") end
plate(4,16,18,3,"m","i","d");plate(4,8,18,3,"t","b","d")
disk(20,12,3,"d");disk(20,12,2,"y");disk(20,12,1,"w")
plate(4,26,18,3,"s","m","d")
for x=20,26,3 do plate(x,22+x%2,3,6,"u","b","d") end
finish(26,"manual")

local function crescent(x,y,r)
 disk(x,y,r,"m");disk(x,y,r-1,"p");disk(x-1,y,r-2,"w")
 for j=-r,r do for i=-r,r do
  if (i-r//2)^2+(j+r//2)^2<=(r-1)^2 then im:putPixel(x+i,y+j,0) end
 end end
end
local function star(x,y)
 b(x,y-1,1,3,"l");b(x-1,y,3,1,"l");p(x,y,"w")
end
-- 27 Camp cot, folded blanket and a moon.
crescent(20,9,6);star(11,7);star(27,12);p(7,9,"y")
plate(3,12,4,15,"m","i","s");plate(26,17,3,10,"m","i","s")
plate(6,16,20,7,"l","w","s");plate(6,14,8,5,"i","w","m")
plate(13,16,13,7,"u","b","t");b(15,17,8,1,"v");b(16,16,2,6,"b")
plate(3,22,26,3,"m","l","d");bolt(4,23);bolt(26,23)
finish(27,"rest")

-- 28 Hand lantern with a loop, a brass cage, amber glass and feet.
crescent(9,10,7);star(23,5);star(5,20)
disk(18,11,5,"m");disk(18,11,4,"i");disk(18,11,3,"d")
plate(15,10,7,4,"m","i","s");plate(11,12,15,4,"u","b","d")
plate(11,16,15,10,"o","a","r");b(14,16,9,9,"a");b(15,17,6,7,"y")
b(17,18,3,6,"p");b(17,20,2,3,"w")
line(12,15,14,25,"l");line(24,15,22,25,"m")
plate(10,24,17,3,"u","b","t");plate(11,27,15,2,"s","m","d")
p(13,14,"w");p(23,14,"w");b(18,25,3,2,"a")
finish(28,"explore")

-- 29 Recovered belongings, with a worn name tag.
plate(10,5,12,7,"o","y","r");b(12,7,8,4,"k")
plate(4,9,24,17,"o","y","r");b(5,12,22,5,"a")
for _,x in ipairs({6,23}) do
 plate(x,9,3,17,"s","l","d");bolt(x,11);bolt(x,22)
end
b(4,16,24,2,"r");plate(13,14,6,6,"m","i","d");b(15,16,2,3,"k")
line(20,8,26,15,"i");line(26,15,24,21,"l")
plate(18,19,9,10,"i","w","m");b(21,20,2,1,"d")
b(20,23,5,1,"s");b(20,25,3,1,"m")
finish(29,"relics")

-- 30 Laminated energy shield.
for y=0,24 do
 local r=math.min(11,2+y*2,1+(24-y)*3//2)
 b(16-r,4+y,r*2+1,1,y<10 and "f" or "v")
 if r>3 then
  b(18-r,4+y,r*2-3,1,"t");b(19-r,4+y,r-2,1,"u")
 end
end
line(18,9,13,16,"d",4);line(13,16,20,16,"d",4);line(20,16,15,23,"d",4)
line(18,8,13,15,"y",3);line(13,15,20,15,"y",3);line(20,15,15,22,"a",3)
line(18,8,13,15,"w");b(13,15,8,1,"p");line(20,15,15,22,"y")
finish(30,"shield")

-- 31 Open stores. A glint over the lid and metal corners.
plate(5,8,22,12,"g","j","d");plate(8,10,16,8,"s","m","d")
for i=0,3 do plate(7+i*5,13-i%2*2,4,7,i%2==0 and "o" or "a","p","r") end
plate(4,17,24,10,"h","j","g");b(5,20,22,6,"g");b(5,20,22,1,"d")
for _,x in ipairs({5,23}) do plate(x,17,4,10,"m","i","s");bolt(x+1,23) end
plate(13,18,6,6,"o","p","r");b(15,19,2,3,"y")
star(7,5);star(27,12);disk(20,7,2,"y");b(20,3,1,9,"w");b(16,7,9,1,"w")
finish(31,"loot")

-- 32 Three shapes cutting across the red horizon.
disk(16,15,12,"r");disk(16,15,11,"q");disk(16,15,9,"x");b(5,12,22,1,"z")
for _,v in ipairs({{8,16},{24,15},{16,12}}) do
 local x,y=v[1],v[2]
 disk(x,y,4,"d");b(x-2,y+1,5,5,"d");b(x-2,y-4,4,1,"m")
 b(x-3,y-3,1,4,"s");b(x-2,y,2,1,"z");b(x+1,y,2,1,"x")
 line(x-5,y+7,x-2,y+5,"s",2);line(x+5,y+7,x+2,y+5,"s",2)
 b(x-4,y+7,9,21-y,"d");b(x-2,y+5,5,4,"d")
end
b(4,26,24,2,"k");b(11,28,10,1,"q")
finish(32,"wave")

-- 33 Transfer station and pulsing signal.
disk(15,10,3,"u");disk(15,10,2,"b");p(15,9,"w")
for _,sign in ipairs({-1,1}) do
 for r=6,10,4 do
  for y=-r+3,r-3 do
   local x=15+sign*math.floor(math.sqrt(r*r-y*y)+.5)
   p(x,y+10,"b");p(x+sign,y+10,"u")
  end
 end
 line(15+sign,14,15+sign*6,27,"s",3);line(15+sign,14,15+sign*6,27,"i")
 line(15+sign*3,18,15-sign*4,24,"m")
end
plate(5,25,20,4,"m","i","d");plate(18,19,10,9,"o","y","r")
b(22,20,2,7,"p");b(20,22,6,2,"w")
finish(33,"station")

-- 34 Work coats, raised collars and a shoulder patch.
for _,v in ipairs({{22,10,"m","s"},{12,12,"v","u"}}) do
 local x,y=v[1],v[2]
 disk(x,y,5,"d");b(x-3,y,7,6,"o");b(x-2,y,6,5,"z");b(x-1,y+1,2,1,"p")
 b(x-4,y-4,8,4,v[4]);b(x-3,y-5,6,2,v[3])
 b(x-5,y-1,11,2,"d");b(x-3,y-1,9,1,"l")
 b(x-5,y+6,11,8,v[4]);b(x-7,y+8,15,7,v[4])
 b(x-6,y+7,13,2,v[3]);b(x-2,y+6,6,3,"s")
 line(x-3,y+5,x+1,y+10,"i");line(x+4,y+5,x+1,y+10,"l")
 b(x+1,y+10,1,5,"d");b(x-6,y+11,3,2,"y")
end
finish(34,"resident")

-- 35 Crooked roof, split facade and fallen bricks.
plate(6,12,19,14,"m","i","d");b(8,15,5,5,"d");b(9,16,3,3,"o")
b(18,16,5,10,"s");b(19,17,3,9,"d")
plate(20,5,4,9,"s","m","d")
line(4,13,14,5,"r",4);line(14,5,26,14,"r",4)
line(4,12,14,4,"x",2);line(14,4,26,13,"x",2)
line(18,6,13,13,"k",3);line(13,13,17,15,"k",3);line(17,15,12,23,"k",3)
line(17,7,12,13,"i");line(16,15,11,23,"l")
for i=0,3 do plate(3+i*6,24+i%2*2,6,3,"s","l","d") end
finish(35,"damage")

-- 36 Recorder cassette with a recessed steel shutter.
plate(5,4,22,24,"u","b","d");plate(8,4,15,9,"l","w","s")
b(18,5,3,6,"d");b(19,5,1,6,"m")
plate(8,15,16,13,"i","w","m");b(9,17,13,2,"o")
b(10,21,10,1,"m");b(10,23,7,1,"m")
bolt(6,25);bolt(24,25);disk(24,22,6,"d");disk(24,22,5,"v");disk(24,22,4,"t")
line(24,19,24,22,"w");line(24,22,27,23,"w")
finish(36,"latest")

-- 37 Alarm clock, amber hands, return to daybreak.
for _,x in ipairs({9,23}) do
 disk(x,9,5,"o");disk(x,8,4,"y");b(x-2,5,4,1,"w")
 line(x,24,x-1,28,"m",3)
end
disk(16,17,11,"s");disk(16,16,10,"i");disk(16,16,9,"u");disk(16,16,8,"d")
for i=0,11 do
 local a=i*math.pi/6
 p(math.floor(16.5+math.cos(a)*7),math.floor(16.5+math.sin(a)*7),i%3==0 and "w" or "m")
end
line(16,16,16,11,"y",2);line(16,16,21,18,"w");disk(16,16,1,"a")
b(14,3,5,2,"m");b(15,3,3,1,"w")
finish(37,"morning")

-- 38 A shoot breaking through the old foundation.
disk(17,13,10,"o");disk(17,13,9,"a");disk(17,13,7,"y");disk(17,13,5,"p")
b(4,15,24,2,"s");b(7,17,19,4,"m");b(12,16,11,1,"y")
for i=0,3 do plate(3+i*6,22+i%2,7,5,"s","l","d") end
line(15,24,17,13,"g",3);line(16,23,17,14,"j")
for i=0,7 do
 local w=math.min(i+1,9-i)
 b(17+i,13-i//2-w,w+1,w+2,"g");b(18+i,13-i//2-w,w,w,"h")
 b(14-i,18-i//2-w,w,w+1,"g");b(14-i,17-i//2-w,w,w,"h")
end
line(17,14,25,8,"j");line(16,18,8,13,"j")
finish(38,"new")

-- 39 A packed bag with an extra transfer seal.
plate(10,4,10,6,"m","i","d");b(12,6,6,3,"k")
plate(4,13,23,14,"o","a","r");plate(6,8,18,20,"g","h","d")
plate(6,8,18,9,"h","j","g");plate(8,17,14,9,"u","b","t")
for _,x in ipairs({9,18}) do
 b(x,9,3,12,"d");b(x,9,1,9,"m");plate(x-1,14,5,4,"o","p","r")
end
disk(23,22,7,"k");disk(23,22,6,"v");disk(23,22,5,"t")
b(22,18,3,9,"b");b(19,21,9,3,"b");b(22,18,1,8,"w");b(19,21,8,1,"f")
finish(39,"plus")

sheet:deleteLayer(sheet.layers[1])
local src=app.fs.joinPath(base,"assets/source/relay/works.aseprite")
local out=app.fs.joinPath(base,"assets/runtime/relay/works.png")
app.fs.makeAllDirectories(app.fs.filePath(src))
app.fs.makeAllDirectories(app.fs.filePath(out))
sheet:saveAs(src)
sheet:saveCopyAs(out)
print(src,out,#sheet.layers)
