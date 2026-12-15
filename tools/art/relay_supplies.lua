-- Aseprite 1.3. Run from the project root with -b --script tools/art/relay_supplies.lua.
-- Draw at delivery resolution. Each object has a separate layer, local to a 40px tile.
local base = PROJECT_ROOT or app.fs.joinPath(app.fs.filePath(app.scriptPath),"../..")
local atlas=Sprite(320,240,ColorMode.RGB)
local rgba=app.pixelColor.rgba
local function ramp(s)
  local t={}
  for h in s:gmatch("%x+") do
    t[#t+1]=rgba(tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5),16),255)
  end
  return t
end
local S=ramp("10141e 1e2631 313e4d 47596a 657e8a 98aeb0 d1d5bf fff3cc")
local O=ramp("251e20 38312d 4b4837 686445 8b8958 b0aa71 d6c790 f7e0ad")
local B=ramp("281b22 41282b 603534 8e4e35 b96d3d e4984c f9c66a fff1ba")
local A=ramp("10202b 163545 235565 257982 36a9ae 63d9d5 a3fcf2 f7fff0")
local R=ramp("251926 462732 742f35 a53d37 d95340 f57c51 ffac6b ffedbd")
local W=ramp("201e26 453942 6c5851 8f7c68 b4a083 d6c39b f2dfb8 fff6d9")
local G=ramp("1b2321 30392e 48593b 708a47 9ab850 c1d760 e6ee95 feffd2")
local K=S[1]
local tile,spin,ox,oy
local function start()
  tile={}
  for i=0,39 do tile[i]={} end
  spin,ox,oy=0,0,0
end
local function at(x,y,c)
  x,y=x+ox,y+oy
  if x>=0 and y>=0 and x<40 and y<40 then tile[y][x]=c end
end
local function r(x,y,w,h,c)
  for j=y,y+h-1 do for i=x,x+w-1 do at(i,j,c) end end
end
local function line(x,y,a,b,c)
  local n=math.max(1,math.abs(a-x),math.abs(b-y))
  for i=0,n do at(math.floor(x+(a-x)*i/n+.5),math.floor(y+(b-y)*i/n+.5),c) end
end
local function poly(c,...)
  local t={...}
  local min,max=40,0
  for i=2,#t,2 do min=math.min(min,t[i]); max=math.max(max,t[i]) end
  for y=min,max do
    local xs={}
    for i=1,#t,2 do
      local j=i%#t+2
      if j>#t then j=1 end
      local x1,y1,x2,y2=t[i],t[i+1],t[j],t[j+1]
      if (y1<=y and y2>y) or (y1>y and y2<=y) then
        xs[#xs+1]=x1+(y-y1)*(x2-x1)/(y2-y1)
      end
    end
    table.sort(xs)
    for i=1,#xs,2 do
      for x=math.ceil(xs[i]),math.floor(xs[i+1]) do at(x,y,c) end
    end
  end
  for i=1,#t,2 do local j=(i+1)%#t+1;line(t[i],t[i+1],t[j],t[j+1],c) end
end
local function oval(x,y,w,h,c)
  for j=-h,h do
    local u=math.floor(w*math.sqrt(1-(j/(h+.25))^2)+.25)
    r(x-u,y+j,2*u+1,1,c)
  end
end
local function bolt(x,y)
  r(x,y,2,2,K);at(x,y,S[7]);at(x+1,y,S[4])
end
local function plate(x,y,w,h,m)
  r(x+1,y,w-2,h,m[2]);r(x,y+1,w,h-2,m[2])
  r(x+1,y+1,w-2,h-3,m[4])
  r(x+1,y,w-2,1,m[6]);r(x,y+1,1,h-3,m[5])
  r(x+1,y,math.max(1,w//3),1,m[7])
  r(x+w-2,y+2,1,h-3,m[3])
  r(x+1,y+h-2,w-2,1,m[3])
  at(x+1,y+1,m[5]);at(x+w-2,y+1,m[5])
end
local function band(x,y,w,m)
  r(x,y,w,4,K)
  r(x,y,w-1,1,m[5]);r(x,y+1,w-1,2,m[3])
  r(x+2,y,3,1,m[7]);r(x+2,y+1,2,2,m[5])
  r(x+w-4,y,2,3,m[2]);at(x+w-2,y+1,m[5])
end
local function lens(x,y,n,m)
  oval(x,y,n+2,n+2,K);oval(x,y-1,n+1,n+1,S[5])
  oval(x,y,n+1,n+1,S[2]);oval(x,y,n,n,m[2])
  oval(x,y+1,n-1,n-1,m[4]);oval(x+1,y+1,n-2,n-2,m[5])
  r(x-2,y-2,2,2,m[7]);at(x-1,y-2,m[8]);at(x-2,y,m[6])
  at(x+1,y+n-1,m[7])
end
local function finish(id,key)
  local img=Image(40,40,ColorMode.RGB)
  local function sample(x,y)
    if spin~=0 then
      local a,b=x-19.5,y-19.5
      local c,s=math.cos(spin),math.sin(spin)
      x,y=math.floor(20+c*a+s*b),math.floor(20-s*a+c*b)
    end
    if tile[y] then return tile[y][x] end
  end
  for y=0,39 do for x=0,39 do
    local c=sample(x,y)
    if not c then
      if sample(x-1,y) or sample(x+1,y) or sample(x,y-1) or sample(x,y+1) then c=rgba(9,12,19,255)
      elseif sample(x-1,y-2) or sample(x-1,y-1) then c=rgba(4,10,16,140) end
    end
    if c then img:putPixel(x,y,c) end
  end end
  local layer=atlas:newLayer()
  layer.name=key
  atlas:newCel(layer,1,img,Point((id%8)*40,(id//8)*40))
end

local function battery()
  -- Housing is rolled toward the viewer. The glass window carries its own specular ramp.
  spin=.23
  plate(13,5,15,31,S)
  r(16,2,8,4,K);r(17,2,6,3,W[5]);r(17,2,3,2,W[8]);r(21,2,2,3,B[4])
  band(11,5,18,S)
  r(13,9,14,22,S[2]);r(14,9,1,22,S[7]);r(26,11,1,19,S[4])
  r(16,10,9,20,A[2]);r(16,10,1,19,A[4]);r(23,10,1,19,A[3])
  for i=0,3 do
    local y=11+i*5
    r(17,y,6,4,A[4]);r(17,y,4,3,A[5]);r(18,y,2,3,A[6])
    r(17,y,6,1,A[7]);at(22,y+1,A[6]);at(18,y,A[8])
  end
  r(12,9,1,20,S[4]);r(27,9,1,21,S[3])
  for _,y in ipairs{10,24} do
    r(12,y,3,4,S[3]);r(12,y,3,1,S[7]);bolt(13,y+1)
    r(25,y,3,4,S[2]);r(25,y,3,1,S[5]);at(26,y+1,B[6])
  end
  band(11,30,18,S);r(14,34,12,2,S[2]);r(15,34,3,1,S[4])
  for i=0,2 do line(17+3*i,31,18+3*i,30,B[6]) end
  r(14,6,5,1,B[5]);at(15,6,B[8])
end

local function pack(big)
  local m=big and B or O
  r(14,3,12,6,S[2]);r(16,4,8,3,nil)
  r(15,2,9,1,W[6]);r(14,3,1,3,W[4])
  for _,x in ipairs{7,26} do plate(x,6,7,28,m) end
  plate(8,8,23,28,m)
  poly(m[3],10,9,25,9,27,13,27,34,23,36,10,35,8,31,8,14)
  r(9,15,17,15,m[4]);r(11,15,10,13,m[5])
  for _,x in ipairs{3,29} do
    plate(x,18,7,15,m);plate(x,17,7,6,m)
    r(x+2,20,3,5,W[2]);r(x+2,21,2,2,W[6]);r(x+2,27,3,1,m[5])
    at(x+1,30,m[6]);r(x+4,23,1,8,m[3])
  end
  for i=0,2 do
    r(9,15+i*3,18,2,m[3]);r(10,15+i*3,16,1,m[6])
    for x=11,24,4 do r(x,15+i*3,1,2,m[4]) end
  end
  plate(8,6,22,10,m)
  r(10,8,16,3,m[5]);r(11,7,5,1,m[6]);line(22,8,27,10,m[4])
  r(15,10,8,4,W[2]);r(16,10,6,3,B[4]);r(17,11,3,1,W[7])
  for _,x in ipairs{11,24} do
    r(x,6,3,16,W[2]);r(x,6,2,14,W[4]);r(x,7,1,5,W[6])
    plate(x-1,12,5,5,S);r(x,13,3,2,K);at(x+1,13,W[6])
    r(x+1,18,1,3,W[3])
  end
  plate(10,23,17,11,m)
  r(11,24,14,1,m[5]);r(11,25,15,1,m[2]);r(12,26,12,1,m[6]);r(22,25,2,3,B[7])
  r(12,28,7,4,m[5]);r(12,29,4,1,m[6]);at(13,30,m[4])
  r(21,29,3,2,S[2]);r(21,29,2,1,A[6])
  line(9,33,12,35,W[3]);line(12,35,23,35,W[2])
  r(11,33,14,1,m[2]);r(11,32,11,1,m[4])
  for x=12,20,2 do at(x,32,m[6]) end
  for _,x in ipairs{4,30} do
    r(x+1,26,3,1,m[3]);r(x+1,27,1,4,m[5]);at(x+2,31,m[6]);at(x+3,26,m[2])
    line(x,18,x+2,17,m[7]);at(x+1,19,m[5])
  end
  r(14,7,7,1,m[7]);at(14,8,m[6]);at(20,6,m[5]);r(15,12,7,1,B[3])
  at(17,10,B[7]);r(16,11,4,1,W[7])
  r(22,28,1,3,W[2]);at(22,29,B[8])
  if big then
    plate(4,4,30,6,O)
    for _,x in ipairs{10,25} do r(x,4,3,6,W[2]);r(x,4,1,4,W[5]) end
    r(17,11,4,1,B[6]);r(27,20,3,11,S[3])
    for x=15,21,4 do r(x,28,2,4,B[7]) end
  end
end

local function vest(heavy)
  local m=heavy and S or O
  poly(S[2],3,12,6,5,12,3,16,7,23,7,27,3,33,5,36,12,31,14,31,31,27,36,11,35,7,31,7,14)
  r(13,5,14,4,K);r(15,6,10,1,W[5])
  for _,x in ipairs{7,25} do
    plate(x,4,7,13,m);r(x+1,5,2,6,m[5])
    r(x+1,9,5,3,S[2]);r(x+2,9,3,1,W[6])
    if heavy then plate(x-3,5,13,7,S);r(x-2,7,9,2,B[5]);r(x,7,5,1,B[7]) end
  end
  plate(7,17,26,17,m)
  for y=17,28,4 do r(7,y,26,2,S[2]);r(7,y,26,1,m[5]) end
  poly(S[2],10,12,15,10,26,10,30,15,28,25,12,25,9,19)
  poly(S[5],10,13,15,10,25,10,29,14,28,22,25,24,14,23,10,19)
  poly(S[4],11,14,15,11,24,11,27,14,26,20,24,23,14,22,11,20)
  poly(S[3],24,12,28,14,27,22,23,23,20,22)
  line(12,13,15,11,S[7]);line(15,11,21,11,S[6])
  plate(13,13,13,5,S);r(14,14,11,2,K);r(15,14,6,1,heavy and B[7] or A[6])
  for x=14,24,4 do r(x,19,2,1,S[6]);r(x,20,2,1,S[2]) end
  for i=0,2 do
    local x=9+i*7
    plate(x,23,7,10,m);plate(x,22,7,5,m)
    r(x+1,24,4,1,m[5]);r(x+2,25,2,4,W[2]);at(x+2,26,W[7]);r(x+2,30,3,1,m[5])
  end
  if not heavy then
    poly(O[3],3,12,6,6,9,5,8,13,5,15)
    line(3,12,6,6,O[6]);line(5,11,7,7,O[5])
    poly(O[3],31,6,34,7,36,12,33,14,31,13)
    line(33,7,35,11,O[5])
  end
  line(11,14,13,12,S[6]);at(12,16,S[7]);at(14,17,S[6])
  line(24,18,26,16,S[5]);line(19,21,22,21,S[5])
  for _,x in ipairs{10,17,24} do
    r(x,31,4,1,m[4]);at(x,31,m[6]);r(x+3,26,1,5,m[3])
    at(x,23,m[7]);at(x+1,28,W[6])
  end
  r(12,34,15,1,S[3]);r(12,34,6,1,W[4]);bolt(18,34)
  if heavy then
    for _,x in ipairs{5,29} do plate(x,15,5,13,S);r(x+1,18,2,5,B[6]);bolt(x+1,24) end
  end
end

local function medical()
  -- A sealed field injector, straight diagonal contour without resampling.
  for i=0,10 do at(2+i,37-i,S[6]);at(2+i,38-i,S[3]) end
  poly(S[3],8,28,12,24,15,27,11,31)
  line(9,28,12,25,W[7]);line(10,30,13,27,S[5])
  poly(S[2],18,16,30,4,35,9,23,21)
  line(22,14,31,5,S[7]);line(24,14,32,6,S[5]);line(26,16,34,8,S[4])
  poly(R[3],26,4,29,2,37,10,35,13)
  line(27,4,35,12,R[5]);line(29,2,37,10,R[6]);line(29,2,31,4,W[8])
  poly(S[2],8,23,22,9,30,17,16,31)
  poly(A[6],9,23,21,11,28,18,16,30)
  poly(A[3],11,24,20,15,26,20,16,30)
  poly(R[4],10,23,17,16,23,22,16,29)
  line(11,23,17,17,R[7]);line(12,23,18,17,R[6]);line(10,23,21,12,W[8])
  line(15,26,20,21,R[5]);line(16,28,26,18,A[6])
  for i=0,2 do line(15+i*3,20-i*3,16+i*3,21-i*3,S[2]) end
  poly(S[4],17,10,20,8,31,19,29,22)
  line(18,10,29,21,W[7]);line(20,9,30,19,S[6]);at(22,13,S[8])
  line(15,28,17,30,S[5])
end

local function scrap()
  poly(S[3],3,19,15,8,22,10,27,16,30,16,36,23,25,35,9,33,3,28)
  poly(B[3],3,21,13,10,20,12,21,21,12,30,3,27)
  line(3,21,13,10,B[7]);line(3,22,19,22,B[5])
  for i=0,3 do line(5+i*3,20,13+i*2,12,B[4]) end
  for i=0,1 do
    local x=22+6*i
    poly(S[3],x-4,17,x+1,4,x+6,6,x+1,20)
    line(x-4,17,x+1,4,S[6]);line(x-3,17,x+2,5,S[5])
    line(x,15,x+4,6,S[2]);line(x+1,4,x+6,6,W[7])
  end
  for i=0,2 do
    local m=i==1 and S or B
    local x=10+i*6
    poly(m[3],x,29,x+13,16,x+17,19,x+4,33)
    line(x,29,x+13,16,m[7]);line(x+1,29,x+14,16,m[5]);line(x+4,32,x+16,20,m[2])
    oval(x+2,31,3,3,m[5]);oval(x+2,31,2,2,K);at(x+2,32,m[3])
  end
  for i=0,7 do
    local x=math.floor(13+8*math.cos(.7854*i))
    local y=math.floor(19+8*math.sin(.7854*i))
    plate(x-2,y-2,5,5,S)
  end
  oval(13,20,8,8,S[2]);oval(13,18,8,7,S[6]);oval(13,19,7,7,S[4])
  oval(13,20,5,5,S[3]);oval(13,19,4,4,B[6]);oval(13,20,3,3,B[3]);oval(13,19,2,2,K)
  at(8,15,S[8]);at(9,14,S[8]);line(15,24,18,21,S[5])
end

local function gauze()
  spin=.14
  poly(W[4],4,18,17,9,32,15,36,28,16,35,4,29)
  poly(W[6],5,18,20,13,35,20,17,26,5,23)
  for i=0,4 do line(7,20+i*2,16,24+i*2,W[i%2+4]) end
  plate(12,9,22,20,W)
  r(13,12,17,14,W[6]);r(15,13,8,13,W[7]);r(30,12,2,15,W[5])
  for y=19,26,3 do r(13,y,4,1,W[5]);r(27,y-1,5,1,W[4]) end
  oval(22,10,11,5,W[7]);oval(22,10,9,4,W[5]);oval(22,10,8,3,W[8])
  oval(22,10,6,2,W[5]);oval(22,11,5,2,W[3]);r(19,11,7,1,S[1])
  r(20,15,4,11,R[5]);r(16,18,12,4,R[5]);r(16,18,10,1,R[6]);r(20,15,1,11,R[6])
  line(17,29,32,25,W[4]);line(17,30,30,27,W[7])
end

local function seeds(wheat)
  spin=wheat and .18 or -.2
  local m=wheat and O or B
  plate(7,5,26,30,m)
  r(9,9,21,20,W[5]);r(10,9,18,17,W[6]);r(10,9,16,4,W[7])
  r(8,7,23,1,m[2]);r(9,9,22,1,m[4]);r(10,28,20,2,W[3])
  for x=9,30,3 do r(x,5,1,2,m[3]);at(x,33,W[6]) end
  r(10,11,8,2,m[3]);r(19,11,3,2,m[4])
  for i=0,3 do r(24+i*2,11,1,2,m[4]) end
  line(19,28,20,17,O[2])
  if wheat then
    for i=0,2 do
      poly(O[3],18,21+i*3,14,17+i*3,17,17+i*3,19,19+i*3)
      line(15,17+i*3,18,19+i*3,G[4])
      poly(G[3],21,22+i*3,21,19+i*3,25,16+i*3,24,19+i*3)
      line(21,20+i*3,24,17+i*3,G[5])
    end
    oval(20,16,1,2,O[3])
  else
    poly(G[3],20,25,14,24,12,20,16,20,20,23)
    poly(G[4],21,25,23,21,27,20,25,24)
    oval(20,18,4,4,R[3]);oval(20,17,3,3,R[5]);r(18,15,2,2,R[7]);at(21,19,R[6])
  end
  r(10,31,10,1,W[7]);r(22,31,5,1,m[5])
  line(29,27,31,25,W[7]);at(9,25,m[2])
end

local function vial()
  spin=-.16
  plate(15,5,10,16,A)
  r(16,9,8,9,A[2]);r(17,9,1,9,A[7]);r(22,11,1,6,A[4])
  plate(13,3,14,6,B)
  for x=15,23,2 do r(x,5,1,3,B[3]) end
  poly(A[4],15,15,24,15,34,30,33,34,30,36,9,36,6,34,5,30)
  poly(A[2],16,15,23,15,32,30,31,33,8,33,7,30)
  poly(A[5],12,23,26,22,32,31,30,34,9,33,7,31)
  poly(A[4],24,23,29,24,33,31,30,34,11,34,10,32,26,32)
  oval(20,23,8,2,A[6]);line(13,23,20,22,A[7]);r(14,27,3,2,A[7])
  line(8,31,16,16,A[7]);line(9,29,14,20,A[8]);r(10,35,11,1,S[7])
  for _,p in ipairs{{23,30},{19,28},{17,31},{21,19},{19,14},{16,25}} do at(p[1],p[2],A[8]) end
end

local function key(n)
  local m=({O,B,A})[n]
  local high=({G,B,A})[n]
  poly(W[3],10,15,15,10,36,31,32,35)
  for i=0,2 do
    local x=21+i*4
    local h=2+((n+i)%3)
    poly(m[5],x,x+3,x+3,x,x+3+h,x+h,x+1,x+h+4,x-h+1,x+h+2)
    line(x-h+1,x+h+2,x,x+1,m[7])
  end
  poly(m[4],11,14,14,11,36,32,33,35)
  line(13,12,35,33,m[7]);line(15,13,34,32,m[6]);line(16,17,32,33,m[3])
  line(21,19,33,31,W[8])
  line(16,20,21,15,S[2]);line(15,19,20,14,W[7])
  if n==1 then
    oval(12,12,9,9,m[3]);oval(12,11,9,8,m[6]);oval(12,11,8,7,m[4])
  elseif n==2 then
    plate(4,4,17,17,m);r(5,10,14,7,m[5]);r(7,18,11,1,m[3])
  else
    poly(m[4],3,10,11,3,17,4,22,10,20,17,13,22,6,19)
    line(4,10,11,3,m[7]);line(11,3,17,4,m[6]);line(7,18,13,21,m[3])
  end
  oval(11,10,5,5,m[2]);oval(11,10,4,4,m[7]);oval(11,10,3,3,K)
  line(3,8,9,3,S[6]);line(3,9,8,13,S[4]);line(9,3,13,4,S[7])
  plate(3,16,11,12,S);r(4,17,9,8,m[3]);r(5,18,7,6,high[4])
  for i=1,n do r(5+3*i-n*1-1,19,1,4,high[8]) end
  at(6,17,W[7])
end

local function long(kind,elite)
  -- Diagonal equipment portraits. Keep a dark silhouette separating the profiles.
  local m=elite and B or S
  local e=elite and B or A
  local coat=kind==2 and R or m
  poly(S[2],2,26,9,20,16,19,14,25,8,28,5,33,2,33)
  poly(S[4],2,26,10,20,14,21,11,24,6,27,5,30,3,31)
  line(2,26,10,20,S[6]);line(4,27,10,23,S[5])
  line(3,30,4,32,W[5]);line(6,27,9,25,m[2]);at(3,26,W[8])
  poly(S[2],13,21,18,20,20,25,19,30,14,33,13,30,15,26)
  line(16,26,15,31,S[4]);line(17,26,16,29,m[5]);line(15,31,18,29,S[5])
  poly(S[2],20,20,25,16,27,21,31,24,27,28,24,26)
  line(24,22,28,26,S[5]);line(24,21,29,25,S[3]);line(26,26,30,23,coat[6])
  poly(S[3],23,14,35,5,37,8,35,12,26,19)
  line(24,14,36,5,S[6]);line(26,15,37,7,S[4])
  if kind==3 then
    poly(S[2],12,14,21,7,24,9,21,14,15,17)
    line(13,13,21,7,m[6]);line(15,14,21,9,S[4]);line(14,14,16,16,S[6])
    line(19,8,22,11,m[7]);line(21,7,23,9,A[5]);at(22,7,A[7])
    line(12,15,14,17,S[2]);line(18,11,20,13,S[2])
    poly(S[3],30,8,35,4,38,6,37,8,33,11)
    line(30,8,35,4,m[6]);line(35,5,37,7,S[7])
  elseif kind==2 then
    poly(S[4],23,16,34,8,38,12,27,21)
    line(27,18,37,11,S[7]);line(28,19,37,12,S[3])
    line(34,8,37,11,R[6]);line(33,9,36,12,S[1])
    poly(W[3],11,16,20,10,25,15,16,20)
    line(12,16,20,10,B[7]);line(13,17,21,11,B[4])
  else
    poly(m[3],12,17,16,12,22,12,23,15,19,18)
    line(14,15,17,12,m[7]);r(17,12,4,1,S[6]);r(17,13,4,2,S[2]);at(20,13,e[6])
    line(32,7,34,10,S[7]);line(31,8,33,11,S[2])
  end
  poly(S[2],9,21,23,12,26,14,29,18,22,24,18,24,15,27,11,24)
  poly(m[4],10,20,23,11,26,15,19,20,14,24)
  line(10,20,23,11,m[7]);line(11,20,23,12,m[6]);line(12,21,20,16,m[5])
  r(16,26,1,4,S[5]);at(17,26,W[7]);at(29,24,S[6])
  line(11,21,13,24,S[7]);line(13,19,15,21,m[3])
  poly(S[2],15,21,22,16,24,18,17,23)
  line(16,21,22,17,e[5]);line(17,21,21,18,e[7]);at(17,20,A[8])
  poly(coat[4],22,13,27,9,32,14,26,18)
  line(22,13,27,9,coat[7]);line(26,17,31,14,coat[2])
  for i=0,2 do line(24+i*2,13-i,25+i*2,14-i,coat[2]) end
  line(23,14,25,16,S[6]);bolt(14,22)
  if kind==2 then
    poly(R[4],19,23,23,20,29,20,30,23,25,26,21,25)
    line(22,23,28,20,B[6]);line(24,24,29,21,R[6]);line(26,26,30,23,S[6])
    line(17,24,23,20,B[6]);line(18,25,23,21,R[4])
  elseif kind==3 then
    line(31,9,36,5,W[6]);line(32,11,37,7,S[5]);line(35,6,37,8,W[7])
    line(18,7,22,4,S[6]);line(18,8,22,5,S[3]);line(22,4,25,7,S[5]);line(19,8,22,10,S[2])
    line(23,5,25,7,A[6]);at(23,6,A[8])
    line(24,17,29,13,S[5]);line(26,18,31,14,m[6])
  end
  if kind==1 then line(24,11,29,15,S[6]);line(36,6,37,8,S[7]);line(6,27,10,24,S[6]) end
  if elite then
    line(8,22,10,25,B[6]);line(9,21,11,24,W[7])
    line(21,14,24,17,B[7]);line(22,13,25,16,K)
    line(27,19,30,16,R[5]);line(28,19,31,16,R[7])
    line(15,21,21,17,A[6])
  end
end

local function blade(kind,elite)
  local m=elite and B or S
  local e=({S,A,B})[kind]
  poly(S[2],4,29,12,21,19,27,10,36,5,37,2,34)
  line(3,33,13,23,m[6]);line(6,34,14,26,B[4])
  line(4,35,14,25,W[3]);line(6,35,15,26,B[3])
  for i=0,3 do
    line(5+2*i,31-2*i,8+2*i,34-2*i,S[2])
    at(6+i*2,32-i*2,W[6])
  end
  line(3,34,6,37,m[6]);line(4,33,7,36,m[4]);at(5,35,W[8])
  if kind==1 then
    poly(S[3],12,21,32,3,36,3,34,11,19,27)
    poly(S[5],13,22,32,3,36,3,28,12,16,25)
    line(13,22,32,3,S[7]);line(16,23,34,5,S[4])
    poly(S[6],18,25,35,5,33,11,20,25)
    line(20,25,33,11,S[8]);line(19,25,29,15,S[7])
    line(15,21,23,13,S[3])
  else
    poly(e[3],11,21,24,8,37,2,35,13,20,28)
    poly(e[5],14,22,24,9,36,3,31,11,18,25)
    line(17,24,35,5,e[7]);line(21,19,36,3,e[8])
    line(20,26,34,12,e[7]);line(17,17,24,9,e[6])
    if kind==3 then
      poly(R[4],21,20,28,11,34,9,30,14)
      line(20,23,34,9,B[7]);line(10,18,14,13,B[6])
    end
  end
  poly(m[3],7,20,11,18,22,29,21,32,19,32,8,22)
  line(7,20,19,32,m[6]);line(9,20,20,31,m[4]);line(11,19,21,29,m[7])
  plate(12,22,6,6,m);r(14,24,2,2,e[7])
  if elite then
    poly(B[4],8,20,17,15,12,21)
    poly(B[5],19,28,24,22,22,30)
    line(16,18,21,23,B[6]);line(17,17,22,22,B[7])
    line(8,20,16,15,B[7]);line(22,27,24,22,W[7])
  end
end

local function vision()
  plate(6,7,27,17,O);plate(10,5,19,9,S)
  r(12,7,15,2,S[2]);r(13,7,6,1,S[6])
  plate(5,11,29,8,S)
  for _,x in ipairs{10,28} do
    plate(x-5,12,12,16,S)
    for k=0,2 do r(x-5,13+k*2,11,1,S[2]);r(x-4,13+k*2,3,1,S[5]) end
    lens(x,24,6,A)
    line(x-5,20,x-2,18,W[8])
    r(x-3,26,4,1,A[3]);at(x+2,24,A[8])
  end
  plate(16,13,7,8,O);bolt(18,15);r(17,19,4,1,B[6])
end

local function suit()
  for _,pair in ipairs{{8,1},{31,-1}} do
    local x,d=pair[1],pair[2]
    plate(x-4,6,9,10,S);plate(x-2,15,6,13,S)
    r(x-1,14,3,10,S[7]);r(x-1,16,1,8,B[5])
    for y=16,22,3 do r(x-2,y,5,1,S[3]) end
    oval(x,10,3,3,S[2]);bolt(x-1,9)
    plate(x-3,23,8,13,B);r(x-1,26,3,7,S[2]);r(x,27,1,5,A[6])
    r(x-3,34,8,2,S[5]);r(x-3,36,8,1,S[3])
    for i=0,2 do line(x,3+i*2,x+10*d,9+i*2,S[6-i]) end
    line(x,27,x+10*d,17,S[2]);line(x,26,x+10*d,16,S[6])
  end
  plate(15,6,10,20,S)
  for i=0,3 do band(15,7+i*4,10,S) end
  r(18,9,4,10,A[2]);r(19,10,2,8,A[6]);r(19,10,1,4,A[8])
  plate(13,22,14,6,O);r(17,24,6,2,B[5])
end

local function aim()
  spin=-.10
  for i=7,32,4 do
    r(i,4,2,32,B[5]);r(4,i,32,2,B[5]);at(i,4,B[7]);at(4,i,B[7])
  end
  plate(6,6,28,28,S)
  r(8,8,23,23,A[2])
  for i=10,29,4 do r(9,i,21,1,A[3]);r(i,9,1,21,A[3]) end
  for _,p in ipairs{{9,9},{9,28},{28,9},{28,28}} do bolt(p[1],p[2]) end
  oval(19,19,9,9,A[6]);oval(19,19,8,8,S[2]);oval(19,19,6,6,A[3]);oval(19,19,5,5,A[2])
  r(9,19,7,1,A[7]);r(23,19,7,1,A[7]);r(19,9,1,7,A[7]);r(19,23,1,7,A[7])
  r(18,18,3,3,R[6]);at(19,19,W[8])
  r(12,31,5,1,A[5]);r(18,31,2,1,B[7])
end

local function core()
  for i=0,7 do
    local x=math.floor(20+13*math.cos(.7854*i))
    local y=math.floor(20+13*math.sin(.7854*i))
    plate(x-3,y-3,7,7,S);bolt(x-1,y-1)
  end
  oval(20,20,14,14,S[2]);oval(20,19,13,13,S[5]);oval(20,20,12,12,S[3])
  oval(20,20,11,11,K);oval(20,20,9,9,R[3])
  for i=0,7 do
    local x=math.floor(20+11*math.cos(.7854*i))
    local y=math.floor(20+11*math.sin(.7854*i))
    r(x-1,y-1,3,3,B[4]);r(x-1,y-1,2,1,B[7])
  end
  poly(R[5],12,21,19,9,27,20,20,31);poly(B[6],16,19,19,11,23,19,20,27)
  poly(W[8],18,18,19,15,21,19,20,24)
  line(13,20,19,10,R[7]);line(15,23,20,30,R[4]);line(21,29,27,20,B[7])
end

local function optic(elite)
  local m=elite and B or S
  local glass=elite and B or A
  spin=-.28
  plate(11,22,16,8,S);r(13,25,13,2,K)
  for k=0,2 do r(13+4*k,28,2,2,m[6]) end
  plate(5,13,28,11,m)
  plate(3,11,8,15,S);r(5,12,1,12,m[6]);r(8,12,1,12,S[2])
  r(12,16,12,1,m[6]);r(14,18,11,3,S[3]);r(15,13,2,10,S[2])
  plate(13,9,8,5,S);r(15,10,4,1,m[5]);bolt(16,17)
  plate(22,11,9,15,m);r(24,13,1,11,m[6])
  lens(29,18,6,glass)
  r(25,19,8,1,glass[2]);r(30,14,1,8,glass[2]);at(30,19,R[7])
end

local function device(kind,elite)
  local m=elite and B or S
  if kind==5 then
    spin=.17
    plate(5,9,30,24,m);r(7,11,26,19,K)
    for i=0,2 do
      local x=8+i*8
      plate(x+1,5,4,6,B)
      plate(x,10,7,20,S)
      r(x+1,13,5,14,A[3])
      for j=0,3 do
        r(x+1,13+j*4,5,3,A[5]);r(x+2,13+j*4,2,3,A[6]);r(x+2,13+j*4,1,2,A[8])
        at(x+5,15+j*4,A[4])
      end
    end
    band(6,9,28,m);band(6,28,28,m)
    bolt(8,29);bolt(29,29)
    if elite then plate(13,17,14,7,B);r(15,18,10,3,S[2]);r(17,19,6,1,B[7]) end
    return
  end
  spin=-.44
  plate(8,10,17,6,S)
  for i=0,3 do r(10+4*i,10,2,3,m[6]) end
  plate(4,14,28,13,m)
  r(5,16,24,1,m[5]);r(6,23,24,2,m[3])
  for i=0,3 do r(6+3*i,18,2,6,S[2]);r(6+3*i,18,1,3,S[5]) end
  bolt(6,15)
  if kind==1 then
    plate(15,15,5,11,B);r(16,16,2,7,B[6]);r(11,16,3,1,A[7])
    plate(20,12,10,17,S)
    lens(28,20,7,W)
    oval(28,20,5,5,W[8]);r(27,14,1,13,W[8])
    r(20,19,18,1,W[8]);at(36,18,B[6]);at(35,16,B[7])
  elseif kind==2 then
    plate(4,15,18,9,S);r(6,17,13,5,S[2])
    r(7,18,8,2,R[4]);r(7,18,5,1,R[7]);bolt(17,18)
    lens(25,20,5,R)
    r(25,20,14,1,R[6]);r(25,19,8,1,R[5]);r(25,20,5,1,W[8]);at(33,20,R[7])
  elseif kind==3 then
    plate(7,12,19,17,B)
    for x=9,19,4 do
      r(x,14,3,13,B[3]);r(x,14,2,11,B[5]);r(x,15,1,6,B[7])
    end
    plate(20,12,6,17,S)
    oval(29,20,7,8,S[5]);oval(29,21,6,7,S[2]);oval(30,21,4,5,K)
    r(28,22,4,1,B[5]);r(29,21,3,1,R[5])
  else
    plate(9,12,18,16,m)
    for i=0,3 do
      local x=11+i*4
      r(x,15,3,10,S[2]);r(x,16,2,7,K);r(x,24,2,1,m[5]);at(x,25,m[7])
    end
    oval(30,20,6,7,S[5]);oval(31,21,5,6,S[3]);oval(31,21,4,5,K)
    line(29,15,33,16,S[7]);r(33,21,1,3,S[3])
  end
  if elite then
    r(9,10,15,2,B[5]);r(9,10,8,1,B[7])
    for x=6,10,4 do line(x,25,x+3,22,B[6]);line(x,26,x+3,23,B[7]) end
  end
end

start(); battery(); finish(0,"battery_basic")
start(); medical(); finish(1,"medical_needle")
start(); scrap(); finish(2,"scrap")
start(); long(1,false); finish(3,"rifle_basic")
start(); blade(1,false); finish(4,"knife_basic")
start(); vest(false); finish(5,"armor_basic")
start(); pack(false); finish(6,"backpack_small")
start(); vision(); finish(7,"nightvision")
start(); suit(); finish(8,"exoskeleton")
start(); aim(); finish(9,"aim_assist")
start(); seeds(false); finish(10,"seed_catalyst")
start(); seeds(true); finish(11,"seed_material")
start(); vial(); finish(12,"catalyst")
start(); long(1,true); finish(13,"rifle_advanced")
start(); optic(false); finish(14,"scope_basic")
start(); blade(3,false); finish(15,"trade_blade")
start(); long(2,false); finish(16,"scatter_basic")
start(); long(3,false); finish(17,"sniper_basic")
start(); blade(2,false); finish(18,"energy_blade")
start(); key(1); finish(19,"suburbs_key")
start(); key(2); finish(20,"armory_key")
start(); key(3); finish(21,"city_key")
start(); core(); finish(22,"boss_core")
start(); device(1,false); finish(23,"tactical_light")
start(); device(2,false); finish(24,"tactical_laser")
start(); device(3,false); finish(25,"tactical_launcher")
start(); gauze(); finish(26,"bandage")
start(); device(4,false); finish(27,"muzzle_basic")
start(); device(5,false); finish(28,"capacitor_basic")
start(); vest(true); finish(29,"armor_advanced")
start(); pack(true); finish(30,"backpack_large")
start(); optic(true); finish(31,"scope_advanced")
start(); device(1,true); finish(32,"tactical_light_advanced")
start(); device(2,true); finish(33,"tactical_laser_advanced")
start(); device(3,true); finish(34,"tactical_launcher_advanced")
start(); device(4,true); finish(35,"muzzle_advanced")
start(); device(5,true); finish(36,"capacitor_advanced")
start(); long(2,true); finish(37,"scatter_advanced")
start(); long(3,true); finish(38,"sniper_advanced")
start(); blade(1,true); finish(39,"knife_advanced")
start(); blade(2,true); finish(40,"energy_blade_advanced")
-- Recessed, desaturated module guides. Leave a clear gap between guides and
-- the larger, high-contrast installed modules on the same surface.
local M=ramp("12222d 1d333e 294551 3a5762 466772 537880 648990 80a4ab")
start()
oval(19,19,9,9,M[4]);oval(19,18,8,8,M[6]);oval(19,19,7,7,M[1])
for _,i in ipairs({7,25}) do
  r(18,i,3,7,M[2]);r(i,18,7,3,M[2])
end
for _,i in ipairs({7,25}) do r(i,19,7,1,M[7]);r(19,i,1,7,M[7]) end
r(18,18,3,3,M[6]);at(18,18,M[8])
finish(41,"slot_scope")
start()
plate(8,16,16,8,M);plate(13,13,16,14,M)
for i=0,2 do r(15+i*4,16,2,8,M[1]);r(15+i*4,24,2,1,M[6]) end
r(27,14,2,11,M[6]);r(27,18,1,4,M[8])
finish(42,"slot_muzzle")
start()
r(8,19,24,2,M[5]);plate(12,10,6,20,M);plate(22,10,6,20,M)
r(14,13,2,12,M[2]);r(24,13,2,12,M[2]);r(14,13,2,3,M[7]);r(24,13,2,3,M[7])
finish(43,"slot_capacitor")
start()
plate(7,16,12,8,M);plate(16,13,6,14,M);r(20,16,2,8,M[7])
for n=-1,1 do line(24,19+n*3,30,19+n*6,M[6]);line(24,20+n*3,30,20+n*6,M[4]) end
finish(44,"slot_tactical")
-- HUD instruments, centred in the inner 24px of each tile for 1:1 display.
start()
poly(R[3],10,15,14,11,17,11,19,13,21,13,23,11,26,11,29,14,29,20,20,29,10,19)
poly(R[5],10,15,14,11,17,11,20,14,23,11,26,11,28,13,28,18,19,26,10,18)
poly(R[6],11,15,14,12,17,12,19,14,15,19,11,18)
r(13,14,3,1,R[8]);at(12,15,R[7]);line(22,13,25,12,R[7])
poly(R[4],26,20,19,26,14,21,19,23)
r(10,19,5,1,R[8]);line(15,19,17,16,R[8]);line(17,16,20,22,R[8])
line(20,22,22,18,R[8]);r(22,18,7,1,R[8])
finish(45,"hud_heart")
start()
plate(10,12,20,17,S);r(11,14,18,12,S[2])
for _,x in ipairs({12,24}) do
  r(x,10,4,2,S[6]);r(x,10,2,1,S[8]);r(x,15,4,10,A[3])
  for y=15,24,3 do r(x,y,4,2,A[5]);r(x,y,1,1,A[7]) end
end
poly(B[5],21,13,23,13,21,18,24,18,17,26,19,20,16,20)
poly(B[7],21,13,22,13,20,18,23,18,18,24,20,19,17,19)
r(12,27,4,1,S[6]);r(24,27,4,1,S[6])
finish(46,"hud_station")
start()
plate(13,12,14,18,S);r(17,10,6,2,W[6]);r(17,10,3,1,W[8])
r(14,14,12,14,A[1]);r(14,13,4,1,S[7]);r(15,14,10,13,A[3])
for y=15,24,3 do
  r(16,y,8,2,A[5]);r(16,y,2,2,A[6]);r(16,y,1,1,A[8]);at(23,y+1,A[4])
end
finish(47,"hud_battery")
atlas:deleteLayer(atlas.layers[1])
local src=app.fs.joinPath(base,"assets/source/relay/field_gear.aseprite")
local out=app.fs.joinPath(base,"assets/runtime/relay/field_gear.png")
app.fs.makeAllDirectories(app.fs.filePath(src))
app.fs.makeAllDirectories(app.fs.filePath(out))
atlas:saveAs(src)
atlas:saveCopyAs(out)
print(src,out,#atlas.layers)
