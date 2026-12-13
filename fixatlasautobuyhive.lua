local a=getgenv()
local function P(b,c)return b=="Purchase"and type(c)=="table"and c.Category=="HiveSlot"and c.Type~="Hive Slot"end
local function C(b)local c={}for d,e in pairs(b)do c[d]=e end;c.Type="Hive Slot"return c end
local b=false
if not a.__hiveSlotFixV2Namecall then
a.__hiveSlotFixV2Namecall,a.__hiveSlotFixV2NamecallCount,b=true,0,true
local c
c=hookmetamethod(game,"__namecall",newcclosure(function(d,...)
if getnamecallmethod()=="InvokeServer"and typeof(d)=="Instance"and d.Name=="ItemPackageEvent"then
local e=table.pack(...)
if e.n>=2 and P(e[1],e[2])then a.__hiveSlotFixV2NamecallCount+=1;e[2]=C(e[2]);return c(d,table.unpack(e,1,e.n))end
end
return c(d,...)
end))
end
if not a.__hiveSlotFixV2Proto and not a.__hiveSlotTypeShim2 then
a.__hiveSlotFixV2Proto,a.__hiveSlotFixV2ProtoCount,b=true,0,true
local c
c=hookfunction(Instance.new"RemoteFunction".InvokeServer,newcclosure(function(d,e,f,...)
if typeof(d)=="Instance"and d.Name=="ItemPackageEvent"and P(e,f)then a.__hiveSlotFixV2ProtoCount+=1;f=C(f)end
return c(d,e,f,...)
end))
end
return b and"installed"or"already installed"
