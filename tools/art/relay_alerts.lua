-- Transparent status marks. Designed for one-to-one drawing over dark scenes.
local base=PROJECT_ROOT or app.fs.joinPath(app.fs.filePath(app.scriptPath),"../..")
local atlas=Sprite(88,22,ColorMode.RGB)
local function col(h)
 return app.pixelColor.rgba(tonumber(h:sub(1,2),16),tonumber(h:sub(3,4),16),tonumber(h:sub(5),16),255)
end
local colors={k=col("09121b"),r=col("a53728"),o=col("ec6440"),a=col("ffb552"),p=col("fff0ba"),
 t=col("518d8a"),c=col("68e4d6"),w=col("f5f8df")}
local function symbol(index,name,pattern)
 local layer=atlas:newLayer();layer.name=name
 local img=Image(22,22,ColorMode.RGB)
 for n=1,2 do
  for y,row in ipairs(pattern) do
   for x=1,#row do
    local c=colors[row:sub(x,x)]
    if c then
     if n==1 then
      for j=-1,1 do for i=-1,1 do img:putPixel(x+i,y+j,colors.k) end end
     else img:putPixel(x,y,c) end
    end
   end
  end
 end
 atlas:newCel(layer,1,img,Point(index*22,0))
end
symbol(0,"rake",{
 "....................",
 "..........p.........",
 ".........pa...a.....",
 "........pao..pa...a.",
 ".......pao..pao..ao.",
 "......pao..pao..pao.",
 "......pao..pao..ao..",
 ".....pao..pao..paor.",
 "....pao..pao..pao...",
 "....aor..aor..ao....",
 "...par..pao..por....",
 "...aor..ao...ao.....",
 "..aor..pao..por.....",
 "..ao...ao..ao.......",
 "..or..ao...or.......",
 ".or...or..ao........",
 ".r...or...r.........",
 ".....r.............."})
symbol(1,"spore",{
 "....................",
 "............r..o....",
 "..........o..oo...a.",
 ".............ao..ao.",
 "..........o.aa..ao..",
 "........ro.aa..oo...",
 "......ooaaoa..ar....",
 ".....appppao.ao...r.",
 "....apwwpppao....o..",
 "...opwwaappao..ao...",
 "...oppaaoopaoro.....",
 "...opaoorrapooo...a.",
 "...oaaoorraaor..ao..",
 "...raaoooaaooroo....",
 "....oaaaaoooro......",
 ".....ooooorr........",
 "......rrrr.........."})
symbol(2,"call",{
 "....................",
 "..............t.....",
 "..............cc....",
 "...............wc...",
 "..........c..t..wc..",
 ".........cc..cc..ct.",
 "........cwc...wc.ct.",
 "....tttcwwc...tc..c.",
 "..tccccwwwc....c..c.",
 "..cwwwwwwcc....c..c.",
 "..ccccccccct...c..c.",
 "..ttttccccc...tc..c.",
 "....ct..ccc...wc.ct.",
 "....tct..cc..cc..ct.",
 ".....ct...t..t..wc..",
 ".....tct.......wc...",
 "..............cc....",
 "..............t....."})
symbol(3,"impact",{
 "....................",
 "....pa.aa.aa.aa.....",
 "...ppo.pp.pp.pp.o...",
 "...pao.aa.aa.aa.ao..",
 "...aao.oo.oo.oo.ao..",
 "..oaaaoooooorrroao..",
 "..oaoooorrroaaaoor..",
 "..oooorrroaaaoooor..",
 "...orrrrooooooooo...",
 "...rooooooooorrr....",
 "....oooorrrrrrr.....",
 ".....rrrrrrrrr......",
 "..a..............a..",
 "...pa..........ap...",
 ".o..ao...pp...oa..o.",
 "..o..o..paap..o..o..",
 "....ao.pa..ap.oa....",
 "......or....ro......"})
atlas:deleteLayer(atlas.layers[1])
local src=app.fs.joinPath(base,"assets/source/relay/alerts.aseprite")
local out=app.fs.joinPath(base,"assets/runtime/relay/alerts.png")
app.fs.makeAllDirectories(app.fs.filePath(src))
app.fs.makeAllDirectories(app.fs.filePath(out))
atlas:saveAs(src)
atlas:saveCopyAs(out)
print(src,out,#atlas.layers)
