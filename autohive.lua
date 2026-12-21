local a=game:GetService"Players"
local b=game:GetService"ReplicatedStorage"
local c=game:GetService"Workspace"
local d=game:GetService"UserInputService"
local e=a.LocalPlayer

local f=0.3
local g=0.6
local h=3.5
local i=15
local j=50
local k="__autohive_terminal_cleanup"

local l=Enum.Font.Code
local m=Enum.Font.Gotham


local n=Color3.fromRGB(12,12,12)
local o=Color3.fromRGB(31,31,31)
local p=Color3.fromRGB(43,43,43)
local q=Color3.fromRGB(45,45,45)
local r=Color3.fromRGB(204,204,204)
local s=Color3.fromRGB(136,136,136)
local t=Color3.fromRGB(90,90,90)
local u=Color3.fromRGB(204,168,0)
local v=Color3.fromRGB(231,72,86)
local w=Color3.fromRGB(196,43,28)

local function getGlobalEnv()
if type(getgenv)=="function"then
local x,y=pcall(getgenv)
if x and type(y)=="table"then return y end
end
return _G
end

local x=getGlobalEnv()
if type(x[k])=="function"then
pcall(x[k])
end


local function requireModule(y)
local z,A=pcall(function()
return require(b:WaitForChild(y,10))
end)
if z then return A end
return nil
end

local y=requireModule"Events"
local z=requireModule"ClientStatCache"
local A=requireModule"BeeTypes"


local B={"Common","Rare","Epic","Legendary","Mythic","Event"}
local C={
Common={"Basic"},
Rare={"Bomber","Brave","Bumble","Cool","Hasty","Looker","Rad","Rascal","Stubborn"},
Epic={"Bubble","Bucko","Commander","Demo","Exhausted","Fire","Frosty","Honey","Rage","Riley","Shocked"},
Legendary={"Baby","Carpenter","Demon","Diamond","Lion","Music","Ninja","Shy"},
Mythic={"Buoyant","Fuzzy","Precise","Spicy","Tadpole","Vector"},
Event={"Bear","Windy","Digital","Gummy","Puppy","Photon","Tabby","Vicious","Cobalt","Crimson","Festive"},
}
local D={
Digital=true,Windy=true,Bear=true,Tabby=true,Vicious=true,Cobalt=true,Basic=true,
Cool=true,Fuzzy=true,Music=true,Rage=true,Commander=true,Frosty=true,Bubble=true,
Tadpole=true,Looker=true,Ninja=true,Bomber=true,Buoyant=true,Bucko=true,Bumble=true,
Shocked=true,Gummy=true,Puppy=true,
}
local E={
Digital=true,Vicious=true,Bear=true,Tabby=true,Photon=true,Festive=true,Crimson=true,
Basic=true,Riley=true,Rad=true,Brave=true,Commander=true,Carpenter=true,Precise=true,
Spicy=true,Vector=true,Fuzzy=true,
}

local F={}
local G={}
for H,I in ipairs(B)do
for J,K in ipairs(C[I])do
local L={name=K,rarity=I,blue=D[K]==true,red=E[K]==true}
F[#F+1]=L
G[K]=L
end
end


local H={}

local I={}
local J

local function toAssetId(K)
if type(K)=="number"and K>=100 and K==math.floor(K)then
return"rbxassetid://"..string.format("%d",K)
end
if type(K)=="string"then
local L=K:match"rbxassetid://(%d+)"or K:match"^%s*(%d+)%s*$"
if L then return"rbxassetid://"..L end
end
return nil
end

local K={"Icon","IconId","Image","ImageId","AssetId","Asset","Texture","Face","Portrait","Thumbnail","Sprite"}

local function assetFromDef(L)
if type(L)~="table"then return nil end
for M,N in ipairs(K)do
local O=toAssetId(L[N])
if O then return O end
end
for M,N in pairs(L)do
if type(N)=="table"then
for O,P in ipairs(K)do
local Q=toAssetId(N[P])
if Q then return Q end
end
end
end
return nil
end

local function buildInstanceAssetIndex()
J={}
local L={
b:FindFirstChild"Gui",
b:FindFirstChild"Assets",
b,
e:FindFirstChild"PlayerGui",
}
for M,N in ipairs(L)do
if N then
local O,P=pcall(function()return N:GetDescendants()end)
if O and type(P)=="table"and#P<=12000 then
for Q,R in ipairs(P)do
local S,T=pcall(function()return R.Name end)
if S and type(T)=="string"and J[T]==nil then
local U,V=pcall(function()return R.Image end)
if not U or V==nil then
U,V=pcall(function()return R.Texture end)
end
if U then
local W=toAssetId(V)
if W then J[T]=W end
end
end
end
end
end
end
end

local function assetFromInstances(L)
if J==nil then buildInstanceAssetIndex()end
local M={L.."Bee",L,L.."BeeIcon",L.."Icon",L.." Bee",L.."BeeIconImage"}
for N,O in ipairs(M)do
local P=J[O]
if P then return P end
end
return nil
end

local function resolveAssetId(L)
local M=I[L]
if M~=nil then return M end
local N=H[L]
if not N and A then
local O,P=pcall(function()return A:Get(L)end)
if O then N=assetFromDef(P)end
end
if not N then N=assetFromInstances(L)end
local O=N or"asset id unknown"
I[L]=O
return O
end


local L={}
for M,N in ipairs(F)do
L[N.name]={normal=0,gifted=0}
end

local M={autoBlue=false,autoRed=false}
local N=false
local O=false
local P=0
local Q
local R=0
local S=0
local T=false
local U
local V=0

local W={}
local function connect(X,Y)
local Z=X:Connect(Y)
W[#W+1]=Z
return Z
end


local X={"RollToGifted","RollToLegendary","RollToMythic","RollToMutation"}

local function readStats()
if not z then return nil end
local Y,Z=pcall(function()return z:Get()end)
if Y and type(Z)=="table"then return Z end
return nil
end

local function traitsGifted(Y)
if type(Y)~="table"then return false end
for Z,_ in ipairs(Y)do
if _=="Gifted"then return true end
end
for Z,_ in pairs(Y)do
if Z=="Gifted"or _=="Gifted"then return true end
end
return false
end

local function cellsFromCache(Y)
local Z=Y and Y.Honeycomb
if type(Z)~="table"then return nil end
local _={}
for aa=1,5 do
local ab=Z["x"..aa]
if type(ab)~="table"then ab=Z[aa]end
if type(ab)=="table"then
for ac=1,10 do
local ad=ab["y"..ac]or ab[ac]
if type(ad)=="table"and type(ad.Type)=="string"and ad.Type~=""then
_[#_+1]={
x=aa,
y=ac,
bee=ad.Type,
gifted=traitsGifted(ad.Traits),
locked=ad.Locked==true or ad.Lock==true or ad.IsLocked==true,
}
end
end
end
end
return _
end

local function cellsFromUi()
local aa,ab=pcall(function()
local aa={}
local ab=e.Honeycomb.Value
local ac=ab and ab:FindFirstChild"Cells"
if not ac then return aa end
for ad,Y in ipairs(ac:GetChildren())do
local Z,_=Y.Name:match"^C(%d+),(%d+)$"
if Z then
local ae=Y:FindFirstChild"CellType"
local af=ae and tostring(ae.Value)or nil
if af then af=string.gsub(af,"Bee$","")end
local ag=Y:FindFirstChild"CellLocked"
aa[#aa+1]={
x=tonumber(Z),
y=tonumber(_),
bee=af,
gifted=Y:FindFirstChild"GiftedCell"~=nil,
locked=ag~=nil and ag.Value==true,
}
end
end
return aa
end)
if aa and type(ab)=="table"then return ab end
return nil
end

local function cellAt(aa,ab,ac)
for ad,ae in ipairs(aa)do
if ae.x==ab and ae.y==ac then return ae end
end
return nil
end

local function rarityOf(aa)
local ab=G[aa]
if ab then return ab.rarity end
if A then
local ac,ad=pcall(function()return A:Get(aa)end)
if ac and type(ad)=="table"and type(ad.Rarity)=="string"then return ad.Rarity end
end
return nil
end

local function countCells(aa)
local ab={}
local ac,ad={},{}
for ae,af in ipairs(aa)do
local ag=af.bee
if ag and ag~=""then
local Y=ab[ag]
if not Y then
Y={total=0,nonGifted=0,gifted=0}
ab[ag]=Y
end
Y.total+=1
if af.gifted then Y.gifted+=1 else Y.nonGifted+=1 end
local Z=G[ag]
if Z then
if Z.blue then ac[ag]=true end
if Z.red then ad[ag]=true end
end
end
end
return ab,ac,ad
end

local function setSize(aa)
local ab=0
for ac in pairs(aa)do ab+=1 end
return ab
end

local function gateOpen(aa)
local ab,ac=pcall(function()
local ab=c:FindFirstChild"Gates"
local ac=ab and ab:FindFirstChild(aa.." HQ Gate")
local ad=ac and ac:FindFirstChild"Door"
if ad then return ad.CanCollide==false end
return nil
end)
if ab then return ac end
return nil
end

local function getHivePos()
local aa,ab=pcall(function()
local aa=e:FindFirstChild"SpawnPos"
return aa and aa.Value or nil
end)
if not aa or ab==nil then return nil end
if typeof(ab)=="Vector3"then return ab end
if typeof(ab)=="CFrame"then return ab.Position end
local ac,ad=pcall(function()return ab.Position end)
if ac and typeof(ad)=="Vector3"then return ad end
return nil
end

local function ensureNearHive()
local aa=e.Character
local ab=aa and aa:FindFirstChild"HumanoidRootPart"
local ac=getHivePos()
if not ab or not ac then return false end
local function distance()
local ad,ae=pcall(function()return(ab.Position-ac).Magnitude end)
return(ad and type(ae)=="number")and ae or math.huge
end
if distance()>9 then

pcall(function()
ab.CFrame=CFrame.new(ac+Vector3.new(0,3,0))
ab.AssemblyLinearVelocity=Vector3.zero
end)
task.wait(0.35)
end
return distance()<=12
end


local function make(aa,ab,ac)
local ad=Instance.new(aa)
for ae,af in pairs(ab)do
if ae~="Parent"then ad[ae]=af end
end
if ac then ad.Parent=ac end
return ad
end

local function textButton(aa,ab)
local ac=make("TextButton",{
AutoButtonColor=false,
BorderSizePixel=0,
BackgroundTransparency=1,
Font=l,
TextSize=14,
TextColor3=r,
Text="",
},ab)
for ad,ae in pairs(aa)do ac[ad]=ae end
return ac
end

local aa=make("ScreenGui",{
Name="AutoHiveTerminal",
ResetOnSpawn=false,
IgnoreGuiInset=true,
DisplayOrder=500,
ZIndexBehavior=Enum.ZIndexBehavior.Sibling,
})
aa.Parent=e:WaitForChild"PlayerGui"

local ab=make("Frame",{
Name="Window",
Size=UDim2.fromOffset(660,490),
Position=UDim2.fromScale(0.5,0.5),
AnchorPoint=Vector2.new(0.5,0.5),
BackgroundColor3=n,
BorderSizePixel=0,
},aa)
make("UIStroke",{Color=p,Thickness=1},ab)

local ac=make("UIScale",{},ab)
local ad=c.CurrentCamera
local function updateScale()
local ae=ad and ad.ViewportSize or Vector2.new(1280,720)
ac.Scale=math.clamp(math.min(ae.X/720,ae.Y/540),0.55,1.15)
end
updateScale()
if ad then
connect(ad:GetPropertyChangedSignal"ViewportSize",updateScale)
end

local ae=make("Frame",{
Name="TitleStrip",
Size=UDim2.new(1,0,0,36),
BackgroundColor3=o,
BorderSizePixel=0,
},ab)
make("Frame",{
Size=UDim2.new(1,0,0,1),
Position=UDim2.new(0,0,1,-1),
BackgroundColor3=p,
BorderSizePixel=0,
},ae)

local af=make("Frame",{
Name="ActiveTab",
Position=UDim2.fromOffset(8,4),
Size=UDim2.fromOffset(270,32),
BackgroundColor3=n,
BorderSizePixel=0,
},ae)
make("UICorner",{CornerRadius=UDim.new(0,6)},af)
make("TextLabel",{
Position=UDim2.fromOffset(10,0),
Size=UDim2.fromOffset(22,32),
BackgroundTransparency=1,
Font=m,
TextSize=12,
TextColor3=s,
Text=">_",
},af)
make("TextLabel",{
Position=UDim2.fromOffset(34,0),
Size=UDim2.fromOffset(200,32),
BackgroundTransparency=1,
Font=m,
TextSize=13,
TextColor3=r,
TextXAlignment=Enum.TextXAlignment.Left,
TextTruncate=Enum.TextTruncate.AtEnd,
Text="autohive — Bee Swarm Simulator",
},af)
local ag=textButton({
Position=UDim2.new(1,-26,0,0),
Size=UDim2.fromOffset(26,32),
Font=m,
TextSize=14,
TextColor3=s,
Text="×",
},af)

local Y=textButton({
Position=UDim2.fromOffset(286,0),
Size=UDim2.fromOffset(28,36),
Font=m,
TextSize=17,
TextColor3=s,
Text="+",
},ae)
local Z=textButton({
Position=UDim2.fromOffset(314,0),
Size=UDim2.fromOffset(24,36),
Font=m,
TextSize=12,
TextColor3=s,
Text="⌄",
},ae)

local _=textButton({
Position=UDim2.new(1,-138,0,0),
Size=UDim2.fromOffset(46,32),
Font=m,
TextSize=14,
TextColor3=r,
Text="−",
},ae)
local ah=textButton({
Position=UDim2.new(1,-92,0,0),
Size=UDim2.fromOffset(46,32),
Font=m,
TextSize=12,
TextColor3=r,
Text="□",
},ae)
local ai=textButton({
Position=UDim2.new(1,-46,0,0),
Size=UDim2.fromOffset(46,32),
Font=m,
TextSize=15,
TextColor3=r,
Text="×",
},ae)

for aj,ak in ipairs{
{btn=ag,hoverColor=q},
{btn=Y,hoverColor=q},
{btn=Z,hoverColor=q},
{btn=_,hoverColor=q},
{btn=ah,hoverColor=q},
{btn=ai,hoverColor=w,hoverText=Color3.fromRGB(255,255,255)},
}do
connect(ak.btn.MouseEnter,function()
ak.btn.BackgroundTransparency=0
ak.btn.BackgroundColor3=ak.hoverColor
if ak.hoverText then ak.btn.TextColor3=ak.hoverText end
end)
connect(ak.btn.MouseLeave,function()
ak.btn.BackgroundTransparency=1
if ak.hoverText then ak.btn.TextColor3=r end
end)
end

local aj=make("Frame",{
Name="Body",
Position=UDim2.fromOffset(0,36),
Size=UDim2.new(1,0,1,-36),
BackgroundColor3=n,
BorderSizePixel=0,
},ab)

local ak=make("TextLabel",{
Position=UDim2.fromOffset(10,4),
Size=UDim2.new(1,-20,0,18),
BackgroundTransparency=1,
Font=l,
TextSize=14,
TextXAlignment=Enum.TextXAlignment.Left,
Text="",
},aj)
make("TextLabel",{
Position=UDim2.fromOffset(0,0),
Size=UDim2.fromOffset(180,18),
BackgroundTransparency=1,
Font=l,
TextSize=14,
TextColor3=s,
TextXAlignment=Enum.TextXAlignment.Left,
Text="PS C:\\Users\\you\\bss>",
},ak)
make("TextLabel",{
Position=UDim2.fromOffset(176,0),
Size=UDim2.fromOffset(120,18),
BackgroundTransparency=1,
Font=l,
TextSize=14,
TextColor3=r,
TextXAlignment=Enum.TextXAlignment.Left,
Text="autohive",
},ak)

make("TextLabel",{
Position=UDim2.fromOffset(10,22),
Size=UDim2.new(1,-20,0,16),
BackgroundTransparency=1,
Font=l,
TextSize=12,
TextColor3=s,
TextXAlignment=Enum.TextXAlignment.Left,
Text="Bee Swarm Simulator · auto hive builder · Royal Jelly rolls",
},aj)

local al=make("Frame",{
Position=UDim2.fromOffset(10,46),
Size=UDim2.new(1,-20,0,22),
BackgroundTransparency=1,
},aj)
make("TextLabel",{
Position=UDim2.fromOffset(0,0),
Size=UDim2.fromOffset(52,22),
BackgroundTransparency=1,
Font=l,
TextSize=14,
TextColor3=s,
TextXAlignment=Enum.TextXAlignment.Left,
Text="bees:",
},al)

local am={Common=78,Rare=62,Epic=62,Legendary=100,Mythic=78,Event=70}
local an={}
local ao="Common"
local ap={}

local function setActiveTab(aq)
ao=aq
for ar,as in pairs(an)do
local at=ar==aq
as.BackgroundTransparency=at and 0 or 1
as.BackgroundColor3=r
as.TextColor3=at and n or r
end
for ar,as in ipairs(ap)do
as.frame.Visible=as.rarity==aq
end
end

do
local aq=54
for ar,as in ipairs(B)do
local at=am[as]
local au=textButton({
Position=UDim2.fromOffset(aq,0),
Size=UDim2.fromOffset(at,22),
Text=as,
TextSize=14,
TextColor3=r,
},al)
an[as]=au
connect(au.MouseButton1Click,function()setActiveTab(as)end)
connect(au.MouseEnter,function()
if ao~=as then
au.BackgroundTransparency=0
au.BackgroundColor3=q
end
end)
connect(au.MouseLeave,function()
if ao~=as then
au.BackgroundTransparency=1
end
end)
aq+=at+6
end
end

do
local aq=make("Frame",{
Position=UDim2.fromOffset(10,74),
Size=UDim2.new(1,-20,0,16),
BackgroundTransparency=1,
},aj)
local function headerCell(ar,as,at,au)
make("TextLabel",{
Position=UDim2.fromOffset(as,0),
Size=UDim2.fromOffset(at,16),
BackgroundTransparency=1,
Font=l,
TextSize=11,
TextColor3=t,
TextXAlignment=au or Enum.TextXAlignment.Left,
Text=ar,
},aq)
end
headerCell("BEE",8,146)
headerCell("RARITY",162,72)
headerCell("ASSET ID",264,198)
headerCell("TARGET",480,86,Enum.TextXAlignment.Center)
end

local aq=make("ScrollingFrame",{
Position=UDim2.fromOffset(10,92),
Size=UDim2.new(1,-22,1,-202),
BackgroundTransparency=1,
BorderSizePixel=0,
CanvasSize=UDim2.new(),
AutomaticCanvasSize=Enum.AutomaticSize.Y,
ScrollBarThickness=5,
ScrollBarImageColor3=Color3.fromRGB(77,77,77),
ScrollingEnabled=true,
ClipsDescendants=true,
},aj)
make("UIListLayout",{Padding=UDim.new(0,0),SortOrder=Enum.SortOrder.LayoutOrder},aq)

local function makeRow(ar,as)
local at=make("Frame",{
Size=UDim2.new(1,-8,0,26),
BackgroundTransparency=1,
BorderSizePixel=0,
LayoutOrder=#ap+1,
},aq)

local au=make("TextLabel",{
Position=UDim2.fromOffset(8,0),
Size=UDim2.fromOffset(150,26),
BackgroundTransparency=1,
Font=l,
TextSize=14,
TextXAlignment=Enum.TextXAlignment.Left,
TextColor3=as and u or r,
Text=as and(ar.name.." (gifted)")or ar.name,
},at)

make("TextLabel",{
Position=UDim2.fromOffset(162,0),
Size=UDim2.fromOffset(72,26),
BackgroundTransparency=1,
Font=l,
TextSize=12,
TextXAlignment=Enum.TextXAlignment.Left,
TextColor3=t,
Text=ar.rarity,
},at)

local av=resolveAssetId(ar.name)
if av~="asset id unknown"then
make("ImageLabel",{
Position=UDim2.fromOffset(238,2),
Size=UDim2.fromOffset(22,22),
BackgroundTransparency=1,
BorderSizePixel=0,
Image=av,
ImageColor3=Color3.fromRGB(255,255,255),
ScaleType=Enum.ScaleType.Fit,
},at)
end

make("TextLabel",{
Position=UDim2.fromOffset(264,0),
Size=UDim2.fromOffset(198,26),
BackgroundTransparency=1,
Font=l,
TextSize=11,
TextXAlignment=Enum.TextXAlignment.Left,
TextColor3=s,
TextTruncate=Enum.TextTruncate.AtEnd,
Text=av,
},at)

local aw=make("TextLabel",{
Position=UDim2.fromOffset(508,0),
Size=UDim2.fromOffset(30,26),
BackgroundTransparency=1,
Font=l,
TextSize=14,
TextXAlignment=Enum.TextXAlignment.Center,
Text="0",
},at)

local function refresh()
local ax=L[ar.name]
local ay=as and ax.gifted or ax.normal
aw.Text=tostring(ay)
aw.TextColor3=ay>0 and r or t
if as then
au.TextColor3=u
end
end

local function adjust(ax)
local ay=L[ar.name]
if as then
ay.gifted=math.clamp(ay.gifted+ax,0,j)
else
ay.normal=math.clamp(ay.normal+ax,0,j)
end
refresh()
end

local ax=textButton({
Position=UDim2.fromOffset(480,2),
Size=UDim2.fromOffset(24,22),
Text="-",
TextSize=15,
TextColor3=s,
},at)
local ay=textButton({
Position=UDim2.fromOffset(542,2),
Size=UDim2.fromOffset(24,22),
Text="+",
TextSize=15,
TextColor3=s,
},at)

for az,aA in ipairs{ax,ay}do
connect(aA.MouseEnter,function()
aA.BackgroundTransparency=0
aA.BackgroundColor3=q
aA.TextColor3=r
end)
connect(aA.MouseLeave,function()
aA.BackgroundTransparency=1
aA.TextColor3=s
end)
end

connect(at.MouseEnter,function()at.BackgroundTransparency=0;at.BackgroundColor3=Color3.fromRGB(24,24,24)end)
connect(at.MouseLeave,function()at.BackgroundTransparency=1 end)
connect(ax.MouseButton1Click,function()adjust(-1)end)
connect(ay.MouseButton1Click,function()adjust(1)end)
refresh()

ap[#ap+1]={frame=at,rarity=ar.rarity}
end

for ar,as in ipairs(F)do
makeRow(as,false)
makeRow(as,true)
end


local ar={}
local as={84,65,46}
for at=1,3 do
ar[at]=make("TextLabel",{
Position=UDim2.new(0,10,1,-as[at]),
Size=UDim2.new(1,-20,0,17),
BackgroundTransparency=1,
Font=l,
TextSize=12,
TextXAlignment=Enum.TextXAlignment.Left,
TextColor3=at==3 and r or s,
TextTruncate=Enum.TextTruncate.AtEnd,
Text="",
},aj)
end

local at=make("TextLabel",{
Position=UDim2.new(0,10,1,-108),
Size=UDim2.new(1,-20,0,16),
BackgroundTransparency=1,
Font=l,
TextSize=12,
TextXAlignment=Enum.TextXAlignment.Left,
TextColor3=s,
TextTruncate=Enum.TextTruncate.AtEnd,
Text="",
},aj)

local au=make("Frame",{
Position=UDim2.new(0,0,1,-26),
Size=UDim2.new(1,0,0,18),
BackgroundTransparency=1,
},aj)
make("TextLabel",{
Position=UDim2.fromOffset(10,0),
Size=UDim2.fromOffset(180,18),
BackgroundTransparency=1,
Font=l,
TextSize=14,
TextColor3=s,
TextXAlignment=Enum.TextXAlignment.Left,
Text="PS C:\\Users\\you\\bss>",
},au)

local av=textButton({
Position=UDim2.fromOffset(176,0),
Size=UDim2.fromOffset(128,18),
TextSize=14,
TextXAlignment=Enum.TextXAlignment.Left,
Text="autohive start",
},au)
local aw=textButton({
Position=UDim2.fromOffset(310,0),
Size=UDim2.fromOffset(132,18),
TextSize=14,
TextXAlignment=Enum.TextXAlignment.Left,
Text="--blue-hq:off",
},au)
local ax=textButton({
Position=UDim2.fromOffset(448,0),
Size=UDim2.fromOffset(132,18),
TextSize=14,
TextXAlignment=Enum.TextXAlignment.Left,
Text="--red-hq:off",
},au)

local function bindPromptHover(ay)
connect(ay.MouseEnter,function()
ay.BackgroundTransparency=0
ay.BackgroundColor3=q
end)
connect(ay.MouseLeave,function()
ay.BackgroundTransparency=1
end)
end
bindPromptHover(av)
bindPromptHover(aw)
bindPromptHover(ax)

local ay={}
local function log(az)
ay[#ay+1]=os.date"%H:%M:%S".."  "..tostring(az)
if#ay>3 then table.remove(ay,1)end
for aA=1,3 do
ar[aA].Text=ay[aA]or""
end
end

local az="idle"
local aA="RJ ?  targets 0/0  blue 0/4  red 0/4"

local function refreshStatus()
at.Text="  "..az.."   "..aA
end

local function setStatus(aB)
az=tostring(aB)
refreshStatus()
end

local function setSummary(aB)
aA=tostring(aB)
refreshStatus()
end

local function refreshStartButton()
if N then
av.Text="autohive stop"
av.TextColor3=v
else
av.Text="autohive start"
av.TextColor3=u
end
end

local function refreshToggles()
aw.Text=M.autoBlue and"--blue-hq:on"or"--blue-hq:off"
aw.TextColor3=M.autoBlue and u or s
ax.Text=M.autoRed and"--red-hq:on"or"--red-hq:off"
ax.TextColor3=M.autoRed and u or s
end

local aB=false
local aC=false
local function applyWindowState()
if aB then
ab.Size=UDim2.fromOffset(aC and 900 or 660,36)
elseif aC then
ab.Size=UDim2.new(1,-48,1,-48)
else
ab.Size=UDim2.fromOffset(660,490)
end
aj.Visible=not aB
end

local function destroy()
if O then return end
O=true
N=false
P+=1
Q=nil
for aD,aE in ipairs(W)do
pcall(function()aE:Disconnect()end)
end
W={}
pcall(function()aa:Destroy()end)
if x[k]==destroy then x[k]=nil end
end

x[k]=destroy

do
local aD,aE,aF=false
local function beginDrag(aG)
if aG.UserInputType==Enum.UserInputType.MouseButton1 then
aD=true
aE=aG.Position
aF=ab.Position
end
end
connect(ae.InputBegan,beginDrag)
connect(af.InputBegan,beginDrag)
connect(d.InputChanged,function(aG)
if aD and aE and aF and aG.UserInputType==Enum.UserInputType.MouseMovement then
local aH=aG.Position-aE
ab.Position=UDim2.new(aF.X.Scale,aF.X.Offset+aH.X,aF.Y.Scale,aF.Y.Offset+aH.Y)
end
end)
connect(d.InputEnded,function(aG)
if aG.UserInputType==Enum.UserInputType.MouseButton1 then
aD=false
end
end)
end

connect(_.MouseButton1Click,function()
aB=not aB
applyWindowState()
end)
connect(ah.MouseButton1Click,function()
aC=not aC
if aC then aB=false end
applyWindowState()
end)
connect(ag.MouseButton1Click,destroy)

local aD

local function applySettings(aE,aF)
local aG=aF and aF.Settings
if type(aG)~="table"then return false,"settings cache unavailable",false end
local aH=os.clock()
local aI={}
for aJ,aK in ipairs(X)do
if(aG[aK]==true)~=(aE[aK]==true)then
aI[#aI+1]=aK
end
end
if#aI==0 then
U=nil
return true
end
U=U or aH
if aH-U>8 then
U=nil
return false,"auto-jelly setting not applying ("..aI[1]..")",true
end
if aH-V<1.2 then
return false,"aligning auto-jelly settings...",false
end
local aJ=aI[1]
local aK,aL=pcall(function()
y.ClientCall("PlayerSettingsEvent",aJ,aE[aJ]==true)
end)
V=aH
if not aK then
return false,"settings remote error: "..tostring(aL),true
end
return false,"aligning auto-jelly settings ("..aJ..")",false
end

local function rollCell(aE,aF)
local aG,aH,aI,aJ,aK,aL=pcall(function()
return y.ClientCall("ConstructHiveCellFromEgg",aE.x,aE.y,"RoyalJelly",1,false)
end)
if not aG then return false,"remote error: "..tostring(aH)end
if not aI then return false,"remote rejected (success="..tostring(aI)..")"end
pcall(function()
if type(aH)=="number"then z:Set({"Eggs","RoyalJelly"},aH)end
if aJ then z:Set("Honeycomb",aJ)end
if aK then z:Set("DiscoveredBees",aK)end
if aL then z:Set({"Totals","EggUses"},aL)end
end)
Q={
x=aE.x,
y=aE.y,
prevBee=aE.bee,
prevGifted=aE.gifted,
start=os.clock(),
}
return true,aF
end

local function performRoll(aE,aF,aG,aH)
if not ensureNearHive()then
setStatus"move closer to hive"
return
end
local aI,aJ,aK=applySettings(aF,aG)
if not aI then
if aK then
log(tostring(aJ))
aD(aJ)
else
setStatus(tostring(aJ))
end
return
end
local aL,aM=rollCell(aE,aH)
if not aL then
log("roll failed: "..tostring(aM))
setStatus("roll failed: "..tostring(aM))
S+=1
if S>=3 then
S=0
R=os.clock()+i
log("pausing "..i.."s after 3 failed rolls")
end
return
end
log(string.format("roll (%d,%d) -> %s",aE.x,aE.y,aH))
setStatus("rolling for "..aH)
end


local function buildSummary(aE,aF,aG,aH)
local aI,aJ=0,0
for aK,aL in ipairs(F)do
if aL.rarity~="Event"then
local aM=L[aL.name]
local aN=aM.normal+aM.gifted
if aN>0 then
local aO=aF[aL.name]
aI+=math.min(aO and aO.total or 0,aN)
aJ+=aN
end
end
end
return string.format("RJ %s  targets %d/%d  blue %d/4  red %d/4",aE~=nil and tostring(aE)or"?",aI,aJ,aG,aH)
end

local function refreshIdleSummary()
local aE=readStats()
local aF=aE and cellsFromCache(aE)
if not aF or#aF==0 then aF=cellsFromUi()end
if not aF then return end
local aG,aH,aI=countCells(aF)
local aJ=aE and aE.Eggs and tonumber(aE.Eggs.RoyalJelly)or nil
setSummary(buildSummary(aJ,aG,setSize(aH),setSize(aI)))
end

local function tick()
if not N or O then return end
if not y or not z then
aD"Events/ClientStatCache module missing"
return
end
local aE=os.clock()
if aE<R then
setStatus(string.format("paused %.0fs",R-aE))
return
end

local aF=readStats()
local aG=aF and cellsFromCache(aF)
if not aG or#aG==0 then aG=cellsFromUi()end
if not aG then
setStatus"waiting for hive data"
return
end


if Q then
local aH=aE-Q.start
if aH<g then
setStatus(string.format("verifying (%d,%d) %.1fs",Q.x,Q.y,aH))
return
end
local aI=cellAt(aG,Q.x,Q.y)
if aI and(aI.bee~=Q.prevBee or aI.gifted~=Q.prevGifted)then
Q=nil
S=0
return
end
if aH>h then
log(string.format("cell (%d,%d) unchanged after %.1fs",Q.x,Q.y,aH))
Q=nil
S+=1
if S>=3 then
S=0
R=os.clock()+i
log("pausing "..i.."s after 3 failed rolls")
end
else
setStatus(string.format("waiting for server (%.1fs)",aH))
end
return
end

local aH,aI,aJ=countCells(aG)
local aK,aL=setSize(aI),setSize(aJ)
local aM=aF and aF.Eggs and tonumber(aF.Eggs.RoyalJelly)or nil

if aM~=nil and aM<=0 then
aD"out of Royal Jelly"
return
end

setSummary(buildSummary(aM,aH,aK,aL))

local aN={}
do
local aO,aP={},{}
for aQ,aR in pairs(L)do
aO[aQ]=aR.gifted+aR.normal
aP[aQ]=aR.normal
end
for aQ,aR in ipairs(aG)do
if aR.gifted and aR.bee and(aO[aR.bee]or 0)>0 then
aN[aQ]=true
aO[aR.bee]-=1
end
end
for aQ,aR in pairs(L)do
local aS=(aR.gifted+aR.normal)-aO[aQ]
aP[aQ]=math.max(0,aR.normal-math.max(0,aS-aR.gifted))
end
for aQ,aR in ipairs(aG)do
if not aR.gifted and aR.bee and(aP[aR.bee]or 0)>0 then
aN[aQ]=true
aP[aR.bee]-=1
end
end
end

local function coreProtected(aO,aP)
if aP.locked then return true end
if not aP.bee or aP.bee==""then return true end
local aQ=rarityOf(aP.bee)
if aQ=="Event"or aQ=="Mythic"or aQ==nil then return true end
if aN[aO]then return true end
return false
end

local aO,aP=gateOpen"Blue",gateOpen"Red"
local aQ=M.autoBlue and aO~=true and aK<4
local aR=M.autoRed and aP~=true and aL<4

if aQ or aR then
local aS,aT,aU={},{},{}
for aV,aW in ipairs(aG)do
local aX=G[aW.bee]
if aX then
if aQ and aX.blue and not aT[aW.bee]then
aT[aW.bee]=true
aS[aV]=true
end
if aR and aX.red and not aU[aW.bee]then
aU[aW.bee]=true
aS[aV]=true
end
end
end
local aV
for aW,aX in ipairs(aG)do
if not aS[aW]and not coreProtected(aW,aX)then
local aY=G[aX.bee]
local aZ=aY and((aQ and aY.blue)or(aR and aY.red))
if not aZ then
aV=aX
break
end
end
end
if aV then
local aW={RollToGifted=false,RollToLegendary=false,RollToMythic=false,RollToMutation=false}
local aX="HQ "..(aQ and"blue"or"")..((aQ and aR)and"+red"or(aR and"red"or""))
performRoll(aV,aW,aF,aX)
else
setStatus"HQ: no rerollable slot"
end
return
end

local aS
for aT,aU in ipairs(F)do
if aU.rarity~="Event"then
local aV=L[aU.name]
if aV.normal>0 or aV.gifted>0 then
local aW=aH[aU.name]
local aX=aW and aW.gifted or 0
local aY=aW and aW.nonGifted or 0
local aZ=math.max(0,aV.gifted-aX)
local a_=math.max(0,aX-aV.gifted)
local a0=math.max(0,aV.normal-(aY+a_))
if a0>0 or aZ>0 then
aS={name=aU.name,rarity=aU.rarity,gifted=a0<=0}
break
end
end
end
end

if not aS then
if not T then
T=true
log"all targets complete"
end
setStatus"idle: all targets complete"
return
end
T=false

local aT
for aU,aV in ipairs(aG)do
if not coreProtected(aU,aV)then
aT=aV
break
end
end
if not aT then
setStatus("no rerollable slot for "..aS.name)
return
end

local aU={
RollToGifted=aS.gifted==true,
RollToLegendary=aS.rarity=="Legendary",
RollToMythic=aS.rarity=="Mythic",
RollToMutation=false,
}
local aV=aS.name..(aS.gifted and" [gifted]"or"").." ("..string.lower(aS.rarity)..")"
performRoll(aT,aU,aF,aV)
end

aD=function(aE)
local aF=N
N=false
P+=1
Q=nil
U=nil
refreshStartButton()
setStatus("stopped: "..tostring(aE))
if aF then log("stop: "..tostring(aE))end
end

local function startBuild()
if N or O then return end
if not y or not z then
log"Events/ClientStatCache module missing"
setStatus"cannot start: game modules missing"
return
end
N=true
P+=1
local aE=P
Q=nil
R=0
S=0
T=false
U=nil
V=0
refreshStartButton()
log"start: building hive with Royal Jelly"
setStatus"starting..."
task.spawn(function()
while N and not O and P==aE do
local aF,aG=pcall(tick)
if not aF then
log("error: "..tostring(aG))
setStatus("error: "..tostring(aG))
task.wait(0.5)
end
task.wait(f)
end
end)
end

connect(av.MouseButton1Click,function()
if N then
aD"user pressed stop"
else
startBuild()
end
end)

connect(aw.MouseButton1Click,function()
M.autoBlue=not M.autoBlue
refreshToggles()
end)

connect(ax.MouseButton1Click,function()
M.autoRed=not M.autoRed
refreshToggles()
end)

connect(ai.MouseButton1Click,destroy)

setActiveTab"Common"
refreshStartButton()
refreshToggles()
refreshIdleSummary()
log"ready: set targets, then run autohive start"

task.spawn(function()
while not O do
if not N then
pcall(refreshIdleSummary)
end
task.wait(1.5)
end
end)
