local _,ns=...
local trim={}
ns.FarmTrim=trim

local function line(frame,side,inset,start,finish,r,g,b,a)
    local bar=frame:CreateTexture(nil,"BORDER",nil,1)
    if side=="TOP" or side=="BOTTOM" then
        local y=side=="TOP" and -inset or inset
        bar:SetPoint(side.."LEFT",start,y)
        bar:SetPoint(side.."RIGHT",-finish,y)
        bar:SetHeight(1)
    else
        local x=side=="LEFT" and inset or -inset
        bar:SetPoint("TOP"..side,x,-start)
        bar:SetPoint("BOTTOM"..side,x,finish)
        bar:SetWidth(1)
    end
    bar:SetColorTexture(r,g,b,a or 1)
    return bar
end

local function surface(frame,r,g,b)
    local base=frame:CreateTexture(nil,"BACKGROUND",nil,-7)
    base:SetAllPoints()
    base:SetColorTexture(r,g,b,.995)
    return base
end

-- A single metal surround on the window. Group boxes use a shallow inset.
function trim.panel(frame,major)
    local base=surface(frame,.072,.076,.078)
    local grain=frame:CreateTexture(nil,"BACKGROUND",nil,-6)
    grain:SetPoint("TOPLEFT",3,-3)
    grain:SetPoint("BOTTOMRIGHT",-3,3)
    grain:SetTexture("Interface\\AddOns\\SimpleFarm\\Media\\Parchment")
    grain:SetDesaturated(true)
    grain:SetVertexColor(.22,.225,.23,major and .2 or .34)
    if major and frame.SetBackdrop then
        frame:SetBackdrop({edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",edgeSize=17})
        frame:SetBackdropBorderColor(.74,.67,.54,1)
    end
    local depth=major and 6 or 1
    for _,side in ipairs({"TOP","LEFT","RIGHT","BOTTOM"}) do
        line(frame,side,depth,depth,depth,.019,.017,.012)
    end
    line(frame,"TOP",depth+1,depth+1,depth+1,.56,.45,.31,.85)
    line(frame,"BOTTOM",depth+1,depth+1,depth+1,.34,.28,.21,.8)
    if major then
        for _,side in ipairs({"TOP","BOTTOM"}) do
            line(frame,side,8,18,18,.77,.56,.29,.7)
        end
    end
    return base
end

function trim.inset(parent)
    local base=surface(parent,.122,.127,.128)
    line(parent,"TOP",0,0,0,.27,.26,.23,.66)
    line(parent,"BOTTOM",0,0,0,.03,.028,.026)
    return base
end

function trim.highlight(row)
    local over=row:CreateTexture(nil,"HIGHLIGHT")
    over:SetAllPoints()
    over:SetColorTexture(.96,.74,.39,.11)
    local bar=row:CreateTexture(nil,"HIGHLIGHT")
    bar:SetPoint("TOPLEFT",0,-1)
    bar:SetPoint("BOTTOMLEFT",0,1)
    bar:SetWidth(2)
    bar:SetColorTexture(.94,.68,.29,1)
end

function trim.button(control)
    local selected=control.layerActive
    local muted=not control:IsEnabled() and not selected
    local hover=control.hovered and not muted
    if not control.edge then
        for _,texture in ipairs(control.skin) do texture:Hide() end
        control.surface=surface(control,.18,.18,.17)
        control.edge=line(control,"TOP",0,1,1,.44,.38,.29)
        line(control,"LEFT",0,1,1,.31,.29,.25)
        line(control,"RIGHT",0,1,1,.07,.06,.05)
        line(control,"BOTTOM",0,0,0,.024,.02,.018)
        control.accent=line(control,"BOTTOM",1,1,1,.95,.7,.33)
        control.caption:SetShadowColor(0,0,0,.88)
        control.caption:SetShadowOffset(1,-1)
    end
    if selected then
        control.surface:SetColorTexture(.24,.285,.22,1)
        control.caption:SetTextColor(1,.86,.55)
    elseif muted then
        control.surface:SetColorTexture(.102,.107,.109,1)
        control.caption:SetTextColor(.63,.63,.6)
    elseif hover then
        control.surface:SetColorTexture(.285,.24,.18,1)
        control.caption:SetTextColor(1,.91,.72)
    else
        control.surface:SetColorTexture(.17,.174,.171,1)
        control.caption:SetTextColor(.94,.912,.85)
    end
    control.edge:SetColorTexture(.63,.53,.39,(selected or hover) and 1 or .58)
    control.accent:SetShown(selected or false)
    control.caption:Show()
end

-- Status and time have independent bounds. The colon never shares a glyph
-- box with the adjacent digits, even at fractional UI scales.
function trim.clock(parent,right,top,large)
    local clock=CreateFrame("Frame",nil,parent)
    local size=large and 16 or 13
    local slot=large and 36 or 31
    local width=3*slot+16
    clock:SetPoint("TOPRIGHT",right,-top)
    clock:SetSize(width,24)
    trim.inset(clock)
    local function field(x,w)
        local t=clock:CreateFontString(nil,"OVERLAY")
        t:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,"")
        t:SetPoint("LEFT",x,0)
        t:SetSize(w,21)
        t:SetWordWrap(false)
        t:SetJustifyH("CENTER")
        t:SetTextColor(.99,.91,.75)
        return t
    end
    local hours=field(3,slot)
    local minutes=field(8+slot,slot)
    local seconds=field(13+2*slot,slot)
    for _,x in ipairs({3+slot,8+2*slot}) do
        local colon=field(x,5)
        colon:SetText(":")
        colon:SetTextColor(.8,.67,.47)
    end
    local state,recording
    if large then
        state=ns.FarmUI.font(clock,14)
        state:SetPoint("RIGHT",clock,"LEFT",-10,0)
        state:SetJustifyH("RIGHT")
        state:SetSize(125,20)
        state:SetWordWrap(false)
    else
        recording=clock:CreateTexture(nil,"OVERLAY")
        recording:SetSize(14,14)
        recording:SetPoint("RIGHT",clock,"LEFT",-11,0)
        recording:SetTexture("Interface\\COMMON\\Indicator-Yellow")
        recording:SetVertexColor(1,.045,.025,1)
    end
    function clock:update(elapsed,active)
        local n=math.floor(elapsed)
        hours:SetText(("%02d"):format(math.floor(n/3600)))
        minutes:SetText(("%02d"):format(math.floor(n/60)%60))
        seconds:SetText(("%02d"):format(n%60))
        if recording then
            recording:SetShown(active and true or false)
        else
            state:SetText(active and "Recording" or "Paused")
            if active then state:SetTextColor(.62,.82,.61) else state:SetTextColor(.73,.72,.67) end
        end
    end
    return clock
end
