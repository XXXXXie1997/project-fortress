-- Aseprite 1.3. Each map symbol has its own layer at actual display size.
local base=PROJECT_ROOT or app.fs.joinPath(app.fs.filePath(app.scriptPath),"../..")
local sheet=Sprite(224,28,ColorMode.RGB)
local ramps={
 "152b32 314851 627a71 98ad83 d3d6a2 fff1bf",
 "112c32 14564e 278d71 43c683 89f0b1 eaffda",
 "37261f 764425 b16930 db9036 ffc864 fff3c9",
 "202834 424150 705d58 a58362 d5b283 fee3b4",
 "102839 1a4664 2e7485 42acbb 83e3dd dbfff0",
 "3b2724 803c26 bf5f28 f19536 ffcd55 fff4b8",
 "33212a 612a36 913435 c14e40 fa8765 fff0bd",
 "182934 2c4852 527185 7e9da6 b8d0c8 fff3d6"
}
local c,buf
local function color(hex)
 return app.pixelColor.rgba(tonumber(hex:sub(1,2),16),tonumber(hex:sub(3,4),16),tonumber(hex:sub(5),16),255)
end
local function start(n)
 c={}
 for h in ramps[n]:gmatch("%x+") do c[#c+1]=color(h) end
 buf=Image(28,28,ColorMode.RGB)
end
local function px(x,y,k) buf:putPixel(x,y,c[k]) end
local function box(x,y,w,h,k)
 for j=y,y+h-1 do for i=x,x+w-1 do px(i,j,k) end end
end
local function line(x,y,X,Y,k)
 local n=math.max(1,math.abs(X-x),math.abs(Y-y))
 for i=0,n do px(math.floor(x+.5+i*(X-x)/n),math.floor(y+.5+i*(Y-y)/n),k) end
end
local function finish(n,name)
 local dest=Image(28,28,ColorMode.RGB)
 for y=1,26 do for x=1,26 do
  local p=buf:getPixel(x,y)
  if p~=0 then dest:putPixel(x,y,p)
  elseif (buf:getPixel(x-1,y)|buf:getPixel(x+1,y)|buf:getPixel(x,y-1)|buf:getPixel(x,y+1))~=0 then
   dest:putPixel(x,y,color("071018"))
  end
 end end
 local layer=sheet:newLayer()
 layer.name=name
 sheet:newCel(layer,1,dest,Point(n*28,0))
end

-- Canvas tent, rolled flap, ridge pennant.
start(1)
box(3,21,22,2,2);box(10,4,1,6,5);box(11,4,6,2,5);box(11,6,4,1,4)
for i=0,12 do
 local d=(i*7)//12
 box(10-d,9+i,8+2*d,1,3)
 box(10-d,9+i,1+2*d,1,5)
 if i>=5 then local v=((i-5)*4)//7; box(10-v,9+i,1+2*v,1,1) end
 px(10+d,9+i,6);px(17+d,9+i,4)
end
line(11,9,17,9,6);line(13,10,19,20,4);line(16,10,22,20,2);box(17,20,8,2,2)
line(5,21,9,13,4);px(6,21,6);px(22,20,5)
finish(0,"spawn")

-- Exit to the base, lit door with a leftward return arrow.
start(2)
box(10,4,13,19,2);box(10,4,12,18,5);box(12,6,8,15,1)
box(13,7,6,13,2);box(20,7,1,13,4);box(10,4,6,1,6)
box(7,21,17,2,3);box(10,21,13,1,5);box(7,23,18,1,1)
box(5,12,13,6,1);box(6,13,11,3,5);box(6,13,10,1,6)
for i=0,5 do box(3+i,14-i,1,1+2*i,i<4 and 6 or 5) end
finish(1,"extraction")

-- Amber route sign.
start(3)
box(12,4,4,21,1);box(12,4,2,20,4);box(12,4,1,19,5)
box(4,6,16,8,3);box(4,6,15,5,5);box(4,6,12,1,6)
for i=0,4 do box(19+i,6+i,1,math.max(1,8-2*i),5) end
line(20,13,23,10,4);box(13,9,2,2,2);px(13,9,6)
box(8,15,12,5,3);box(8,15,12,1,5)
for i=0,2 do box(5+i,17-i,1,1+i*2,4) end
box(12,16,2,2,2);px(12,16,6)
finish(2,"exit")

start(4)
box(7,5,13,10,2);box(9,4,9,2,5);box(7,7,3,7,5);box(17,6,3,7,4)
box(10,7,7,7,1);box(8,6,3,2,6);box(15,4,3,2,6)
box(5,12,18,12,2);box(5,12,17,10,4);box(5,12,17,2,5);box(5,12,9,1,6)
box(6,14,1,7,5);box(20,14,2,7,3);box(12,15,4,4,1);box(13,19,2,2,1)
finish(3,"locked")

start(5)
for _,s in ipairs({-1,1}) do
 for i=0,1 do
  line(14+6*s,4+i,14+10*s,8+i,5);line(14+10*s,8,14+10*s,13,4)
  line(14+10*s,13-i,14+7*s,16-i,4)
  line(14+4*s,7+i,14+6*s,9+i,5);line(14+6*s,10,14+5*s,12,5)
 end
 line(14,12,14+5*s,23,5);line(14,14,14+4*s,23,3)
end
box(12,8,5,5,4);box(13,8,3,4,6);box(12,9,5,2,5);box(13,9,2,2,6)
box(11,19,7,2,4);box(8,23,13,2,3);box(10,23,8,1,5)
finish(4,"travel")

start(6)
for i=0,11 do
 local w=1+i*2
 for _,y in ipairs({2+i,24-i}) do
  box(13-i,y,w,1,5)
  if i>=3 then box(16-i,y,w-6,1,2) end
 end
end
box(12,7,3,9,6);box(12,17,3,3,6);line(3,12,12,3,6)
finish(5,"objective")

start(7)
box(10,4,8,4,2);box(11,4,6,2,5);box(7,7,14,16,2)
box(5,11,18,11,3);box(5,13,18,4,5);box(7,8,14,13,4)
box(8,8,11,1,5);box(9,12,10,9,2);box(10,11,8,2,5)
box(12,13,4,6,6);box(10,15,8,2,6);box(7,21,14,1,1);box(7,22,14,1,3)
finish(6,"death")

start(8)
box(7,8,14,15,2);box(8,6,13,14,5);box(9,7,12,12,1)
box(11,4,6,4,4);box(12,4,4,2,6);box(11,10,8,1,4);box(11,13,6,1,5);box(11,16,7,1,5)
line(15,22,23,14,4);line(15,21,22,14,6);px(14,23,6)
finish(7,"notes")

sheet:deleteLayer(sheet.layers[1])
local src=app.fs.joinPath(base,"assets/source/relay/waypoints.aseprite")
local out=app.fs.joinPath(base,"assets/runtime/relay/waypoints.png")
app.fs.makeAllDirectories(app.fs.filePath(src))
app.fs.makeAllDirectories(app.fs.filePath(out))
sheet:saveAs(src)
sheet:saveCopyAs(out)
print(src,out,#sheet.layers)
