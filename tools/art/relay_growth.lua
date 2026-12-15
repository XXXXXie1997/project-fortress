-- Aseprite 1.3, native 40 px inventory scale, one editable layer per tile.
local root=PROJECT_ROOT or app.fs.joinPath(app.fs.filePath(app.scriptPath),"../..")
local atlas=Sprite(320,80,ColorMode.RGB)
local function ramp(palette)
 local ramp={}
 for code in palette:gmatch("%x+") do
  ramp[#ramp+1]=app.pixelColor.rgba(tonumber(code:sub(1,2),16),tonumber(code:sub(3,4),16),tonumber(code:sub(5,6),16),255)
 end
 return ramp
end
local S=ramp("0b121d 182535 2c4052 4b6378 8096a1 bbc6bf fff2d3")
local B=ramp("281821 552c24 89452a c66c32 ed9c45 ffcc66 ffe7ab")
local T=ramp("0b1b28 123643 1b5363 26858a 51c1b4 8be2d0 d1fff0")
local R=ramp("281726 522437 832e37 c44739 eb6451 ff9665 ffdb9e")
local W=ramp("221d26 413438 624c3d 93735b b99b72 e6c187 fff2cc")
local G=ramp("152128 283e36 456044 748f4a 9cbb58 c9db69 eff39e")
local K=S[1]
local im=Image(40,40,ColorMode.RGB)
local function p(x,y,c)
 im:putPixel(x,y,c)
end
local function rect(x,y,w,h,c)
 for j=y,y+h-1 do for i=x,x+w-1 do p(i,j,c) end end
end
local function l(x,y,u,v,c,w)
 local n=math.max(1,math.abs(x-u),math.abs(y-v))
 w=w or 1
 for i=0,n do
  rect(math.floor(x+.5+(u-x)*i/n)-w//2, math.floor(y+.5+(v-y)*i/n)-w//2,w,w,c)
 end
end
local function chain(c,w,...)
 local a={...}
 for i=1,#a-2,2 do l(a[i],a[i+1],a[i+2],a[i+3],c,w) end
end
local function oval(x,y,r,h,c)
 for j=-h,h do
  local k=math.floor(math.sqrt(1-j*j/(h+.2)^2)*r+.35)
  rect(x-k,y+j,2*k+1,1,c)
 end
end
local function disc(x,y,r,c) oval(x,y,r,r,c) end
local function case(x,y,w,h,a)
 rect(x+2,y,w-4,h,a[2]);rect(x,y+2,w,h-4,a[2])
 rect(x+1,y+1,w-2,h-2,a[3]);rect(x+2,y+2,w-5,h-5,a[4])
 rect(x+2,y,w-4,1,a[6]);rect(x+3,y,math.floor(w*.4),1,a[7])
 rect(x,y+2,1,h-5,a[5]);p(x+1,y+1,a[5]);p(x+2,y+2,a[5])
end
local function screw(x,y)
 rect(x,y,2,2,K);p(x,y,S[6]);p(x+1,y,S[4])
end
local function finish(index,key)
 local out=Image(40,40,ColorMode.RGB)
 local function at(x,y)
  if x<0 or y<0 or x>=40 or y>=40 then return 0 end
  return im:getPixel(x,y)
 end
 for y=0,39 do for x=0,39 do
  local color=at(x,y)
  if color==0 then
   if at(x-1,y)~=0 or at(x+1,y)~=0 or at(x,y-1)~=0 or at(x,y+1)~=0 then color=K
   elseif at(x-1,y-1)~=0 or at(x-1,y-2)~=0 then color=app.pixelColor.rgba(4,10,16,140) end
  end
  if color~=0 then out:putPixel(x,y,color) end
 end end
 local layer=atlas:newLayer();layer.name=key
 atlas:newCel(layer,1,out,Point(index%8*40,index//8*40))
 im=Image(40,40,ColorMode.RGB)
end

-- Pulse passing across a ceramic heart.
for i=0,15 do
 local w=15-i
 rect(19-w,19+i,2*w+1,1,R[2])
 rect(19-w,19+i,math.max(1,2*w-1),1,R[4])
 if w>3 then rect(19-w+1,19+i,2*w-5,1,R[5]) end
end
for _,x in ipairs{12,26} do
 disc(x,15,8,R[3]);disc(x,14,7,R[4]);disc(x-1,14,6,R[5])
 l(x-5,12,x-2,9,R[6],2);l(x-3,9,x+1,9,R[7]);p(x-4,12,R[7])
end
rect(12,16,15,7,R[5]);rect(24,21,4,3,R[4])
for _,v in ipairs{{K,3},{T[6],2},{S[7],1}} do
 chain(v[1],v[2],3,21,12,21,15,16,19,27,23,12,26,21,36,21)
end
finish(0,"vitality")

-- Worn leather boot, ribbed sole, brass hooks and trailing dust.
for i=0,2 do rect(4+i*2,12+i*4,10-i*2,1,T[5-i]);p(2+i*2,12+i*4,T[6-i]) end
case(14,6,15,14,W);rect(15,9,12,6,B[3]);rect(14,8,15,2,B[5]);rect(14,7,9,1,B[7])
for y=11,16,4 do l(17,y,26,y+2,W[6],2);l(17,y+2,26,y,W[3]);screw(16,y);screw(26,y) end
chain(W[2],9,19,18,15,24,8,26);rect(10,22,19,7,W[3])
case(5,24,16,8,W);rect(6,25,8,2,W[5]);l(7,24,15,21,W[6])
rect(19,18,10,11,W[4]);rect(24,19,5,9,B[3]);rect(26,19,2,7,W[5])
for i=0,2 do l(13+3*i,22-i*2,16+3*i,24-i*2,B[6],2);screw(16+3*i,24-i*2) end
rect(5,28,25,4,S[2]);rect(5,28,24,1,S[6]);rect(6,29,12,2,S[4])
for x=6,28,4 do rect(x,31,3,2,S[3]);p(x,31,S[5]) end
chain(T[5],2,30,20,35,15,30,10);chain(T[7],1,30,18,33,15,30,12)
finish(1,"stamina")

-- Three nested calibration rings, enamel ticks, floating focal point.
for i,c in ipairs{S[3],S[5],S[2],K,T[3],T[2],T[2],T[3],T[5],T[2],T[1],K,B[3],B[6],S[7]} do
 disc(19,19,15-i,c)
end
chain(S[7],1,7,15,9,11,13,8,16,7);chain(T[6],1,23,28,26,26,28,22)
for _,a in ipairs{{3,19,14,19},{24,19,35,19},{19,3,19,14},{19,24,19,35}} do
 l(a[1],a[2],a[3],a[4],K,4);l(a[1],a[2],a[3],a[4],B[5],2)
 l(a[1],a[2],a[3],a[4],B[7])
end
for _,v in ipairs{{10,10},{28,10},{10,28},{28,28}} do screw(v[1],v[2]) end
finish(2,"accuracy")
-- Shadowed hood with a single reflected strip.
for _,v in ipairs{{S[2],12,15,18},{S[4],11,14,17},{S[3],10,14,17},{T[2],8,12,18}} do
 oval(v[3],v[4],v[2],13,v[1])
end
chain(S[5],2,7,21,8,13,15,6,20,5,25,8)
chain(S[6],1,9,12,15,6,20,5)
chain(S[2],5,9,25,5,33,14,31,25,26)
chain(S[4],2,6,32,11,25,11,18,17,11,23,9,30,14)
chain(K,5,17,19,29,15,25,25,21,28)
chain(T[1],3,15,20,26,18,24,26)
chain(S[2],3,14,19,20,13,28,13,32,16)
chain(S[6],1,14,17,20,12,27,12,32,15)
l(22,19,28,17,T[4],2);l(23,18,27,17,T[7])
chain(T[4],4,29,23,23,23,12,28,19,32,26,31)
chain(T[5],1,29,21,23,22,13,27);chain(T[2],2,28,26,20,28,24,29)
chain(T[2],2,11,29,25,34,30,31)
l(31,7,33,7,B[6]);l(32,6,32,8,B[7]);p(34,11,B[5])
finish(3,"stealth")

-- Orange double chevron and a field dressing marked with a pulse bolt.
for i=0,1 do
 local x=i*7+18
 chain(R[2],5,x,6,x+9,19,x,32);chain(B[5],3,x,6,x+9,19,x,32)
 chain(B[7],1,x,5,x+9,18);l(x+9,20,x,32,B[4])
end
case(4,14,18,13,R);rect(6,16,13,8,R[4])
rect(7,19,11,3,R[7]);rect(11,15,3,11,S[7])
chain(K,5,18,4,13,14,22,13,13,34)
chain(B[5],3,18,4,13,14,22,13,13,34)
chain(B[7],1,17,4,12,14,21,13,13,31)
finish(4,"hurt_speed")

-- Industrial shelving. Layered lip and anchors distinguish it from a crate.
case(5,5,29,30,S);rect(8,8,23,24,K)
for y=10,30,10 do
 for i=0,1 do
  local x=9+11*i
  local palette=(i==1 and y==10) and T or W
  if y==30 then break end
  case(x,y,10,8,palette);rect(x+1,y+2,7,4,palette[4])
  rect(x+4,y,2,3,palette[6]);rect(x+2,y+4,3,2,palette[7])
 end
end
for y=18,28,10 do rect(7,y,25,2,S[4]);rect(7,y,23,1,S[6]) end
for x=5,32,27 do
 rect(x,7,2,27,S[4]);rect(x,8,1,21,S[6]);rect(x,31,2,3,B[5])
 for y=6,32,6 do screw(x,y) end
end
rect(10,6,17,2,T[4]);rect(12,6,7,1,T[7])
for x=13,25,5 do l(x,31,x-2,33,B[5],2) end
finish(5,"storage")

-- Seedling behind the glass of a return capsule.
case(10,6,20,27,S)
rect(11,8,17,22,T[2]);rect(13,9,14,20,T[3]);rect(13,10,1,17,T[6])
oval(20,27,8,3,W[3]);oval(19,26,7,2,W[4]);oval(18,25,2,1,W[6])
chain(G[4],3,20,26,19,18,23,12);chain(G[7],1,19,25,18,18,22,11)
chain(G[3],5,18,18,13,13,8,12);chain(G[5],3,18,17,13,12,7,11)
chain(G[7],1,17,17,13,13,8,11);chain(G[5],6,22,13,27,9,30,5)
chain(G[6],3,21,12,25,7,31,4);chain(G[7],1,22,13,26,9,32,4)
case(9,30,22,5,S);rect(12,31,15,2,T[4]);rect(13,31,9,1,T[7])
chain(B[4],2,31,26,35,21,35,15,33,11)
chain(B[6],2,30,21,30,27,35,27)
finish(6,"agriculture")

-- Reset dial with opposing loops.
disc(19,19,12,S[2]);disc(19,19,10,S[3]);disc(19,18,9,S[4])
disc(19,19,8,S[2]);disc(19,19,6,B[3]);disc(19,18,5,B[5])
disc(19,18,3,B[6]);rect(18,15,3,7,W[7]);rect(16,17,7,3,W[7])
for i=0,1 do
 local function arc(m,w,c,...)
  local v={...}
  for j=1,#v do v[j]=(i==0 and v[j] or 38-v[j])+m end
  chain(c,w,table.unpack(v))
 end
 local a=i==0 and T or B
 arc(0,4,a[3],5,21,6,14,11,8,18,5,24,6,30,11)
 arc(0,2,a[5],5,21,6,14,11,8,18,5,24,6,30,11)
 arc(-1,1,a[7],5,21,6,14,11,8,18,5,24,6,30,11)
 arc(0,4,a[4],30,5,31,13,23,13);arc(-1,2,a[6],30,5,31,13,23,13)
end
finish(7,"reset")

-- A weathered logbook with a field receiver fixed to its cover.
case(6,7,22,27,W)
rect(8,9,18,23,W[5]);rect(8,30,18,3,W[7]);rect(10,31,14,1,W[5])
rect(7,8,3,24,B[3]);rect(8,8,1,22,B[5])
for y=10,26,5 do rect(5,y,5,2,S[3]);rect(5,y,4,1,S[6]) end
rect(12,10,12,6,W[6]);rect(13,11,8,1,W[3]);rect(13,13,6,1,W[4])
rect(12,18,5,9,W[4]);rect(13,18,2,8,B[5]);l(26,7,31,2,S[6],2)
case(18,13,16,22,S)
rect(20,15,12,6,T[1]);rect(21,16,10,4,T[3])
chain(T[7],1,21,18,24,18,25,16,26,19,27,17,28,18,30,18)
for y=23,29,2 do rect(20,y,7,1,K);p(21,y+1,S[5]) end
disc(30,28,3,K);disc(30,27,2,B[5]);p(29,26,B[7])
case(27,10,6,4,S);rect(21,10,3,3,B[5]);rect(21,9,3,1,B[7])
finish(8,"main_1")

-- Roof aerial and the first return signal from the city.
rect(4,26,9,8,S[3]);rect(7,21,5,13,S[3]);rect(26,24,8,10,S[2]);rect(30,19,4,13,S[4])
for y=25,31,3 do
 for x=7,31,3 do if x<12 or x>26 then rect(x,y,1,2,(x+y)%2==0 and B[5] or S[5]) end end
end
chain(S[2],4,12,33,19,11,26,33);chain(S[6],2,12,33,19,11,26,33)
chain(B[5],2,16,21,22,21,13,30,25,30,16,21)
rect(13,31,14,3,S[3]);rect(11,31,17,1,S[6]);rect(15,33,9,1,B[4])
for _,m in ipairs{-1,1} do
 for i=0,1 do
  local dx=8+i*6
  local dy=4+i*3
  local x=19+dx*m
  chain(T[4],3,x-dy*m//2,11-dy,x,9,x,13,x-dy*m//2,11+dy)
  chain(T[7-i],1,x-dy*m//2,11-dy,x,9,x,13,x-dy*m//2,11+dy)
 end
end
disc(19,11,5,K);disc(19,11,4,B[4]);disc(19,10,3,B[6]);disc(19,10,1,S[7])
finish(9,"main_2")

-- Infected warning mask on a red, chipped hazard triangle.
chain(R[3],5,4,31,19,5,34,31,4,31);chain(R[5],3,4,30,19,5,34,30,4,30)
chain(B[7],1,4,29,19,4,26,16)
oval(19,19,9,9,W[3]);oval(18,18,8,8,G[3]);oval(18,16,7,6,W[5])
chain(W[6],2,12,15,15,12,20,11,23,13)
rect(14,22,11,7,G[3]);rect(16,24,7,5,K)
for x=16,22,2 do rect(x,24,1,3,W[6]) end
chain(K,4,13,18,17,20);chain(K,4,21,20,25,18)
l(13,18,16,19,R[5]);l(21,19,24,18,R[5]);p(15,18,B[6]);p(23,18,B[6])
rect(18,21,2,2,K);chain(W[3],1,19,10,17,13,20,14,19,17)
l(9,30,10,29,S[1],2);p(26,28,R[7])
finish(10,"daily_kill")

-- Parts consignment. Torn-open flaps, serial seal, exposed tubing.
case(6,15,28,18,B)
l(8,15,16,8,W[5],5);l(32,15,25,9,W[6],5)
rect(10,13,20,8,W[2])
for i=0,1 do
 local x=14+i*10
 l(x,17,x+3,9,S[2],8);l(x-2,17,x+2,9,S[5],4)
 disc(x+3,9,4,S[6]);disc(x+3,9,3,S[4]);disc(x+3,9,2,S[1]);p(x+1,8,S[7])
end
rect(9,19,22,11,W[4]);rect(8,19,1,11,W[5])
for i=1,3 do rect(9,20+i*3,21,1,W[3]) end
rect(14,19,4,13,W[6]);rect(15,19,1,12,W[7])
chain(W[5],5,8,17,5,22,15,22,18,17,8,17);l(7,15,17,15,W[7])
chain(B[4],5,22,17,31,17,34,22,24,22,22,17);l(22,15,30,15,B[7])
rect(21,25,8,5,S[6]);rect(22,26,5,1,S[3]);rect(22,28,3,1,S[4])
chain(W[7],1,5,22,8,17,14,17);rect(7,21,6,1,W[4]);rect(10,18,2,3,W[6])
l(21,16,24,22,B[6]);l(30,16,32,22,B[3]);rect(24,18,4,1,B[5]);rect(26,19,2,1,B[5])
finish(11,"daily_scrap")

-- Mechanical timer.
case(15,3,9,5,S);rect(16,4,7,2,B[5]);l(9,12,6,9,S[5],4);l(29,12,32,9,S[5],4)
disc(19,21,14,S[2]);disc(19,20,13,S[6]);disc(19,21,12,S[4]);disc(19,21,11,S[1])
disc(19,21,10,T[2])
for i=0,11 do
 local dx,dy=math.cos(math.pi*i/6),math.sin(math.pi*i/6)
 local function round(f)return math.floor(f+.5)end
 l(19+round(8*dx),21+round(8*dy),19+round(10*dx),21+round(10*dy),i%3==0 and B[6] or S[5])
end
chain(R[5],2,20,10,25,12,29,16,30,20)
chain(T[7],2,13,18,19,21,25,14);disc(19,21,2,B[5]);p(19,20,B[7])
finish(12,"time")

-- Patinated badge with pierced chevrons and enamel star.
case(9,5,21,19,S);rect(11,6,17,13,T[3]);rect(13,6,4,13,T[5]);rect(22,6,4,13,T[5])
chain(B[3],5,7,25,19,33,31,25);chain(B[6],2,7,24,19,32,31,24)
chain(S[4],3,7,20,19,28,31,20);chain(S[6],1,7,19,19,27,31,19)
disc(19,17,10,K);disc(19,17,9,B[5]);disc(19,17,8,B[3]);disc(19,16,7,T[2])
-- Silhouette cut to the individual pixels to keep the five points at 1:1.
for row,shape in ipairs{
 "       #       ","       #       ","      ###      ","      ###      ",
 "     #####     ","###############","  ###########  ","   #########   ",
 "    #######    ","    #######    ","   #########   ","   ###   ###   ",
 "   ##     ##   ","  #         #  "} do
 for i=1,#shape do
  if shape:sub(i,i)=="#" then
   p(11+i,8+row,i<=8 and (row<=7 and B[7] or B[6]) or (row<8 and B[6] or B[5]))
  end
 end
end
finish(13,"experience")

-- Laminated identity pass under a steel clip.
case(6,8,27,26,S);rect(8,10,22,21,W[6]);rect(9,11,20,19,W[7]);rect(8,11,3,19,T[4])
rect(12,13,10,12,S[4]);disc(17,17,3,W[5]);rect(15,14,5,3,W[2]);rect(14,15,2,4,W[3])
oval(17,23,4,2,T[2]);rect(16,21,3,2,B[4])
for y=13,24,3 do rect(23,y,5,1,W[4]);p(28,y,W[5]) end
for x=12,28,2 do rect(x,27,1,2,S[2]) end
case(14,4,11,7,S);rect(16,5,7,2,S[1]);rect(18,3,3,5,S[5])
l(25,30,30,25,S[6]);screw(7,10);screw(30,30)
finish(14,"profile")

-- Folded district map with a red enamel pin.
for x=4,33 do
 local i=(x-4)%10
 local dy=math.floor(((x-4)//10==1 and i or 9-i)/2)
 local fill=(x-4)//10==1 and W[5] or W[6]
 rect(x,13+dy,1,17,fill);p(x,13+dy,W[7]);p(x,29+dy,W[4])
 if i==0 then rect(x,14+dy,1,15,W[7]) end
end
chain(G[4],3,7,20,12,17,17,21,9,24)
chain(T[4],2,6,30,13,25,20,28,27,25,31,27)
chain(S[3],1,11,28,16,22,19,23,25,19,31,21)
chain(R[3],4,18,13,24,22,30,13)
disc(24,11,8,R[3]);disc(24,10,7,R[5]);disc(24,10,4,R[7]);disc(24,10,3,R[2])
chain(R[7],1,18,9,20,6,23,4);l(21,16,24,21,R[6])
finish(15,"map")

atlas:deleteLayer(atlas.layers[1])
local src=app.fs.joinPath(root,"assets/source/relay/growth.aseprite")
local out=app.fs.joinPath(root,"assets/runtime/relay/growth.png")
app.fs.makeAllDirectories(app.fs.filePath(src))
app.fs.makeAllDirectories(app.fs.filePath(out))
atlas:saveAs(src)
atlas:saveCopyAs(out)
print(src,out,#atlas.layers)
