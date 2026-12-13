local g=getgenv()
local function P(a,b)return a=="Purchase"and type(b)=="table"and b.Category=="HiveSlot"and b.Type~="Hive Slot"end
local function C(t)local c={}for k,v in pairs(t)do c[k]=v end;c.Type="Hive Slot";c.Amount=c.Amount or 1;return c end
local done=false
if not g.__hiveSlotFixV2Namecall then
g.__hiveSlotFixV2Namecall,g.__hiveSlotFixV2NamecallCount,done=true,0,true
local old
old=hookmetamethod(game,"__namecall",newcclosure(function(s,...)
if getnamecallmethod()=="InvokeServer"and typeof(s)=="Instance"and s.Name=="ItemPackageEvent"then
local a=table.pack(...)
if a.n>=2 and P(a[1],a[2])then g.__hiveSlotFixV2NamecallCount+=1;a[2]=C(a[2]);return old(s,table.unpack(a,1,a.n))end
end
return old(s,...)
end))
end
if not g.__hiveSlotFixV2Proto then
g.__hiveSlotFixV2Proto,g.__hiveSlotFixV2ProtoCount,done=true,0,true
local h
h=hookfunction(Instance.new("RemoteFunction").InvokeServer,newcclosure(function(s,a,b,...)
if typeof(s)=="Instance"and s.Name=="ItemPackageEvent"and P(a,b)then g.__hiveSlotFixV2ProtoCount+=1;b=C(b)end
return h(s,a,b,...)
end))
end
if not g.__fcdShim then
g.__fcdShim,g.__fcdShimCount,done=true,0,true
local old
old=hookfunction(fireclickdetector,newcclosure(function(cd,d,e,...)
if type(e)~="string"then g.__fcdShimCount+=1;e="MouseClick"end
return old(cd,d,e,...)
end))
end
return done and "installed" or "already installed"
