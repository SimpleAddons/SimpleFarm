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
local media="Interface\\AddOns\\SimpleFarm\\Media\\"
function trim.panel(frame,major)
    local pad=major and 8 or 4
    local base=surface(frame,.065,.05,.04)
    local tex={0,22/1024,1-22/1024,1}
    local vert={0,22/512,1-22/512,1}
    for x=1,3 do
        for y=1,3 do
            local t=frame:CreateTexture(nil,"BACKGROUND",nil,-5)
            t:SetTexture(media.."Treasury")
            -- Each slice has two unambiguous corner anchors, including small cards.
            local left=x==3 and "RIGHT" or "LEFT"
            local top=y==3 and "BOTTOM" or "TOP"
            if x==2 and y==2 then
                t:SetPoint("TOPLEFT",pad,-pad)
                t:SetPoint("BOTTOMRIGHT",-pad,pad)
            elseif x==2 then
                t:SetPoint(top.."LEFT",pad,0)
                t:SetPoint(top.."RIGHT",-pad,0)
                t:SetHeight(pad)
            elseif y==2 then
                t:SetPoint("TOP"..left,0,-pad)
                t:SetPoint("BOTTOM"..left,0,pad)
                t:SetWidth(pad)
            else
                t:SetPoint(top..left)
                t:SetSize(pad,pad)
            end
            t:SetTexCoord(tex[x],tex[x+1],vert[y],vert[y+1])
        end
    end
    return base
end

function trim.inset(parent)
    local base=surface(parent,.122,.127,.128)
    base:SetTexture(media.."Hide")
    base:SetVertexColor(.87,.86,.84)
    line(parent,"TOP",0,0,0,.65,.45,.22,.9)
    line(parent,"LEFT",0,0,0,.39,.26,.13,.9)
    line(parent,"RIGHT",0,0,0,.29,.19,.09,.95)
    line(parent,"BOTTOM",0,0,0,.44,.30,.16,.9)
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
    local art=selected and "Ember" or control.primary and "Bullion" or hover and "Rivet" or "Bronze"
    local toggle=control.statusToggle and selected
    for _,tex in ipairs(control.skin) do
        tex:SetTexture(media..art)
        if toggle then tex:SetVertexColor(.36,1,.45,1)
        elseif selected then tex:SetVertexColor(.83,.77,.64,1)
        elseif not hover and not control.primary then tex:SetVertexColor(.73,.65,.55,muted and .52 or 1)
        else tex:SetVertexColor(1,1,1,1) end
        tex:Show()
    end
    control.caption:SetShadowColor(0,0,0,.95)
    control.caption:SetShadowOffset(1,-1)
    if toggle then control.caption:SetTextColor(.69,1,.63)
    elseif selected or hover or control.primary then control.caption:SetTextColor(1,.87,.52)
    elseif muted then control.caption:SetTextColor(.64,.58,.48)
    else control.caption:SetTextColor(1,.953,.855) end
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
